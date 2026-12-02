import SwiftUI
import TideKit

/// Tap-to-page for the widgets (user-approved design): when warnings don't fit, or the text is set
/// too large for the normal layout, a widget becomes a set of pages. Page 1 is always the normal
/// widget, warnings first. The page number ("1/5") sits alone in the bottom-right corner and turns
/// the page when tapped; content uses the space beside it.
///
/// Widget text has a ceiling (small: Largest standard; medium and large: Accessibility 2) because even
/// one word doesn't fit a small widget at Accessibility 3–5. The app, VoiceOver and read-aloud have none.
public enum WidgetSize: Sendable {
    case small, medium, large, extraLarge

    public var textCeiling: DynamicTypeSize { self == .small ? .xxxLarge : .accessibility2 }

    /// From this text size on, the normal layout doesn't fit (found by rendering every size on the
    /// iPhone simulator), so the widget switches to the very-large-text pages.
    /// Sea widgets: their stacked charts can't take larger text, so the large-text pages start earlier.
    var seaBigFrom: DynamicTypeSize {
        switch self {
        case .small, .medium: .xxxLarge
        case .large, .extraLarge: .xxLarge
        }
    }

    var bigFrom: DynamicTypeSize {
        switch self {
        case .small, .medium: .xxxLarge
        // Large widgets keep their normal layout (over two pages if needed) through the standard
        // sizes; the one-item-per-page mode was far too sparse at 120–135% (user, session 6).
        case .large, .extraLarge: .accessibility1
        }
    }
}

/// Which page a widget shows and how to turn it. The widget extension supplies a button that runs its
/// "next page" intent; previews in the app just show the number.
public struct WidgetPager {
    public var page: Int
    let button: @MainActor (_ page: Int, _ count: Int) -> AnyView

    public init(page: Int, button: @escaping @MainActor (_ page: Int, _ count: Int) -> AnyView) {
        self.page = page
        self.button = button
    }

    /// No paging at all: everything that fits on one page, as before (the Apple TV Top Shelf, which can't be tapped).
    public static var disabled: WidgetPager { WidgetPager(page: -1) { _, _ in AnyView(EmptyView()) } }
    var isDisabled: Bool { page < 0 }

    /// Page 1, number only (the app's previews).
    public static var first: WidgetPager { WidgetPager(page: 0) { p, n in AnyView(PageNumber(page: p, count: n)) } }
}

/// "1/5": the page number, alone in the corner. It grows less than the text so it always fits.
public struct PageNumber: View {
    let page: Int, count: Int
    public init(page: Int, count: Int) {
        self.page = page
        self.count = count
    }

    public var body: some View {
        Text("\(page + 1)/\(count)")
            .font(.caption.weight(.bold))
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Color.secondary.opacity(0.18), in: Capsule())
            .fixedSize()
            .contentShape(Rectangle())
    }
}

/// A last row whose content uses the space to the left of the page number.
struct PagedRow<Content: View>: View {
    let pager: WidgetPager
    let count: Int
    /// On pages with spare room, the number may drop below a row too long to sit beside it
    /// (a single long word such as "RESTRICTED" can't wrap).
    var mayDropBelow = false
    @ViewBuilder let content: Content

    var body: some View {
        if mayDropBelow && count > 1 {
            ViewThatFits(in: .horizontal) {
                beside
                VStack(alignment: .leading, spacing: 2) {
                    content.frame(maxWidth: .infinity, alignment: .leading)
                    HStack { Spacer(minLength: 0); pager.button(pager.page % count, count) }
                }
            }
        } else {
            // The row wraps beside the page number rather than pushing it off the bottom.
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                content.frame(maxWidth: .infinity, alignment: .leading)
                if count > 1 { pager.button(pager.page % count, count) }
            }
        }
    }

    private var beside: some View {
        HStack(alignment: .lastTextBaseline, spacing: 4) {
            content.fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: 4)
            pager.button(pager.page % count, count)
        }
    }
}

// MARK: - Plans

