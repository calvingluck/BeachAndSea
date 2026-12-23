import Foundation

/// One widget reload for a whole round of refreshes (1.0.1). The app used to reload every widget after each
/// location, so opening it with 16 locations rebuilt some widgets six times in 20 seconds (iPhone log,
/// December 23, 2026).
@MainActor
public final class ReloadBatch {
    private let reload: @MainActor () -> Void
    /// A slow location (no network) holds back the others' new data no longer than this.
    private let longestWait: Duration
    private var running = 0
    private var pending = false

    public init(longestWait: Duration = .seconds(10), reload: @escaping @MainActor () -> Void) {
        self.longestWait = longestWait
        self.reload = reload
    }

    /// New data arrived: reloads now, or once at the end of the round in progress.
    public func request() {
        if running > 0 { pending = true } else { reload() }
    }

    /// Runs a round of refreshes and reloads once after it, if anything asked for it.
    public func run(_ round: () async -> Void) async {
        running += 1
        let late = Task {
            try? await Task.sleep(for: longestWait)
            if !Task.isCancelled { flush() }
        }
        await round()
        late.cancel()
        running -= 1
        flush()
    }

    /// Sends a waiting reload now. Also called when the app leaves the screen: iOS may suspend it mid-round.
    public func flush() {
        guard pending else { return }
        pending = false
        reload()
    }
}

/// Refreshes one location before the rest, so on a slow connection it doesn't share it with 15 others (1.0.1).
public enum RefreshOrder {
    /// Runs `work` for `first`, then for the others together. They start after `headStart` at the latest,
    /// so a location that can't load doesn't hold them up.
    @MainActor
    public static func run(_ ids: [String], first: String?, headStart: Duration = .seconds(10),
                           _ work: @escaping @MainActor @Sendable (String) async -> Void) async {
        await withTaskGroup(of: Void.self) { group in
            if let first, ids.contains(first) {
                let lead = Task { await work(first) }
                group.addTask { await lead.value }
                let (done, finish) = AsyncStream<Void>.makeStream()
                Task { await lead.value; finish.finish() }
                let limit = Task { try? await Task.sleep(for: headStart); finish.finish() }
                for await _ in done {}
                limit.cancel()
            }
            for id in ids where id != first { group.addTask { await work(id) } }
        }
    }
}

extension StationSnapshot {
    /// When each piece of data was loaded: unchanged when a refresh found nothing due or every source failed.
    public var loadTimes: [Date?] {
        [tide?.fetchedAt, buoy?.fetchedAt, warnings?.fetchedAt, forecast?.fetchedAt, seaForecast?.fetchedAt, sources?.resolvedAt]
    }
}
