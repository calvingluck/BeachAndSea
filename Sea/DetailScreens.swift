import SwiftUI
import TideKit
import TideUI

/// A screen opened from a row of "Right now" (1.1; user, December 25, 2026). What a screen shows is no longer
/// on the location page, which keeps that page short.
enum DetailScreen: Hashable {
    /// An alert, by `NWSAlert.screenKey`.
    case alert(String)
    case noAlerts, bar, beachForecast, seas, seaTemperature, tide, wind
    /// A widget with its details and description.
    case widget(WidgetPage)
    case moreWidgets
    /// Off the location page since they're long; a line there opens each (user, December 25, 2026).
    case boatGuide, buoyReadings

    #if DEBUG
    /// Simulator testing only: `-openDetail <alert|noAlerts|bar|beach|seas|seaTemperature|tide|wind|widgetWind|widgetBeach|widgetSea|moreWidgets|boatGuide|buoyReadings>`; `alert` is the first one.
    @MainActor static func fromArguments(_ snap: StationSnapshot) -> DetailScreen? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-openDetail"), args.count > i + 1 else { return nil }
        return switch args[i + 1] {
        case "alert": snap.ordered(snap.warnings?.alerts ?? [], now: .now).first.map { .alert($0.screenKey) }
        case "noAlerts": .noAlerts
        case "bar": .bar
        case "beach": .beachForecast
        case "widgetWind": .widget(.init(kind: .wind, size: .medium))
        case "widgetBeach": .widget(.init(kind: .beach, size: .large))
        case "widgetSea": .widget(.init(kind: .sea, size: WidgetMetrics.hasExtraLarge ? .extraLarge : .large))
        case "moreWidgets": .moreWidgets
        case "boatGuide": .boatGuide
        case "buoyReadings": .buoyReadings
        case "seas": .seas
        case "seaTemperature": .seaTemperature
        case "tide": .tide
        case "wind": .wind
        default: nil
        }
    }
    #endif
}

/// A row of "Right now" that opens its detail screen: the whole row is the button, with ">" at its end.
struct DetailLink<Content: View>: View {
    let screen: DetailScreen
    /// The approved spoken sentence; VoiceOver adds "button" and the hint.
    let spoken: String
    let names: [String]
    var hint = "Opens details."
    @ViewBuilder let content: Content

    var body: some View {
        NavigationLink(value: screen) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                content.frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            }
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(DetailRowStyle())
        .accessibilityLabel(Text(spoken: spoken))
        .accessibilityHint(hint)
        .accessibilityInputLabels(names)
    }
}

/// Keeps the row's own colors; shows a press, and focus on Apple TV.
struct DetailRowStyle: ButtonStyle {
    @Environment(\.isFocused) private var focused

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            #if os(tvOS)
            .padding(.horizontal, 10)
            .background(RoundedRectangle(cornerRadius: 14).fill(focused ? Color.white.opacity(0.14) : .clear))
            #endif
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

/// A scrolling page that read aloud can read: it follows the spoken words, shows the floating controls and
/// adds the speaker button. The location page and the detail screens use it.
struct ReadAloudPage<Content: View>: View {
    let reader: ReadAloud
    var anchor: UnitPoint? = nil
    /// Nil until there's something to read.
    let script: (() -> [(ReadAloud.Target, [String])])?
    /// A button after the speaker (the location page's Refresh).
    var trailing: AnyView? = nil
    @ViewBuilder let content: Content

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var viewport: CGFloat = 0
    @State private var readAnchor: CGFloat = 0

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) { content }.padding()
            }
            .defaultScrollAnchor(anchor)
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
        .onChange(of: voiceOver) { _, on in if on { reader.stop() } }
        #if os(tvOS)
        .onPlayPauseCommand { if reader.isActive { reader.togglePause() } else if let script { reader.start(script()) } }
        #endif
        .toolbar {
            if !voiceOver, let script {
                ToolbarItem {
                    Button {
                        if reader.isActive { reader.stop() } else { reader.start(script()) }
                    } label: {
                        Label(reader.isActive ? "Stop reading" : "Read aloud", systemImage: reader.isActive ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    }
                    .accessibilityInputLabels(["Read aloud", "Read", "Speak"])
                }
            }
            if let trailing { ToolbarItem { trailing } }
        }
    }
}

