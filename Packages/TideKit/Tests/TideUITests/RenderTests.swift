import SwiftUI
import Testing
import TideKit
@testable import TideUI

/// Renders each widget size (iOS point sizes for a 6.1" iPhone) to PNG in light and dark.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["RENDER_DIR"] != nil))
@MainActor struct RenderTests {
    let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["RENDER_DIR"] ?? "/tmp")

    func render<V: View>(_ view: V, _ size: CGSize, _ name: String, dark: Bool, padding: CGFloat = 16) {
        let framed = view
            .padding(padding)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background(dark ? Color.black : Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .environment(\.colorScheme, dark ? .dark : .light)
        let r = ImageRenderer(content: framed)
        r.scale = 2
        // On the iPhone simulator, text follows Dynamic Type (macOS has none).
        #if canImport(UIKit)
        guard let png = r.uiImage?.pngData() else { return }
        #else
        guard let img = r.nsImage, let tiff = img.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
        #endif
        try? png.write(to: dir.appendingPathComponent("\(name)-\(dark ? "dark" : "light").png"))
    }

    @Test func renderAll() {
        let now = Date.now
        for (label, snap) in [("warn", StationSnapshot.seaPreview(now: now)), ("clear", StationSnapshot.preview(now: now, rough: false, warnings: false))] {
            let d = snap.display(at: now)
            for dark in [false, true] {
                // Small: 170 (large iPhones, Mac), 158 (most iPhones), 155, 148 (iPhone SE)
                for w in [170, 158, 155, 148] {
                    render(SmallTideView(d), CGSize(width: w, height: w), "small\(w == 170 ? "" : "\(w)")-\(label)", dark: dark, padding: SmallTideView.margin)
                }
                render(MediumTideView(d), CGSize(width: 364, height: 170), "medium-\(label)", dark: dark)
                // Smaller real-world medium sizes (most iPhones / Mac, and iPhone SE)
                render(MediumTideView(d), CGSize(width: 329, height: 155), "medium329-\(label)", dark: dark)
                render(MediumTideView(d), CGSize(width: 292, height: 141), "medium292-\(label)", dark: dark)
                render(LargeTideView(d), CGSize(width: 364, height: 382), "large-\(label)", dark: dark)
                render(ExtraLargeTideView(d), CGSize(width: 634.5, height: 305.5), "ipad-xl-\(label)", dark: dark)
                render(ExtraLargeTideView(d), CGSize(width: 715.5, height: 337.5), "ipad-xl-big-\(label)", dark: dark)
                // Apple TV Top Shelf card at roughly iOS-equivalent text size (tvOS text is ~2.15× larger).
                render(ExtraLargeTideView(d), CGSize(width: 595, height: 335), "tv-card-\(label)", dark: true)
                // iPad mini (6th generation)
                render(SmallTideView(d), CGSize(width: 141, height: 141), "ipad-small-\(label)", dark: dark, padding: SmallTideView.margin)
                render(MediumTideView(d), CGSize(width: 305.5, height: 141), "ipad-medium-\(label)", dark: dark)
                render(LargeTideView(d), CGSize(width: 305.5, height: 305.5), "ipad-large-\(label)", dark: dark)
            }
        }
    }

    @Test func renderSea() {
        let now = Date.now
        let d = StationSnapshot.seaPreview(now: now).display(at: now)
        for (bl, boat) in [("boat", Boat.Preset.cruiser.boat), ("noboat", nil)] {
            for dark in [false, true] {
                for g in SeaGraph.allCases {
                    render(SmallSeaView(d, graph: g, boat: boat), CGSize(width: 158, height: 158), "sea-small-\(g)-\(bl)", dark: dark, padding: SmallTideView.margin)
                    render(SmallSeaView(d, graph: g, boat: boat), CGSize(width: 141, height: 141), "sea-small141-\(g)-\(bl)", dark: dark, padding: SmallTideView.margin)
                    render(MediumSeaView(d, graph: g, boat: boat), CGSize(width: 364, height: 170), "sea-medium-\(g)-\(bl)", dark: dark)
                    render(MediumSeaView(d, graph: g, boat: boat), CGSize(width: 292, height: 141), "sea-medium292-\(g)-\(bl)", dark: dark)
                }
                render(LargeSeaView(d, boat: boat), CGSize(width: 364, height: 382), "sea-large-\(bl)", dark: dark)
                for g in SeaGraph.allCases {
                    render(LargeTopicSeaView(d, graph: g, boat: boat), CGSize(width: 364, height: 382), "sea-large-\(g)-\(bl)", dark: dark)
                }
                render(LargeSeaView(d, boat: boat), CGSize(width: 305.5, height: 305.5), "sea-ipad-large-\(bl)", dark: dark)
                render(ExtraLargeSeaView(d, boat: boat), CGSize(width: 715.5, height: 337.5), "sea-xl-\(bl)", dark: dark)
                render(ExtraLargeSeaView(d, boat: boat), CGSize(width: 595, height: 335), "sea-tv-\(bl)", dark: true)
            }
        }
    }

    @Test func renderGlance() {
        let now = Date.now
        for (name, snap) in [("warn", StationSnapshot.preview(now: now)), ("calm", StationSnapshot.preview(now: now, rough: false, warnings: false))] {
            for dark in [false, true] {
                render(GlanceView(snap.display(at: now)), CGSize(width: 170, height: 170), "glance-\(name)", dark: dark, padding: 16)
                render(GlanceView(snap.display(at: now)), CGSize(width: 141, height: 141), "glance141-\(name)", dark: dark, padding: 12)
            }
        }
    }

    @Test func renderLockScreen() {
        let now = Date.now
        for (name, snap) in [("warn", StationSnapshot.preview(now: now)), ("calm", StationSnapshot.preview(now: now, rough: false, warnings: false))] {
            let d = snap.display(at: now)
            render(GlanceInlineView(d), CGSize(width: 300, height: 40), "lock-inline-\(name)", dark: true)
            render(GlanceRectangularView(d), CGSize(width: 170, height: 76), "lock-rect-\(name)", dark: true)
            render(GlanceCircularView(d), CGSize(width: 76, height: 76), "lock-circle-\(name)", dark: true)
            render(GlanceView(d), CGSize(width: 170, height: 170), "glance-tideft-\(name)", dark: true, padding: 16)
        }
        let d = StationSnapshot.seaPreview(now: now).display(at: now)
        for v in BeachValue.allCases {
            render(ValueCircularView(v, d), CGSize(width: 76, height: 76), "lock-value-\(v.rawValue)", dark: true)
        }
        render(ValueRectangularView(.nextLow, d), CGSize(width: 170, height: 76), "lock-valuerect-nextLow", dark: true)
        render(ValueRectangularView(.waveHeight, d), CGSize(width: 170, height: 76), "lock-valuerect-waveHeight", dark: true)
    }

    /// Session 9 accessibility pass: Beach Glance and the Lock Screen widgets at four text sizes.
    @Test func renderGlanceTypeSizes() {
        let now = Date.now
        let d = StationSnapshot.preview(now: now).display(at: now)
        let sea = StationSnapshot.seaPreview(now: now).display(at: now)
        for (t, type) in [("L", DynamicTypeSize.large), ("XL", .xLarge), ("XXL", .xxLarge), ("XXXL", .xxxLarge), ("AX2", .accessibility2), ("AX5", .accessibility5)] {
            render(GlanceView(d).environment(\.dynamicTypeSize, type), CGSize(width: 170, height: 170), "a11y-glance-\(t)", dark: true, padding: 16)
            render(GlanceView(d).environment(\.dynamicTypeSize, type), CGSize(width: 141, height: 141), "a11y-glance141-\(t)", dark: true, padding: 12)
            render(GlanceInlineView(d).environment(\.dynamicTypeSize, type), CGSize(width: 300, height: 40), "a11y-inline-\(t)", dark: true)
            render(GlanceRectangularView(d).environment(\.dynamicTypeSize, type), CGSize(width: 170, height: 76), "a11y-rect-\(t)", dark: true)
            render(GlanceCircularView(d).environment(\.dynamicTypeSize, type), CGSize(width: 76, height: 76), "a11y-circle-\(t)", dark: true)
            render(ValueCircularView(.nextLow, sea).environment(\.dynamicTypeSize, type), CGSize(width: 76, height: 76), "a11y-vcircle-\(t)", dark: true)
            render(ValueRectangularView(.windDirection, sea).environment(\.dynamicTypeSize, type), CGSize(width: 170, height: 76), "a11y-vrect-\(t)", dark: true)
        }
    }

    /// Renders a real snapshot saved by `LIVE=1 RENDER_DIR=… swift test --filter seaWidgetData`.
    @Test func renderLiveSea() throws {
        let url = dir.appendingPathComponent("live-snapshot.json")
        guard let data = try? Data(contentsOf: url) else { return }
        let d = try JSONDecoder().decode(StationSnapshot.self, from: data).display(at: .now)
        let boat = Boat.Preset.cruiser.boat
        for g in SeaGraph.allCases {
            render(SmallSeaView(d, graph: g, boat: boat), CGSize(width: 158, height: 158), "live-small-\(g)", dark: false, padding: SmallTideView.margin)
            render(MediumSeaView(d, graph: g, boat: boat), CGSize(width: 364, height: 170), "live-medium-\(g)", dark: false)
            render(LargeTopicSeaView(d, graph: g, boat: boat), CGSize(width: 364, height: 382), "live-large-\(g)", dark: false)
        }
        render(LargeSeaView(d, boat: boat), CGSize(width: 364, height: 382), "live-large", dark: true)
        render(ExtraLargeSeaView(d, boat: boat), CGSize(width: 715.5, height: 337.5), "live-xl", dark: false)
    }

    /// Text-size check: each widget at the default size, the largest standard size and two accessibility sizes.
    @Test func renderTextSizes() {
        let now = Date.now
        let d = StationSnapshot.preview(now: now).display(at: now)
        let sea = StationSnapshot.seaPreview(now: now).display(at: now)
        let boat = Boat.Preset.cruiser.boat
        for (name, size) in [("L", DynamicTypeSize.large), ("XL", .xLarge), ("XXL", .xxLarge), ("XXXL", .xxxLarge), ("AX1", .accessibility1), ("AX2", .accessibility2), ("AX5", .accessibility5)] {
            func r<V: View>(_ v: V, _ s: CGSize, _ n: String, pad: CGFloat = 16) {
                render(v.environment(\.dynamicTypeSize, size), s, "type-\(n)-\(name)", dark: false, padding: pad)
            }
            r(SmallTideView(d), CGSize(width: 158, height: 158), "small", pad: SmallTideView.margin)
            r(MediumTideView(d), CGSize(width: 364, height: 170), "medium")
            r(LargeTideView(d), CGSize(width: 364, height: 382), "large")
            r(SmallSeaView(sea, graph: .waves, boat: boat), CGSize(width: 158, height: 158), "seasmall", pad: SmallTideView.margin)
            r(MediumSeaView(sea, graph: .wind, boat: boat), CGSize(width: 364, height: 170), "seamedium")
        }
    }

    /// Every page of each widget, at normal text (5 warnings) and very large text.
    @Test func renderPages() {
        let now = Date.now
        let d = StationSnapshot.preview(now: now).display(at: now)
        let sea = StationSnapshot.seaPreview(now: now).display(at: now)
        let boat = Boat.Preset.cruiser.boat
        let small = CGSize(width: 158, height: 158), medium = CGSize(width: 364, height: 170), large = CGSize(width: 364, height: 382)
        for (tag, type) in [("L", DynamicTypeSize.large), ("XL", .xLarge), ("XXXL", .xxxLarge), ("AX5", .accessibility5)] {
            func r<V: View>(_ v: (WidgetPager) -> V, _ size: WidgetSize, _ s: CGSize, _ name: String, pages: Int, pad: CGFloat = 16) {
                for i in 0..<pages {
                    render(v(WidgetPager(page: i) { p, n in AnyView(PageNumber(page: p, count: n)) }).environment(\.dynamicTypeSize, type),
                           s, "pages-\(name)-\(tag)-\(i + 1)", dark: false, padding: pad)
                }
            }
            let w = d.warnings.count
            r({ SmallTideView(d, pager: $0) }, .small, small, "small", pages: WidgetPlan.beach(warnings: w, size: .small, type: type).count, pad: SmallTideView.margin)
            r({ MediumTideView(d, pager: $0) }, .medium, medium, "medium", pages: WidgetPlan.beach(warnings: w, size: .medium, type: type).count)
            r({ LargeTideView(d, pager: $0) }, .large, large, "large", pages: WidgetPlan.beach(warnings: w, size: .large, type: type).count)
            // Small and medium Sea: above 100%, the graph page and then the text pages.
            func seaPages(_ g: SeaGraph, _ size: WidgetSize) -> Int {
                let t = min(type, size.textCeiling)
                // Pages are measured when drawn; render enough to see them all (they wrap around).
                return t > .large ? 7 : 1
            }
            for g in SeaGraph.allCases {
                r({ SmallSeaView(sea, graph: g, boat: boat, pager: $0) }, .small, small, "seasmall-\(g)", pages: seaPages(g, .small), pad: SmallTideView.margin)
                r({ MediumSeaView(sea, graph: g, boat: boat, pager: $0) }, .medium, medium, "seamedium-\(g)", pages: seaPages(g, .medium))
            }
        }
    }

    /// iPhone 15 (small 158, medium 338×158) and iPhone SE (148, 321×148) with one warning, as in the
    /// user's screenshots, at 100% and one size larger.
    @Test func renderIPhone15() {
        let now = Date.now
        var d = StationSnapshot.preview(now: now).display(at: now)
        d.stationName = "Lincoln City, OR"
        d.warnings = d.warnings.filter { $0.kind == .bar }
        for (tag, type) in [("L", DynamicTypeSize.large), ("XL", .xLarge)] {
            for (dev, sm, md) in [("iphone15", CGSize(width: 158, height: 158), CGSize(width: 338, height: 158)),
                                  ("se", CGSize(width: 148, height: 148), CGSize(width: 321, height: 148))] {
                for i in 0..<2 {
                    let pager = WidgetPager(page: i) { p, n in AnyView(PageNumber(page: p, count: n)) }
                    render(SmallTideView(d, pager: pager).environment(\.dynamicTypeSize, type), sm, "p15-small-\(dev)-\(tag)-\(i + 1)", dark: true, padding: SmallTideView.margin)
                    render(MediumTideView(d, pager: pager).environment(\.dynamicTypeSize, type), md, "p15-medium-\(dev)-\(tag)-\(i + 1)", dark: true)
                }
            }
        }
    }

    /// Large Beach at 110–135% text, every page: Pro Max (364×382) and iPad mini (about 305×305).
    /// The large Sea widget's pages at each text size (two pages at 120% and 135%, session 12), and its one-page layout forced.
    @Test func renderLargeSeaPages() {
        let now = Date.now
        let sea = StationSnapshot.seaPreview(now: now).display(at: now)
        let boat = Boat.Preset.cruiser.boat
        for (tag, type) in [("L", DynamicTypeSize.large), ("XL", .xLarge), ("XXL", .xxLarge), ("XXXL", .xxxLarge), ("AX1", .accessibility1)] {
            let n = WidgetPlan.sea(graph: nil, size: .large, type: type).count
            for i in 0..<n {
                let pager = WidgetPager(page: i) { p, c in AnyView(PageNumber(page: p, count: c)) }
                render(LargeSeaView(sea, boat: boat, pager: pager).environment(\.dynamicTypeSize, type), CGSize(width: 364, height: 382), "seapg-\(tag)-\(i + 1)", dark: false)
            }
            render(LargeSeaView(sea, boat: boat, pager: .disabled).environment(\.dynamicTypeSize, type), CGSize(width: 364, height: 382), "seapg-\(tag)-forced", dark: false)
            // Extra-large (iPad): the larger iPads and the iPad mini.
            let xn = WidgetPlan.sea(graph: nil, size: .extraLarge, type: type).count
            for (dev, sz) in [("big", CGSize(width: 715.5, height: 337.5)), ("mini", CGSize(width: 634.5, height: 305.5))] {
                for i in 0..<xn {
                    let pager = WidgetPager(page: i) { p, c in AnyView(PageNumber(page: p, count: c)) }
                    render(ExtraLargeSeaView(sea, boat: boat, pager: pager).environment(\.dynamicTypeSize, type), sz, "seaxl-\(dev)-\(tag)-\(i + 1)", dark: false)
                }
                render(ExtraLargeSeaView(sea, boat: boat, pager: .disabled).environment(\.dynamicTypeSize, type), sz, "seaxl-\(dev)-\(tag)-forced", dark: false)
            }
        }
    }

    /// Every paged widget at 100–135% text, every page (session 12's audit). Pages wrap around, so the
    /// small and medium Sea widgets render 7 and duplicates show where they repeat.
    @Test func renderTextAudit() {
        let now = Date.now
        let d = StationSnapshot.preview(now: now).display(at: now)
        let sea = StationSnapshot.seaPreview(now: now).display(at: now)
        let boat = Boat.Preset.cruiser.boat
        let w = d.warnings.count
        for (tag, type) in [("1-100", DynamicTypeSize.large), ("2-110", .xLarge), ("3-120", .xxLarge), ("4-135", .xxxLarge)] {
            func r<V: View>(_ name: String, _ s: CGSize, _ n: Int, pad: CGFloat = 16, _ v: @escaping (WidgetPager) -> V) {
                for i in 0..<n {
                    render(v(WidgetPager(page: i) { p, c in AnyView(PageNumber(page: p, count: c)) }).environment(\.dynamicTypeSize, type),
                           s, "audit-\(name)-\(tag)-\(i + 1)", dark: false, padding: pad)
                }
            }
            let small = CGSize(width: 158, height: 158), medium = CGSize(width: 364, height: 170), large = CGSize(width: 364, height: 382)
            r("beach-small", small, WidgetPlan.beach(warnings: w, size: .small, type: type).count, pad: SmallTideView.margin) { SmallTideView(d, pager: $0) }
            r("beach-medium", medium, WidgetPlan.beach(warnings: w, size: .medium, type: type).count) { MediumTideView(d, pager: $0) }
            r("beach-large", large, WidgetPlan.beach(warnings: w, size: .large, type: type).count) { LargeTideView(d, pager: $0) }
            r("beach-xl", CGSize(width: 715.5, height: 337.5), WidgetPlan.beach(warnings: w, size: .extraLarge, type: type).count) { ExtraLargeTideView(d, pager: $0) }
            r("beach-xlmini", CGSize(width: 634.5, height: 305.5), WidgetPlan.beach(warnings: w, size: .extraLarge, type: type).count) { ExtraLargeTideView(d, pager: $0) }
            for g in SeaGraph.allCases {
                let zoom = type > .large ? 7 : 1
                r("sea-\(g)-small", small, zoom, pad: SmallTideView.margin) { SmallSeaView(sea, graph: g, boat: boat, pager: $0) }
                r("sea-\(g)-medium", medium, zoom) { MediumSeaView(sea, graph: g, boat: boat, pager: $0) }
                r("sea-\(g)-large", large, WidgetPlan.sea(graph: g, size: .large, type: type, alerts: { sea.topicAlerts($0).count }).count) { LargeTopicSeaView(sea, graph: g, boat: boat, pager: $0) }
            }
            render(GlanceView(d).environment(\.dynamicTypeSize, type), small, "audit-glance-small-\(tag)-1", dark: false, padding: SmallTideView.margin)
        }
    }

    @Test func renderLargeLargerText() {
        let now = Date.now
        var d = StationSnapshot.preview(now: now).display(at: now)
        d.stationName = "Southbeach"
        d.warnings = d.warnings.filter { $0.kind == .bar }
        for (tag, type) in [("XL", DynamicTypeSize.xLarge), ("XXL", .xxLarge), ("XXXL", .xxxLarge)] {
            for (dev, size) in [("promax", CGSize(width: 364, height: 382)), ("ipad", CGSize(width: 305, height: 305))] {
                for i in 0..<2 {
                    let pager = WidgetPager(page: i) { p, c in AnyView(PageNumber(page: p, count: c)) }
                    render(LargeTideView(d, pager: pager).environment(\.dynamicTypeSize, type), size, "lg-\(dev)-\(tag)-\(i + 1)", dark: true)
                    if dev == "ipad" {
                        render(ExtraLargeTideView(d, pager: pager).environment(\.dynamicTypeSize, type), CGSize(width: 634, height: 305), "xl-ipad-\(tag)-\(i + 1)", dark: true)
                        let sea = StationSnapshot.seaPreview(now: now).display(at: now)
                        render(LargeSeaView(sea, boat: Boat.Preset.cruiser.boat, pager: pager).environment(\.dynamicTypeSize, type), size, "sealg-ipad-\(tag)-\(i + 1)", dark: true)
                    }
                }
            }
        }
    }
}
