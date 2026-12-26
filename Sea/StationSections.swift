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
            .accessibilityLabel(Text(spoken: Speech.ownText(title)))
            .accessibilityInputLabels([title, Speech.ownText(title)])
            .font(.callout)
        }
        #endif
    }
}

// MARK: - 1. Alerts

extension NWSAlert {
    /// Names the alert's screen. NWS gives each update a new id, so an open screen follows the event itself.
    var screenKey: String { eventKey ?? id }
}

extension StationSnapshot {
    /// The alert's title in the app, as on the widgets: a sneaker-wave alert that NWS names otherwise is
    /// "Sneaker waves (Beach Hazards Statement)"; the NWS name stays word for word (session 11).
    func alertTitle(_ a: NWSAlert) -> String {
        widgetKind(a) == .sneakerWave && !a.event.lowercased().contains("sneaker") ? "Sneaker waves (\(a.event))" : a.event
    }

    /// Finds an alert by `screenKey`.
    func alert(_ key: String) -> NWSAlert? { warnings?.alerts?.first { $0.screenKey == key } }

    /// The harbor bar's report while it's restricted or closed.
    var restrictedBar: BarReport? { warnings?.bar.flatMap { $0.isRestricted(now: .now) ? $0 : nil } }

    /// Same shapes as the widgets: widget alerts use their warning type, the rest go by the NWS event name.
    @MainActor func badge(_ a: NWSAlert) -> SeverityBadge {
        if let kind = widgetKind(a) { return SeverityBadge(BeachWarning(id: a.id, kind: kind, title: a.event)) }
        return SeverityBadge(AlertSeverity(event: a.event))
    }

    /// "Sneaker waves, from a Beach Hazards Statement, until tomorrow at 2:55 PM.": titled the way the widgets
    /// show it before being spoken.
    func spokenAlert(_ a: NWSAlert, now: Date = .now) -> String {
        var named = a
        named.event = alertTitle(a)
        return Speech().alertLine(named, now: now)
    }

    /// The location's zone the alert covers, and that zone's page on weather.gov.
    func zone(of a: NWSAlert) -> String? {
        let zones = sources?.alertZones ?? []
        return zones.first { a.isIn([$0]) } ?? zones.first
    }

    func alertLink(_ a: NWSAlert) -> URL? {
        guard let area = zone(of: a) else { return nil }
        if area == sources?.county?.uppercased(), let shore = sources?.shoreZone { return Links.alerts(zone: shore, county: area) }
        return Links.alerts(zone: area)
    }
}

// widgetKind(_:) and ordered(_:now:) live in TideKit (Snapshot.swift).

/// Top of the location screen, "Right now" (user-approved, session 6): the alerts, then one line each for
/// seas, sea temperature, tide and wind. Every row opens its detail screen (1.1).
struct AlertTitles: View {
    let snap: StationSnapshot

    var body: some View {
        let now = Date.now
        let alerts = snap.ordered(snap.warnings?.alerts ?? [], now: now)
        let bar = snap.restrictedBar
        VStack(alignment: .leading, spacing: 0) {
            Text("Right now").font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader).tvFocusable().padding(.bottom, 6)
            if alerts.isEmpty && bar == nil {
                if snap.warnings?.alerts == nil {
                    Label("Loading alerts…", systemImage: "clock").foregroundStyle(.secondary).padding(.vertical, 7).tvFocusable()
                } else {
                    noAlerts
                }
                Divider()
            }
            ForEach(alerts) { a in
                let onWidget = snap.widgetKind(a) != nil
                let title = snap.alertTitle(a)
                // One VoiceOver stop: "Sneaker waves, from a Beach Hazards Statement, until tomorrow at 2:55 PM."
                DetailLink(screen: .alert(a.screenKey), spoken: snap.spokenAlert(a, now: now), names: [title, a.event]) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        snap.badge(a)
                        // One run of text, so at large sizes the time wraps after the name instead of
                        // squeezing it into a narrow column ("Advi-sory").
                        Text("\(Text(title).fontWeight(onWidget ? .semibold : .regular).foregroundColor(onWidget ? .red : .primary)) \(Text(Fmt.span(a.onset, a.ends, now: now)).font(.callout).foregroundColor(.secondary))")
                    }
                }
                Divider()
            }
            if let bar {
                DetailLink(screen: .bar, spoken: "\(bar.name) bar \(bar.status.lowercased()).", names: ["\(bar.name) bar", "Bar"]) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        SeverityBadge(bar.isClosed ? .warning : .advisory, red: bar.isClosed)
                        Text("\(bar.name) bar: \(bar.status)").fontWeight(.semibold).foregroundStyle(.red)
                    }
                }
                Divider()
            }
            RightNowRows(snap: snap, d: snap.display(at: now))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
        SafetyNote()
    }

    /// Opens the location's notification settings; the Apple TV has none, so there it's only a line.
    @ViewBuilder private var noAlerts: some View {
        let label = Label("No active alerts", systemImage: "checkmark.circle").foregroundStyle(.secondary)
        #if os(tvOS)
        label.padding(.vertical, 7).tvFocusable()
        #else
        DetailLink(screen: .noAlerts, spoken: "No active alerts.", names: ["No active alerts", "Alerts", "Notifications"],
                   hint: "Opens notification settings for this location.") { label }
        #endif
    }
}

