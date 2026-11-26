import SwiftUI
import TideKit
import TideUI

/// "Open <page>" link with an arrow, used under each section for its source web page.
struct SourceLink: View {
    let title: String
    let url: URL?

    var body: some View {
        #if os(tvOS)
        // Apple TV has no web browser.
        EmptyView()
        #else
        if let url {
            Link(destination: url) {
                Label(title, systemImage: "arrow.up.right.square")
            }
            .font(.callout)
        }
        #endif
    }
}

// MARK: - 1. Active alerts (raw text)

struct AlertsSection: View {
    let snap: StationSnapshot

    var body: some View {
        let zones = snap.sources?.alertZones ?? []
        let alerts = sorted(snap.warnings?.alerts ?? [])
        let bar = snap.warnings?.bar.flatMap { $0.isRestricted(now: .now) ? $0 : nil }
        GroupBox("Active alerts") {
            VStack(alignment: .leading, spacing: 14) {
                if snap.warnings?.alerts == nil {
                    Text(snap.warnings == nil ? "Loading alerts…" : "Refresh to load the full alert text.")
                        .foregroundStyle(.secondary)
                } else if alerts.isEmpty && bar == nil {
                    Text("No active NWS alerts for \(zones.joined(separator: ", ")).")
                        .foregroundStyle(.secondary)
                }
                ForEach(alerts) { a in
                    let area = zones.first { a.isIn([$0]) } ?? zones.first
                    AlertText(alert: a, onWidget: kind(a) != nil, zone: area, url: area.flatMap(link))
                    Divider()
                }
                if let bar { BarText(report: bar).tvFocusable() }
                SafetyNote()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .selectable()
        }
    }

    private func kind(_ a: NWSAlert) -> BeachWarning.Kind? { snap.widgetKind(a) }

    private func link(_ area: String) -> URL? {
        if area == snap.sources?.county?.uppercased(), let shore = snap.sources?.shoreZone { return Links.alerts(zone: shore, county: area) }
        return Links.alerts(zone: area)
    }

    private func sorted(_ alerts: [NWSAlert]) -> [NWSAlert] { snap.ordered(alerts) }
}

extension StationSnapshot {
    /// The widget warning type of an alert, or nil if the widgets don't count it.
    func widgetKind(_ a: NWSAlert) -> BeachWarning.Kind? {
        a.isIn(sources?.widgetZones ?? []) ? BeachWarning.Kind.from(alert: a) : nil
    }

    /// Widget (beach-safety) alerts first in widget priority order, then the rest by type and start time.
    func ordered(_ alerts: [NWSAlert], now: Date = .now) -> [NWSAlert] {
        alerts
            .filter { ($0.ends ?? .distantFuture) > now }
            .sorted { a, b in
                let ka = widgetKind(a)?.priority ?? Int.max, kb = widgetKind(b)?.priority ?? Int.max
                if ka != kb { return ka < kb }
                if ka == Int.max, a.typeRank != b.typeRank { return a.typeRank < b.typeRank }
                return (a.onset ?? .distantPast) < (b.onset ?? .distantPast)
            }
    }
}

/// Top of the location screen: just the title and time of each active alert. The full text is in Active alerts.
struct AlertTitles: View {
    let snap: StationSnapshot