enum BeachPage: Equatable {
    /// The normal widget with only the first `n` warnings (the small widget also leaves out its sea lines).
    case main(Int)
    /// More warnings, normal text.
    case warnings(Range<Int>)
    /// Small widget: the sea lines page 1 had no room for.
    case seas
    /// Medium widget: the 4th tide time and Air/Sea temperatures page 1 had no room for.
    case extras
    /// Large widget: the buoy readings page 1 had no room for.
    case buoys
    /// Very large text: warnings, then the tide, then the sea.
    case bigWarnings(Range<Int>)
    case bigTide
    case bigSeas
    case bigWind
}

enum SeaPage: Equatable {
    case normal
    /// Very large text: the values of one graph, then its chart; the large sizes add the boat check.
    case bigValues(SeaGraph)
    case bigChart(SeaGraph)
    case bigBoat
    /// The large Sea widget at 120% and 135% text: all three graphs, then the values and the boat (session 12).
    case graphs
    case details
    /// The extra-large Sea widget at 120% and 135%: the readings panel on a page of its own.
    case readings
}

enum WidgetPlan {
    private static func chunks(_ range: Range<Int>, by n: Int) -> [Range<Int>] {
        stride(from: range.lowerBound, to: range.upperBound, by: n).map { $0..<min($0 + n, range.upperBound) }
    }

    /// Pages for a Beach widget. One page means "no paging": the widget is drawn exactly as before.
    static func beach(warnings w: Int, size: WidgetSize, type: DynamicTypeSize) -> [BeachPage] {
        if type >= size.bigFrom {
            let perPage = switch size {
            case .small: 1
            case .medium: 2
            case .large, .extraLarge: 3
            }
            return chunks(0..<w, by: perPage).map { .bigWarnings($0) } + [.bigTide, .bigSeas, .bigWind]
        }
        let roomy = type <= .large
        switch size {
        case .small:
            guard w >= 2 else { return [.main(w)] }
            let first = roomy ? 2 : 1
            return [.main(first)] + chunks(first..<w, by: roomy ? 3 : 2).map { .warnings($0) } + [.seas]
        case .medium:
            guard w >= 2 else { return [.main(w)] }
            let first = roomy ? 2 : 1
            return [.main(first)] + chunks(first..<w, by: roomy ? 3 : 2).map { .warnings($0) } + [.extras]
        case .large:
            guard w > 3 else { return [.main(w)] }
            return [.main(3)] + chunks(3..<w, by: roomy ? 6 : 4).map { .warnings($0) }
        case .extraLarge:
            guard w > 4 else { return [.main(w)] }
            return [.main(4)] + chunks(4..<w, by: 6).map { .warnings($0) }
        }
    }

    /// Pages for a Sea widget: only very large text needs them (there are no warnings to overflow).
    static func sea(graph: SeaGraph?, size: WidgetSize, type: DynamicTypeSize) -> [SeaPage] {
        // The large Sea widget from 120%, and the extra-large from 110%: two pages instead of seven sparse
        // ones until the accessibility sizes (user's choice, session 12).
        if graph == nil, size == .extraLarge, type >= .xLarge, type < .accessibility1 {
            return type == .xLarge ? [.graphs, .details] : [.graphs, .readings, .details]
        }
        guard type >= size.seaBigFrom else { return [.normal] }
        if graph == nil, size == .large, type < .accessibility1 { return [.graphs, .details] }
        let graphs = graph.map { [$0] } ?? SeaGraph.allCases
        let pages = graphs.flatMap { [SeaPage.bigValues($0), .bigChart($0)] }
        return graph == nil ? pages + [.bigBoat] : pages
    }
}

// MARK: - Very large text helpers

