import SwiftUI
import AVFoundation
import TideKit
import TideUI

/// Read aloud (user-approved, session 6): reads the location page top to bottom with the system's
/// Spoken Content voice; the page scrolls to and outlines the part being read, and a floating Pause /
/// Resume and Stop control appears. Hidden while VoiceOver is on (VoiceOver users already hear it all).
@MainActor @Observable
final class ReadAloud: NSObject, AVSpeechSynthesizerDelegate {
    /// The page's parts in reading order (the page shows them in this order too).
    enum Part: String, CaseIterable, Hashable {
        case rightNow, alerts, minusTides, boat, forecast, buoys, ratio, sources
    }

    private(set) var current: Part?
    /// How far through the current part (0 at its first line, 1 at its last), so long parts scroll along.
    private(set) var progress: Double = 0
    private(set) var isPaused = false
    var isActive: Bool { current != nil }

    @ObservationIgnored private let synth = AVSpeechSynthesizer()
    @ObservationIgnored private var parts: [ObjectIdentifier: (part: Part, progress: Double)] = [:]
    @ObservationIgnored private var last: ObjectIdentifier?

    override init() {
        super.init()
        synth.delegate = self
    }

    func start(_ script: [(Part, [String])]) {
        stop()
        #if os(iOS) || os(tvOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        for (part, all) in script {
            let lines = all.filter { !$0.isEmpty }
            for (i, line) in lines.enumerated() {
                let u = AVSpeechUtterance(string: Speech.spokenAbbreviations(line))
                // The voice and speed from Settings > Accessibility > Spoken Content.
                u.prefersAssistiveTechnologySettings = true
                u.postUtteranceDelay = 0.15
                parts[ObjectIdentifier(u)] = (part, lines.count > 1 ? Double(i) / Double(lines.count - 1) : 0)
                last = ObjectIdentifier(u)
                synth.speak(u)
            }
        }
        current = script.first?.0
        isPaused = false
    }

    func togglePause() {
        if isPaused { synth.continueSpeaking() } else { synth.pauseSpeaking(at: .word) }
        isPaused.toggle()
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
        parts = [:]
        last = nil
        current = nil
        progress = 0
        isPaused = false
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didStart u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        MainActor.assumeIsolated {
            if let p = parts[id] {
                current = p.part
                progress = p.progress
            }
        }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        MainActor.assumeIsolated { if id == last { stop() } }
    }
}

