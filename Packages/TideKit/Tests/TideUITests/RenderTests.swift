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
        guard let img = r.nsImage, let tiff = img.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: dir.appendingPathComponent("\(name)-\(dark ? "dark" : "light").png"))
    }

    @Test func renderAll() {
        let now = Date.now
        for (label, snap) in [("warn", StationSnapshot.preview(now: now)), ("clear", StationSnapshot.preview(now: now, rough: false, warnings: false))] {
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
}