extension BeachWarning {
    /// Mixed case for very large text: narrower than capitals ("Sneaker Waves" vs "SNEAKER WAVES").
    var mixedLabel: String {
        kind.shortLabel.lowercased().split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    /// Very large text: nothing if already in effect (the user's rule), else the start time today or
    /// the start day.
    func startText(now: Date) -> String? {
        guard kind != .bar, let s = start, s > now else { return nil }
        return Calendar.current.isDate(s, inSameDayAs: now) ? Fmt.time(s) : Fmt.weekday(s)
    }
}

/// A short warning line for the small widget at normal text: shape, then the label, wrapping to two
/// lines instead of being cut off.
struct ShortWarningRow: View {
    let w: BeachWarning
    var bold = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            SeverityBadge(w)
            // Above 100% text, mixed case: narrower, so words like "Restricted" still fit.
            Text(typeSize > .large ? w.mixedLabel : w.kind.shortLabel).fontWeight(bold ? .bold : .semibold)
                // One long word ("Restricted") can't wrap: let it shrink a little rather than be cut off.
                .minimumScaleFactor(0.85)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption2)
    }
}

/// One very-large-text warning on a wide widget: shape, mixed-case name, start time.
struct BigWarningRow: View {
    let w: BeachWarning
    let now: Date

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            SeverityBadge(w)
            (Text(w.mixedLabel).fontWeight(.bold) + Text(w.startText(now: now).map { " " + $0 } ?? "").fontWeight(.regular))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.headline)
    }
}

// MARK: - Page views (shared by all Beach widget sizes)

/// The first `range` warnings, the last one sharing its row with the page number.
struct PagedWarnings: View {
    let d: Display
    let range: Range<Int>
    let pager: WidgetPager
    let count: Int
    var short = false
    var mayDropBelow = false
    var shortTitles = false

    var body: some View {
        let ws = Array(d.warnings[range])
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(ws.dropLast().enumerated()), id: \.element.id) { i, w in row(w, first: i == 0 && range.lowerBound == 0) }
            if let last = ws.last {
                PagedRow(pager: pager, count: count, mayDropBelow: mayDropBelow) { row(last, first: ws.count == 1 && range.lowerBound == 0) }
            }
        }
    }

    @ViewBuilder private func row(_ w: BeachWarning, first: Bool) -> some View {
        if short { ShortWarningRow(w: w, bold: first) } else { WarningLine(w: w, now: d.date, shortTitle: shortTitles) }
    }
}

/// A page of further warnings at normal text.
struct WarningsPage: View {
    let d: Display
    let range: Range<Int>
    let pager: WidgetPager
    let count: Int
    var short = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(d.stationName).font(short ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                .foregroundStyle(Contrast.secondary).lineLimit(1)
            Spacer(minLength: 0)
            PagedWarnings(d: d, range: range, pager: pager, count: count, short: short, mayDropBelow: true)
        }
    }
}

/// Small widget: the sea lines page 1 had no room for.
struct SmallSeasPage: View {
    let d: Display
    let pager: WidgetPager
    let count: Int

