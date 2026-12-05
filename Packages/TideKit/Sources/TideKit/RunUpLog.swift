import Foundation

/// One row of the run-up log: the run-up index at refresh time next to whether NWS had a sneaker-wave
/// alert active, so the user can compare them over the winter. Saved as CSV (opens in Numbers/Excel).
public struct RunUpLogEntry: Hashable, Sendable {
    public var loggedAt: Date
    public var stationID: String
    public var stationName: String
    public var swellBuoy: String?
    public var swell: RunUpIndex?
    public var waveBuoy: String?
    public var sea: RunUpIndex?
    public var tideFeet: Double?
    /// Nil when alerts haven't loaded. True only between the alert's start and end.
    public var nwsSneaker: Bool?
    /// Every NWS alert event in effect now (started and not ended), e.g. ["Beach Hazards Statement", "Gale Warning"].
    public var nwsAlerts: [String]

    public init(snapshot s: StationSnapshot, now: Date) {
        loggedAt = now
        stationID = s.station.id
        stationName = s.station.displayName
        swellBuoy = s.buoy?.swellStation?.id
        swell = s.buoy?.swell?.swellRunUpIndex
        waveBuoy = s.buoy?.waveStation?.id
        sea = s.buoy?.waves?.seaRunUpIndex
        tideFeet = s.tide?.curve.height(at: now)
        // Only alerts in effect at this moment (session 13): an alert issued ahead of time counts from its
        // start (NWS "onset", else "effective") until its end, so the log lines up with the hazard itself.
        func inEffect(_ start: Date?, _ end: Date?) -> Bool { (start ?? .distantPast) <= now && now < (end ?? .distantFuture) }
        nwsSneaker = s.warnings.map { w in w.items.contains { $0.kind == .sneakerWave && inEffect($0.start, $0.end) } }
        nwsAlerts = (s.warnings?.alerts ?? [])
            .filter { inEffect($0.onset, $0.ends) }
            .map(\.event)
            .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
    }

    public var hasData: Bool { swell != nil || sea != nil }

    /// What must change for a new row to be written: new buoy observations or a change in alerts.
    /// The app and the widget both refresh, so without this the log would fill with duplicates.
    public var dedupeKey: String {
        [stationID, swellBuoy ?? "", time(swell?.time), waveBuoy ?? "", time(sea?.time),
         nwsSneaker.map { $0 ? "yes" : "no" } ?? "", nwsAlerts.joined(separator: "; ")].joined(separator: "|")
    }

    public static let csvHeader = "logged_at,station,swell_buoy,swell_observed,swell_ft,swell_s,swell_index,wave_buoy,wave_observed,wvht_ft,dpd_s,sea_index,tide_ft,nws_sneaker_alert,nws_alerts"

    public var csvRow: String {
        func n(_ v: Double?, _ digits: Int) -> String { v.map { String(format: "%.\(digits)f", $0) } ?? "" }
        return [
            time(loggedAt), Self.csvField(stationName),
            swellBuoy ?? "", time(swell?.time), n(swell?.heightFeet, 1), n(swell?.period, 1), n(swell?.value, 1),
            waveBuoy ?? "", time(sea?.time), n(sea?.heightFeet, 1), n(sea?.period, 1), n(sea?.value, 1),
            n(tideFeet, 1),
            nwsSneaker.map { $0 ? "yes" : "no" } ?? "",
            Self.csvField(nwsAlerts.joined(separator: "; ")),
        ].joined(separator: ",")
    }

    static func csvField(_ s: String) -> String {
        s.contains(",") || s.contains("\"") ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s
    }

    /// Splits one CSV line written by `csvRow` (handles quoted fields).
    static func csvFields(_ line: String) -> [String] {
        var out: [String] = [], cur = "", quoted = false
        let it = Array(line)
        var i = 0
        while i < it.count {
            let c = it[i]
            if quoted {
                if c == "\"" {
                    if i + 1 < it.count, it[i + 1] == "\"" { cur.append("\""); i += 1 } else { quoted = false }
                } else { cur.append(c) }
            } else if c == "\"" { quoted = true }
            else if c == "," { out.append(cur); cur = "" }
            else { cur.append(c) }
            i += 1
        }
        out.append(cur)
        return out
    }

    /// Local time, "2026-11-23 14:10", which spreadsheets read as a date.
    private func time(_ d: Date?) -> String {
        guard let d else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: d)
    }
}

public extension SharedStore {
    /// CSV of run-up index readings for one station, kept in the shared container so the
    /// app and the widget both add to it.
    func runUpLogURL(for stationID: String) -> URL { directory.appendingPathComponent("logs/runup-\(stationID).csv") }

    private func runUpLastKeyURL(for stationID: String) -> URL { directory.appendingPathComponent("logs/runup-\(stationID).last") }

    /// Appends a row after a refresh unless nothing has changed since the last row. Returns true if a row was written.
    @discardableResult
    func appendRunUpLog(_ snap: StationSnapshot, now: Date = .now) -> Bool {
        // Off unless turned on in About (session 10).
        guard runUpLoggingEnabled else { return false }
        let entry = RunUpLogEntry(snapshot: snap, now: now)
        guard entry.hasData else { return false }
        let id = snap.key
        let keyURL = runUpLastKeyURL(for: id)
        if (try? String(contentsOf: keyURL, encoding: .utf8)) == entry.dedupeKey { return false }

        let url = runUpLogURL(for: id)
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let line = entry.csvRow + "\n"
        if let h = try? FileHandle(forWritingTo: url) {
            defer { try? h.close() }
            _ = try? h.seekToEnd()
            try? h.write(contentsOf: Data(line.utf8))
        } else {
            try? Data((RunUpLogEntry.csvHeader + "\n" + line).utf8).write(to: url, options: .atomic)
        }
        try? entry.dedupeKey.write(to: keyURL, atomically: true, encoding: .utf8)
        return true
    }

    /// Data rows (header excluded), oldest first, as column name → value.
    func runUpLogRows(for stationID: String) -> [[String: String]] {
        guard let text = try? String(contentsOf: runUpLogURL(for: stationID), encoding: .utf8) else { return [] }
        let names = RunUpLogEntry.csvHeader.split(separator: ",").map(String.init)
        return text.split(whereSeparator: \.isNewline).dropFirst().map { line in
            Dictionary(zip(names, RunUpLogEntry.csvFields(String(line))), uniquingKeysWith: { a, _ in a })
        }
    }
}
