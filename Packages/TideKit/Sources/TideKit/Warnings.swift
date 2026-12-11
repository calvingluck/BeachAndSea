import Foundation

/// A beach-safety warning shown in place of the minus-tide line.
/// Ordered by importance: `Kind` cases are declared most important first.
public struct BeachWarning: Codable, Hashable, Sendable, Identifiable {
    public enum Kind: Int, Codable, Sendable, Comparable, CaseIterable {
        // Declaration order is the priority. Raw values are saved in cached snapshots: never change one;
        // give a new case an unused number.
        case tsunamiWarning = 0, tsunamiAdvisory = 1, tsunamiWatch = 2
        case sneakerWave = 3
        case beachHazards = 4
        // Warnings
        case coastalFloodWarning = 12
        case highSurfWarning = 5
        case hurricaneForceWind = 7, storm = 8, gale = 9
        case highWind = 100
        case bar = 10
        case ripCurrent = 11
        // Advisories, then watches, then statements
        case coastalFloodAdvisory = 13, highSurfAdvisory = 6
        case coastalFloodWatch = 14
        case coastalFloodStatement = 15

        public static func < (a: Kind, b: Kind) -> Bool { a.priority < b.priority }

        /// 0 = most important.
        public var priority: Int { Self.allCases.firstIndex(of: self)! }

        /// Very short label for the small widget.
        public var shortLabel: String {
            switch self {
            case .tsunamiWarning: "TSUNAMI WARNING"
            case .tsunamiAdvisory: "TSUNAMI ADVISORY"
            case .tsunamiWatch: "TSUNAMI WATCH"
            case .sneakerWave: "SNEAKER WAVES"
            case .beachHazards: "BEACH HAZARDS STMT"
            case .highSurfWarning: "HIGH SURF WARN"
            case .highSurfAdvisory: "HIGH SURF ADV"
            case .hurricaneForceWind: "HURRICANE WARNING"
            case .storm: "STORM WARNING"
            case .gale: "GALE WARNING"
            case .highWind: "HIGH WIND WARNING"
            case .bar: "BAR RESTRICTED"
            case .ripCurrent: "RIP CURRENT STMT"
            case .coastalFloodWarning: "COASTAL FLOOD WARN"
            case .coastalFloodAdvisory: "COASTAL FLOOD ADV"
            case .coastalFloodWatch: "COASTAL FLOOD WATCH"
            case .coastalFloodStatement: "COASTAL FLOOD STMT"
            }
        }

        /// Map an NWS event name to a kind. Nil = not a beach-safety alert we show
        /// (e.g. Small Craft Advisory, Hazardous Seas — at-sea only).
        public static func from(alert a: NWSAlert) -> Kind? {
            from(event: a.event, text: (a.nwsHeadline ?? "") + " " + a.headline + " " + a.description)
        }

        static func from(event: String, text: String) -> Kind? {
            let e = event.lowercased()
            let mentionsSneaker = text.lowercased().contains("sneaker")
            switch e {
            case "tsunami warning": return .tsunamiWarning
            case "tsunami advisory": return .tsunamiAdvisory
            case "tsunami watch": return .tsunamiWatch
            case "sneaker wave warning", "sneaker wave advisory", "sneaker wave statement": return .sneakerWave
            // NWS issues sneaker-wave hazards as Beach Hazards Statements (sometimes inside High Surf products).
            case "beach hazards statement": return mentionsSneaker ? .sneakerWave : .beachHazards
            case "high surf warning": return mentionsSneaker ? .sneakerWave : .highSurfWarning
            case "high surf advisory": return mentionsSneaker ? .sneakerWave : .highSurfAdvisory
            case "hurricane force wind warning": return .hurricaneForceWind
            case "storm warning": return .storm
            case "gale warning": return .gale
            case "high wind warning": return .highWind
            case "rip current statement": return .ripCurrent
            case "coastal flood warning": return .coastalFloodWarning
            case "coastal flood advisory": return .coastalFloodAdvisory
            case "coastal flood watch": return .coastalFloodWatch
            case "coastal flood statement": return .coastalFloodStatement
            default: return nil
            }
        }
    }