    var body: some View {
        let m = d.wind
        VStack(alignment: .leading, spacing: 3) {
            Text(d.stationName).font(.caption.weight(.semibold)).foregroundStyle(Contrast.secondary).lineLimit(1)
            // Page 1 shows the next two tide times; the later two are here.
            ForEach(Array(d.nextEvents.dropFirst(2).prefix(2).enumerated()), id: \.offset) { _, e in CompactEventRow(e: e) }
            Label(d.wavesSummary, systemImage: "water.waves").font(.caption.weight(.medium)).opacity(d.wavesStale ? 0.45 : 1)
            Spacer(minLength: 0)
            PagedRow(pager: pager, count: count) {
                Label("G\(Fmt.num(m?.gustKnots?.value)) \(Fmt.num(m?.windSpeedKnots?.value))kt \(Fmt.compass(m?.windDirection?.value))", systemImage: "wind")
                    .font(.caption.weight(.medium)).opacity(d.windStale ? 0.45 : 1)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .monospacedDigit()
    }
}

/// Very large text: warnings. Small widgets stack the shape above the name; wider ones list them.
struct BigWarningsPage: View {
    let d: Display
    let range: Range<Int>
    let size: WidgetSize
    let pager: WidgetPager
    let count: Int

    var body: some View {
        let ws = Array(d.warnings[range])
        if size == .small, let w = ws.first {
            VStack(alignment: .leading, spacing: 0) {
                SeverityBadge(w).font(.headline)
                Text(w.mixedLabel).font(.headline.weight(.bold))
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                PagedRow(pager: pager, count: count) { Text(w.startText(now: d.date) ?? " ").font(.body) }
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(ws.dropLast()) { BigWarningRow(w: $0, now: d.date) }
                Spacer(minLength: 0)
                if let last = ws.last { PagedRow(pager: pager, count: count) { BigWarningRow(w: last, now: d.date) } }
            }
        }
    }
}

/// Very large text: the tide now and next.
struct BigTidePage: View {
    let d: Display
    let size: WidgetSize
    let pager: WidgetPager
    let count: Int

    private func arrow(_ e: TideEvent) -> String { e.kind == .high ? "▲" : "▼" }
    private func color(_ e: TideEvent) -> Color { e.kind == .high ? Contrast.teal : .blue }

    var body: some View {
        let next = d.nextEvents.prefix(size == .large || size == .extraLarge ? 2 : 1)
        VStack(alignment: .leading, spacing: 2) {
            Text("\(d.rising == true ? "↑" : "↓") \(size == .small ? "" : "Tide ")\(d.height.map { Fmt.feet($0) } ?? "—") ft")
                .font(.headline.weight(.bold))
            if size == .small, let e = next.first {
                Text("\(arrow(e)) \(Fmt.time(e.time))").font(.body.weight(.semibold)).foregroundStyle(color(e))
                Spacer(minLength: 0)
                PagedRow(pager: pager, count: count) {
                    Text("\(Fmt.feet(e.height)) ft").font(.body.weight(.semibold)).foregroundStyle(e.height < 0 ? .orange : color(e))
                }
            } else {
                ForEach(Array(next.dropLast().enumerated()), id: \.offset) { _, e in line(e) }
                Spacer(minLength: 0)
                if let e = next.last { PagedRow(pager: pager, count: count) { line(e) } }
            }
        }
        .monospacedDigit()
    }

    private func line(_ e: TideEvent) -> some View {
        Text("\(arrow(e)) \(e.kind == .high ? "High" : "Low") \(Fmt.time(e.time))  \(Fmt.feet(e.height)) ft")
            .font(.body.weight(.semibold)).foregroundStyle(color(e))
            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
    }
}

/// Very large text: the sea (and, on wide widgets, the wind).
struct BigSeasPage: View {
    let d: Display
    let size: WidgetSize
    let pager: WidgetPager
    let count: Int

    var body: some View {
        let h = d.seaState.waveHeightFeet ?? d.waves?.waveHeightFeet?.value
        let p = d.seaState.dominantPeriod
        VStack(alignment: .leading, spacing: 2) {
            if d.seaState.isRough { Text("Rough").font(.headline.weight(.heavy)).foregroundStyle(.red).accentable() }
            Text("Waves \(Fmt.num(h, 1)) ft").font(.headline.weight(.bold))
            Spacer(minLength: 0)
            PagedRow(pager: pager, count: count) {
                Text(p.map { "every \(Fmt.num($0)) s" } ?? " ").font(.body)
            }
        }
        .monospacedDigit()
        .opacity(d.wavesStale ? 0.45 : 1)
    }

}

/// Very large text, small widget: wind on its own page.
struct BigWindPage: View {
    let d: Display
    let pager: WidgetPager
    let count: Int

    var body: some View {
        let m = d.wind
        VStack(alignment: .leading, spacing: 2) {
            Text("Wind \(Fmt.compass(m?.windDirection?.value))").font(.headline.weight(.bold))
            Text("\(Fmt.num(m?.windSpeedKnots?.value)) kt").font(.headline.weight(.bold))
            Spacer(minLength: 0)
            PagedRow(pager: pager, count: count) { Text(m?.gustKnots.map { "gusts \(Fmt.num($0.value))" } ?? " ").font(.body) }
        }
        .monospacedDigit()
        .opacity(d.windStale ? 0.45 : 1)
    }
}

/// Draws the very-large-text and continuation pages; `main` draws page 1.
struct BeachPageView<Main: View>: View {
    let d: Display
    let size: WidgetSize
    let pages: [BeachPage]
    let pager: WidgetPager
    @ViewBuilder let main: (Int) -> Main

    var body: some View {
        let count = pages.count
        switch pages[pager.page % count] {
        case .main(let k): main(k)
        case .warnings(let r): WarningsPage(d: d, range: r, pager: pager, count: count, short: size == .small)
        case .seas: SmallSeasPage(d: d, pager: pager, count: count)
        case .extras: MediumExtrasPage(d: d, pager: pager, count: count)
        case .buoys: LargeBuoysPage(d: d, pager: pager, count: count)
        case .bigWarnings(let r): BigWarningsPage(d: d, range: r, size: size, pager: pager, count: count)
        case .bigTide: BigTidePage(d: d, size: size, pager: pager, count: count)
        case .bigSeas: BigSeasPage(d: d, size: size, pager: pager, count: count)
        case .bigWind: BigWindPage(d: d, pager: pager, count: count)
        }
    }
}

/// Medium widget: the temperatures (and above 100% text the later tide times) that page 1 had no room for.
struct MediumExtrasPage: View {
    let d: Display
    let pager: WidgetPager
    let count: Int
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let w = d.waves, m = d.wind
        VStack(alignment: .leading, spacing: 3) {
            Text(d.stationName).font(.subheadline.weight(.semibold)).foregroundStyle(Contrast.secondary).lineLimit(1)
            // Above 100% text, page 1 is the text layout with the next two tide times, so the later two are
            // here. At 100% page 1 is the graph layout, which already lists all four (user, session 10).
            if typeSize > .large {
                ForEach(Array(d.nextEvents.dropFirst(2).prefix(2).enumerated()), id: \.offset) { _, e in EventRow(e: e, now: d.date) }
            }
            Spacer(minLength: 0)
            PagedRow(pager: pager, count: count) {
                HStack(spacing: 8) {
                    Stat(label: "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°")
                    Stat(label: "Sea", value: Fmt.num((w?.waterTempF ?? m?.waterTempF)?.value), unit: "°")
                }
            }
        }
    }
}

/// At 100% text, a layout that doesn't fit is drawn a size or two smaller before anything moves to
/// another page (the user's rule); at larger text sizes it goes straight to `fallback`.
struct FitOrShrink<Content: View, Fallback: View>: View {
    let shrink: Bool
    @ViewBuilder let content: () -> Content
    @ViewBuilder let fallback: () -> Fallback

