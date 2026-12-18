import Foundation
#if canImport(Darwin)
import Darwin
#endif

/// An optional log of what the app and its widgets do, for people to send when something isn't working
/// (session 10). Off unless turned on in About; turning it off deletes it. It stays on the device and is
/// only shared by the person, from About. Kept in the App Group (the widgets write to it too), rolled at
/// 200 KB into one older file, and lines older than 7 days are dropped when it's exported.
/// Never log coordinates or names: saved locations appear as "Location N" (`label(for:)`).
public enum DiagnosticLog {
    public static let enabledKey = "diagnosticLogging"
    static let maxBytes = 200_000
    public static let retention: TimeInterval = 7 * 86400

    private static let lock = NSLock()
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()

    private static var defaults: UserDefaults? { UserDefaults(suiteName: SharedStore.appGroup) }
    // Its own folder: the run-up logs are in "logs", and on a case-insensitive disk "Logs" is the same folder,
    // so turning logging off (which deletes this folder) would have deleted them too.
    static var directory: URL { SharedStore.shared.directory.appendingPathComponent("diagnostics", isDirectory: true) }
    static var current: URL { directory.appendingPathComponent("diagnostic.log") }
    static var previous: URL { directory.appendingPathComponent("diagnostic.1.log") }

    public static var isEnabled: Bool {
        get { defaults?.bool(forKey: enabledKey) ?? false }
        set {
            defaults?.set(newValue, forKey: enabledKey)
            if newValue {
                log("Logging turned on")
            } else {
                lock.lock(); defer { lock.unlock() }
                try? FileManager.default.removeItem(at: directory)
                deleteExport()
            }
        }
    }

    /// Which process wrote the line: the app, a widget or the Apple TV Top Shelf.
    private static let source: String = {
        guard Bundle.main.bundleURL.pathExtension == "appex" else { return "app" }
        return (Bundle.main.bundleIdentifier ?? "").hasSuffix("topshelf") ? "topshelf" : "widget"
    }()

    /// Appends one line, if logging is on. Cheap when off (one UserDefaults read).
    public static func log(_ message: @autoclosure () -> String, now: Date = .now) {
        guard isEnabled else { return }
        let text = message()
        lock.lock(); defer { lock.unlock() }
        let line = "\(formatter.string(from: now)) \(source) \(String(format: "%.1f", memoryMB())) MB  \(text)\n"
        let fm = FileManager.default
        try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
        // The size comes from seeking to the end, not from the file's attributes: Apple counts reading
        // attributes as file-timestamp access, which a privacy manifest would have to declare.
        if let h = try? FileHandle(forWritingTo: current) {
            let size = (try? h.seekToEnd()) ?? 0
            if size <= UInt64(maxBytes) {
                try? h.write(contentsOf: Data(line.utf8))
                try? h.close()
                return
            }
            try? h.close()
            try? fm.removeItem(at: previous)
            try? fm.moveItem(at: current, to: previous)
        }
        try? Data(line.utf8).write(to: current)
    }

    /// How the log names a saved location: "Location 2" by its place in the saved list, never its name
    /// (people can type anything as a name) or position (session 11). Only read when logging is on.
    public static func label(for favoriteID: String, in favorites: [Favorite]? = nil) -> String {
        let list = favorites ?? SharedStore.shared.favorites()
        guard let i = list.firstIndex(where: { $0.id == favoriteID }) else { return "a location not in the saved list" }
        return "Location \(i + 1)"
    }

    /// This process's memory use (what iOS compares with the widget's ~30 MB limit).
    public static func memoryMB() -> Double {
        #if canImport(Darwin)
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let r = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return r == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
        #else
        return 0
        #endif
    }

    /// The last 7 days of the log as text, oldest first, after a header (app version and system).
    public static func text(header: String, now: Date = .now) -> String {
        lock.lock(); defer { lock.unlock() }
        let cutoff = formatter.string(from: now - retention)
        let lines = [previous, current]
            .compactMap { try? String(contentsOf: $0, encoding: .utf8) }
            .joined()
            .split(separator: "\n")
            // Timestamps sort as text, so older lines compare lower.
            .filter { $0.prefix(19) >= cutoff }
        return header + "\n\n" + (lines.isEmpty ? "(no entries)" : lines.joined(separator: "\n")) + "\n"
    }

    static let exportSuffix = "Beach and Sea diagnostic log.txt"

    /// The shared file's name starts with the local date and time, "20261212_1344 Beach and Sea diagnostic
    /// log.txt" (1.0.1, user's request December 12, 2026): saving it doesn't ask to overwrite the last one,
    /// and the files are easy to tell apart.
    static func exportName(at date: Date, timeZone: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return String(format: "%04d%02d%02d_%02d%02d ", c.year!, c.month!, c.day!, c.hour!, c.minute!) + exportSuffix
    }

    /// Writes the export to a temporary file named for sharing.
    public static func exportFile(header: String, now: Date = .now) throws -> URL {
        deleteExport()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(exportName(at: now))
        try text(header: header).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// Deletes the shared copy (session 11), whatever its date (and the undated name used before 1.0.1).
    /// The share button doesn't say when sharing is done, so this runs when About closes, when logging is
    /// turned off and at the next launch, not right after sharing.
    public static func deleteExport() {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory
        for name in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] where name.hasSuffix(exportSuffix) {
            try? fm.removeItem(at: dir.appendingPathComponent(name))
        }
    }
}

extension DiagnosticLog {
    /// iPhone/iPad: copies the diagnostic and run-up logs from the App Group (which `devicectl` can't read on
    /// iOS) into the app's Documents/DeviceLogs, so the developer's /wrapup can back them up from their own
    /// devices (session 10). The copies stay on the device like the originals.
    /// Called from Debug builds only.
    public static func mirrorForDevelopment() {
        let fm = FileManager.default
        removeOldDebugLog()
        guard let dest = mirrorDirectory else { return }
        try? fm.removeItem(at: dest)
        try? fm.createDirectory(at: dest, withIntermediateDirectories: true)
        let runUp = SharedStore.shared.directory.appendingPathComponent("logs", isDirectory: true)
        for folder in [directory, runUp] {
            for file in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            where ["log", "csv"].contains(file.pathExtension) {
                try? fm.copyItem(at: file, to: dest.appendingPathComponent(file.lastPathComponent))
            }
        }
    }

    /// Release builds: deletes a copy left by an earlier Debug build.
    public static func removeDevelopmentMirror() {
        removeOldDebugLog()
        guard let dest = mirrorDirectory else { return }
        try? FileManager.default.removeItem(at: dest)
    }

    /// Session 10's temporary widget-debugging log (Documents/diag.log), which named locations; found still on
    /// the developer's iPhone in session 12.
    private static func removeOldDebugLog() {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        try? FileManager.default.removeItem(at: docs.appendingPathComponent("diag.log"))
    }

    private static var mirrorDirectory: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("DeviceLogs", isDirectory: true)
    }
}
