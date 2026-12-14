import SwiftUI
import TideKit

// The app's "Right now" box (Sea/StationSections.swift: AlertTitles + RightNowRows, user-approved in session 6)
// for Android. Same text and the same approved spoken sentences; changes for SkipUI are marked.

struct RightNowView: View {
    let snap: StationSnapshot

    var body: some View {
        let now = Date.now
        let alerts = snap.ordered(snap.warnings?.alerts ?? [], now: now)
        let bar = snap.warnings?.bar.flatMap { $0.isRestricted(now: now) ? $0 : nil }
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Right now").font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 4) {
                    if alerts.isEmpty && bar == nil {
                        HStack(spacing: 6) {
                            Symbol("checkmark.circle")
                            Text(snap.warnings == nil ? "Loading alerts…" : "No active alerts")
                        }
                        .foregroundStyle(.secondary)
                    }
                    ForEach(alerts.map { ($0.id, $0) }, id: \.0) { _, a in
                        let onWidget = snap.widgetKind(a) != nil
                        VStack(alignment: .leading, spacing: 0) { HStack(alignment: .firstTextBaseline, spacing: 6) {
                            badge(a)
                            // Skip trial: no Text interpolation of Texts, so name and time are two texts.
                            VStack(alignment: .leading, spacing: 0) {
                                Text(snap.alertTitle(a)).fontWeight(onWidget ? .semibold : .regular).foregroundStyle(onWidget ? Color.red : Color.primary)
                                let span = Fmt.span(a.onset, a.ends, now: now)
                                if !span.isEmpty { Text(span).font(.callout).foregroundStyle(.secondary) }
                            }
                        }.accessibilityHidden(true) }
                        // One TalkBack stop per alert, with the approved sentence.
                        .accessibilityLabel(Text(verbatim: spokenLine(a, now: now)))
                    }
                    if let bar {
                        VStack(alignment: .leading, spacing: 0) { HStack(alignment: .firstTextBaseline, spacing: 6) {
                            SeverityBadge(bar.isClosed ? .warning : .advisory, red: bar.isClosed)
                            Text("\(bar.name) bar: \(bar.status)").fontWeight(.semibold).foregroundStyle(.red)
                        }.accessibilityHidden(true) }
                        .accessibilityLabel(Text(verbatim: "\(bar.name) bar \(bar.status.lowercased())."))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Divider()
                RightNowRows(d: snap.display(at: now))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
            Text("Not official and not for navigation. Always check NWS alerts, beach signs, lifeguards and Coast Guard bar reports, and never turn your back on the ocean.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func badge(_ a: NWSAlert) -> SeverityBadge {
        if let kind = snap.widgetKind(a) { return SeverityBadge(BeachWarning(id: a.id, kind: kind, title: a.event)) }
        return SeverityBadge(AlertSeverity(event: a.event))
    }

    private func spokenLine(_ a: NWSAlert, now: Date) -> String {
        var named = a
        named.event = snap.alertTitle(a)
        return Speech().alertLine(named, now: now)
    }
}

/// The condition lines; each is one TalkBack stop with the approved spoken sentence.
struct RightNowRows: View {
    let d: StationSnapshot.Display

    var body: some View {
        let spoken = Speech().rightNow(d)
        let s = d.seaState
        VStack(alignment: .leading, spacing: 8) {
            row("water.waves", "Seas", spoken.seas) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if s.isRough { RoughBadge(sea: s) }
                    if let h = s.waveHeightFeet ?? d.waves?.waveHeightFeet?.value {
                        Text("\(Fmt.num(h, 1)) ft" + (s.dominantPeriod.map { " every \(Fmt.num($0)) s" } ?? ""))
                    } else {
                        Text("No wave data").foregroundStyle(.secondary)
                    }
                }
            }
            if let sea = d.seaTempF, let line = spoken.seaTemperature {
                row("thermometer.medium", "Sea", line) {
                    #if os(Android)
                    // Skip trial: no Text + Text in SkipUI, so an HStack of texts (each wraps in its share).
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("\(Fmt.num(sea.value))°F")
                        if let risk = SeaTempRisk(seaF: sea.value) { Text(" · \(risk.note)").foregroundStyle(.orange) }
                    }
                    #else
                    Text("\(Fmt.num(sea.value))°F") + Text(SeaTempRisk(seaF: sea.value).map { " · \($0.note)" } ?? "").foregroundColor(.orange)
                    #endif
                }
            }
            row(d.rising == true ? "arrow.up" : "arrow.down", "Tide", spoken.tide) {
                let next = d.nextEvents.first
                #if os(Android)
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(d.height.map { "\(Fmt.feet($0)) ft \(d.rising == true ? "rising" : "falling")" } ?? "—")
                    if let next {
                        Text(" · \(next.kind == .high ? "high" : "low") \(Fmt.time(next.time)), ").foregroundStyle(.secondary)
                        Text("\(Fmt.feet(next.height)) ft").foregroundStyle(next.height < 0 ? Color.orange : Color.secondary)
                    }
                }
                #else
                Text(d.height.map { "\(Fmt.feet($0)) ft \(d.rising == true ? "rising" : "falling")" } ?? "—")
                    + Text(next.map { " · \($0.kind == .high ? "high" : "low") \(Fmt.time($0.time)), " } ?? "").foregroundColor(.secondary)
                    + Text(next.map { "\(Fmt.feet($0.height)) ft" } ?? "").foregroundColor(next.map { $0.height < 0 } == true ? .orange : .secondary)
                #endif
            }
            if let m = d.wind, let speed = m.windSpeedKnots?.value, let line = spoken.wind {
                row("wind", "Wind", line) {
                    Text("\(Fmt.compass(m.windDirection?.value)) \(Fmt.num(speed)) kt" + (m.gustKnots.map { ", gusts \(Fmt.num($0.value))" } ?? ""))
                }
            }
        }
        .tabularDigits()
    }

    /// Icon and label beside the value. Skip trial: the accessibility-size layout (value on its own line) needs
    /// dynamicTypeSize, left out here.
    private func row<V: View>(_ icon: String, _ label: String, _ spoken: String, @ViewBuilder value: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Symbol(icon).frame(width: 24).foregroundStyle(Contrast.teal)
                Text(label).foregroundStyle(.secondary).frame(minWidth: 44, alignment: .leading)
                value().fontWeight(.semibold).lineLimit(nil).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityHidden(true)
        }
        .accessibilityLabel(Text(verbatim: spoken))
    }
}

extension StationSnapshot {
    /// Copied from the app (Sea/StationSections.swift, session 11): a sneaker-wave alert that NWS names otherwise
    /// is "Sneaker waves (Beach Hazards Statement)"; the NWS name stays word for word.
    func alertTitle(_ a: NWSAlert) -> String {
        widgetKind(a) == .sneakerWave && !a.event.lowercased().contains("sneaker") ? "Sneaker waves (\(a.event))" : a.event
    }
}