/// The "Right now" condition lines; each is one VoiceOver stop with the approved spoken sentence,
/// and opens its detail screen.
private struct RightNowRows: View {
    let snap: StationSnapshot
    let d: StationSnapshot.Display
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let spoken = Speech().rightNow(d)
        let s = d.seaState
        VStack(alignment: .leading, spacing: 0) {
            let beach = snap.seaForecast?.observed?.current(at: d.date)
            row("beach.umbrella", "Beach", beach?.spoken ?? "Beach: no current weather.", .beachForecast, ["Beach", "Weather", "Forecast"]) {
                if let beach { Text(beach.text) } else { Text("No current weather").foregroundStyle(.secondary) }
            }
            Divider()
            row("water.waves", "Seas", spoken.seas, .seas, ["Seas", "Waves"]) {
                // At accessibility sizes the badge sits above the numbers so they use the full width.
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                          : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
                layout {
                    if s.isRough { RoughBadge(sea: s) }
                    if let h = s.waveHeightFeet ?? d.waves?.waveHeightFeet?.value {
                        Text("\(Fmt.num(h, 1)) ft" + (s.dominantPeriod.map { " every \(Fmt.num($0)) s" } ?? ""))
                    } else {
                        Text("No wave data").foregroundStyle(.secondary)
                    }
                }
            }
            if let sea = d.seaTempF, let line = spoken.seaTemperature {
                Divider()
                row("thermometer.medium", "Sea", line, .seaTemperature, ["Sea temperature", "Sea"]) {
                    Text("\(Fmt.num(sea.value))°F") + Text(SeaTempRisk(seaF: sea.value).map { " · \($0.note)" } ?? "").foregroundColor(.orange)
                }
            }
            Divider()
            row(d.rising == true ? "arrow.up" : "arrow.down", "Tide", spoken.tide, .tide, ["Tide", "Tides"]) {
                let next = d.nextEvents.first
                Text(d.height.map { "\(Fmt.feet($0)) ft \(d.rising == true ? "rising" : "falling")" } ?? "—")
                    + Text(next.map { " · \($0.kind == .high ? "high" : "low") \(Fmt.time($0.time)), " } ?? "").foregroundColor(.secondary)
                    + Text(next.map { "\(Fmt.feet($0.height)) ft" } ?? "").foregroundColor(next.map { $0.height < 0 } == true ? .orange : .secondary)
            }
            if let m = d.wind, let speed = m.windSpeedKnots?.value, let line = spoken.wind {
                Divider()
                row("wind", "Wind", line, .wind, ["Wind"]) {
                    Text("\(Fmt.compass(m.windDirection?.value)) \(Fmt.num(speed)) kt" + (m.gustKnots.map { ", gusts \(Fmt.num($0.value))" } ?? ""))
                }
            }
        }
        .monospacedDigit()
    }

    /// Icon and label beside the value; at accessibility sizes, the value goes on the next line.
    @ViewBuilder private func row<V: View>(_ icon: String, _ label: String, _ spoken: String, _ screen: DetailScreen, _ names: [String], @ViewBuilder value: () -> V) -> some View {
        DetailLink(screen: screen, spoken: spoken, names: names) {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        Image(systemName: icon).foregroundStyle(Contrast.teal)
                        Text(label).foregroundStyle(.secondary)
                    }
                    value().fontWeight(.semibold).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: icon).frame(width: 24).foregroundStyle(Contrast.teal)
                    Text(label).foregroundStyle(.secondary).frame(minWidth: 50, alignment: .leading)
                    value().fontWeight(.semibold)
                }
            }
        }
    }
}