    public var id: String
    public var kind: Kind
    /// e.g. "Gale Warning", "Beach Hazards Statement (sneaker waves)", "Yaquina Bay bar"
    public var title: String
    /// e.g. "Restricted – ALL recreational"; nil for NWS alerts (times are shown instead).
    public var detail: String?
    public var start: Date?
    public var end: Date?
    /// The NWS event (VTEC) the warning comes from, the same across updates; nil for the bar.
    public var eventKey: String?

    public init(id: String, kind: Kind, title: String, detail: String? = nil, start: Date? = nil, end: Date? = nil, eventKey: String? = nil) {
        self.id = id
        self.kind = kind
        self.title = title
        self.detail = detail
        self.start = start
        self.end = end
        self.eventKey = eventKey
    }
}

public extension NWSAlert {
    func isIn(_ z: [String]) -> Bool { zones.contains { z.contains($0.uppercased()) } }

    /// Order for alerts that aren't on the widgets: warnings, advisories, watches, statements, the rest.
    var typeRank: Int {
        ["warning", "advisory", "watch", "statement"].firstIndex { event.lowercased().hasSuffix($0) } ?? 4
    }
}

public enum WarningRanker {
    /// Beach-safety warnings, most important first, one per kind, excluding anything already over.
    public static func warnings(alerts: [NWSAlert], bar: BarReport?, now: Date) -> [BeachWarning] {
        var out: [BeachWarning] = []
        for a in alerts {
            if let end = a.ends, end < now { continue }
            guard let kind = BeachWarning.Kind.from(alert: a) else { continue }
            let title = kind == .sneakerWave && !a.event.lowercased().contains("sneaker") ? "Sneaker waves (\(a.event))" : a.event
            out.append(BeachWarning(id: a.id, kind: kind, title: title, start: a.onset, end: a.ends, eventKey: a.eventKey))
        }
        if let bar, bar.isRestricted(now: now) {
            let rec = bar.recreationalRestriction.map { " – \($0) recreational" } ?? ""
            out.append(BeachWarning(
                id: "bar:\(bar.name)", kind: .bar, title: "\(bar.name) bar",
                detail: (bar.isClosed ? "Closed" : "Restricted") + rec, start: bar.time
            ))
        }
        // Most important first; within a kind, the one starting soonest.
        out.sort { ($0.kind, $0.start ?? .distantPast) < ($1.kind, $1.start ?? .distantPast) }
        var seen = Set<BeachWarning.Kind>()
        return out.filter { seen.insert($0.kind).inserted }
    }
}

/// How serious an alert is, shown by shape as well as color so it survives color blindness, tinted
/// Home Screens and red filters: octagon = warning, triangle = advisory, square "i" = watch or statement.
public enum AlertSeverity: Int, Sendable, Comparable {
    case warning, advisory, statement

    public static func < (a: AlertSeverity, b: AlertSeverity) -> Bool { a.rawValue < b.rawValue }

    /// From the NWS event name ("… Warning", "… Advisory", "… Watch", "… Statement").
    public init(event: String) {
        let e = event.lowercased()
        self = e.hasSuffix("warning") ? .warning : e.hasSuffix("advisory") ? .advisory : .statement
    }
}

public extension BeachWarning {
    var severity: AlertSeverity {
        switch kind {
        case .tsunamiWarning, .coastalFloodWarning, .highSurfWarning, .hurricaneForceWind, .storm, .gale, .highWind: .warning
        // Sneaker waves come in a Beach Hazards Statement, but they're the most dangerous item: keep the triangle.
        case .tsunamiAdvisory, .highSurfAdvisory, .coastalFloodAdvisory, .sneakerWave: .advisory
        case .bar: detail?.lowercased().hasPrefix("closed") == true ? .warning : .advisory
        case .tsunamiWatch, .coastalFloodWatch, .beachHazards, .ripCurrent, .coastalFloodStatement: .statement
        }
    }

    /// Red for warnings and sneaker waves, orange for advisories, blue for watches and statements.
    var isRed: Bool { severity == .warning || kind == .sneakerWave }
}

