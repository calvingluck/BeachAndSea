import SwiftUI
import AVFoundation
import MediaPlayer
import TideKit
import TideUI

/// Read aloud (user-approved, session 6): reads the location page top to bottom with the system's
/// Spoken Content voice; the page scrolls to and outlines the part being read, and a floating Pause /
/// Resume and Stop control appears. Hidden while VoiceOver is on (VoiceOver users already hear it all).
@MainActor @Observable
final class ReadAloud: NSObject, AVSpeechSynthesizerDelegate {
    /// The page's parts in reading order (the page shows them in this order too).
    enum Part: String, CaseIterable, Hashable {
        case rightNow, alerts, minusTides, beachForecast, forecast, runUp, ratio, boat, buoys, sources
    }

    /// What's outlined and scrolled to: a part, or one item in it (an alert; session 13, user's request:
    /// each alert its own outline and its own section for Back and Forward).
    struct Target: Hashable {
        let part: Part
        var item: String? = nil
    }

    private(set) var current: Target?
    /// Each target's height on the page, so the page knows which parts are taller than the screen.
    @ObservationIgnored var heights: [Target: CGFloat] = [:]
    /// How far through the current part (0 at its first line, 1 at its last), so long parts scroll along.
    private(set) var progress: Double = 0
    private(set) var isPaused = false
    var isActive: Bool { current != nil }

    @ObservationIgnored private let synth = AVSpeechSynthesizer()
    /// Each line's part, where it starts in that part and the part's length (characters), and its section.
    @ObservationIgnored private var parts: [ObjectIdentifier: (part: Target, start: Int, length: Int, section: Int)] = [:]
    /// The whole script, the section being read and when it started (for Back and Forward, session 13).
    @ObservationIgnored private var script: [(Target, [String])] = []
    @ObservationIgnored private var section = 0
    @ObservationIgnored private var sectionStarted = Date.distantPast
    @ObservationIgnored private var last: ObjectIdentifier?

    override init() {
        super.init()
        synth.delegate = self
    }

    func start(_ script: [(Target, [String])]) {
        stop()
        #if os(iOS) || os(tvOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        self.script = script.filter { !$0.1.allSatisfy(\.isEmpty) }
        ScreensaverSetting.hold(true)
        speak(from: 0)
        attachRemote(title: script.first?.1.first ?? "Beach and Sea")
    }

    /// Queues the script from section `first` on.
    private func speak(from first: Int) {
        parts = [:]
        last = nil
        for (k, (part, all)) in script.enumerated() where k >= first {
            let lines = all.filter { !$0.isEmpty }.map { Speech.spokenAbbreviations($0) }
            // The page follows the words being spoken (session 13: counting lines put it several rows
            // off, since an alert paragraph can be ten times a heading).
            let length = max(1, lines.reduce(0) { $0 + $1.count + 1 })
            var start = 0
            for line in lines {
                let u = AVSpeechUtterance.spoken(line)
                // The voice and speed from Settings > Accessibility > Spoken Content.
                u.prefersAssistiveTechnologySettings = true
                u.postUtteranceDelay = 0.15
                parts[ObjectIdentifier(u)] = (part, start, length, k)
                start += line.count + 1
                last = ObjectIdentifier(u)
                synth.speak(u)
            }
        }
        section = first
        sectionStarted = .now
        current = first < script.count ? script[first].0 : nil
        progress = 0
        isPaused = false
    }

    // Back and Forward (user's request, session 13): by section, like a music player's tracks. Back goes to
    // the start of this section, or to the section before when this one started under 3 seconds ago.
    @ObservationIgnored private var lastSkip = Date.distantPast

    func next() {
        guard isActive, skipAllowed() else { return }
        if section + 1 < script.count { jump(to: section + 1) } else { stop() }
    }

    func previous() {
        guard isActive, skipAllowed() else { return }
        jump(to: Date.now.timeIntervalSince(sectionStarted) < 3 ? max(section - 1, 0) : section)
    }

