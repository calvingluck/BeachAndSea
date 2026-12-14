import SwiftUI
import TideKit

public typealias Display = StationSnapshot.Display

// MARK: - Header bits

struct TrendLabel: View {
    let d: Display
    var font: Font = .headline
    var showWord = true

    var body: some View {
        HStack(spacing: 3) {
            Symbol(d.rising == true ? "arrow.up" : "arrow.down")
                .font(font.weight(.bold))
                .foregroundStyle(d.rising == true ? Contrast.teal : Color.blue)
            Text(d.height.map { "\(Fmt.feet($0)) ft" } ?? "— ft")
                .font(font.weight(.semibold))
                .tabularDigits()
            if showWord {
                Text(d.rising == true ? "rising" : "falling")
                    .font(.caption2)
                    .foregroundStyle(Contrast.secondary)
            }
        }
        .lineLimit(1)
    }
}

public struct RoughBadge: View {
    let sea: SeaState
    var compact = false

    public init(sea: SeaState, compact: Bool = false) {
        self.sea = sea
        self.compact = compact
    }

    public var body: some View {
        switch sea.condition {
        case .rough:
            Label("ROUGH", systemImage: "exclamationmark.triangle.fill")
                .labelStyle(.titleAndIcon)
                .font(.caption2.weight(.heavy))
                .padding(.horizontal, compact ? 4 : 5).padding(.vertical, 2)
                .background(Color.red.opacity(0.9), in: Capsule())
                .foregroundStyle(.white)
                .lineLimit(1)
                .fixedSize()
                .accentable()
        case .calm:
            Text("CALM").font(.caption2.weight(.bold)).foregroundStyle(.green).fixedSize()
        case .ok, .unknown:
            EmptyView()
        }
    }
}

struct EventRow: View {
    let e: TideEvent
    let now: Date

    var body: some View {
        HStack(spacing: 4) {
            Text(e.kind == .high ? "H" : "L")
                .font(.caption.weight(.bold))
                .foregroundStyle(e.kind == .high ? Contrast.teal : Color.blue)
                .frame(width: 11, alignment: .leading)
            Text(Fmt.dayTime(e.time, relativeTo: now))
                .font(.caption)
            Spacer(minLength: 2)
            Text(Fmt.feet(e.height))
                .font(.caption.weight(.medium))
                .foregroundStyle(e.height < 0 ? Color.orange : Color.primary)
        }
        .tabularDigits()
        .lineLimit(1)
    }
}

/// Small widget's two-column event cell: time only ("3:42p"), no H/L letter. The time is
/// colored like the H/L letters elsewhere (teal = high, blue = low) to fit ~55 pt columns.
struct CompactEventRow: View {
    let e: TideEvent
    var font: Font = .caption2

    var body: some View {
        HStack(spacing: 0) {
            Text((e.kind == .high ? "▲" : "▼") + Fmt.time(e.time))
                .font(font.weight(.semibold))
                .fixedSize()
                .foregroundStyle(e.kind == .high ? Contrast.teal : Color.blue)
            Spacer(minLength: 3)
            Text(Fmt.feet(e.height))
                .font(font.weight(.medium))
                .fixedSize()
                .foregroundStyle(e.height < 0 ? Color.orange : Color.primary)
        }
        .tabularDigits()
        .lineLimit(1)
    }
}

// MARK: - Warnings & minus tide

// Skip trial: SkipUI has no @Entry macro; the long form works on both.
struct BrightWarningDetailKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Extra-large Beach layout: a warning's detail and times as bright as its title (December 10, 2026).
    var brightWarningDetail: Bool {
        get { self[BrightWarningDetailKey.self] }
        set { self[BrightWarningDetailKey.self] = newValue }
    }
}

struct WarningLine: View {
    @Environment(\.brightWarningDetail) var brightDetail
    let w: BeachWarning
    let now: Date
    var extra = 0
    /// Short name ("Sneaker Waves") so the line fits on one row (the medium widget's first page).
    var shortTitle = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            SeverityBadge(w)
            // One text, so a long title wraps to a second line instead of being cut off.
            let span = w.kind == .bar ? "" : Fmt.span(w.start, w.end, now: now)
            #if os(Android)
            // Skip trial: SkipUI can't join Texts with +, so the title and the rest are stacked.
            let rest = (w.detail.map { " " + $0 } ?? "") + (span.isEmpty ? "" : " " + span)
            VStack(alignment: .leading, spacing: 0) {
                Text(shortTitle && w.kind != .bar ? w.mixedLabel : w.title).fontWeight(.semibold)
                if !rest.isEmpty {
                    Text(rest.trimmingCharacters(in: .whitespaces)).foregroundStyle(brightDetail ? .primary : Contrast.secondary)
                }
            }
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
            #else
            (Text(shortTitle && w.kind != .bar ? w.mixedLabel : w.title).fontWeight(.semibold)
             + Text(w.detail.map { " " + $0 } ?? "").foregroundColor(brightDetail ? .primary : Contrast.secondary)
             + Text(span.isEmpty ? "" : " " + span).foregroundColor(brightDetail ? .primary : Contrast.secondary))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            #endif
            if extra > 0 { Spacer(minLength: 2); Text("+\(extra)").foregroundStyle(Contrast.secondary) }
        }
        .font(.caption)
    }

}

