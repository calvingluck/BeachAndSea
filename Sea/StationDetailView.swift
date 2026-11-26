import SwiftUI
import TideKit
import TideUI

struct StationDetailView: View {
    @Environment(AppModel.self) private var model
    let favorite: Favorite

    var body: some View {
        let snap = model.snapshots[favorite.id]
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let snap { AlertTitles(snap: snap) }
                #if !os(tvOS)
                // iPhone, iPad and Mac: the widgets first.
                if let snap { WidgetPreviews(snap: snap) }
                #endif
                if let snap {
                    AlertsSection(snap: snap)
                    MinusTideList(snap: snap)
                    BuoyReadingsSection(snap: snap)
                    RatioSection(snap: snap)
                    BoatGuideSection(snap: snap)
                    ForecastSection(snap: snap)
                    SourcesView(snap: snap)
                } else {
                    ProgressView("Loading \(favorite.displayName)…")
                        .frame(maxWidth: .infinity)
                }
                OverridesForm(favorite: favorite)
                if let snap {
                    #if os(tvOS)
                    WidgetPreviews(snap: snap)
                    #endif
                    if !snap.errors.isEmpty {
                        GroupBox("Problems") {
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
        .navigationTitle(favorite.displayName)
        .toolbar {
            ToolbarItem {
                if model.refreshing.contains(favorite.id) {
                    ProgressView()
                } else {
                    Button { Task { await model.refresh(favorite, force: true) } } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                }
            }
        }
        .task(id: favorite.id) { await model.refresh(favorite) }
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
                ExtraLargeTideView(d)
                    .padding(36)
                    .frame(width: 1280, height: 720, alignment: .topLeading)
                    .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 24))
                    .environment(\.colorScheme, .dark)
            }
            .tvFocusable()
            VStack(alignment: .leading, spacing: 12) {
                Text("Top Shelf preview: Sea").font(.headline).foregroundStyle(.secondary)
                ExtraLargeSeaView(d, boat: model.boat)
                    .padding(36)
                    .frame(width: 1280, height: 720, alignment: .topLeading)
                    .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 24))
                    .environment(\.colorScheme, .dark)
            }
            .tvFocusable()
            #else
            // Largest first.
            Text("Beach Widgets").font(.title3.weight(.semibold))
            FlowRow {
                WidgetFrame(size: .init(width: 364, height: 382)) { LargeTideView(d) }
                WidgetFrame(size: .init(width: 364, height: 170)) { MediumTideView(d) }
                WidgetFrame(size: .init(width: 170, height: 170), padding: SmallTideView.margin) { SmallTideView(d) }
            }
            Text("Sea Widgets").font(.title3.weight(.semibold)).padding(.top, 8)
            FlowRow {
                WidgetFrame(size: .init(width: 364, height: 382)) { LargeSeaView(d, boat: model.boat) }
                ForEach(SeaGraph.allCases, id: \.self) { g in
                    WidgetFrame(size: .init(width: 364, height: 170)) { MediumSeaView(d, graph: g, boat: model.boat) }
                }
                ForEach(SeaGraph.allCases, id: \.self) { g in
                    WidgetFrame(size: .init(width: 170, height: 170), padding: SmallTideView.margin) { SmallSeaView(d, graph: g, boat: model.boat) }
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

struct MinusTideList: View {
    let snap: StationSnapshot

    var body: some View {
        GroupBox("Daylight minus tides (≤ −2.0 ft, sun up)") {
            VStack(alignment: .leading, spacing: 4) {
                let upcoming = snap.tide?.minusTides.filter { $0.daylightEnd > .now } ?? []
                if upcoming.isEmpty {
                    Text("None before \(snap.tide?.minusTideSearchEnd.formatted(date: .abbreviated, time: .omitted) ?? "—").")
                        .foregroundStyle(.secondary)
                        .tvFocusable()
                }
                ForEach(upcoming, id: \.lowTime) { m in
                    HStack {
                        Text(Fmt.day(m.lowTime)).bold()
                        Text("low \(Fmt.feet(m.lowHeight)) ft at \(Fmt.time(m.lowTime))").foregroundStyle(.orange)
                        Spacer()
                        Text("≤ −2 with sun up \(Fmt.time(m.daylightStart))–\(Fmt.time(m.daylightEnd))")
                            .foregroundStyle(.secondary)
                    }
                    .monospacedDigit()
                    .tvFocusable()
                }
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            SourceLink(title: "NOAA tide predictions for \(snap.station.id)", url: Links.tideStation(snap.station.id))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct SourcesView: View {
    let snap: StationSnapshot

    var body: some View {
        GroupBox("Data sources") {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                if let p = snap.place {
                    row("Nearest beach", String(format: "%@ (%.3f, %.3f)", p.name, p.latitude, p.longitude))
                }
                row("Tide station", "\(snap.station.name) \(snap.station.id)\(tideDistance) (\(snap.station.isReference ? "6-minute predictions" : "interpolated from high/low"))",
                    Links.tideStation(snap.station.id))
                row("Wave buoy", buoy(snap.buoy?.waveStation, snap.buoy?.waveDistanceNM), snap.buoy?.waveStation.flatMap { Links.buoy($0.id) })
                row("Wind station", buoy(snap.buoy?.windStation, snap.buoy?.windDistanceNM), snap.buoy?.windStation.flatMap { Links.buoy($0.id) })
                row("Swell buoy", buoy(snap.buoy?.swellStation, snap.buoy?.swellDistanceNM) + " (run-up index)", snap.buoy?.swellStation.flatMap { Links.buoy($0.id) })
                row("Marine zone", snap.sources?.marineZone ?? "—", snap.sources?.marineZone.flatMap(Links.alerts))
                row("Shore zone", snap.sources?.shoreZone ?? "—", snap.sources?.shoreZone.flatMap(Links.alerts))
                row("County / fire zone", [snap.sources?.county, snap.sources?.fireZone].compactMap { $0 }.joined(separator: " / ") + " (app alerts only)")
                row("Nearest bar", bar(snap.warnings?.bar), snap.warnings?.bar == nil ? nil : Links.bars)
                row("Updated", [
                    snap.tide.map { "tide \($0.fetchedAt.formatted(date: .omitted, time: .shortened))" },
                    snap.buoy.map { "buoy \($0.fetchedAt.formatted(date: .omitted, time: .shortened))" },
                    snap.warnings.map { "alerts \($0.fetchedAt.formatted(date: .omitted, time: .shortened))" },
                    snap.forecast.map { "forecast \($0.fetchedAt.formatted(date: .omitted, time: .shortened))" },
                ].compactMap { $0 }.joined(separator: " · "))
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            .selectable()
            .tvFocusable()
        }
    }

    private func row(_ k: String, _ v: String, _ url: URL? = nil) -> some View {
        GridRow {
            Text(k).foregroundStyle(.secondary)
            #if os(tvOS)
            Text(v)
            #else
            if let url { Link(v, destination: url) } else { Text(v) }
            #endif
        }
    }

    private var tideDistance: String {
        guard let p = snap.place else { return "" }
        return String(format: " · %.0f nm", Geo.distanceNM(lat1: p.latitude, lon1: p.longitude, lat2: snap.station.latitude, lon2: snap.station.longitude))
    }

    private func buoy(_ b: BuoyStation?, _ d: Double?) -> String {
        guard let b else { return "—" }
        return "\(b.id) \(b.name == b.id ? "" : b.name)" + (d.map { String(format: " · %.0f nm", $0) } ?? "")
    }

    private func bar(_ r: BarReport?) -> String {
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
        GroupBox("Override sources (leave blank for automatic)") {
            VStack(alignment: .leading, spacing: 8) {
                Picker("Tide station", selection: Binding(
                    get: { favorite.station.id },
                    set: { id in if let s = tideChoices.first(where: { $0.id == id }) { model.setTideStation(favorite.id, s) } }
                )) {
                    ForEach(tideChoices) { s in Text(s.displayName).tag(s.id) }
                }
                field("Wave buoy ID (e.g. 46050)", $wave)
                field("Wind station ID (e.g. NWPO3)", $wind)
                field("Marine zone (e.g. PZZ252)", $marine)
                field("Shore zone (e.g. ORZ001)", $shore)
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

    private func field(_ label: String, _ text: Binding<String>) -> some View {
        TextField(label, text: text)
            .roundedField()
            .autocorrectionDisabled()
            #if os(iOS)
            .textInputAutocapitalization(.characters)
            #endif
    }
}