    /// One remote press can reach both the system media controls and the page: count it once.
    private func skipAllowed() -> Bool {
        guard Date.now.timeIntervalSince(lastSkip) > 0.3 else { return false }
        lastSkip = .now
        return true
    }

    private func jump(to k: Int) {
        // Cancelled lines report didCancel, not didFinish, so the old `last` can't end reading.
        synth.stopSpeaking(at: .immediate)
        speak(from: k)
        updatePlaybackState()
    }

    func pause() {
        guard isActive, !isPaused else { return }
        synth.pauseSpeaking(at: .word)
        isPaused = true
    }

    func resume() {
        guard isActive, isPaused else { return }
        synth.continueSpeaking()
        isPaused = false
    }

    // MARK: Remote and Now Playing
    // While speech plays, the Apple TV remote's Play/Pause (and headphone buttons, Control Center and the
    // Lock Screen) go to the system's media controls, not to the app's views. Answer them here.

    @ObservationIgnored private var remoteTargets: [Any] = []

    private func attachRemote(title: String) {
        detachRemote()
        let c = MPRemoteCommandCenter.shared()
        remoteTargets = [
            c.togglePlayPauseCommand.addTarget { [weak self] _ in
                MainActor.assumeIsolated { self?.togglePause() }
                return .success
            },
            c.pauseCommand.addTarget { [weak self] _ in
                MainActor.assumeIsolated { self?.pause() }
                return .success
            },
            c.playCommand.addTarget { [weak self] _ in
                MainActor.assumeIsolated { self?.resume() }
                return .success
            },
            c.stopCommand.addTarget { [weak self] _ in
                MainActor.assumeIsolated { self?.stop() }
                return .success
            },
            c.nextTrackCommand.addTarget { [weak self] _ in
                MainActor.assumeIsolated { self?.next() }
                return .success
            },
            c.previousTrackCommand.addTarget { [weak self] _ in
                MainActor.assumeIsolated { self?.previous() }
                return .success
            },
        ]
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [MPMediaItemPropertyTitle: title, MPMediaItemPropertyArtist: "Beach and Sea"]
        updatePlaybackState()
    }

    private func detachRemote() {
        let c = MPRemoteCommandCenter.shared()
        for t in remoteTargets {
            c.togglePlayPauseCommand.removeTarget(t)
            c.pauseCommand.removeTarget(t)
            c.playCommand.removeTarget(t)
            c.stopCommand.removeTarget(t)
            c.nextTrackCommand.removeTarget(t)
            c.previousTrackCommand.removeTarget(t)
        }
        remoteTargets = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func updatePlaybackState() {
        #if os(macOS)
        MPNowPlayingInfoCenter.default().playbackState = !isActive ? .stopped : isPaused ? .paused : .playing
        #endif
    }

    @ObservationIgnored private var lastToggle = Date.distantPast

    func togglePause() {
        // One remote press can reach both the system media controls and the page: count it once.
        guard Date.now.timeIntervalSince(lastToggle) > 0.5 else { return }
        lastToggle = .now
        if isPaused { resume() } else { pause() }
        updatePlaybackState()
    }

    func stop() {
        ScreensaverSetting.hold(false)
        detachRemote()
        synth.stopSpeaking(at: .immediate)
        #if os(iOS) || os(tvOS)
        // Other apps' audio was lowered while reading: give it its volume back (code review, session 13).
        if isActive { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        #endif
        parts = [:]
        last = nil
        script = []
        current = nil
        progress = 0
        isPaused = false
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didStart u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        MainActor.assumeIsolated {
            if let p = parts[id] {
                current = p.part
                progress = Double(p.start) / Double(p.length)
                if p.section != section { section = p.section; sectionStarted = .now }
            }
        }
    }

    /// Within a long line: moves the page along every 3% of the part (not every word, to keep scrolling calm).
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, willSpeakRangeOfSpeechString range: NSRange, utterance u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        MainActor.assumeIsolated {
            guard let p = parts[id] else { return }
            let now = Double(p.start + range.location) / Double(p.length)
            if now - progress > 0.03 { progress = now }
        }
    }

    // Pauses and resumes that come from outside the app (an interruption, the system) keep the button right.
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didPause u: AVSpeechUtterance) {
        MainActor.assumeIsolated { if isActive { isPaused = true } }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didContinue u: AVSpeechUtterance) {
        MainActor.assumeIsolated { isPaused = false }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        MainActor.assumeIsolated { if id == last { stop() } }
    }
}

