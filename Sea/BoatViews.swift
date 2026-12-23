import SwiftUI
import TideKit
import TideUI

/// "My boat": a typical size or exact figures. One setting shared by every location.
/// Goes inside a Form section.
struct BoatEditor: View {
    @Environment(AppModel.self) private var model

    enum Choice: Hashable {
        case none, preset(Boat.Preset), custom
    }

    private var choice: Binding<Choice> {
        Binding {
            guard let b = model.boat else { return .none }
            if let p = b.preset, p.boat == b { return .preset(p) }
            return .custom
        } set: { new in
            switch new {
            case .none: model.setBoat(nil)
            case .preset(let p): model.setBoat(p.boat)
            case .custom:
                var b = model.boat ?? Boat.Preset.cruiser.boat
                b.preset = nil
                model.setBoat(b)
            }
        }
    }

    /// Editing a figure turns a preset into custom figures.
    private func figure(_ key: WritableKeyPath<Boat, Double>) -> Binding<Double> {
        Binding {
            model.boat?[keyPath: key] ?? 0
        } set: { v in
            guard var b = model.boat, v > 0 else { return }
            b[keyPath: key] = v
            b.preset = nil
            model.setBoat(b)
        }
    }

    private var options: [(Choice, String)] {
        [(.none, "None")] + Boat.Preset.allCases.map { (.preset($0), $0.title) } + [(.custom, "Custom")]
    }

    var body: some View {
        #if os(tvOS)
        // On Apple TV a Picker in this dialog either came up empty or ignored the remote: plain
        // buttons with a checkmark on the current choice.
        ForEach(options, id: \.0) { c, title in
            Button { choice.wrappedValue = c } label: {
                BoatOptionLabel(title: title, selected: choice.wrappedValue == c)
            }
            .accessibilityAddTraits(choice.wrappedValue == c ? .isSelected : [])
        }
        #else
        Picker("Boat", selection: choice) {
            ForEach(options, id: \.0) { c, title in Text(title).tag(c) }
        }
        #endif
        if let boat = model.boat {
            number("Length overall (ft)", figure(\.lengthFeet))
            number("Beam (ft)", figure(\.beamFeet))
            number("Displacement (lb)", figure(\.displacementPounds))
            if let csf = boat.capsizeScreening {
                LabeledContent("Capsize screening") {
                    Text(String(format: "%.2f", csf) + (csf <= Boat.capsizeScreeningLimit ? " (≤ 2.0: offshore guideline met)" : " (over 2.0: offshore guideline not met)"))
                        .foregroundStyle(csf <= Boat.capsizeScreeningLimit ? Color.secondary : Color.orange)
                }
            }
        }
    }

    private func number(_ label: String, _ value: Binding<Double>) -> some View {
        LabeledContent(label) {
            TextField(label, value: value, format: .number.precision(.fractionLength(0...1)))
                .multilineTextAlignment(.trailing)
                #if os(iOS)
                .keyboardType(.decimalPad)
                #endif
        }
    }
}

/// Station screen: what the yacht-capsize research says about today's sea, for the user's boat.
struct BoatGuideSection: View {
    @Environment(AppModel.self) private var model
    let snap: StationSnapshot
    @State private var editing = false

    var body: some View {
        HeadedBox("Boat guide (sailing yachts)", experimental: true) {
            VStack(alignment: .leading, spacing: 8) {
                header
                if let g = BoatGuide(observations: snap.buoy?.waves) {
                    findings(g)
                } else {
                    Text("No wave height from the wave buoy right now.").foregroundStyle(.secondary).tvFocusable()
                }
                caveat
                SourceLink(title: "Southampton capsize tests (Claughton and Handley 1984)", url: Links.southamptonCapsize)
                SourceLink(title: "US Naval Academy capsize tests in breaking waves", url: Links.usnaCapsizeTests)
                SourceLink(title: "IMO MSC.1/Circ.1228 (2007)", url: Links.imoCirc1228)
                SourceLink(title: "NDBC wave steepness definitions", url: Links.ndbcSteepness)
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        #if DEBUG
        // Simulator testing only: `-openBoatEditor` opens this dialog on launch.
        .onAppear { if ProcessInfo.processInfo.arguments.contains("-openBoatEditor") { editing = true } }
        #endif
        .sheet(isPresented: $editing) {
            NavigationStack {
                Form {
                    Section {
                        BoatEditor()
                    } footer: {
                        Text("Applies to all your locations and both widgets.")
                    }
                    #if os(tvOS)
                    Button("Done") { editing = false }
                    #endif
                }
                .formStyle(.grouped)
                .navigationTitle("My boat")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { editing = false } } }
            }
            #if os(macOS)
            .frame(minWidth: 420, minHeight: 320)
            #endif
        }
    }

