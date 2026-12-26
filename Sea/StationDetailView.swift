import SwiftUI
import TideKit
import TideUI

struct StationDetailView: View {
    @Environment(AppModel.self) private var model
    let favorite: Favorite

    @AppStorage(AlertFeedback.settingKey) private var alertFeedback = true
    @State private var reader = ReadAloud()
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    /// Changes whenever the set of alerts does.
    private func alertKey(_ snap: StationSnapshot?) -> String {
        guard let snap else { return "" }
        let d = snap.display(at: .now)
        return (d.warnings.map { "\($0.id)\($0.detail ?? "")" } + d.otherAlerts.map(\.id)).joined(separator: ",")
    }

    /// Simulator testing only: `-scrollTo 0.5` opens the page halfway down, for screenshots.
    private static var testScrollAnchor: UnitPoint? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-scrollTo"), args.count > i + 1, let y = Double(args[i + 1]) { return UnitPoint(x: 0, y: y) }
        #endif
        return nil
    }

    /// Read aloud's scrolling: the page's height, and how far through the current part it has scrolled.
    @State private var viewport: CGFloat = 0
    @State private var readAnchor: CGFloat = 0

    var body: some View {
        let snap = model.snapshots[favorite.id]
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let snap { VStack(alignment: .leading, spacing: 20) { AlertTitles(snap: snap) }.readAloudTarget(.rightNow, reader) }
                if let snap {
                    // The user's order (session 7): the everyday parts first, the technical ones later, so
                    // read aloud (top to bottom) can be stopped once enough has been heard.
                    AlertsSection(snap: snap, reader: reader).readAloudTarget(.alerts, reader)
                    MinusTideList(snap: snap).readAloudTarget(.minusTides, reader)
                    // The widgets (not read aloud: they repeat "Right now"); Top Shelf cards on Apple TV.
                    WidgetPreviews(snap: snap)
                    BeachForecastSection(snap: snap).readAloudTarget(.beachForecast, reader)
                    ForecastSection(snap: snap).readAloudTarget(.forecast, reader)
                    RunUpSection(snap: snap).readAloudTarget(.runUp, reader)
                    RatioSection(snap: snap).readAloudTarget(.ratio, reader)
                    BoatGuideSection(snap: snap).readAloudTarget(.boat, reader)
                    BuoyReadingsSection(snap: snap).readAloudTarget(.buoys, reader)
                    SourcesView(snap: snap).readAloudTarget(.sources, reader)
                } else {
                    ProgressView("Loading \(favorite.displayName)…")
                        .frame(maxWidth: .infinity)
                }
                OverridesForm(favorite: favorite)
                if let snap {
                    if !snap.errors.isEmpty {
                        HeadedBox("Problems") {
                            ForEach(snap.errors.sorted(by: { $0.key < $1.key }), id: \.key) { k, v in
                                Label("\(k): \(v)", systemImage: "exclamationmark.triangle")
                                    .font(.caption)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .tvFocusable()
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .defaultScrollAnchor(Self.testScrollAnchor)
        // Follow the reading down the page.
        // Follow the reading down the page: each part's top comes into view as it starts, then the page
        // moves on through long parts (a full alert) sentence by sentence.
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewport = $0 }
        .onChange(of: reader.current) { _, part in
            guard let part else { return }
            readAnchor = 0
            withAnimation(.easeInOut(duration: 0.4)) { proxy.scrollTo(part, anchor: UnitPoint(x: 0.5, y: 0.02)) }
        }
        .onChange(of: reader.progress) { _, p in
            // Only parts taller than the screen move along, and only forward (session 13: a short part, the
            // bar report, crept backward). The words being read stay a quarter of the way down: scrollTo puts
            // the part's point a·h at a·viewport, so a = (p·h − viewport/4) / (h − viewport).
            guard let part = reader.current, p > 0, let h = reader.heights[part], h > viewport, viewport > 0 else { return }
            let a = min(1, max(0, (p * h - 0.25 * viewport) / (h - viewport)))
            guard a > readAnchor else { return }
            readAnchor = a
            withAnimation(.easeInOut(duration: 0.6)) { proxy.scrollTo(part, anchor: UnitPoint(x: 0.5, y: a)) }
        }
        }
        .overlay(alignment: .bottom) {
            if reader.isActive && !voiceOver { ReadAloudControls(reader: reader) }
        }
        .onDisappear { reader.stop() }
        #if DEBUG
        // Simulator testing only: `-readAloud` starts reading once the data is in.
        .task(id: snap == nil) {
            if let snap, ProcessInfo.processInfo.arguments.contains("-readAloud"), !reader.isActive {
                reader.start(ReadAloudScript.make(snap, boat: model.boat))
                // `-pauseAfter <s>`: press Pause after that many seconds.
                let args = ProcessInfo.processInfo.arguments
                if let i = args.firstIndex(of: "-pauseAfter"), args.count > i + 1, let t = Double(args[i + 1]) {
                    try? await Task.sleep(for: .seconds(t))
                    reader.togglePause()
                }
            }
        }
        #endif
        .onChange(of: voiceOver) { _, on in if on { reader.stop() } }
        #if os(tvOS)
        .onPlayPauseCommand { if reader.isActive { reader.togglePause() } else if let snap { reader.start(ReadAloudScript.make(snap, boat: model.boat)) } }
        #endif
        #if !os(tvOS)
        // New alerts for the location on screen: vibration, sound and a VoiceOver announcement.
        .task(id: alertKey(snap)) {
            guard let snap, snap.warnings != nil, alertFeedback,
                  let new = AlertFeedback.takeNew(snap.display(at: .now), favoriteID: favorite.id) else { return }
            AlertFeedback.play(new)
        }
        #endif
        .navigationTitle(favorite.displayName)
        .toolbar {
            if !voiceOver, let snap {
                ToolbarItem {
                    Button {
                        if reader.isActive { reader.stop() } else { reader.start(ReadAloudScript.make(snap, boat: model.boat)) }
                    } label: {
                        Label(reader.isActive ? "Stop reading" : "Read aloud", systemImage: reader.isActive ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    }
                    .accessibilityInputLabels(["Read aloud", "Read", "Speak"])
                }
            }
            ToolbarItem {
                if model.refreshing.contains(favorite.id) {
                    ProgressView().accessibilityLabel("Refreshing")
                } else {
                    Button { Task { await model.refresh(favorite, force: true) } } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    .accessibilityInputLabels(["Refresh", "Reload", "Update"])
                }
            }
        }
        .task(id: favorite.id) {
            // VoiceOver says once if this location's readings are old (3 hours or more).
            if let note = model.snapshots[favorite.id].flatMap({ Speech().staleNote($0.display(at: .now)) }) {
                try? await Task.sleep(for: .seconds(1))
                AccessibilityNotification.Announcement(note).post()
            }
        }
        .modifier(KeepFresh(favorite: favorite))
    }
}

/// Refreshes whatever is due (alerts after 30 minutes) when a location is opened or the app comes back to it,
/// and every 5 minutes while it stays on screen, so an open page doesn't keep showing old alerts.
struct KeepFresh: ViewModifier {
    let favorite: Favorite
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase

    private struct Key: Hashable { let id: String, away: Bool }

    func body(content: Content) -> some View {
        content.task(id: Key(id: favorite.id, away: phase == .background)) {
            guard phase != .background else { return }
            while !Task.isCancelled {
                // Its own task, so leaving the page meanwhile doesn't cut the downloads off.
                let fav = model.favorites.first { $0.id == favorite.id } ?? favorite
                await Task { await model.refresh(fav) }.value
                try? await Task.sleep(for: .seconds(5 * 60))
            }
        }
    }
}

/// The three widget sizes at their real point sizes, side by side when there's room.
struct WidgetPreviews: View {
    @Environment(AppModel.self) private var model
    let snap: StationSnapshot

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { ctx in
            let d = snap.display(at: ctx.date)
            VStack(alignment: .leading, spacing: 16) {
            #if os(tvOS)
            // The Top Shelf card (Apple TV has no widgets). tvOS text is ~2.15× larger than iOS.
            VStack(alignment: .leading, spacing: 12) {
                Text("Top Shelf preview").font(.headline).foregroundStyle(.secondary)
                ExtraLargeTideView(d, pager: .disabled)
                    .padding(36)
                    .frame(width: 1280, height: 720, alignment: .topLeading)
                    .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 24))
                    .environment(\.colorScheme, .dark)
            }
            .tvFocusable()
            VStack(alignment: .leading, spacing: 12) {
                Text("Top Shelf preview: Sea").font(.headline).foregroundStyle(.secondary)
                ExtraLargeSeaView(d, boat: model.boat, pager: .disabled)
                    .padding(36)
                    .frame(width: 1280, height: 720, alignment: .topLeading)
                    .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 24))
                    .environment(\.colorScheme, .dark)
            }
            .tvFocusable()
            #else
            // Largest first.
            Text("Beach Widgets").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            FlowRow {
                WidgetFrame(size: WidgetMetrics.large) { LargeTideView(d) }
                WidgetFrame(size: WidgetMetrics.medium) { MediumTideView(d) }
                WidgetFrame(size: WidgetMetrics.small, padding: SmallTideView.margin) { SmallTideView(d) }
            }
            Text("Sea Widgets").font(.title3.weight(.semibold)).padding(.top, 8).accessibilityAddTraits(.isHeader)
            FlowRow {
                WidgetFrame(size: WidgetMetrics.large) { LargeSeaView(d, boat: model.boat) }
                ForEach(SeaGraph.allCases, id: \.self) { g in
                    WidgetFrame(size: WidgetMetrics.large) { LargeTopicSeaView(d, graph: g, boat: model.boat) }
                }
                ForEach(SeaGraph.allCases, id: \.self) { g in
                    WidgetFrame(size: WidgetMetrics.medium) { MediumSeaView(d, graph: g, boat: model.boat) }
                }
                ForEach(SeaGraph.allCases, id: \.self) { g in
                    WidgetFrame(size: WidgetMetrics.small, padding: SmallTideView.margin) { SmallSeaView(d, graph: g, boat: model.boat) }
                }
            }
            #endif
            }
        }
    }
}

