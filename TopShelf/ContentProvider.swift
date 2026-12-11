import ImageIO
import SwiftUI
import TVServices
import TideKit
import TideUI
import UniformTypeIdentifiers
/// Apple TV Top Shelf: one card per saved location, shown when Beach and Sea is in the top row of the
/// Home Screen. Each card is the extra-large widget layout, rendered to an image.
final class ContentProvider: TVTopShelfContentProvider {
    override func loadTopShelfContent() async -> (any TVTopShelfContent)? {
        let store = SharedStore.shared
        let favorites = Array(store.favorites().prefix(10))
        let now = Date.now
        // Only in the optional diagnostic log, and only counts (session 11: the system-log lines were removed).
        DiagnosticLog.log("Top Shelf started: \(favorites.count) location(s)")
        var status = TopShelfStatus(ran: now, locations: favorites.count)
        // Saved first, so if tvOS stops the extension part-way the app still shows that it started.
        var started = status
        started.problems = ["It started but didn't finish (tvOS may have stopped it)"]
        store.saveTopShelfStatus(started)

        // No locations saved on this Apple TV yet: show a card that says so instead of nothing.
        guard !favorites.isEmpty else {
            let item = TVTopShelfSectionedItem(identifier: "empty")
            item.title = "Add a location"
            item.imageShape = .hdtv
            if let url = await TopShelfCard.writeEmpty(store: store) {
                item.setImageURL(url, for: .screenScale1x)
                item.setImageURL(url, for: .screenScale2x)
                status.cards = 1
            }
            if let open = URL(string: "beachandsea://") {
                item.displayAction = TVTopShelfAction(url: open)
                item.playAction = TVTopShelfAction(url: open)
            }
            store.saveTopShelfStatus(status)
            let section = TVTopShelfItemCollection(items: [item])
            section.title = "Beach and Sea"
            return TVTopShelfSectionedContent(sections: [section])
        }

        // One location at a time, two refreshing at once: refresh, draw both cards, let the data go. All 8
        // refreshing at once and every card kept in memory got the extension stopped silently by tvOS while
        // drawing the first Sea card (nothing shown since December 5, 2026; found December 10).
        // The system gives this extension little time, so use saved data when a refresh is slow, and stop
        // refreshing after `refreshBudget` seconds. The app refreshes too and saves what it gets.
        let boat = store.boat()
        let started0 = Date.now
        func mb() -> String { String(format: "%.1f MB", DiagnosticLog.memoryMB()) }
        func secs() -> String { String(format: "%.1f s", Date.now.timeIntervalSince(started0)) }
        var items: [TVTopShelfSectionedItem] = []
        var missing = 0
        for chunkStart in stride(from: 0, to: favorites.count, by: 2) {
            let chunk = Array(favorites[chunkStart..<min(chunkStart + 2, favorites.count)])
            let refresh = Date.now.timeIntervalSince(started0) < Self.refreshBudget
            let snaps = await withTaskGroup(of: (Int, StationSnapshot?).self) { group in
                for (i, fav) in chunk.enumerated() {
                    let cached = store.snapshot(for: fav.id)
                    group.addTask {
                        guard refresh else { return (i, cached) }
                        let fresh = await withTimeout(cached == nil ? 12 : 5) {
                            await SnapshotLoader().refresh(cached, favorite: fav, now: now)
                        }
                        return (i, fresh ?? cached)
                    }
                }
                var out = [StationSnapshot?](repeating: nil, count: chunk.count)
                for await (i, snap) in group { out[i] = snap }
                return out
            }
            for (i, snap) in snaps.enumerated() {
                let label = "Location \(chunkStart + i + 1)"
                guard let snap else { missing += 1; continue }
                store.save(snap)
                store.appendRunUpLog(snap, now: now)
                // One row: each location's Beach card, then its Sea card beside it (user, session 6).
                let c = await card(snap, boat: boat, now: now, store: store)
                items.append(c.beach)
                items.append(c.sea)
                status.cards += c.drawn
                if let p = c.problem { status.problems.append(p) }
                DiagnosticLog.log("Top Shelf \(label): \(refresh ? "refreshed" : "saved data"), cards drawn at \(secs()), \(mb())")
            }
        }
        if missing > 0 {
            status.problems.append("No data yet for \(missing) location(s)")
        }
        store.saveTopShelfStatus(status)
        DiagnosticLog.log("Top Shelf finished: \(status.cards) card(s), \(status.problems.count) problem(s), \(secs()), \(mb())")
        guard !items.isEmpty else { return nil }
        let section = TVTopShelfItemCollection(items: items)
        section.title = "Beach and Sea"
        return TVTopShelfSectionedContent(sections: [section])
    }

    /// Seconds after which locations use their saved data instead of refreshing.
    static let refreshBudget: TimeInterval = 8