    var body: some View {
        FirstFitting {
            content()
            // Text styles barely shrink below 100% (caption sizes bottom out at 11 pt), so the whole
            // layout is drawn a little larger and scaled down evenly instead.
            if shrink {
                ForEach([0.94, 0.88, 0.82], id: \.self) { scale in
                    ScaledLayout(scale: scale) { content().environment(\.chartSlotScale, scale) }
                        .scaleEffect(scale, anchor: .topLeading)
                }
            }
            fallback()
        }
    }
}

/// Lays its content out in a space 1/scale larger; with `.scaleEffect(scale)` outside, the content
/// is drawn at `scale` and fills the original space. Reports the scaled size so a fit check is exact.
struct ScaledLayout: Layout {
    let scale: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let s = subviews.first else { return .zero }
        let inner = ProposedViewSize(width: proposal.width.map { $0 / scale }, height: proposal.height.map { $0 / scale })
        let size = s.sizeThatFits(inner)
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width / scale, height: bounds.height / scale))
    }
}

// MARK: - Chart slots

/// Where a chart goes in a layout that `FirstFitting` / `FitOrShrink` measures in several versions: an empty,
/// flexible frame. `.chartHost { … }` then draws the real chart once, in the slot of the version shown.
/// Every version used to hold its own chart; iOS builds and archives all of them (parked ones too), and the
/// medium and large Sea Weather widgets, with up to 14 versions, pushed the widget process past its ~30 MB
/// limit and drew empty on the iPhone (session 10).
struct ChartSlot: View {
    /// Tells the host which variant to draw (the small Beach graph with or without time labels).
    var tag = 0
    @Environment(\.chartSlotScale) private var scale
    var body: some View {
        Color.clear.anchorPreference(key: ChartSlotKey.self, value: .bounds) { [ChartSlotKey.Slot(anchor: $0, scale: scale, tag: tag)] }
    }
}

