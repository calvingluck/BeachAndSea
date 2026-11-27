import SwiftUI
import Testing
import TideKit
@testable import TideUI

/// Renders the medium Waves, Wind and Weather widgets with and without alerts at iPhone 15 and SE sizes.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["RENDER_DIR"] != nil))
@MainActor struct SeaTopicRenders {
    @Test func render() throws {
        let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["RENDER_DIR"]!)
        let now = Date.now
        var withAlerts = StationSnapshot.seaPreview(now: now).display(at: now)
        withAlerts.otherAlerts = [
            NWSAlert(id: "a", event: "Small Craft Advisory", headline: "", nwsHeadline: nil, description: "", severity: "Minor", onset: now - 600, ends: now + 9 * 3600, zones: []),
            NWSAlert(id: "b", event: "Dense Fog Advisory", headline: "", nwsHeadline: nil, description: "", severity: "Minor", onset: now + 2 * 3600, ends: now + 9 * 3600, zones: []),
        ]
        var none = withAlerts
        none.warnings = []
        none.otherAlerts = []
        let cases: [(String, Display, Boat)] = [("alerts", withAlerts, Boat.Preset.dinghy.boat), ("none", none, Boat.Preset.dinghy.boat),
                                                ("none-cruiser", none, Boat.Preset.cruiser.boat)]
        for (tag, d, boat) in cases {
            for g in SeaGraph.allCases {
                for (dev, size) in [("iphone15", CGSize(width: 338, height: 158)), ("se", CGSize(width: 321, height: 148))] {
                    let v = MediumSeaView(d, graph: g, boat: boat)
                        .environment(\.dynamicTypeSize, .large)
                        .padding(16).frame(width: size.width, height: size.height).background(.black).environment(\.colorScheme, .dark)
                    let r = ImageRenderer(content: v); r.scale = 3
                    #if canImport(UIKit)
                    let data = r.uiImage!.pngData()!
                    #else
                    let data = NSBitmapImageRep(data: r.nsImage!.tiffRepresentation!)!.representation(using: .png, properties: [:])!
                    #endif
                    try data.write(to: dir.appendingPathComponent("topic-\(tag)-\(g)-\(dev).png"))
                }
            }
        }
    }
}
