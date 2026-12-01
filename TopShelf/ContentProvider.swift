import SwiftUI
import TVServices
import TideKit
import TideUI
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

        // The system gives this extension little time, so use saved data when a refresh is slow.
        // The app refreshes too and saves what it gets.
        let snapshots = await withTaskGroup(of: (Int, StationSnapshot?).self) { group in
            for (i, fav) in favorites.enumerated() {
                let cached = store.snapshot(for: fav.id)
                group.addTask {
                    let fresh = await withTimeout(cached == nil ? 12 : 5) {
                        await SnapshotLoader().refresh(cached, favorite: fav, now: now)
                    }
                    return (i, fresh ?? cached)
                }
            }
            var out = [StationSnapshot?](repeating: nil, count: favorites.count)
            for await (i, snap) in group { out[i] = snap }
            return out.compactMap { $0 }
        }

        let boat = store.boat()
        // One row: each location's Beach card, then its Sea card beside it (user, session 6).
        var items: [TVTopShelfSectionedItem] = []
        for snap in snapshots {
            store.save(snap)
            store.appendRunUpLog(snap, now: now)
            let name = snap.place?.name ?? snap.station.displayName
            let item = TVTopShelfSectionedItem(identifier: snap.key)
            item.title = "\(name) · Beach"
            item.imageShape = .hdtv
            if let url = await TopShelfCard.write(snap, now: now, store: store) {
                item.setImageURL(url, for: .screenScale1x)
                item.setImageURL(url, for: .screenScale2x)
                status.cards += 1
            } else {
                status.problems.append("Couldn't draw the card for \(item.title)")
            }
            if let open = TopShelfCard.openURL(snap.key) {
                item.displayAction = TVTopShelfAction(url: open)
                item.playAction = TVTopShelfAction(url: open)
            }
            items.append(item)

            // Beside it: the Sea layout (graphs and boat check) for the same location.
            let sea = TVTopShelfSectionedItem(identifier: snap.key + "-sea")
            sea.title = "\(name) · Sea"
            sea.imageShape = .hdtv
            if let url = await TopShelfCard.writeSea(snap, boat: boat, now: now, store: store) {
                sea.setImageURL(url, for: .screenScale1x)
                sea.setImageURL(url, for: .screenScale2x)
                status.cards += 1
            }
            sea.displayAction = item.displayAction
            sea.playAction = item.playAction
            items.append(sea)
        }
        if snapshots.count < favorites.count {
            status.problems.append("No data yet for \(favorites.count - snapshots.count) location(s)")
        }
        store.saveTopShelfStatus(status)
        DiagnosticLog.log("Top Shelf finished: \(status.cards) card(s), \(status.problems.count) problem(s)")
        guard !items.isEmpty else { return nil }
        let section = TVTopShelfItemCollection(items: items)
        section.title = "Beach and Sea"
        return TVTopShelfSectionedContent(sections: [section])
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
    @MainActor
    private static func bitmapPNG(_ view: some View) -> Data? {
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(size)
        var png: Data?
        renderer.render { _, draw in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return }
            draw(ctx)
            png = ctx.makeImage().flatMap { UIImage(cgImage: $0).pngData() }
        }
        return png
    }

    @MainActor
    private static func render(_ content: some View, name: String, now: Date, store: SharedStore) -> URL? {
        let view = content
            .padding(36)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background(Color(white: 0.08))
            .environment(\.colorScheme, .dark)
        guard let data = bitmapPNG(view) else { return nil }
        let dir = store.directory.appendingPathComponent("topshelf", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safe = name.replacingOccurrences(of: "/", with: "_")
        for old in (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        where old.lastPathComponent.hasPrefix(safe + "-") {
            try? FileManager.default.removeItem(at: old)
        }
        let url = dir.appendingPathComponent("\(safe)-\(Int(now.timeIntervalSince1970)).png")
        return (try? data.write(to: url, options: .atomic)) == nil ? nil : url
    }
}