    var body: some View {
        let now = Date.now
        let alerts = snap.ordered(snap.warnings?.alerts ?? [], now: now)
        let bar = snap.warnings?.bar.flatMap { $0.isRestricted(now: now) ? $0 : nil }
        VStack(alignment: .leading, spacing: 4) {
            if alerts.isEmpty && bar == nil {
                Label(snap.warnings == nil ? "Loading alerts…" : "No active alerts", systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
            }
            ForEach(alerts) { a in
                let onWidget = snap.widgetKind(a) != nil
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(onWidget ? .red : .orange)
                    Text(a.event).fontWeight(onWidget ? .semibold : .regular).foregroundStyle(onWidget ? .red : .primary)
                    Text(Fmt.span(a.onset, a.ends, now: now)).font(.callout).foregroundStyle(.secondary)
                }
            }
            if let bar {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                    Text("\(bar.name) bar: \(bar.status)").fontWeight(.semibold).foregroundStyle(.red)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .tvFocusable()
        SafetyNote()
    }
}

private struct AlertText: View {
    let alert: NWSAlert
    let onWidget: Bool
    let zone: String?
    let url: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(alert.event).font(.headline).foregroundStyle(onWidget ? .red : .primary)
                if !onWidget { Text("not shown on widget").font(.caption).foregroundStyle(.secondary) }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(alert.headline).font(.subheadline).foregroundStyle(.secondary)
                if let h = alert.nwsHeadline { Text("...\(h)...").font(.callout.weight(.semibold)) }
            }
            .tvFocusable()
            Paragraphs(text: alert.description).font(.callout)
            if let i = alert.instruction, !i.isEmpty {
                Text("PRECAUTIONARY/PREPAREDNESS ACTIONS").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Paragraphs(text: i).font(.callout)
            }
            if let zone { SourceLink(title: "Alerts for \(zone) on weather.gov", url: url) }
        }
    }
}

private struct BarText: View {
    let report: BarReport

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(report.name) bar: \(report.status)").font(.headline).foregroundStyle(.red)
            if let t = report.time {
                Text("Reported \(t.formatted(date: .abbreviated, time: .shortened))").font(.subheadline).foregroundStyle(.secondary)
            }
            if !report.restrictions.isEmpty { Text("Restrictions: \(report.restrictions)").font(.callout) }
            if !report.conditions.isEmpty { Text("Conditions: \(report.conditions)").font(.callout) }
            SourceLink(title: "Bar observations (NWS Portland)", url: Links.bars)
        }
    }
}

// MARK: - 3. Buoy readings

struct BuoyReadingsSection: View {
    let snap: StationSnapshot

