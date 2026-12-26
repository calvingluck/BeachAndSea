import SwiftUI
import TideKit
#if canImport(WidgetKit)
import WidgetKit
#endif

// Lock Screen widgets (session 9). The Lock Screen draws them in one tint, so meaning never rests on
// color: alerts keep their shapes, tides their ▲/▼.

/// The most important alert as a symbol and short name, plus "+N" for the rest.
private struct TopAlert {
    let symbol: String
    let name: String
    let more: Int

    init?(_ d: StationSnapshot.Display) {
        let count = d.warnings.count + d.otherAlerts.count
        more = max(0, count - 1)
        if let w = d.warnings.first {
            symbol = Self.symbol(w.severity)
            name = GlanceView.short(w.title)
        } else if let a = d.otherAlerts.first {
            symbol = Self.symbol(AlertSeverity(event: a.event))
            name = a.event
        } else {
            return nil
        }
    }

    static func symbol(_ s: AlertSeverity) -> String {
        switch s {
        case .warning: "exclamationmark.octagon.fill"
        case .advisory: "exclamationmark.triangle.fill"
        case .statement: "info.square.fill"
        }
    }

    var text: String { name + (more > 0 ? " +\(more)" : "") }
}

private func tideText(_ e: TideEvent, _ d: StationSnapshot.Display, word: Bool = true) -> String {
    let arrow = e.kind == .high ? "▲" : "▼"
    let kind = word ? (e.kind == .high ? " High" : " Low") : ""
    return "\(arrow)\(kind) \(Fmt.num(e.height, 1)) ft \(Speech().clock(e.time))"
}

/// Beach Glance, inline (beside the date): "⛔ Sneaker waves +4 ▼2.8 ft". The date takes part of the line, so the
/// word and the time are left out: with them the height was cut off (user, December 25, 2026).
public struct GlanceInlineView: View {
    let d: StationSnapshot.Display
    public init(_ d: StationSnapshot.Display) { self.d = d }

    public var body: some View {
        let tide = d.nextEvents.first.map { " \($0.kind == .high ? "▲" : "▼")\(Fmt.num($0.height, 1)) ft" } ?? ""
        Group {
            if let a = TopAlert(d) {
                Label(a.text + tide, systemImage: a.symbol)
            } else {
                Text("No warnings" + tide)
            }
        }
        .spoken(Speech().summary(d, length: .brief))
    }
}

/// Beach Glance, rectangular: the four approved lines, with the tide height.
public struct GlanceRectangularView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let d: StationSnapshot.Display
    public init(_ d: StationSnapshot.Display) { self.d = d }

    public var body: some View {
        // Larger text: the place name goes first, so the alert, waves and tide all stay (session 9).
        // At default text size and below the place name stays, as approved; larger, it goes before any other line would.
        Group {
            if typeSize <= .large {
                lines(name: true)
            } else {
                ViewThatFits(in: .vertical) {
                    lines(name: true)
                    lines(name: false)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .spoken(Speech().summary(d, length: .brief))
    }

    private func lines(name: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if name { Text(d.stationName).font(.caption.weight(.semibold)) }
            if let a = TopAlert(d) {
                Label(a.text, systemImage: a.symbol)
                    .truncationMode(a.more > 0 ? .middle : .tail)
                    .font(.headline)
            } else {
                Text("No warnings").font(.headline)
            }
            if let h = d.seaState.waveHeightFeet {
                Text((d.seaState.isRough ? "" : "Waves ") + "\(Int(h.rounded())) ft"
                     + (d.seaState.dominantPeriod.map { "  \(Int($0.rounded())) s" } ?? "")
                     + (d.seaState.isRough ? "  ROUGH" : ""))
                    .font(.headline)
            }
            if let e = d.nextEvents.first {
                Text(tideText(e, d)).font(.headline)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Beach Glance, circular: the alert count with its shape, then the next tide.
public struct GlanceCircularView: View {
    let d: StationSnapshot.Display
    public init(_ d: StationSnapshot.Display) { self.d = d }

    public var body: some View {
        ZStack {
            #if canImport(WidgetKit) && !os(tvOS)
            AccessoryWidgetBackground()
            #endif
            VStack(spacing: 0) {
                if let a = TopAlert(d) {
                    HStack(spacing: 1) {
                        Image(systemName: a.symbol)
                        Text("\(a.more + 1)")
                    }
                    .font(.system(size: 14, weight: .bold))
                } else {
                    Text("No alerts").font(.system(size: 11, weight: .semibold))
                }
                if let e = d.nextEvents.first {
                    Text("\(e.kind == .high ? "▲" : "▼")\(Fmt.num(e.height, 1))")
                        .font(.system(size: 20, weight: .bold))
                    Text(Speech().clock(e.time).replacingOccurrences(of: " AM", with: "").replacingOccurrences(of: " PM", with: ""))
                        .font(.system(size: 13, weight: .semibold))
                }
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(4)
        }
        .spoken(Speech().summary(d, length: .brief))
    }
}

/// Beach Value, circular: label, value, unit or detail.
public struct ValueCircularView: View {
    let r: BeachValueReading
    public init(_ v: BeachValue, _ d: StationSnapshot.Display) { r = Speech().reading(v, d) }

    public var body: some View {
        ZStack {
            #if canImport(WidgetKit) && !os(tvOS)
            AccessoryWidgetBackground()
            #endif
            VStack(spacing: 0) {
                Text(r.label).font(.system(size: 12, weight: .semibold))
                Text(r.value).font(.system(size: 22, weight: .bold))
                Text(r.detail ?? r.unit).font(.system(size: 12, weight: .semibold))
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(5)
        }
        .spoken(r.spoken)
    }
}

/// Beach Value, rectangular: the place, then the value large, then the unit and detail.
public struct ValueRectangularView: View {
    let r: BeachValueReading
    let name: String
    public init(_ v: BeachValue, _ d: StationSnapshot.Display) {
        r = Speech().reading(v, d)
        name = d.stationName
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.caption.weight(.semibold))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(r.label).font(.headline)
                Text(r.value).font(.title2.weight(.bold))
                Text(r.unit).font(.headline)
            }
            if let detail = r.detail { Text(detail).font(.caption.weight(.semibold)) }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Three lines need room: larger text stops growing at XXL (session 9).
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .spoken(r.spoken)
    }
}