/// One "Right now" row in full: what it covers first, the explanation at the bottom.
struct DetailScreenView: View {
    let favorite: Favorite
    let screen: DetailScreen
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var reader = ReadAloud()
    @State private var width: CGFloat = .infinity
    #if os(iOS)
    @Environment(\.verticalSizeClass) private var verticalSize
    #endif

    /// The parts of a screen in reading order, for read aloud's outline, Back and Forward.
    enum Part: String { case top, graph, readings, notifications, boat, meaning, rank }

    var body: some View {
        // The live snapshot, so the screen follows each refresh.
        let snap = model.snapshots[favorite.id]
        let script = snap.map { s in { DetailScript.make(s, screen, boat: model.boat) } }
        ReadAloudPage(reader: reader, anchor: StationDetailView.testScrollAnchor, script: script) {
            if let snap {
                let d = snap.display(at: .now)
                switch screen {
                case .alert(let id): alert(snap, id)
                case .noAlerts: noAlerts(snap)
                case .bar: bar(snap)
                case .beachForecast: beachForecast(snap, d)
                case .widget(let page): widget(snap, d, page)
                case .moreWidgets: moreWidgets(d)
                case .boatGuide: BoatGuideSection(snap: snap).readAloudTarget(.boat, reader)
                case .buoyReadings: BuoyReadingsSection(snap: snap).readAloudTarget(.buoys, reader)
                case .seas: seas(snap, d)
                case .seaTemperature: seaTemperature(snap, d)
                case .tide: tide(snap, d)
                case .wind: wind(snap, d)
                }
                SafetyNote()
            }
        }
        .navigationTitle(favorite.displayName)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .safeAreaInset(edge: .top, spacing: 0) {
            if case .widget(let page) = screen, isPinned(page), let snap { pinned(page, snap) }
        }
        .modifier(KeepFresh(favorite: favorite))
    }

    /// Medium and small widgets always stay at the top. Larger ones do up to 100% text with the screen upright;
    /// otherwise they scroll away with the rest, so there's room to read (user's choice D). On Apple TV the card
    /// scrolls: it would fill most of the screen.
    private func isPinned(_ page: WidgetPage) -> Bool {
        #if os(tvOS)
        return false
        #else
        if page.size == .medium || page.size == .small { return true }
        #if os(iOS)
        if verticalSize == .compact { return false }
        #endif
        return typeSize <= .large
        #endif
    }