/// What read aloud says for each part: the page's own words, with NOAA's text verbatim.
@MainActor
enum ReadAloudScript {
    static func make(_ snap: StationSnapshot, boat: Boat?, now: Date = .now) -> [(ReadAloud.Part, [String])] {
        let d = snap.display(at: now)
        let speech = Speech()
        var out: [(ReadAloud.Part, [String])] = []

        // 1. Right now: alert names, then seas, sea temperature, tide, wind.
        var rightNow = ["\(snap.place?.name ?? snap.station.displayName). Right now."]
        let alertLines = d.warnings.map { speech.warningLine($0, now: now) } + d.otherAlerts.map { speech.alertLine($0, now: now) }
        rightNow += alertLines.isEmpty ? ["No active alerts."] : alertLines
        let r = speech.rightNow(d)
        rightNow += [r.seas, r.seaTemperature, r.tide, r.wind].compactMap { $0 }
        out.append((.rightNow, rightNow))

        // 2. Active alerts: NOAA's full text, then the bar report.
        var alerts = ["Active alerts."]
        let all = snap.ordered(snap.warnings?.alerts ?? [], now: now)
        for a in all {
            alerts.append(a.event + (snap.widgetKind(a) == nil ? ", not shown on widget." : "."))
            alerts.append(a.headline)
            if let h = a.nwsHeadline { alerts.append(h) }
            alerts += paragraphs(a.description)
            if let i = a.instruction, !i.isEmpty {
                alerts.append("Precautionary and preparedness actions.")
                alerts += paragraphs(i)
            }
        }
        if let bar = snap.warnings?.bar, bar.isRestricted(now: now) {
            alerts.append("\(bar.name) bar: \(bar.status).")
            if let t = bar.time { alerts.append("Reported \(t.formatted(date: .abbreviated, time: .shortened)).") }
            if !bar.restrictions.isEmpty { alerts.append("Restrictions: \(bar.restrictions)") }
            if !bar.conditions.isEmpty { alerts.append("Conditions: \(bar.conditions)") }
        }
        if alerts.count == 1 { alerts.append("No active alerts.") }
        out.append((.alerts, alerts))

        // 3. Daylight minus tides.
        var minus = ["Daylight minus tides, 2 feet below low water or lower, with the sun up."]
        let upcoming = snap.tide?.minusTides.filter { $0.daylightEnd > now } ?? []
        if upcoming.isEmpty {
            minus.append("None before \(snap.tide?.minusTideSearchEnd.formatted(date: .long, time: .omitted) ?? "the end of the search").")
        }
        for m in upcoming {
            minus.append("\(Fmt.day(m.lowTime)): low \(Fmt.feet(m.lowHeight)) feet at \(Fmt.time(m.lowTime)), with the sun up from \(Fmt.time(m.daylightStart)) to \(Fmt.time(m.daylightEnd)).")
        }
        out.append((.minusTides, minus))

        // 4. Boat guide.
        var boatLines = ["Boat guide for sailing yachts."]
        boatLines.append(boat.map { "Your boat: \($0.title)." } ?? "No boat set.")
        if let g = BoatGuide(observations: snap.buoy?.waves) {
            if let boat { boatLines.append(BoatText.status(g, boat: boat) + ".") }
            boatLines += [BoatText.largestWave(g), BoatText.capsizeTests(g), BoatText.steepness(g)]
            boatLines += [BoatText.forecastPeak(snap, boat: boat), BoatText.followingSeas(g, boat: boat), BoatText.capsizeScreening(boat)].compactMap { $0 }
        } else {
            boatLines.append("No wave height from the wave buoy right now.")
        }
        boatLines.append(BoatText.caveat)
        out.append((.boat, boatLines))

        // 5. Detailed forecast (NOAA's text).
        var forecast = ["Detailed forecast."]
        if let f = snap.forecast?.marine {
            if let u = f.updated { forecast.append("Updated \(u.formatted(date: .abbreviated, time: .shortened)).") }
            forecast += f.periods.map { "\($0.name). \($0.text)" }
        } else {
            forecast.append("No forecast loaded.")
        }
        out.append((.forecast, forecast))

        // 6. Buoy readings.
        var buoys = ["Buoy readings."]
        let b = snap.buoy
        for (role, station, distance, obs) in [("Wave buoy", b?.waveStation, b?.waveDistanceNM, b?.waves),
                                               ("Wind station", b?.windStation, b?.windDistanceNM, b?.windStation?.id == b?.waveStation?.id ? nil : b?.wind),
                                               ("Swell buoy", b?.swellStation, b?.swellDistanceNM, b?.swellStation?.id == b?.waveStation?.id ? nil : b?.swell)] {
            guard let obs else { continue }
            let id = station?.id ?? obs.stationID
            let name = station.map { $0.name == $0.id ? "" : " \($0.name)" } ?? ""
            buoys.append("\(role): \(id)\(name)" + (distance.map { String(format: ", %.0f nm", $0) } ?? "") + ".")
            if let t = obs.newestTime { buoys.append("Observed \(t.formatted(date: .omitted, time: .shortened)), \(Fmt.age(t, now: now)).") }
            buoys += BuoyFields.lines(obs).map { Speech.reading($0.code, value: $0.value, unit: $0.unit) + "." }
        }
        if buoys.count == 1 { buoys.append("No buoy data.") }
        out.append((.buoys, buoys))

        // 7. Ratio and run-up index.
        let s = b?.seaState ?? SeaState(waveHeightFeet: nil, dominantPeriod: nil)
        var ratio = [ExperimentalNote.text, "Dominant wave period divided by wave height ratio.", speech.ratio(s), PageText.ratioExplanation, PageText.ratioBeachNote,
                     ExperimentalNote.text, "Sneaker-wave run-up index."]
        if let i = b?.swell?.swellRunUpIndex { ratio.append(String(format: "Swell index %.0f, from %.0f seconds and %.1f feet.", i.value, i.period, i.heightFeet)) }
        if let i = b?.waves?.seaRunUpIndex { ratio.append(String(format: "Whole sea index %.0f, from %.0f seconds and %.1f feet.", i.value, i.period, i.heightFeet)) }
        let sneaker = snap.warnings?.items.contains { $0.kind == .sneakerWave && ($0.end ?? .distantFuture) > now }
        ratio.append("NWS sneaker-wave alert now: \(sneaker == true ? "yes" : "none").")
        ratio += [PageText.runUpExplanation, PageText.runUpReference, PageText.runUpEstimateNote]
        out.append((.ratio, ratio))

        // 8. Data sources.
        out.append((.sources, ["Data sources."] + SourcesView.rows(snap).map { "\($0.0): \($0.1)." }))
        return out
    }

    private static func paragraphs(_ text: String) -> [String] {
        text.components(separatedBy: "\n\n").map { $0.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}

/// Outlines the part being read, and gives it an id the page can scroll to.
struct ReadAloudTarget: ViewModifier {
    let part: ReadAloud.Part
    let reader: ReadAloud

    func body(content: Content) -> some View {
        content
            .id(part)
            .overlay {
                if reader.current == part {
                    RoundedRectangle(cornerRadius: 16).stroke(Contrast.teal, lineWidth: 3).padding(-4)
                        .accessibilityHidden(true)
                }
            }
    }
}

extension View {
    func readAloudTarget(_ part: ReadAloud.Part, _ reader: ReadAloud) -> some View {
        modifier(ReadAloudTarget(part: part, reader: reader))
    }
}

/// The floating Pause / Resume and Stop buttons.
struct ReadAloudControls: View {
    let reader: ReadAloud

    var body: some View {
        HStack(spacing: 10) {
            Button { reader.togglePause() } label: {
                Label(reader.isPaused ? "Resume" : "Pause", systemImage: reader.isPaused ? "play.fill" : "pause.fill")
                    .font(.headline)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 48)
            }
            .buttonStyle(.borderedProminent)
            .tint(Contrast.teal)
            .buttonBorderShape(.capsule)
            Button { reader.stop() } label: {
                Image(systemName: "stop.fill").font(.headline).foregroundStyle(.primary).frame(width: 48, height: 48)
            }
            .buttonStyle(.bordered)
            .tint(.primary)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Stop reading")
        }
        .padding(8)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.2), radius: 10, y: 3)
        .padding(.bottom, 12)
    }
}