/// Lays widgets out left to right, wrapping to new rows as the window allows.
struct FlowRow: Layout {
    var spacing: CGFloat = 16

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews)
        let width = rows.map { $0.reduce(0) { $0 + $1.width } + spacing * CGFloat(max(0, $0.count - 1)) }.max() ?? 0
        let height = rows.map { $0.map(\.height).max() ?? 0 }.reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: min(width, proposal.width ?? width), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        var i = 0
        for row in arrange(width: bounds.width, subviews) {
            var x = bounds.minX
            for size in row {
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
                i += 1
            }
            y += (row.map(\.height).max() ?? 0) + spacing
        }
    }

    private func arrange(width: CGFloat, _ subviews: Subviews) -> [[CGSize]] {
        var rows: [[CGSize]] = [[]]
        var x: CGFloat = 0
        for v in subviews {
            let size = v.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                rows.append([])
                x = 0
            }
            rows[rows.count - 1].append(size)
            x += size.width + spacing
        }
        return rows
    }
}

/// Shows a widget view at its real point size with a widget-like background.
/// Home Screen widget sizes for this iPhone, so the previews look exactly like the real widgets (and
/// fit on an iPhone SE). iPad and Mac keep the large-iPhone sizes.
enum WidgetMetrics {
    /// (small side, medium/large width, large height) by screen size in points.
    private static var sizes: (small: CGFloat, wide: CGFloat, tall: CGFloat) {
        #if os(iOS)
        guard UIDevice.current.userInterfaceIdiom == .phone,
              let screen = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.screen }).first
        else { return (170, 364, 382) }
        let w = min(screen.bounds.width, screen.bounds.height), h = max(screen.bounds.width, screen.bounds.height)
        switch w {
        case 428...: return (170, 364, 382)                  // Pro Max, Plus
        case 414..<428: return (169, 360, 379)               // 11, XR, older Plus
        case 390..<414: return (158, 338, 354)               // 12 – 17, Pro
        case 375..<390: return h > 700 ? (155, 329, 345) : (148, 321, 324)  // mini, X · SE
        default: return (141, 292, 311)                      // 320 pt
        }
        #else
        return (170, 364, 382)
        #endif
    }
    static var small: CGSize { .init(width: sizes.small, height: sizes.small) }
    static var medium: CGSize { .init(width: sizes.wide, height: sizes.small) }
    static var large: CGSize { .init(width: sizes.wide, height: sizes.tall) }
}