    /// The widget stays at the top while its details scroll under it.
    private func pinned(_ page: WidgetPage, _ snap: StationSnapshot) -> some View {
        VStack(spacing: 0) {
            WidgetPreview(page: page, d: snap.display(at: .now), boat: model.boat, width: width - 32).padding(.vertical, 10)
            Divider()
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(.background)
    }

    // MARK: Parts

    /// The screen's heading; it wraps, since an alert's name can be long.
    private func heading(_ title: String) -> some View {
        Text(title).font(.largeTitle.weight(.bold)).fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    /// The heading and the current reading, as one VoiceOver stop after the heading.
    private func top<V: View>(_ title: String, spoken: [String?], @ViewBuilder _ reading: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            heading(title)
            VStack(alignment: .leading, spacing: 4) { reading() }
                .monospacedDigit()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(spoken: spoken.compactMap { $0 }.joined(separator: " ")))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .tvFocusable()
        .readAloudTarget(.detail, item: Part.top.rawValue, reader)
    }

    private func box<V: View>(_ title: String, _ part: Part, spoken: String? = nil, @ViewBuilder _ content: () -> V) -> some View {
        HeadedBox(title, spoken: spoken) {
            VStack(alignment: .leading, spacing: 10) { content() }
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .readAloudTarget(.detail, item: part.rawValue, reader)
    }

    private func texts(_ t: [String]) -> some View {
        ForEach(t, id: \.self) { OwnText($0).fixedSize(horizontal: false, vertical: true).tvFocusable() }
    }

    /// Name and value; at accessibility sizes the value goes on the next line.
    private func row(_ name: String, _ value: String, _ color: Color = .primary, spoken: String) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                                  : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return layout {
            Text(name).foregroundStyle(Contrast.secondary)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            Text(value).fontWeight(.semibold).foregroundStyle(color)
        }
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken: spoken))
    }

    /// A row of a table of levels, the current one marked by a tint, bold text and a word.
    private func level(_ left: String, _ right: String?, mark: String?, tint: Color, spoken: String) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                                  : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return layout {
            Text(left)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            if let right { Text(right) }
            if let mark { Text(mark).font(.caption.weight(.semibold)) }
        }
        .fontWeight(mark == nil ? .regular : .bold)
        .foregroundStyle(mark == nil ? AnyShapeStyle(Contrast.secondary) : AnyShapeStyle(.primary))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(mark == nil ? .clear : tint.opacity(0.18), in: RoundedRectangle(cornerRadius: 6))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken: spoken))
    }

    private func source(_ text: String) -> some View {
        SpokenText(text).font(.caption).foregroundStyle(Contrast.secondary)
    }

    static func station(_ role: String, _ s: BuoyStation?, _ nm: Double?, _ time: Date?) -> String? {
        guard let s else { return nil }
        return "\(role) \(s.id.uppercased())" + (s.name == s.id ? "" : " \(s.name)")
            + (nm.map { String(format: ", %.0f nm away", $0) } ?? "") + (time.map { ", \(Fmt.age($0, now: .now))" } ?? "")
    }

    @ViewBuilder private func notifications(_ snap: StationSnapshot) -> some View {
        #if !os(tvOS)
        HeadedBox("Notifications") { LocationAlertsRow(id: snap.key) }
        #endif
    }

    // MARK: Alerts and the bar

    @ViewBuilder private func alert(_ snap: StationSnapshot, _ id: String) -> some View {
        if let a = snap.alert(id) {
            let kind = snap.widgetKind(a)
            top(snap.alertTitle(a), spoken: [snap.spokenAlert(a)]) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    snap.badge(a)
                    Text(Fmt.span(a.onset, a.ends, now: .now)).font(.title3.weight(.semibold))
                }
            }
            box("Alert from the National Weather Service", .readings) {
                AlertText(alert: a, title: snap.alertTitle(a), onWidget: kind != nil, zone: snap.zone(of: a), url: snap.alertLink(a)).selectable()
            }
            notifications(snap)
            if let meaning = DetailText.meaning(of: a) {
                box(DetailText.meaningTitle(of: a), .meaning) { texts(meaning) }
            }
            if let kind {
                box("Where it ranks", .rank) {
                    // One VoiceOver stop: "This alert is number 5 of 8 in the order the widgets use, after …"
                    VStack(alignment: .leading, spacing: 6) {
                        Text(DetailText.rankIntro).foregroundStyle(Contrast.secondary)
                        ForEach(Array(DetailText.ranks.enumerated()), id: \.offset) { i, name in
                            level("\(i + 1)  \(name)", nil, mark: kind.rank == i + 1 ? "this alert" : nil, tint: .red, spoken: name)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Speech().rank(kind))
                    .tvFocusable()
                }
            }
        } else {
            top("Alert", spoken: [DetailScript.ended]) { Text(DetailScript.ended) }
            notifications(snap)
        }
    }

    @ViewBuilder private func noAlerts(_ snap: StationSnapshot) -> some View {
        let zones = snap.sources?.alertZones ?? []
        top("Alerts", spoken: ["No active alerts."]) {
            Label("No active alerts", systemImage: "checkmark.circle").font(.title3.weight(.semibold))
            if !zones.isEmpty { Text("National Weather Service zones \(zones.joined(separator: ", "))").foregroundStyle(Contrast.secondary) }
        }
        notifications(snap)
    }

    @ViewBuilder private func bar(_ snap: StationSnapshot) -> some View {
        if let b = snap.restrictedBar {
            VStack(alignment: .leading, spacing: 20) {
                heading("\(b.name) bar").tvFocusable()
                HeadedBox("Coast Guard bar report") {
                    BarText(report: b).frame(maxWidth: .infinity, alignment: .leading).selectable().tvFocusable()
                }
            }
            .readAloudTarget(.detail, item: Part.top.rawValue, reader)
        } else {
            top("Harbor bar", spoken: [DetailScript.barOpen]) { Text(DetailScript.barOpen) }
        }
        notifications(snap)
        box("What a restricted bar means", .meaning) { texts(DetailText.bar) }
    }

    // MARK: Conditions

    @ViewBuilder private func beachForecast(_ snap: StationSnapshot, _ d: StationSnapshot.Display) -> some View {
        let w = snap.seaForecast?.observed, c = w?.current(at: d.date)
        top("Beach", spoken: [c?.spoken ?? DetailScript.noWeather]) {
            Text(c?.text ?? DetailScript.noWeather).font(.title2.weight(.bold))
            if let w, let c { Text("From \(w.name) (\(w.stationID)), \(Fmt.age(c.time, now: d.date))").foregroundStyle(Contrast.secondary) }
        }
        BeachForecastSection(snap: snap).readAloudTarget(.beachForecast, reader)
        box("What the numbers mean", .meaning) { texts(DetailText.beachForecast) }
    }

    @ViewBuilder private func nextTides(_ d: StationSnapshot.Display) -> some View {
        box("Next tides", .readings) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(d.nextEvents.prefix(4).enumerated()), id: \.offset) { _, e in
                    row("\(e.kind == .high ? "▲ High" : "▼ Low")  \(Fmt.dayTime(e.time, relativeTo: d.date))", "\(Fmt.feet(e.height)) ft",
                        e.height < 0 ? .orange : .primary, spoken: Speech().tideEvent(e, now: d.date))
                }
            }
            .tvFocusable()
        }
    }

    /// The previous high and low, the next ten, and the lowest and highest in 3 months, with dates.
    @ViewBuilder private func tideLists(_ snap: StationSnapshot, _ d: StationSnapshot.Display) -> some View {
        if let t = snap.tide.map({ TideLists($0, now: d.date) }) {
            box("Tides", .readings) {
                tides("Previous", t.previous)
                tides("Next ten", t.next)
                tides("Lowest tides in the next \(Speech.tidePoolMonths) months", t.lowest)
                tides("Highest tides in the next \(Speech.tidePoolMonths) months", t.highest)
            }
        }
    }

    @ViewBuilder private func tides(_ title: String, _ events: [TideEvent]) -> some View {
        if !events.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.subheadline.weight(.semibold)).accessibilityAddTraits(.isHeader)
                ForEach(events, id: \.time) { e in
                    row("\(e.kind == .high ? "▲ High" : "▼ Low")  \(Fmt.day(e.time)) \(Fmt.time(e.time))", "\(Fmt.feet(e.height)) ft",
                        e.height < 0 ? .orange : .primary, spoken: Speech().datedTideEvent(e))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 6)
            .tvFocusable()
        }
    }

    // MARK: Widgets

    /// The widget's topic in full, then what its parts mean, then the introduction (user, December 22, 2026).
    @ViewBuilder private func widget(_ snap: StationSnapshot, _ d: StationSnapshot.Display, _ page: WidgetPage) -> some View {
        if !isPinned(page) {
            WidgetPreview(page: page, d: d, boat: model.boat, width: width)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .tvFocusable()
        }
        heading(page.title).tvFocusable()
        switch page.kind {
        case .beach:
            alertTexts(snap)
            tideLists(snap, d)
            MinusTideList(snap: snap).readAloudTarget(.minusTides, reader)
            RunUpSection(snap: snap).readAloudTarget(.runUp, reader)
        case .sea:
            ForecastSection(snap: snap).readAloudTarget(.forecast, reader)
            BeachForecastSection(snap: snap).readAloudTarget(.beachForecast, reader)
            BuoyReadingsSection(snap: snap).readAloudTarget(.buoys, reader)
            BoatGuideSection(snap: snap).readAloudTarget(.boat, reader)
        case .weather:
            BeachForecastSection(snap: snap).readAloudTarget(.beachForecast, reader)
        case .wind:
            ForecastSection(snap: snap).readAloudTarget(.forecast, reader)
            gusts(d)
        case .waves:
            ForecastSection(snap: snap).readAloudTarget(.forecast, reader)
            RatioSection(snap: snap).readAloudTarget(.ratio, reader)
            BoatGuideSection(snap: snap).readAloudTarget(.boat, reader)
        }
        let text = page.kind.text
        box(DetailScript.shows, .meaning) { texts(text.description) }
        box(DetailScript.about, .rank) { texts(DetailScript.introduction(text)) }
    }

    @ViewBuilder private func moreWidgets(_ d: StationSnapshot.Display) -> some View {
        #if !os(tvOS)
        heading("More widgets")
        MoreWidgets(d: d)
        ForEach(DetailScript.otherWidgets, id: \.name) { w in
            HeadedBox(w.name) {
                VStack(alignment: .leading, spacing: 10) { texts(w.text.description + DetailScript.otherIntroduction(w)) }
                    .font(.callout).frame(maxWidth: .infinity, alignment: .leading)
            }
            .readAloudTarget(.detail, item: w.name, reader)
        }
        #endif
    }

    @ViewBuilder private func alertTexts(_ snap: StationSnapshot) -> some View {
        let alerts = snap.ordered(snap.warnings?.alerts ?? [], now: .now)
        HeadedBox("Active alerts") {
            VStack(alignment: .leading, spacing: 14) {
                if alerts.isEmpty { Text("No active alerts").readAloudTarget(.detail, item: "none", reader).tvFocusable() }
                ForEach(alerts) { a in
                    AlertText(alert: a, title: snap.alertTitle(a), onWidget: snap.widgetKind(a) != nil, zone: snap.zone(of: a), url: snap.alertLink(a)).selectable()
                        .readAloudTarget(.detail, item: a.id, reader)
                }
                if let b = snap.restrictedBar { BarText(report: b).selectable().tvFocusable().readAloudTarget(.detail, item: "bar", reader) }
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func seas(_ snap: StationSnapshot, _ d: StationSnapshot.Display) -> some View {
        let s = d.seaState, speech = Speech(), b = snap.buoy
        top("Seas", spoken: [speech.rightNow(d).seas, speech.forecastPeakWaves(d)]) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            layout {
                if s.isRough { RoughBadge(sea: s) }
                if let h = s.waveHeightFeet ?? d.waves?.waveHeightFeet?.value {
                    Text("\(Fmt.num(h, 1)) ft" + (s.dominantPeriod.map { " every \(Fmt.num($0)) s" } ?? "")).font(.title2.weight(.bold))
                } else {
                    Text("No wave data").foregroundStyle(Contrast.secondary)
                }
            }
            if let p = d.seaForecast?.series("WVHT", from: d.date, to: d.date + 86400).max(by: { $0.value < $1.value }) {
                Text("Forecast peak \(Fmt.num(p.value, 1)) ft, \(Fmt.dayTime(p.time, relativeTo: d.date))").foregroundStyle(Contrast.secondary)
            }
        }
        box("24 hours back, 24 hours ahead", .graph) { DetailGraph(d, .waves).tvFocusable() }
        box("Readings", .readings) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(DetailScript.seaReadings(snap, d)) { r in row(r.name, r.value, r.color, spoken: r.spoken) }
                if let t = Self.station("Waves from buoy", b?.waveStation, b?.waveDistanceNM, b?.waves?.newestTime) { source(t) }
                if b?.waves?.swellHeightFeet == nil, let t = Self.station("Swell and wind waves from buoy", b?.swellStation, b?.swellDistanceNM, b?.swell?.newestTime) { source(t) }
            }
            .tvFocusable()
        }
        ForecastSection(snap: snap).readAloudTarget(.forecast, reader)
        box("What ROUGH means", .meaning) { texts([DetailText.rough]) }
        RatioSection(snap: snap).readAloudTarget(.ratio, reader)
        RunUpSection(snap: snap).readAloudTarget(.runUp, reader)
    }

    @ViewBuilder private func seaTemperature(_ snap: StationSnapshot, _ d: StationSnapshot.Display) -> some View {
        let f = d.seaTempF?.value, b = snap.buoy
        top("Sea temperature", spoken: [Speech().rightNow(d).seaTemperature ?? "No sea temperature."]) {
            Text(f.map { "\(Fmt.num($0))°F" } ?? "No sea temperature").font(.title2.weight(.bold))
            if let r = f.flatMap({ SeaTempRisk(seaF: $0) }) {
                Text(r.spoken.prefix(1).uppercased() + r.spoken.dropFirst()).fontWeight(.semibold).foregroundStyle(.orange)
            }
        }
        box("Last 24 hours", .graph) {
            DetailGraph(d, .seaTemperature).tvFocusable()
            if b?.waves?.waterTempF != nil {
                if let t = Self.station("From buoy", b?.waveStation, b?.waveDistanceNM, b?.waves?.waterTempF?.time) { source(t) }
            } else if let t = Self.station("From station", b?.windStation, b?.windDistanceNM, b?.wind?.waterTempF?.time) { source(t) }
        }
        box("What the notes mean", .meaning) {
            texts([DetailText.seaTemperatureIntro])
            VStack(alignment: .leading, spacing: 6) {
                ForEach(DetailText.temperatureLevels(seaF: f), id: \.range) { l in
                    level(l.range, l.note, mark: l.isNow ? "now" : nil, tint: .orange, spoken: Speech().temperatureLevel(l))
                }
            }
            .tvFocusable()
            texts([DetailText.seaTemperatureNote])
        }
    }

    @ViewBuilder private func tide(_ snap: StationSnapshot, _ d: StationSnapshot.Display) -> some View {
        top("Tide", spoken: [Speech().tideNow(d)]) {
            Text(d.height.map { "\(Fmt.feet($0)) ft" + (d.rising.map { $0 ? ", rising" : ", falling" } ?? "") } ?? "No tide data").font(.title2.weight(.bold))
        }
        box("24 hours back, 24 hours ahead", .graph) { DetailGraph(d, .tide).tvFocusable() }
        nextTides(d)
        MinusTideList(snap: snap).readAloudTarget(.minusTides, reader)
        box("What the heights mean", .meaning) { texts(DetailText.tide(station: "\(snap.station.name) \(snap.station.id)")) }
    }

    @ViewBuilder private func wind(_ snap: StationSnapshot, _ d: StationSnapshot.Display) -> some View {
        let m = d.wind, speech = Speech(), b = snap.buoy
        top("Wind", spoken: [speech.rightNow(d).wind ?? "No wind data.", speech.forecastPeakGust(d)]) {
            if let speed = m?.windSpeedKnots?.value {
                Text("\(Fmt.compass(m?.windDirection?.value)) \(Fmt.num(speed)) kt" + (m?.gustKnots.map { ", gusts \(Fmt.num($0.value))" } ?? "")).font(.title2.weight(.bold))
            } else {
                Text("No wind data").foregroundStyle(Contrast.secondary)
            }
            if let g = d.peakGust {
                Text("Forecast peak gust \(Fmt.num(g.value)) kt, \(Fmt.dayTime(g.time, relativeTo: d.date))").foregroundStyle(Contrast.secondary)
            }
        }
        box("24 hours back, 24 hours ahead", .graph) {
            DetailGraph(d, .wind).tvFocusable()
            if let t = Self.station("From station", b?.windStation, b?.windDistanceNM, b?.wind?.newestTime) { source(t) }
        }
        gusts(d)
        box("What these mean", .meaning) { texts(DetailText.wind) }
    }

    @ViewBuilder private func gusts(_ d: StationSnapshot.Display) -> some View {
        let speech = Speech()
        if let boat = model.boat {
            box("Gusts and your boat: \(boat.title)", .boat) {
                VStack(alignment: .leading, spacing: 10) {
                    if let g = d.peakGust, let l = GustLevel(gustKnots: g.value, boat: boat) {
                        Text("Forecast peak gust \(Fmt.num(g.value)) kt \(Text(l.label).fontWeight(.bold).foregroundColor(l == .danger ? .red : .orange))")
                            .accessibilityLabel(speech.gustWord(d, boat: boat) ?? "")
                    }
                    ForEach(Array(GustLevel.limits(lengthFeet: boat.lengthFeet).enumerated()), id: \.offset) { _, l in
                        VStack(alignment: .leading, spacing: 1) {
                            row(l.0.label, "from \(Fmt.num(l.1)) kt", spoken: "")
                            Text(DetailText.sails(l.0)).foregroundStyle(Contrast.secondary)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(speech.gustLimit(l.0, knots: l.1))
                    }
                }
                .tvFocusable()
            }
        } else {
            box("Gusts and your boat", .boat) { texts([DetailScript.noBoat]) }
        }
    }
}