#if !os(tvOS)
/// This location's notifications: on, paused until a time, or off, with the button that changes it
/// (user-approved, session 11). The same choices are on each notification (press and hold).
struct LocationAlertsRow: View {
    let id: String
    @Environment(AppModel.self) private var model

    var body: some View {
        let _ = model.locationAlertsChanged
        let now = Date.now
        let state = SharedStore.shared.locationAlerts(for: id, now: now)
        let (icon, text, spoken, button, next): (String, String, String, String, LocationAlerts) = switch state {
        case .on:
            ("bell", "Notifications on for this location", "Notifications on for this location.", "Turn off", .off)
        case .off:
            ("bell.slash", "Notifications off for this location", "Notifications off for this location.", "Turn on", .on)
        case .paused(let until):
            ("bell.slash", "Notifications paused until \(until.formatted(.dateTime.weekday(.abbreviated).hour().minute()))",
             "Notifications paused for this location until \(until.formatted(.dateTime.weekday(.wide).hour().minute())).", "Resume", .on)
        }
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                Label(text, systemImage: icon)
                Spacer()
                Button(button) { AlertNotifications.set(next, for: id) }
            }
            VStack(alignment: .leading, spacing: 6) {
                Label(text, systemImage: icon)
                Button(button) { AlertNotifications.set(next, for: id) }
            }
        }
        .font(.callout)
        // One VoiceOver stop: "Notifications paused for this location until Tuesday 6:40 PM. Resume, button."
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken: "\(spoken) \(button)"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { AlertNotifications.set(next, for: id) }
        .accessibilityInputLabels([button])
    }
}
#endif

struct AlertText: View {
    let alert: NWSAlert
    let title: String
    let onWidget: Bool
    let zone: String?
    let url: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // The alert's name is in the same block as its headline, so the Apple TV reads them in order.
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.headline).foregroundStyle(onWidget ? .red : .primary)
                    if !onWidget { Text("not shown on widget").font(.caption).foregroundStyle(.secondary) }
                }
                SpokenText(alert.headline).font(.subheadline).foregroundStyle(.secondary)
                if let h = alert.nwsHeadline { SpokenText("...\(h)...").font(.callout.weight(.semibold)) }
            }
            .tvFocusable()
            Paragraphs(text: alert.description).font(.callout)
            if let i = alert.instruction, !i.isEmpty {
                Paragraphs(text: i, heading: "PRECAUTIONARY/PREPAREDNESS ACTIONS").font(.callout)
            }
            if let zone { SourceLink(title: "Alerts for \(zone) on weather.gov", url: url) }
        }
    }
}

struct BarText: View {
    let report: BarReport

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(report.name) bar: \(report.status)").font(.headline).foregroundStyle(.red)
            if let t = report.time {
                Text("Reported \(t.formatted(date: .abbreviated, time: .shortened))").font(.subheadline).foregroundStyle(.secondary)
            }
            if !report.restrictions.isEmpty { SpokenText("Restrictions: \(report.restrictions)").font(.callout) }
            if !report.conditions.isEmpty { SpokenText("Conditions: \(report.conditions)").font(.callout) }
            SourceLink(title: "Bar observations (NWS Portland)", url: Links.bars)
        }
    }
}

// MARK: - 3. Buoy readings

struct BuoyReadingsSection: View {
    let snap: StationSnapshot