    private var header: some View {
        // Apple TV: the boat block fills the row, so the Change button goes below it.
        #if os(tvOS)
        let stack = AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
        #else
        let stack = AnyLayout(HStackLayout())
        #endif
        return stack {
            // One selectable block on the Apple TV, so VoiceOver reads the boat before the button.
            HStack {
                Image(systemName: "sailboat.fill").accessibilityHidden(true)
                if let boat = model.boat {
                    Text(boat.title).fontWeight(.semibold)
                    Text(String(format: "%.0f ft × %.1f ft beam, %.0f lb", boat.lengthFeet, boat.beamFeet, boat.displacementPounds))
                        .foregroundStyle(.secondary)
                } else {
                    Text("No boat set").foregroundStyle(.secondary)
                }
            }
            .tvFocusable()
            #if !os(tvOS)
            Spacer()
            #endif
            Button(model.boat == nil ? "Choose boat…" : "Change…") { editing = true }
                .accessibilityInputLabels(model.boat == nil ? ["Choose boat", "Boat settings"] : ["Change", "Change boat", "Boat settings"])
        }
    }

    @ViewBuilder private func findings(_ g: BoatGuide) -> some View {
        let boat = model.boat
        if let boat {
            let st = g.status(for: boat)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(st.label).font(.title2.weight(.bold)).foregroundStyle(color(st))
                Text(String(format: "Largest wave ≈ %.0f%% of your boat's length", g.fraction(of: boat) * 100))
                    .foregroundStyle(.secondary)
            }
            .tvFocusable()
        }
        OwnText(BoatText.largestWave(g)).tvFocusable()
        Text(BoatText.capsizeTests(g)).tvFocusable()
        steepness(g).accessibilityLabel(Text(spoken: Speech.ownText(BoatText.steepness(g)))).tvFocusable()
        if let peak = BoatText.forecastPeak(snap, boat: boat) { OwnText(peak).tvFocusable() }
        if let following = BoatText.followingSeas(g, boat: boat) { OwnText(following).tvFocusable() }
        if let csf = BoatText.capsizeScreening(boat) {
            OwnText(csf).foregroundStyle(.secondary).tvFocusable()
        }
    }

    private func steepness(_ g: BoatGuide) -> Text {
        guard let s = g.steepness else {
            return Text("This buoy doesn't report wave steepness, so it can't say whether waves are breaking offshore.")
                .foregroundStyle(.secondary)
        }
        let label = s.replacingOccurrences(of: "_", with: " ")
        if g.breakingLikely == true {
            return Text("National Data Buoy Center (NDBC) steepness: \(label). Breaking waves are likely; the capsize figures above apply. ")
                .foregroundStyle(.orange)
                + Text("Take breaking seas end-on, not abeam: the US Naval Academy tests found capsizes happen when a boat is caught in the curl of the wave.")
        }
        return Text("National Data Buoy Center (NDBC) steepness: \(label). Offshore waves are mostly not breaking, which the capsize figures assume. ")
            + Text("Near bars, shoals and the beach, waves of this size will still break.").foregroundStyle(.orange)
    }

    private var caveat: some View {
        Text(BoatText.caveat)
            .font(.caption)
            .foregroundStyle(.secondary)
            .tvFocusable()
    }

    private func color(_ s: BoatGuide.Status) -> Color {
        switch s {
        case .ok: .green
        case .caution: .orange
        case .danger: .red
        }
    }
}

#if os(tvOS)
/// A boat choice row. When focused the row turns white, so the text turns dark (in dark mode it
/// stayed white and vanished).
private struct BoatOptionLabel: View {
    let title: String
    let selected: Bool
    @Environment(\.isFocused) private var focused

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            if selected { Image(systemName: "checkmark") }
        }
        .foregroundStyle(focused ? Color.black : Color.primary)
    }
}
#endif