struct WidgetFrame<Content: View>: View {
    let size: CGSize
    var padding: CGFloat = 16
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.quaternary))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }
}

/// Tide Pool Planning (user-approved, session 7; was "Daylight minus tides"): each daylight minus tide
/// in the 3-month search as one sentence, with the window it stays at −2 ft or lower with the sun up.
struct MinusTideList: View {
    let snap: StationSnapshot

    var body: some View {
        HeadedBox("Tide Pool Planning") {
            VStack(alignment: .leading, spacing: 6) {
                let upcoming = snap.tide?.minusTides.filter { $0.daylightEnd > .now } ?? []
                if upcoming.isEmpty {
                    Text("No tides ≤ −2.0 ft during daylight within the next \(Speech.tidePoolMonths) months. Maybe consider dock fouling instead.")
                        .accessibilityLabel(Text(spoken: Speech().tidePoolNone()))
                        .tvFocusable()
                }
                ForEach(upcoming, id: \.lowTime) { m in
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Ideal tides will be \(Fmt.feet(m.bestHeight)) ft during daylight hours on \(Speech().longDate(m.bestTime)) at \(Fmt.time(m.bestTime))")
                        Text("sun up and ≤ −2 ft \(Fmt.time(m.daylightStart))–\(Fmt.time(m.daylightEnd))")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .monospacedDigit()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(spoken: Speech().tidePool(m) + " With the sun up and at minus 2 feet or lower from \(Speech().clock(m.daylightStart)) to \(Speech().clock(m.daylightEnd))."))
                    .tvFocusable()
                }
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            SourceLink(title: "National Oceanic and Atmospheric Administration (NOAA) tide predictions for \(snap.station.id)", url: Links.tideStation(snap.station.id))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct SourcesView: View {
    let snap: StationSnapshot
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HeadedBox("Data sources") {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                ForEach(Self.rows(snap), id: \.0) { k, v, url in row(k, v, url) }
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            .selectable()
            .tvFocusable()
        }
    }

    /// Label beside its value; at accessibility text sizes, label above value so neither is squeezed.
    @ViewBuilder private func row(_ k: String, _ v: String, _ url: URL? = nil) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                Text(k).foregroundStyle(.secondary)
                value(k, v, url)
            }
            .padding(.bottom, 4)
        } else {
            GridRow {
                Text(k).foregroundStyle(.secondary)
                value(k, v, url)
            }
        }
    }

    /// The model row is the app's own text; station names and the rest are NOAA's.
    static func spoken(_ k: String, _ v: String) -> String {
        k == "Model forecasts" ? Speech.ownText(v) : Speech.spokenAbbreviations(v)
    }

    @ViewBuilder private func value(_ k: String, _ v: String, _ url: URL?) -> some View {
        let text = Text(v).accessibilityLabel(Text(spoken: Self.spoken(k, v)))
        #if os(tvOS)
        text
        #else
        if let url { Link(destination: url) { text.multilineTextAlignment(.leading) } } else { text }
        #endif
    }

    /// Label, value and link of each row; also read aloud.
    static func rows(_ snap: StationSnapshot) -> [(String, String, URL?)] {
        var out: [(String, String, URL?)] = []
        if let p = snap.place {
            out.append(("Nearest beach", String(format: "%@ (%.3f, %.3f)", p.name, p.latitude, p.longitude), nil))
        }
        let tideDistance = snap.place.map { p in
            String(format: " · %.0f nm", Geo.distanceNM(lat1: p.latitude, lon1: p.longitude, lat2: snap.station.latitude, lon2: snap.station.longitude))
        } ?? ""
        out.append(("Tide station", "\(snap.station.name) \(snap.station.id)\(tideDistance) (\(snap.station.isReference ? "6-minute predictions" : "interpolated from high/low"))",
                    Links.tideStation(snap.station.id)))
        out.append(("Wave buoy", buoy(snap.buoy?.waveStation, snap.buoy?.waveDistanceNM), snap.buoy?.waveStation.flatMap { Links.buoy($0.id) }))
        out.append(("Wind station", buoy(snap.buoy?.windStation, snap.buoy?.windDistanceNM), snap.buoy?.windStation.flatMap { Links.buoy($0.id) }))
        out.append(("Swell buoy", buoy(snap.buoy?.swellStation, snap.buoy?.swellDistanceNM) + " (run-up index)", snap.buoy?.swellStation.flatMap { Links.buoy($0.id) }))
        out.append(("Marine zone", snap.sources?.marineZone ?? "—", snap.sources?.marineZone.flatMap(Links.alerts)))
        out.append(("Shore zone", snap.sources?.shoreZone ?? "—", snap.sources?.shoreZone.flatMap(Links.alerts)))
        out.append(("County / fire zone", [snap.sources?.county, snap.sources?.fireZone].compactMap { $0 }.joined(separator: " / ") + " (app alerts only)", nil))
        out.append(("Nearest bar", bar(snap.warnings?.bar), snap.warnings?.bar == nil ? nil : Links.bars))
        if let f = snap.seaForecast {
            out.append(("Model forecasts", String(format: "NOAA Global Forecast System (GFS) pressure and WaveWatch III swell near %.2f, %.2f (via the Pacific Islands Ocean Observing System, PacIOOS)", f.latitude, f.longitude), nil))
        }
        if let w = snap.seaForecast?.observed {
            out.append(("Weather station", "\(w.stationID) \(w.name): past rain and fog", URL(string: "https://www.weather.gov/wrh/timeseries?site=\(w.stationID)")))
        }
        out.append(("Updated", [
            snap.tide.map { "tide \($0.fetchedAt.formatted(date: .omitted, time: .shortened))" },
            snap.buoy.map { "buoy \($0.fetchedAt.formatted(date: .omitted, time: .shortened))" },
            snap.warnings.map { "alerts \($0.fetchedAt.formatted(date: .omitted, time: .shortened))" },
            snap.forecast.map { "forecast \($0.fetchedAt.formatted(date: .omitted, time: .shortened))" },
        ].compactMap { $0 }.joined(separator: " · "), nil))
        return out
    }

    private static func buoy(_ b: BuoyStation?, _ d: Double?) -> String {
        guard let b else { return "—" }
        return "\(b.id) \(b.name == b.id ? "" : b.name)" + (d.map { String(format: " · %.0f nm", $0) } ?? "")
    }

    private static func bar(_ r: BarReport?) -> String {
        guard let r else { return "None within 40 nm" }
        let age = r.time.map { " · reported \($0.formatted(date: .abbreviated, time: .shortened))" } ?? ""
        return "\(r.name) · \(r.status)" + (r.distanceNM.map { String(format: " · %.0f nm", $0) } ?? "") + age
    }
}