/// What read aloud says on each detail screen: the same words as VoiceOver, top to bottom.
@MainActor
enum DetailScript {
    static let ended = "This alert is no longer active."
    static let barOpen = "No bar restriction is reported now."
    #if os(tvOS)
    static let shows = "What the card shows", about = "About this card"
    #else
    static let shows = "What the widget shows", about = "About this widget"
    #endif
    static let otherWidgets = [(name: "Beach Glance", text: WidgetText(.glance)), (name: "Beach Value", text: WidgetText(.value))]

    /// What it's for, how to add it, the sizes. Apple TV's cards have one size.
    static func introduction(_ t: WidgetText) -> [String] {
        #if os(tvOS)
        [t.introduction.first, WidgetText.howToAdd].compactMap { $0 }
        #else
        t.introduction + [WidgetText.howToAdd]
        #endif
    }

    /// Beach Glance also goes on the Lock Screen (its own text says how), so these steps name the Home Screen.
    static func otherIntroduction(_ w: (name: String, text: WidgetText)) -> [String] {
        guard w.name == "Beach Glance" else { return w.text.introduction }
        #if os(iOS)
        return w.text.introduction + [WidgetText.howToAdd.replacingOccurrences(of: "To add it:", with: "To add it to the Home Screen:")]
        #else
        return introduction(w.text)
        #endif
    }