/// The boat guide's sentences, shown on the page and read aloud word for word.
enum BoatText {
    static func status(_ g: BoatGuide, boat: Boat) -> String {
        String(format: "%@. Largest wave ≈ %.0f%% of your boat's length", g.status(for: boat).label, g.fraction(of: boat) * 100)
    }

    static func largestWave(_ g: BoatGuide) -> String {
        String(format: """
            Largest wave ≈ %.1f ft: about 1.86 × the significant wave height (WVHT %.1f ft), which is \
            the biggest of roughly 1,000 waves, 2–3 hours at sea.
            """, g.largestWaveFeet, g.waveHeightFeet)
    }

    static func capsizeTests(_ g: BoatGuide) -> String {
        String(format: """
            In model tests at Southampton University after the 1979 Fastnet race, a breaking wave 30%% of a \
            yacht's length (trough to crest) capsized some of the boats tested, and one 60%% of the length \
            capsized all of them. If waves this size break: boats under %.0f ft are at risk; boats under \
            %.0f ft would be overwhelmed.
            """, g.minimumLengthFeet, g.overwhelmedLengthFeet)
    }

    /// Plain text of the steepness note (the page colors parts of it).
    static func steepness(_ g: BoatGuide) -> String {
        guard let s = g.steepness else {
            return "This buoy doesn't report wave steepness, so it can't say whether waves are breaking offshore."
        }
        let label = s.replacingOccurrences(of: "_", with: " ")
        if g.breakingLikely == true {
            return "National Data Buoy Center (NDBC) steepness: \(label). Breaking waves are likely; the capsize figures above apply. Take breaking seas end-on, not abeam: the US Naval Academy tests found capsizes happen when a boat is caught in the curl of the wave."
        }
        return "National Data Buoy Center (NDBC) steepness: \(label). Offshore waves are mostly not breaking, which the capsize figures assume. Near bars, shoals and the beach, waves of this size will still break."
    }

    static func forecastPeak(_ snap: StationSnapshot, boat: Boat?) -> String? {
        guard let peak = snap.display(at: .now).forecastPeak else { return nil }
        let f = BoatGuide(waveHeightFeet: peak.value)
        return String(format: "Forecast peak in the next 24 h: WVHT %.1f ft at %@ → boats under %.0f ft at risk if breaking%@.",
                      peak.value, Fmt.dayTime(peak.time, relativeTo: .now), f.minimumLengthFeet,
                      boat.map { " (\(f.status(for: $0).label) for your boat)" } ?? "")
    }

    static func followingSeas(_ g: BoatGuide, boat: Boat?) -> String? {
        guard let band = g.followingSeaBoatLengths, let L = g.bandWaveLengthFeet, let T = g.bandPeriod else { return nil }
        return String(format: """
            Following seas: %@ %.0f s apart are about %.0f ft long (5.12 × period²). The International Maritime Organization (IMO) warns that ships \
            can lose much of their stability riding a crest when the wave length is 0.6–2.3 × the ship's length: \
            here, boats %.0f–%.0f ft long%@.
            """, g.bandPeriodIsWindWaves ? "wind waves" : "waves", T, L, band.lowerBound, band.upperBound,
                      boat.map { g.inFollowingSeaBand($0) ? ", which includes your boat" : ", not your boat" } ?? "")
    }

    static func capsizeScreening(_ boat: Boat?) -> String? {
        guard let csf = boat?.capsizeScreening else { return nil }
        return String(format: """
            Capsize screening value %.2f: beam ÷ (displacement ÷ 64)^⅓, from the US Sailing/Society of Naval Architects and \
            Marine Engineers (SNAME) \
            "Safety from Capsizing" study (1985). 2.0 or less is the usual guideline for going offshore. \
            It ignores hull shape and ballast, so treat it as a rough screen only.
            """, csf)
    }

    static let caveat = """
        These are rules of thumb from research on sailing yachts, not a safety rating. Seamanship, boat design, \
        crew and the bar report matter more. The widgets rate your boat by wave height alone (OK under 30%, \
        CAUTION from 30%, DANGER from 60%), because waves can break near shore whatever the offshore buoy says.
        """
}