struct OverridesForm: View {
    @Environment(AppModel.self) private var model
    let favorite: Favorite
    @State private var wave = ""
    @State private var wind = ""
    @State private var marine = ""
    @State private var shore = ""

    var body: some View {
        HeadedBox("Override sources (leave blank for automatic)") {
            VStack(alignment: .leading, spacing: 8) {
                Picker("Tide station", selection: Binding(
                    get: { favorite.station.id },
                    set: { id in if let s = tideChoices.first(where: { $0.id == id }) { model.setTideStation(favorite.id, s) } }
                )) {
                    ForEach(tideChoices) { s in Text(s.displayName).tag(s.id) }
                }
                field("Wave buoy ID", "46050", $wave)
                field("Wind station ID", "NWPO3", $wind)
                field("Marine zone", "PZZ252", $marine)
                field("Shore zone", "ORZ001", $shore)
                Button("Apply") {
                    func clean(_ s: String) -> String? {
                        let t = s.trimmingCharacters(in: .whitespaces).uppercased()
                        return t.isEmpty ? nil : t
                    }
                    model.updateOverrides(favorite.id, SourceOverrides(
                        waveBuoyID: clean(wave), windBuoyID: clean(wind), marineZone: clean(marine), shoreZone: clean(shore)
                    ))
                }
                .buttonStyle(.borderedProminent)
                .accessibilityInputLabels(["Apply", "Apply overrides", "Save"])
            }
        }
        .task { await model.loadStationsIfNeeded() }
        .onAppear(perform: load)
        .onChange(of: favorite.id) { load() }
    }

    /// The closest tide stations, always including the current one.
    private var tideChoices: [TideStation] {
        let near = model.allStations.nearest(toLatitude: favorite.latitude, longitude: favorite.longitude, limit: 8).map(\.0)
        return near.contains { $0.id == favorite.station.id } ? near : [favorite.station] + near
    }

    private func load() {
        wave = favorite.overrides.waveBuoyID ?? ""
        wind = favorite.overrides.windBuoyID ?? ""
        marine = favorite.overrides.marineZone ?? ""
        shore = favorite.overrides.shoreZone ?? ""
    }

    /// The name above the field, an example inside it: a long hint inside the field was shrunk to fit
    /// at large text sizes.
    private func field(_ label: String, _ example: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.callout).foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(label, text: text, prompt: Text("e.g. \(example)"))
                .roundedField()
            .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.characters)
                #endif
        }
    }
}