    static let noWeather = "No current weather for this beach."
    static let noBoat = "No boat set. Choose one in the Boat guide on the location page."


    struct Reading: Identifiable {
        let name: String, value: String, color: Color, spoken: String
        var id: String { name }
    }

    static func seaReadings(_ snap: StationSnapshot, _ d: StationSnapshot.Display) -> [Reading] {
        let s = d.seaState, w = d.waves, speech = Speech()
        // The nearest wave buoy may not split out swell; the swell buoy does.
        let t = w?.swellHeightFeet == nil ? snap.buoy?.swell : w
        var out: [Reading] = []
        if let h = s.waveHeightFeet ?? w?.waveHeightFeet?.value {
            out.append(.init(name: "Wave height", value: "\(Fmt.num(h, 1)) ft", color: SeaColor.Value.wvht, spoken: "Wave height, \(speech.feet(h))."))
        }
        if let p = s.dominantPeriod {
            out.append(.init(name: "Dominant wave period", value: "\(Fmt.num(p)) s", color: SeaColor.Value.dpd, spoken: "Dominant wave period, \(Fmt.num(p)) seconds."))
        }
        if let a = w?.averagePeriod?.value {
            out.append(.init(name: "Average wave period", value: "\(Fmt.num(a, 1)) s", color: SeaColor.Value.apd, spoken: "Average wave period, \(Fmt.num(a, 1)) seconds."))
        }
        if let r = s.ratio {
            out.append(.init(name: "Period ÷ height ratio", value: String(format: "%.2f", r) + (s.isRough ? ", rough" : ""), color: s.isRough ? .red : .primary, spoken: speech.ratio(s)))
        }
        for (name, h, p, dir) in [("Swell", t?.swellHeightFeet, t?.swellPeriod, t?.swellDirection), ("Wind waves", t?.windWaveHeightFeet, t?.windWavePeriod, t?.windWaveDirection)] {
            guard let h else { continue }
            out.append(.init(name: name, value: "\(Fmt.num(h.value, 1)) ft" + (p.map { ", \(Fmt.num($0.value)) s" } ?? "") + (dir.map { " \($0)" } ?? ""),
                             color: .primary, spoken: speech.waveTrain(name, height: h.value, period: p?.value, direction: dir)))
        }
        return out
    }