struct ChartSlotKey: PreferenceKey {
    struct Slot { let anchor: Anchor<CGRect>; let scale: CGFloat; let tag: Int }
    static let defaultValue: [Slot] = []
    static func reduce(value: inout [Slot], nextValue: () -> [Slot]) { value += nextValue() }
}

extension EnvironmentValues {
    /// The shrink applied by `FitOrShrink` around a chart slot, so the chart is drawn at the same scale.
    @Entry var chartSlotScale: CGFloat = 1
}

extension View {
    /// Draws `chart` once, over the `ChartSlot` of the layout version that's on screen (unused versions are
    /// parked far outside the widget by `FirstFitting`).
    func chartHost<C: View>(@ViewBuilder _ chart: @escaping () -> C) -> some View {
        chartHost { (_: Int) in chart() }
    }

    /// As above, passing the slot's `tag` to `chart`.
    func chartHost<C: View>(@ViewBuilder _ chart: @escaping (Int) -> C) -> some View {
        overlayPreferenceValue(ChartSlotKey.self, alignment: .topLeading) { slots in
            GeometryReader { g in
                let bounds = CGRect(origin: .zero, size: g.size).insetBy(dx: -2, dy: -2)
                // Every slot of the version on screen (the extra-large Sea widget has three, tagged by graph).
                let shown = slots.filter { bounds.contains(CGPoint(x: g[$0.anchor].midX, y: g[$0.anchor].midY)) }
                ForEach(shown.indices, id: \.self) { i in
                    let s = shown[i], r = g[s.anchor]
                    chart(s.tag)
                        .frame(width: r.width / s.scale, height: r.height / s.scale)
                        .scaleEffect(s.scale, anchor: .topLeading)
                        .offset(x: r.minX, y: r.minY)
                }
            }
        }
    }
}

/// Shows the first option that fits the widget's real size. Unlike `ViewThatFits`, which judges text
/// by its one-line width, this measures each option at the widget's size: text that wraps or shortens
/// as designed (a long place name) fits; text pushed off the bottom, or a fixed-width block wider than
/// the widget, doesn't. The last option is used if none fits.
struct FirstFitting: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let p = ProposedViewSize(bounds.size)
        let chosen = subviews.indices.first { i in
            let size = subviews[i].sizeThatFits(p)
            return size.width <= bounds.width + 0.5 && size.height <= bounds.height + 0.5
        } ?? subviews.count - 1
        for i in subviews.indices {
            if i == chosen {
                subviews[i].place(at: bounds.origin, proposal: p)
            } else {
                // Unused options are parked far outside the widget, where nothing draws.
                subviews[i].place(at: CGPoint(x: bounds.minX - 10_000, y: bounds.minY), proposal: .zero)
            }
        }
    }
}

/// Large widget at larger text: the buoy readings, when page 1 (tide and warnings) had no room for them.
struct LargeBuoysPage: View {
    let d: Display
    let pager: WidgetPager
    let count: Int

    var body: some View {
        // Measured at the widget's real size: four columns if they fit at this text size, else two;
        // on short widgets (iPad mini) MWD, VIS and dew point are left out rather than cut off.
        FirstFitting {
            page(BuoyPanel(d: d).fixedSize(horizontal: true, vertical: false))
            page(BuoyPanelTwoColumn(d: d))
            page(BuoyPanelTwoColumn(d: d, compact: true))
        }
    }

    private func page(_ panel: some View) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(d.stationName).font(.headline).lineLimit(1)
                Spacer(minLength: 0)
            }
            panel
            Spacer(minLength: 0)
            PagedRow(pager: pager, count: count) { Color.clear.frame(height: 1) }
        }
    }
}