    var body: some View {
        GroupBox("Buoy readings") {
            VStack(alignment: .leading, spacing: 14) {
                let b = snap.buoy
                if b?.waves == nil && b?.wind == nil {
                    Text(b == nil ? "Loading buoys…" : "No buoy data.").foregroundStyle(.secondary).tvFocusable()
                }
                if let obs = b?.waves {
                    StationReadings(station: b?.waveStation, distanceNM: b?.waveDistanceNM, role: "Wave buoy", obs: obs)
                }
                if let obs = b?.wind, b?.windStation?.id != b?.waveStation?.id {
                    StationReadings(station: b?.windStation, distanceNM: b?.windDistanceNM, role: "Wind station", obs: obs)
                }
                if let obs = b?.swell, b?.swellStation?.id != b?.waveStation?.id {
                    StationReadings(station: b?.swellStation, distanceNM: b?.swellDistanceNM, role: "Swell buoy", obs: obs)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .selectable()
        }
    }
}

private struct StationReadings: View {
    let station: BuoyStation?
    let distanceNM: Double?
    let role: String
    let obs: BuoyObservations

    var body: some View {
        let lines = BuoyFields.lines(obs)
        let newest = obs.newestTime
        VStack(alignment: .leading, spacing: 3) {
            VStack(alignment: .leading, spacing: 3) {
                Text(header).font(.headline)
                if let newest {
                    Text("Observed \(newest.formatted(date: .omitted, time: .shortened)) (\(Fmt.age(newest, now: .now)))")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .tvFocusable()
            // Groups of 6 lines, each one focus stop on Apple TV.
            ForEach(Array(stride(from: 0, to: lines.count, by: 6)), id: \.self) { start in
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(lines[start..<min(start + 6, lines.count)]) { l in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(l.label) (\(l.code)): \(l.value)\(l.unit)")
                    // Flag readings much older than the station's newest one (NDBC rows are sparse).
                    if let newest, newest.timeIntervalSince(l.time) > 3600 {
                        Text(Fmt.age(l.time, now: .now)).font(.caption).foregroundStyle(.orange)
                    }
                }
                .font(.callout)
                .monospacedDigit()
                    }
                }
                .tvFocusable()
            }
            SourceLink(title: "NDBC station \(obs.stationID)", url: Links.buoy(obs.stationID))
        }
    }

    private var header: String {
        let id = station?.id ?? obs.stationID
        let name = station.map { $0.name == $0.id ? "" : " \($0.name)" } ?? ""
        let dist = distanceNM.map { String(format: " · %.0f nm", $0) } ?? ""
        return "\(role): \(id)\(name)\(dist)"
    }
}

// MARK: - 4. DPD÷WVHT ratio

struct RatioSection: View {
    let snap: StationSnapshot

    var body: some View {
        let s = snap.buoy?.seaState ?? SeaState(waveHeightFeet: nil, dominantPeriod: nil)
        GroupBox("DPD÷WVHT ratio") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(s.ratio.map { String(format: "%.2f", $0) } ?? "—")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(s.isRough ? .red : .primary)
                    if let p = s.dominantPeriod, let h = s.waveHeightFeet {
                        Text(String(format: "%.0f s ÷ %.1f ft", p, h)).foregroundStyle(.secondary)
                    }
                    Text(verdict(s)).fontWeight(.semibold).foregroundStyle(s.isRough ? .red : .secondary)
                }
                .monospacedDigit()
                .tvFocusable()
                Text("""
                The ratio compares how far apart waves are in time (dominant period, seconds) with how tall they are \
                (feet). When the period is short relative to the height, waves are steep and closely packed: a small \
                boat climbs one face and drops into the next trough before it has recovered, which is when boats get \
                swamped, pitch-poled or broached. Long-period swell of the same height passes under a boat as a gentle \
                roller. Below about 2, conditions are uncomfortable to dangerous for small boats, and any sea over \
                8 ft counts as rough regardless of period.
                """)
                .tvFocusable()
                Text("""
                This ratio measures risk to boats, not to people on the beach. Sneaker waves come from the opposite \
                condition, long-period swell, which gives a high ratio, so a "good" ratio does not mean the beach is safe.
                """)
                .foregroundStyle(.secondary)
                .tvFocusable()
                Divider()
                RunUpIndexView(snap: snap)
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func verdict(_ s: SeaState) -> String {
        switch s.condition {
        case .rough: "ROUGH"
        case .calm: "Calm"
        case .ok: "Not rough"
        case .unknown: "No wave data"
        }
    }
}

// MARK: - 5. Marine zone detailed forecast

struct ForecastSection: View {
    let snap: StationSnapshot

    var body: some View {
        let zone = snap.sources?.marineZone
        let f = snap.forecast?.marine
        GroupBox("Detailed Forecast\(zone.map { " — \($0)" } ?? "")") {
            VStack(alignment: .leading, spacing: 8) {
                if let f {
                    if let u = f.updated {
                        Text("Updated \(u.formatted(date: .abbreviated, time: .shortened))").font(.subheadline).foregroundStyle(.secondary)
                    }
                    ForEach(Array(f.periods.enumerated()), id: \.offset) { _, p in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.name).fontWeight(.semibold)
                            Text(p.text)
                        }
                        .tvFocusable()
                    }
                } else {
                    Text(zone == nil ? "No marine zone." : "Loading forecast…").foregroundStyle(.secondary).tvFocusable()
                }
                if let zone { SourceLink(title: "Marine forecast for \(zone) on weather.gov", url: Links.marineForecast(zone)) }
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            .selectable()
        }
    }
}

/// Experimental sneaker-wave run-up index (period × √height), shown next to whether NWS has an
/// active sneaker-wave alert so the user can compare them over the winter.
private struct RunUpIndexView: View {
    let snap: StationSnapshot