/// Apple TV only (1.0.1; user, December 11 and 18, 2026): keeps the screensaver off while the page is read
/// aloud or paused, so the page stays in view. A switch in About, on by default; read aloud ends by Stop or
/// after the last section, and the screensaver can start again then.
enum ScreensaverSetting {
    static let key = "keepScreensaverOff"
    static var isOn: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }

    @MainActor static func hold(_ on: Bool) {
        #if os(tvOS)
        UIApplication.shared.isIdleTimerDisabled = on && isOn
        #endif
    }
}

/// What read aloud says for each part: the page's own words, with NOAA's text verbatim.
@MainActor
enum ReadAloudScript {
    static func make(_ snap: StationSnapshot, boat: Boat?, now: Date = .now) -> [(ReadAloud.Target, [String])] {
        let d = snap.display(at: now)
        let speech = Speech()
        var out: [(ReadAloud.Target, [String])] = []

        // 1. Right now: alert names, then seas, sea temperature, tide, wind.
        var rightNow = ["\(snap.place?.name ?? snap.station.displayName). Right now."]
        let alertLines = d.warnings.map { speech.warningLine($0, now: now) } + d.otherAlerts.map { speech.alertLine($0, now: now) }
        rightNow += alertLines.isEmpty ? ["No active alerts."] : alertLines
        let r = speech.rightNow(d)
        rightNow += [r.seas, r.seaTemperature, r.tide, r.wind].compactMap { $0 }
        rightNow.append(Speech.ownText(SafetyNote.text))  // under the Right now box (user, session 13: it wasn't read)
        out.append((.init(part: .rightNow), rightNow))

        // 2. Active alerts: NOAA's full text, then the bar report; each alert is its own section (outlined
        // alone; Forward goes to the next alert). "Active alerts." starts the first.
        var alerts = ["Active alerts."]
        var sections: [(ReadAloud.Target, [String])] = []
        let all = snap.ordered(snap.warnings?.alerts ?? [], now: now)
        for a in all {
            alerts.append(snap.alertTitle(a) + (snap.widgetKind(a) == nil ? ", not shown on widget." : "."))
            alerts.append(a.headline)
            if let h = a.nwsHeadline { alerts.append(h) }
            alerts += paragraphs(a.description)
            if let i = a.instruction, !i.isEmpty {
                alerts.append("Precautionary and preparedness actions.")
                alerts += paragraphs(i)
            }
            sections.append((.init(part: .alerts, item: a.id), alerts))
            alerts = []
        }
        if sections.isEmpty { alerts = ["Active alerts."] }
        if let bar = snap.warnings?.bar, bar.isRestricted(now: now) {
            alerts.append("\(bar.name) bar: \(bar.status).")
            if let t = bar.time { alerts.append("Reported \(t.formatted(date: .abbreviated, time: .shortened)).") }
            if !bar.restrictions.isEmpty { alerts.append("Restrictions: \(bar.restrictions)") }
            if !bar.conditions.isEmpty { alerts.append("Conditions: \(bar.conditions)") }
            sections.append((.init(part: .alerts, item: "bar"), alerts))
            alerts = []
        }
        if sections.isEmpty { sections.append((.init(part: .alerts), ["Active alerts.", "No active alerts."])) }
        out += sections

        // 3. Tide Pool Planning (user-approved, session 7).
        var minus = ["Tide pool planning."]
        let upcoming = snap.tide?.minusTides.filter { $0.daylightEnd > now } ?? []
        if upcoming.isEmpty { minus.append(speech.tidePoolNone()) }
        minus += upcoming.map { speech.tidePool($0) }
        out.append((.init(part: .minusTides), minus))

        // 4. Detailed beach forecast (NWS's text, mph read as "miles per hour").
        var beach = ["Detailed beach forecast."]
        if let f = snap.forecast?.beach {
            if let u = f.updated { beach.append("Updated \(u.formatted(date: .abbreviated, time: .shortened)).") }
            beach += f.periods.flatMap { [$0.name + ".", $0.text] }  // the name alone, so "Sun" is "Sunday"
        } else {
            beach.append("No forecast loaded.")
        }
        out.append((.init(part: .beachForecast), beach))

        // 5. Detailed marine forecast (NOAA's text).
        var forecast = ["Detailed marine forecast."]
        if let f = snap.forecast?.marine {
            if let u = f.updated { forecast.append("Updated \(u.formatted(date: .abbreviated, time: .shortened)).") }
            forecast += f.periods.flatMap { [$0.name + ".", $0.text] }
        } else {
            forecast.append("No forecast loaded.")
        }
        out.append((.init(part: .forecast), forecast))

        // 6. Run-up index, then the ratio (both experimental).
        let b = snap.buoy
        var runUp = [ExperimentalNote.text, "Sneaker-wave run-up index."]
        if let i = b?.swell?.swellRunUpIndex { runUp.append(String(format: "Swell index %.0f, from %.0f seconds and %.1f feet.", i.value, i.period, i.heightFeet)) }
        if let i = b?.waves?.seaRunUpIndex { runUp.append(String(format: "Whole sea index %.0f, from %.0f seconds and %.1f feet.", i.value, i.period, i.heightFeet)) }
        let sneaker = snap.warnings?.items.contains { $0.kind == .sneakerWave && ($0.end ?? .distantFuture) > now }
        runUp.append(Speech.ownText("NWS sneaker-wave alert now: \(sneaker == true ? "yes" : "none")."))
        runUp += [PageText.runUpExplanation, PageText.runUpReference, PageText.runUpEstimateNote].map(Speech.ownText)
        out.append((.init(part: .runUp), runUp))
        let s = b?.seaState ?? SeaState(waveHeightFeet: nil, dominantPeriod: nil)
        out.append((.init(part: .ratio), [ExperimentalNote.text, "Dominant wave period divided by wave height ratio.", speech.ratio(s), Speech.ownText(PageText.ratioExplanation), PageText.ratioBeachNote]))

        // 7. Boat guide (experimental).
        var boatLines = [ExperimentalNote.text, "Boat guide for sailing yachts."]
        boatLines.append(boat.map { "Your boat: \($0.title)." } ?? "No boat set.")
        if let g = BoatGuide(observations: snap.buoy?.waves) {
            if let boat { boatLines.append(BoatText.status(g, boat: boat) + ".") }
            boatLines += [BoatText.largestWave(g), BoatText.capsizeTests(g), BoatText.steepness(g)].map(Speech.ownText)
            boatLines += [BoatText.forecastPeak(snap, boat: boat), BoatText.followingSeas(g, boat: boat), BoatText.capsizeScreening(boat)].compactMap { $0.map(Speech.ownText) }
        } else {
            boatLines.append("No wave height from the wave buoy right now.")
        }
        boatLines.append(BoatText.caveat)
        out.append((.init(part: .boat), boatLines))

        // 8. Buoy readings.
        var buoys = ["Buoy readings."]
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
        out.append((.init(part: .buoys), buoys))

        // 9. Data sources.
        out.append((.init(part: .sources), ["Data sources."] + SourcesView.rows(snap).map { "\($0.0): \(SourcesView.spoken($0.0, $0.1))." }))
        return out
    }