struct WarningsBlock: View {
    let d: Display
    let maxLines: Int

    var body: some View {
        let shown = Array(d.warnings.prefix(maxLines))
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { i, w in
                WarningLine(w: w, now: d.date, extra: i == shown.count - 1 ? d.warnings.count - shown.count : 0)
            }
        }
    }
}

struct MinusTideLine: View {
    let d: Display

    var body: some View {
        HStack(spacing: 4) {
            Text("🦀")
            if let m = d.minusTide {
                Text(Fmt.day(m.lowTime)).fontWeight(.semibold)
                Text("\(Fmt.feet(m.lowHeight)) ft \(Fmt.time(m.lowTime))")
                    .foregroundStyle(.orange)
                Text("☀︎≤−2 \(Fmt.time(m.daylightStart))–\(Fmt.time(m.daylightEnd))")
                    .foregroundStyle(Contrast.secondary)
            } else if let end = d.minusTideSearchEnd {
                Text("No daylight low ≤ −2 ft before \(end.formatted(.dateTime.month(.abbreviated).day()))")
                    .foregroundStyle(Contrast.secondary)
            } else {
                Text("Minus tides loading…").foregroundStyle(Contrast.secondary)
            }
        }
        .font(.caption)
        .tabularDigits()
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }
}

/// Warnings when there are any (beach safety first); otherwise the next daylight minus tide.
/// "◆ Run-up 36↑ exp.": the latest run-up index, ↑ when it rose more than 5 in 6 hours (session 7).
struct RunUpLine: View {
    let d: Display

    var body: some View {
        if let r = d.runUp, let last = r.latest {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Symbol("diamond.fill").font(.system(size: 8, weight: .bold))
                Text("Run-up").font(.caption.weight(.semibold))
                Text("\(Fmt.num(last.value))\(r.isRising ? "↑" : "")").font(.caption.weight(.bold))
                Text("exp.").font(.caption2).foregroundStyle(Contrast.secondary)
            }
            .foregroundStyle(Contrast.runUp)
            .tabularDigits()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .opacity(d.wavesStale ? 0.45 : 1)
        }
    }
}

struct BottomSlot: View {
    let d: Display
    let maxWarningLines: Int

    var body: some View {
        if d.showMinusTide { MinusTideLine(d: d) } else { WarningsBlock(d: d, maxLines: maxWarningLines) }
    }
}

// MARK: - Buoy

struct Stat: View {
    let label: String
    let value: String
    var unit: String = ""
    var emphasize = false
    /// Colors the label to match a graph line.
    var color: Color? = nil
    /// Colors the value (the ratio is red when rough).
    var valueColor: Color? = nil
    /// The label as bright as the value, in medium weight (extra-large layouts, December 10, 2026).
    var brightLabel = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(label).font(.caption2.weight(color != nil ? .semibold : brightLabel ? .medium : .regular))
                .foregroundStyle(color ?? (brightLabel ? .primary : .secondary))
            Text(value).font(.caption.weight(emphasize ? .bold : .medium)).foregroundStyle(value == "—" ? .primary : (valueColor ?? .primary))
            if !unit.isEmpty { Text(unit).font(.caption2).foregroundStyle(Contrast.secondary) }
        }
        .tabularDigits()
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }
}

struct BuoySourceLabel: View {
    let station: BuoyStation?
    let time: Date?
    let now: Date
    /// One piece of text that can wrap onto a second line (large-text pages).
    var wraps = false

    var body: some View {
        #if os(Android)
        line  // Skip trial: SkipUI has no Text(Image) or Text + Text; the one-line form instead
        #else
        if wraps {
            (Text(Image(systemName: "dot.radiowaves.up.forward")) + Text(" \(station?.id ?? "No buoy")")
                + Text(time.map { " · \(Fmt.age($0, now: now))" } ?? ""))
                .font(.caption2)
                .foregroundStyle(Contrast.secondary)
                .lineLimit(2)
        } else {
            line
        }
        #endif
    }

    private var line: some View {
        HStack(spacing: 3) {
            Symbol("dot.radiowaves.up.forward")
            Text(station?.id ?? "No buoy")
            if let time { Text("· \(Fmt.age(time, now: now))") }
        }
        .font(.caption2)
        .foregroundStyle(Contrast.secondary)
        .lineLimit(1)
    }
}

extension Display {
    // waveTime, windTime, wavesStale and windStale live in TideKit (Speech.swift), shared with the spoken summary.

    var wavesSummary: String {
        guard let h = seaState.waveHeightFeet ?? waves?.waveHeightFeet?.value else { return "—" }
        let p = seaState.dominantPeriod.map { " @ \(Fmt.num($0))s" } ?? ""
        return "\(Fmt.num(h, 1))ft\(p)"
    }

    var ratioText: String { seaState.ratio.map { Fmt.num($0, 2) } ?? "—" }
}