    var body: some View {
        let b = snap.buoy
        let nwsSneaker = snap.warnings?.items.contains { $0.kind == .sneakerWave && ($0.end ?? .distantFuture) > .now }
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 6) {
            Text("Sneaker-wave run-up index (experimental)").font(.headline)
            row("Swell (SwP × √SwH)", b?.swellStation, b?.swell?.swellRunUpIndex,
                missing: b?.swellStation.map { "no recent swell data from \($0.id)" } ?? "no buoy within 150 nm reports swell")
            row("Whole sea (DPD × √WVHT)", b?.waveStation, b?.waves?.seaRunUpIndex, missing: "no wave data")
            HStack(spacing: 4) {
                Text("NWS sneaker-wave alert now:").foregroundStyle(.secondary)
                switch nwsSneaker {
                case true?: Text("YES").fontWeight(.bold).foregroundStyle(.red)
                case false?: Text("none")
                case nil: Text("—")
                }
            }
            }
            .tvFocusable()
            Text("""
            How far a wave runs up the beach grows with period × √height: longer-period waves carry far more \
            energy for the same height and surge much farther up the sand. Unlike DPD÷WVHT, this index rises with \
            long-period swell, which is when sneaker waves happen. The swell figure is the better guide, because \
            sneaker waves come from swell, not local wind waves. Watch for a sudden jump in swell period (e.g. from \
            about 10 s to 16 s or more within a day) after calm days, and remember the same waves reach much farther \
            up the beach near high tide.
            """)
            .tvFocusable()
            Text("For reference: 6 ft @ 9 s = 22 · 3 ft @ 20 s = 35 · 6 ft @ 17 s = 42 · 10 ft @ 18 s = 57.")
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Text("""
            This is our own estimate with no thresholds yet, not an official measure. It never replaces an NWS \
            alert: a low index does not mean the beach is safe.
            """)
            .foregroundStyle(.secondary)
            .tvFocusable()
            RunUpLogView(stationID: snap.key, refreshedAt: b?.fetchedAt)
        }
    }

    private func row(_ label: String, _ station: BuoyStation?, _ i: RunUpIndex?, missing: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label).foregroundStyle(.secondary)
            if let station, i != nil { Text(station.id).foregroundStyle(.secondary) }
            if let i {
                Text(String(format: "%.0f", i.value)).font(.title3.weight(.bold))
                Text(String(format: "%.0f s, %.1f ft", i.period, i.heightFeet)).foregroundStyle(.secondary)
                if let t = i.time { Text(Fmt.age(t, now: .now)).font(.caption).foregroundStyle(.secondary) }
            } else {
                Text("— \(missing)").foregroundStyle(.secondary)
            }
        }
        .monospacedDigit()
    }
}

/// The saved run-up log for this station on this device: a summary, the latest rows, and CSV export.
private struct RunUpLogView: View {
    let stationID: String
    /// Changes after each buoy refresh, so the view re-reads the file.
    let refreshedAt: Date?

    var body: some View {
        let store = SharedStore.shared
        let rows = store.runUpLogRows(for: stationID)
        VStack(alignment: .leading, spacing: 4) {
            Text("Log").font(.headline).padding(.top, 6)
            if rows.isEmpty {
                Text("Nothing saved yet. A row is added after each refresh that brings new buoy readings or a change in NWS alerts.")
                    .foregroundStyle(.secondary)
                    .tvFocusable()
            } else {
                Text("\(rows.count) readings since \(rows.first?["logged_at"] ?? "—") on this device. A row is added after each refresh (app or widget) that brings new buoy readings or a change in NWS alerts.")
                    .foregroundStyle(.secondary)
                ForEach(Array(rows.suffix(5).reversed().enumerated()), id: \.offset) { _, r in
                    HStack(spacing: 8) {
                        Text(r["logged_at"] ?? "")
                        Text("swell \(value(r["swell_index"]))")
                        Text("sea \(value(r["sea_index"]))")
                        Text("tide \(value(r["tide_ft"]))ft")
                        Text("NWS sneaker: \(r["nws_sneaker_alert"].flatMap { $0.isEmpty ? nil : $0 } ?? "—")")
                            .foregroundStyle(r["nws_sneaker_alert"] == "yes" ? .red : .primary)
                    }
                    .font(.caption)
                    .monospacedDigit()
                }
                .tvFocusable()
                #if !os(tvOS)
                ShareLink(item: store.runUpLogURL(for: stationID)) {
                    Label("Export log (CSV)", systemImage: "square.and.arrow.up")
                }
                .padding(.top, 4)
                #endif
            }
        }
        .id(refreshedAt)
    }

    private func value(_ s: String?) -> String {
        guard let s, let v = Double(s) else { return "—" }
        return String(format: "%.0f", v)
    }
}