    /// A location's Beach and Sea cards.
    private func card(_ snap: StationSnapshot, boat: Boat?, now: Date, store: SharedStore) async
        -> (beach: TVTopShelfSectionedItem, sea: TVTopShelfSectionedItem, drawn: Int, problem: String?) {
        var drawn = 0, problem: String?
        let name = snap.place?.name ?? snap.station.displayName
        let item = TVTopShelfSectionedItem(identifier: snap.key)
        item.title = "\(name) · Beach"
        item.imageShape = .hdtv
        if let url = await TopShelfCard.write(snap, now: now, store: store) {
            item.setImageURL(url, for: .screenScale1x)
            item.setImageURL(url, for: .screenScale2x)
            drawn += 1
        } else {
            problem = "Couldn't draw the card for \(item.title)"
        }
        if let open = TopShelfCard.openURL(snap.key) {
            item.displayAction = TVTopShelfAction(url: open)
            item.playAction = TVTopShelfAction(url: open)
        }
        // Beside it: the Sea layout (graphs and boat check) for the same location.
        let sea = TVTopShelfSectionedItem(identifier: snap.key + "-sea")
        sea.title = "\(name) · Sea"
        sea.imageShape = .hdtv
        if let url = await TopShelfCard.writeSea(snap, boat: boat, now: now, store: store) {
            sea.setImageURL(url, for: .screenScale1x)
            sea.setImageURL(url, for: .screenScale2x)
            drawn += 1
        }
        sea.displayAction = item.displayAction
        sea.playAction = item.playAction
        return (item, sea, drawn, problem)
    }
}

/// Runs `op`, giving up after `seconds` (the work is cancelled and nil returned).
func withTimeout<T: Sendable>(_ seconds: Double, _ op: @escaping @Sendable () async -> T) async -> T? {
    await withTaskGroup(of: T?.self) { group in
        group.addTask { await op() }
        group.addTask { try? await Task.sleep(for: .seconds(seconds)); return nil }
        let first = await group.next() ?? nil
        group.cancelAll()
        return first
    }
}

enum TopShelfCard {
    /// tvOS text is about 2.15× larger than iOS, so the card is drawn on a 1280×720 canvas to look
    /// like the 595×335 pt extra-large widget.
    static let size = CGSize(width: 1280, height: 720)

    static func openURL(_ id: String) -> URL? {
        var c = URLComponents()
        c.scheme = "beachandsea"
        c.host = "location"
        c.queryItems = [.init(name: "id", value: id)]
        return c.url
    }

    /// Renders the card into the shared container. A new file name each time makes the system reload it.
    @MainActor
    static func write(_ snap: StationSnapshot, now: Date, store: SharedStore) -> URL? {
        render(ExtraLargeTideView(snap.display(at: now), pager: .disabled), name: snap.key, now: now, store: store)
    }

    @MainActor
    static func writeSea(_ snap: StationSnapshot, boat: Boat?, now: Date, store: SharedStore) -> URL? {
        render(ExtraLargeSeaView(snap.display(at: now), boat: boat, pager: .disabled), name: snap.key + "-sea", now: now, store: store)
    }

    @MainActor
    static func writeEmpty(store: SharedStore) -> URL? {
        let view = VStack(spacing: 24) {
            Image(systemName: "water.waves").font(.system(size: 120))
            Text("Beach and Sea").font(.system(size: 64, weight: .bold))
            Text("Open Beach and Sea and add a location").font(.system(size: 40))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        return render(view, name: "empty", now: .now, store: store)
    }

    /// Draws into a plain bitmap rather than `renderer.uiImage`: in the Top Shelf extension that returned a
    /// fully transparent image (every card was blank, gray on the TV; found November 30, 2026).
    /// The PNG is written after the drawing is done and released, straight from the bitmap with ImageIO: the
    /// extension may use about 25 MB on the Apple TV (measured December 10, 2026), and making the Sea card's PNG
    /// through `UIImage` while the drawing was still in memory went past it (drawn at 21.8 MB, then stopped).
    @MainActor
    private static func bitmapPNG(_ view: some View) -> Data? {
        let image: CGImage? = autoreleasepool {
            let renderer = ImageRenderer(content: view)
            renderer.proposedSize = ProposedViewSize(size)
            var image: CGImage?
            renderer.render { _, draw in
                guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                      let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                          bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
                else { return }
                draw(ctx)
                image = ctx.makeImage()
            }
            return image
        }
        guard let image else { return nil }
        return autoreleasepool {
            let data = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(dest, image, nil)
            guard CGImageDestinationFinalize(dest) else { return nil }
            return data as Data
        }
    }

    @MainActor
    private static func render(_ content: some View, name: String, now: Date, store: SharedStore) -> URL? {
        let view = content
            .padding(36)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background(Color(white: 0.08))
            .environment(\.colorScheme, .dark)
            .environment(\.drawsPicture, true)
        // Each card's images are released right away (in the extension they piled up across cards).
        guard let data = bitmapPNG(view) else { return nil }
        let dir = store.directory.appendingPathComponent("topshelf", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safe = name.replacingOccurrences(of: "/", with: "_")
        // Only this card's older copies, "<name>-<time>.png": the Beach card's name is a prefix of the Sea card's
        // ("<id>-sea-<time>.png"), which it used to delete.
        for old in (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        where old.pathExtension == "png" && old.deletingPathExtension().lastPathComponent.hasPrefix(safe + "-")
            && old.deletingPathExtension().lastPathComponent.dropFirst(safe.count + 1).allSatisfy(\.isNumber) {
            try? FileManager.default.removeItem(at: old)
        }
        let url = dir.appendingPathComponent("\(safe)-\(Int(now.timeIntervalSince1970)).png")
        return (try? data.write(to: url, options: .atomic)) == nil ? nil : url
    }
}