    private static func paragraphs(_ text: String) -> [String] {
        text.components(separatedBy: "\n\n").map { $0.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}

/// Outlines the part being read, and gives it an id the page can scroll to.
struct ReadAloudTarget: ViewModifier {
    let part: ReadAloud.Target
    let reader: ReadAloud

    func body(content: Content) -> some View {
        content
            .id(part)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { reader.heights[part] = $0 }
            .overlay {
                if reader.current == part {
                    RoundedRectangle(cornerRadius: 16).stroke(Contrast.teal, lineWidth: 3).padding(-4)
                        .accessibilityHidden(true)
                }
            }
    }
}

extension View {
    func readAloudTarget(_ part: ReadAloud.Part, item: String? = nil, _ reader: ReadAloud) -> some View {
        modifier(ReadAloudTarget(part: .init(part: part, item: item), reader: reader))
    }

    /// An item inside a part (an alert), when there's a reader.
    @ViewBuilder func readAloudItem(_ part: ReadAloud.Part, item: String, _ reader: ReadAloud?) -> some View {
        if let reader { readAloudTarget(part, item: item, reader) } else { self }
    }
}

/// The floating Pause / Resume and Stop buttons.
struct ReadAloudControls: View {
    let reader: ReadAloud
    #if os(tvOS)
    /// On Apple TV the remote's selection moves to Pause when reading starts; otherwise it stays on the
    /// page and the centre button selects page blocks instead of pausing.
    @FocusState private var pauseFocused: Bool
    #endif

    var body: some View {
        HStack(spacing: 10) {
            skip(back: true)
            Button { reader.togglePause() } label: {
                Label(reader.isPaused ? "Resume" : "Pause", systemImage: reader.isPaused ? "play.fill" : "pause.fill")
                    .font(.headline)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 48)
            }
            .buttonStyle(.borderedProminent)
            .tint(Contrast.teal)
            .buttonBorderShape(.capsule)
            #if os(tvOS)
            .focused($pauseFocused)
            #endif
            Button { reader.stop() } label: {
                Image(systemName: "stop.fill").font(.headline).foregroundStyle(.primary).frame(width: 48, height: 48)
            }
            .buttonStyle(.bordered)
            .tint(.primary)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Stop reading")
            skip(back: false)
        }
        .padding(8)
        #if os(tvOS)
        .focusSection()
        .onPlayPauseCommand { reader.togglePause() }
        .onAppear { pauseFocused = true }
        .defaultFocus($pauseFocused, true)
        #endif
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.2), radius: 10, y: 3)
        .padding(.bottom, 12)
    }

    /// Back (to this section's start, or the one before) and Forward (the next section).
    private func skip(back: Bool) -> some View {
        Button { back ? reader.previous() : reader.next() } label: {
            Image(systemName: back ? "backward.end.fill" : "forward.end.fill")
                .font(.headline).foregroundStyle(.primary).frame(width: 48, height: 48)
        }
        .buttonStyle(.bordered)
        .tint(.primary)
        .buttonBorderShape(.circle)
        .accessibilityLabel(back ? "Previous section" : "Next section")
        .accessibilityInputLabels(back ? ["Back", "Previous", "Previous section"] : ["Forward", "Next", "Skip", "Next section"])
    }
}

extension AVSpeechUtterance {
    /// Read aloud: `text` with its place names marked with their pronunciation.
    static func spoken(_ text: String) -> AVSpeechUtterance {
        let a = NSMutableAttributedString(string: text)
        for m in Pronunciation.marks(in: text) {
            a.addAttribute(NSAttributedString.Key(AVSpeechSynthesisIPANotationAttribute), value: m.ipa,
                           range: NSRange(m.range, in: text))
        }
        return AVSpeechUtterance(attributedString: a)
    }
}