    static func make(_ snap: StationSnapshot, _ screen: DetailScreen, boat: Boat?, now: Date = .now) -> [(ReadAloud.Target, [String])] {
        let d = snap.display(at: now), speech = Speech()
        var out: [(ReadAloud.Target, [String])] = []
        func add(_ part: DetailScreenView.Part, _ lines: [String?]) { out.append((.init(part: .detail, item: part.rawValue), lines.compactMap { $0 })) }
        func own(_ t: [String]) -> [String] { t.map(Speech.ownText) }
        let nextTides = ["Next tides."] + d.nextEvents.prefix(4).map { speech.tideEvent($0, now: now) }
        let gusts = boat.map { b in
            [speech.gustWord(d, boat: b) ?? "Your boat: \(b.title)."] + GustLevel.limits(lengthFeet: b.lengthFeet).map { speech.gustLimit($0.0, knots: $0.1) }
        } ?? [noBoat]

        switch screen {
        case .alert(let id):
            guard let a = snap.alert(id) else { add(.top, [ended]); break }
            add(.top, [snap.spokenAlert(a, now: now)])
            add(.readings, ReadAloudScript.alertText(a))
            if let m = DetailText.meaning(of: a) { add(.meaning, [DetailText.meaningTitle(of: a) + "."] + own(m)) }
            if let k = snap.widgetKind(a) { add(.rank, [speech.rank(k)]) }
        case .noAlerts:
            add(.top, ["No active alerts."])
        case .bar:
            if let b = snap.restrictedBar { add(.top, ReadAloudScript.barText(b)) } else { add(.top, [barOpen]) }
            add(.meaning, ["What a restricted bar means."] + own(DetailText.bar))
        case .beachForecast:
            add(.top, [snap.seaForecast?.observed?.current(at: now)?.spoken ?? noWeather])
            out.append(ReadAloudScript.beachForecast(snap))
            add(.meaning, ["What the numbers mean."] + own(DetailText.beachForecast))
        case .widget(let page):
            let text = page.kind.text
            let first = out.count
            switch page.kind {
            case .beach:
                let alerts = snap.ordered(snap.warnings?.alerts ?? [], now: now)
                for (i, a) in alerts.enumerated() { out.append((.init(part: .detail, item: a.id), (i == 0 ? ["Active alerts."] : []) + ReadAloudScript.alertText(a))) }
                if alerts.isEmpty { out.append((.init(part: .detail, item: "none"), ["No active alerts."])) }
                if let b = snap.restrictedBar { out.append((.init(part: .detail, item: "bar"), ReadAloudScript.barText(b))) }
                if let t = snap.tide { add(.readings, ["Tides."] + speech.tideLists(TideLists(t, now: now))) }
                out.append(ReadAloudScript.minusTides(snap, now: now))
                out.append(ReadAloudScript.runUp(snap, now: now))
            case .sea:
                out += [ReadAloudScript.marineForecast(snap), ReadAloudScript.beachForecast(snap), ReadAloudScript.buoyReadings(snap, now: now), ReadAloudScript.boatGuide(snap, boat: boat)]
            case .weather:
                out.append(ReadAloudScript.beachForecast(snap))
            case .wind:
                out.append(ReadAloudScript.marineForecast(snap))
                add(.boat, gusts)
            case .waves:
                out += [ReadAloudScript.marineForecast(snap), ReadAloudScript.ratio(snap), ReadAloudScript.boatGuide(snap, boat: boat)]
            }
            out[first].1.insert(page.title + ".", at: 0)
            add(.meaning, [shows + "."] + own(text.description))
            add(.rank, [about + "."] + own(introduction(text)))
        case .moreWidgets:
            for w in otherWidgets {
                out.append((.init(part: .detail, item: w.name), [w.name + "."] + own(w.text.description + otherIntroduction(w))))
            }
        case .boatGuide:
            out.append(ReadAloudScript.boatGuide(snap, boat: boat))
        case .buoyReadings:
            out.append(ReadAloudScript.buoyReadings(snap, now: now))
        case .seas:
            add(.top, [speech.rightNow(d).seas, speech.forecastPeakWaves(d)])
            add(.graph, [speech.wavesDetail(d)])
            add(.readings, ["Readings."] + seaReadings(snap, d).map(\.spoken))
            out.append(ReadAloudScript.marineForecast(snap))
            add(.meaning, ["What rough means."] + own([DetailText.rough]))
            out.append(ReadAloudScript.ratio(snap))
            out.append(ReadAloudScript.runUp(snap, now: now))
        case .seaTemperature:
            add(.top, [speech.rightNow(d).seaTemperature ?? "No sea temperature."])
            add(.graph, [speech.seaTemperaturePast(d)])
            add(.meaning, ["What the notes mean.", DetailText.seaTemperatureIntro] + DetailText.temperatureLevels(seaF: d.seaTempF?.value).map(speech.temperatureLevel) + [DetailText.seaTemperatureNote])
        case .tide:
            add(.top, [speech.tideNow(d)])
            add(.graph, [speech.tideDetail(d)])
            add(.readings, nextTides)
            out.append(ReadAloudScript.minusTides(snap, now: now))
            add(.meaning, ["What the heights mean."] + own(DetailText.tide(station: "\(snap.station.name) \(snap.station.id)")))
        case .wind:
            add(.top, [speech.rightNow(d).wind ?? "No wind data.", speech.forecastPeakGust(d)])
            add(.graph, [speech.windDetail(d)])
            add(.boat, gusts)
            add(.meaning, ["What these mean."] + own(DetailText.wind))
        }
        if !out.isEmpty { out[out.count - 1].1.append(Speech.ownText(SafetyNote.text)) }
        return out
    }
}