    var body: some View {
        HeadedBox("Buoy readings") {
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
                SpokenText(header).font(.headline)
                if let newest {
                    SpokenText("Observed \(newest.formatted(date: .omitted, time: .shortened)) (\(Fmt.age(newest, now: .now)))")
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
                // Long form, no codes: "Wave height, 6.2 feet".
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(spoken: Speech.reading(l.code, value: l.value, unit: l.unit)
                    + (newest.map { $0.timeIntervalSince(l.time) > 3600 } == true ? ", \(Speech().updated(l.time, now: .now))" : "")))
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
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let s = snap.buoy?.seaState ?? SeaState(waveHeightFeet: nil, dominantPeriod: nil)
        HeadedBox("DPD÷WVHT ratio", spoken: "Dominant wave period divided by wave height ratio", experimental: true) {
            VStack(alignment: .leading, spacing: 8) {
                // Stacked at accessibility sizes, so "ROUGH" isn't squeezed onto two lines.
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                          : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
                layout {
                    Text(s.ratio.map { String(format: "%.2f", $0) } ?? "—")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(s.isRough ? .red : .primary)
                    if let p = s.dominantPeriod, let h = s.waveHeightFeet {
                        Text(String(format: "%.0f s ÷ %.1f ft", p, h)).foregroundStyle(.secondary)
                    }
                    Text(verdict(s)).fontWeight(.semibold).foregroundStyle(s.isRough ? .red : .secondary)
                }
                .monospacedDigit()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(spoken: Speech().ratio(s)))
                .tvFocusable()
                OwnText(PageText.ratioExplanation)
                .tvFocusable()
                OwnText(PageText.ratioBeachNote)
                .foregroundStyle(.secondary)
                .tvFocusable()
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

/// Paragraphs shown on the page and read aloud word for word.
enum PageText {
    static let ratioExplanation = """
        The ratio compares how far apart waves are in time (dominant wave period, DPD, in seconds) with \
        how tall they are (wave height, WVHT, in feet). When the period is short relative to the height, waves are steep and closely packed: a small \
        boat climbs one face and drops into the next trough before it has recovered, which is when boats get \
        swamped, pitch-poled or broached. Long-period swell of the same height passes under a boat as a gentle \
        roller. Below about 2, conditions are uncomfortable to dangerous for small boats, and any sea over \
        8 ft counts as rough regardless of period.
        """
    static let ratioBeachNote = """
        This ratio measures risk to boats, not to people on the beach. Sneaker waves come from the opposite \
        condition, long-period swell, which gives a high ratio, so a "good" ratio does not mean the beach is safe.
        """
    static let runUpExplanation = """
        How far a wave runs up the beach grows with period × √height: longer-period waves carry far more \
        energy for the same height and surge much farther up the sand. Unlike the dominant wave period ÷ wave \
        height ratio (DPD÷WVHT), this index rises with \
        long-period swell, which is when sneaker waves happen. The swell figure is the better guide, because \
        sneaker waves come from swell, not local wind waves. Watch for a sudden jump in swell period (e.g. from \
        about 10 s to 16 s or more within a day) after calm days, and remember the same waves reach much farther \
        up the beach near high tide. The forecast comes from a wave model and can miss a sudden jump in swell period.
        """
    static let runUpEstimateNote = """
        This is our own estimate with no thresholds yet, not an official measure. It never replaces an NWS \
        alert: a low index does not mean the beach is safe.
        """
    static let runUpReference = "For reference: 6 ft @ 9 s = 22 · 3 ft @ 20 s = 35 · 6 ft @ 17 s = 42 · 10 ft @ 18 s = 57."
}

// MARK: - 5. Marine zone detailed forecast

struct ForecastSection: View {
    let snap: StationSnapshot

    var body: some View {
        let zone = snap.sources?.marineZone
        let f = snap.forecast?.marine
        HeadedBox("Detailed Marine Forecast\(zone.map { " — \($0)" } ?? "")", spoken: "Detailed marine forecast") {
            VStack(alignment: .leading, spacing: 8) {
                if let f {
                    if let u = f.updated {
                        Text("Updated \(u.formatted(date: .abbreviated, time: .shortened))").font(.subheadline).foregroundStyle(.secondary)
                            .tvFocusable()
                    }
                    ForEach(Array(f.periods.enumerated()), id: \.offset) { _, p in
                        VStack(alignment: .leading, spacing: 2) {
                            SpokenText(p.name).fontWeight(.semibold)
                            SpokenText(p.text)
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

// MARK: - Detailed Beach Forecast (session 7)

/// NWS's 7-day forecast for the location, verbatim, as on forecast.weather.gov's MapClick page.
struct BeachForecastSection: View {
    let snap: StationSnapshot

    var body: some View {
        let f = snap.forecast?.beach
        HeadedBox("Detailed Beach Forecast\(f?.place.map { " — \($0)" } ?? "")", spoken: "Detailed beach forecast") {
            VStack(alignment: .leading, spacing: 8) {
                if let f {
                    if let u = f.updated {
                        Text("Updated \(u.formatted(date: .abbreviated, time: .shortened))").font(.subheadline).foregroundStyle(.secondary)
                            .tvFocusable()
                    }
                    ForEach(Array(f.periods.enumerated()), id: \.offset) { _, p in
                        VStack(alignment: .leading, spacing: 2) {
                            SpokenText(p.name).fontWeight(.semibold)
                            SpokenText(p.text)
                        }
                        .tvFocusable()
                    }
                } else {
                    Text("Loading forecast…").foregroundStyle(.secondary).tvFocusable()
                }
                let lat = f?.latitude ?? snap.place?.latitude ?? snap.station.latitude
                let lon = f?.longitude ?? snap.place?.longitude ?? snap.station.longitude
                SourceLink(title: String(format: "NWS forecast for %.4f, %.4f", lat, lon), url: Links.pointForecast(latitude: lat, longitude: lon))
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            .selectable()
        }
    }
}

// MARK: - Sneaker-wave run-up index (its own box since session 7)

struct RunUpSection: View {
    let snap: StationSnapshot

    var body: some View {
        HeadedBox("Sneaker-wave run-up index", experimental: true) {
            RunUpIndexView(snap: snap)
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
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
            row("Swell (swell period × √swell height)", b?.swellStation, b?.swell?.swellRunUpIndex,
                missing: b?.swellStation.map { "no recent swell data from \($0.id)" } ?? "no buoy within 150 nm reports swell")
            row("Whole sea (dominant wave period × √wave height)", b?.waveStation, b?.waves?.seaRunUpIndex, missing: "no wave data")
            HStack(spacing: 4) {
                OwnText("NWS sneaker-wave alert now:").foregroundStyle(.secondary)
                switch nwsSneaker {
                case true?: Text("YES").fontWeight(.bold).foregroundStyle(.red)
                case false?: Text("none")
                case nil: Text("—")
                }
            }
            }
            .tvFocusable()
            OwnText(PageText.runUpExplanation)
            .tvFocusable()
            Text(PageText.runUpReference)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .tvFocusable()
            OwnText(PageText.runUpEstimateNote)
            .foregroundStyle(.secondary)
            .tvFocusable()
            RunUpLogView(stationID: snap.key, refreshedAt: b?.fetchedAt)
        }
    }

    private func row(_ label: String, _ station: BuoyStation?, _ i: RunUpIndex?, missing: String) -> some View {
        // The label spells out its terms, so the values go on their own line.
        VStack(alignment: .leading, spacing: 0) {
            Text(label).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let station, i != nil { Text(station.id).foregroundStyle(.secondary) }
                if let i {
                    Text(String(format: "%.0f", i.value)).font(.title3.weight(.bold))
                    Text(String(format: "%.0f s, %.1f ft", i.period, i.heightFeet)).foregroundStyle(.secondary)
                    if let t = i.time { Text(Fmt.age(t, now: .now)).font(.caption).foregroundStyle(.secondary) }
                } else {
                    Text("— \(missing)").foregroundStyle(.secondary)
                }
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
            // The "Log" heading and its summary are one block, so the Apple TV reads them in order.
            VStack(alignment: .leading, spacing: 4) {
                Text("Log").font(.headline).padding(.top, 6).accessibilityAddTraits(.isHeader)
                OwnText(!store.runUpLoggingEnabled
                     ? "Logging is off. To keep a log of this index here, turn on \"Run-up index log\" in About and Disclaimers."
                     : rows.isEmpty
                     ? "Nothing saved yet. A row is added after each refresh that brings new buoy readings or a change in NWS alerts."
                     : "\(rows.count) readings since \(rows.first?["logged_at"] ?? "—") on this device. A row is added after each refresh (app or widget) that brings new buoy readings or a change in NWS alerts.")
                    .foregroundStyle(.secondary)
            }
            .tvFocusable()
            if !rows.isEmpty {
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
