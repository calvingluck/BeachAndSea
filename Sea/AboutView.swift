import SwiftUI
import TideKit
import UniformTypeIdentifiers

enum AppLinks {
    static let website = URL(string: "https://calvingluck.github.io/BeachAndSea/")!
    static let support = URL(string: "https://calvingluck.github.io/BeachAndSea/#support")!
    static let privacy = URL(string: "https://calvingluck.github.io/BeachAndSea/privacy.html")!
    static let source = URL(string: "https://github.com/calvingluck/BeachAndSea")!
    static let email = "BeachAndSea@gluck.cc"
}

/// The short safety line shown under the alerts and in the About screen.
struct SafetyNote: View {
    static let text = "Not official and not for navigation. Always check National Weather Service (NWS) alerts, beach signs, lifeguards and Coast Guard bar reports, and never turn your back on the ocean."

    var body: some View {
        OwnText(Self.text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .tvFocusable()
    }
}

struct AboutView: View {
    #if !os(tvOS)
    @AppStorage(AlertFeedback.settingKey) private var alertFeedback = true
    #else
    @AppStorage(ScreensaverSetting.key) private var keepScreensaverOff = true
    #endif
    #if os(macOS)
    // iPhone and iPad have this in Settings → Apps → Beach and Sea; the Mac has no such page.
    @AppStorage(AlertNotificationMode.key, store: UserDefaults(suiteName: SharedStore.appGroup))
    private var notificationMode = AlertNotificationMode.standard.rawValue
    #endif
    @Environment(\.dismiss) private var dismiss
    @State private var diagnosticLogging = DiagnosticLog.isEnabled
    @State private var runUpLogging = SharedStore.shared.runUpLoggingEnabled

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }

    static let intro = "Beach and Sea is a free, vibe-coded, open-source app that shows tides, buoy readings, forecasts and beach-safety warnings for US coasts, using public data from the National Oceanic and Atmospheric Administration (NOAA)."
    static let disclaimers: [(String, String)] = [
        ("Not official", "Beach and Sea is not affiliated with or endorsed by NOAA or the National Weather Service. It shows their public data; it is not a source of official warnings."),
        ("Not for navigation", "Tide times and heights are predictions. Conditions at your beach can differ from the nearest buoy, tide station or forecast point."),
        ("Data can be late, missing or wrong", "Buoy readings get only automated checks before they are published, and stations go offline. Each reading shows its age."),
        ("Always check official sources", "Read the National Weather Service's alerts, obey beach signs and lifeguards, and check Coast Guard bar reports before crossing a bar. Never turn your back on the ocean."),
        ("Rules of thumb", "The dominant wave period ÷ wave height ratio (DPD÷WVHT), the sneaker-wave run-up index and the boat guide are rules of thumb from published research, not safety ratings. The run-up index is experimental."),
        ("US coasts only", "Data comes from US government services and covers US coasts, including Alaska and Hawaii."),
        ("No warranty", "The app is provided as is, without warranty of any kind. Use it at your own risk."),
    ]
    static let sources: [(String, String)] = [
        ("Tide predictions", "NOAA Center for Operational Oceanographic Products and Services (CO-OPS), tidesandcurrents.noaa.gov"),
        ("Buoys and coastal stations", "NOAA National Data Buoy Center (NDBC), ndbc.noaa.gov"),
        ("Alerts, zones and forecasts", "NOAA National Weather Service (NWS), api.weather.gov"),
        ("Bar reports", "NWS Portland and the US Coast Guard, weather.gov/pqr/allbars"),
    ]
    static let privacy = "No account, no tracking, no ads, no analytics. Your location is used once, on your device, when you ask, to find the nearest beach; only the beach's position is sent to NOAA's services. Your locations and boat are stored only on your device. Diagnostic logging and the run-up index log are off unless you turn them on, and the logs stay on your device unless you share them. The privacy policy lists everything stored on your device."
    static let runUpFooterTV = "Run-up index log: when on, the app saves the sneaker-wave run-up index for each saved location after every refresh, with the buoy readings, tide and NWS alert names it came from, so you can compare them over time. It stays on this device; turning it off deletes it."
    /// Apple TV (user-approved, December 10, 2026): the TV has no share button; the log is copied off with the developer's tools.
    /// User-approved wording (December 18, 2026).
    static let screensaverFooterTV = "When on, the screensaver doesn't start while the page is being read aloud or is paused. When off, it starts after the time set in the Apple TV's Settings; press Back to return, and read aloud keeps going."
    static let diagnosticFooterTV = "When on, the app keeps a short log of what it and its Top Shelf row did in the last 7 days: refreshes, errors from NOAA's services, timing and memory use. Saved locations appear by number (Location 1, Location 2), not by name. It stays on this device; turning it off deletes it."

    private var diagnosticToggle: some View {
        Toggle("Diagnostic logging", isOn: Binding(
            get: { diagnosticLogging },
            set: { DiagnosticLog.isEnabled = $0; diagnosticLogging = $0 }))
    }

    private var runUpToggle: some View {
        Toggle("Run-up index log", isOn: Binding(
            get: { runUpLogging },
            set: { SharedStore.shared.setRunUpLogging($0); runUpLogging = $0; reloadWidgets() }))
    }

    var body: some View {
        content
            // The shared copy of the diagnostic log isn't needed once About closes.
            .onDisappear { DiagnosticLog.deleteExport() }
            #if os(macOS)
            .frame(minWidth: 520, minHeight: 600)
            #endif
    }

    #if os(tvOS)
    /// Apple TV: a plain scrolling page of focusable blocks, like the location page. The Form's text rows
    /// couldn't take focus, so the remote couldn't scroll down to the switches (December 10, 2026).
    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("About and Disclaimers").font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader).tvFocusable()
                VStack(alignment: .leading, spacing: 8) {
                    OwnText(Self.intro)
                    LabeledContent("Version", value: version)
                    link("Website and support", AppLinks.website)
                    link("Source code (MIT license)", AppLinks.source)
                    LabeledContent("Contact", value: AppLinks.email)
                }
                .tvFocusable()
                heading("Disclaimers")
                ForEach(Self.disclaimers, id: \.0) { item($0.0, $0.1) }
                heading("Data sources")
                ForEach(Self.sources, id: \.0) { item($0.0, $0.1) }
                heading("Privacy")
                VStack(alignment: .leading, spacing: 8) {
                    OwnText(Self.privacy)
                    link("Privacy policy", AppLinks.privacy)
                }
                .tvFocusable()
                heading("Read aloud")
                Toggle("Keep screensaver off during read aloud", isOn: $keepScreensaverOff)
                    // Turned off while reading: let the screensaver start again now.
                    .onChange(of: keepScreensaverOff) { _, on in if !on { ScreensaverSetting.hold(false) } }
                Text(Self.screensaverFooterTV)
                    .font(.callout).foregroundStyle(.secondary).tvFocusable()
                heading("Diagnostics")
                diagnosticToggle
                runUpToggle
                OwnText(Self.diagnosticFooterTV + "\n\n" + Self.runUpFooterTV)
                    .font(.callout).foregroundStyle(.secondary).tvFocusable()
                Button("Done") { dismiss() }
            }
            .padding(.horizontal, 80)
            .padding(.vertical, 40)
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(.headline).accessibilityAddTraits(.isHeader).padding(.top, 12).tvFocusable()
    }
    #else
    private var content: some View {
        NavigationStack {
            Form {
                Section {
                    OwnText(Self.intro)
                    LabeledContent("Version", value: version)
                    link("Website and support", AppLinks.website)
                    link("Source code (MIT license)", AppLinks.source)
                    LabeledContent("Contact", value: AppLinks.email)
                }

                #if !os(tvOS)
                Section {
                    Toggle("Alert sounds and vibration", isOn: $alertFeedback)
                } footer: {
                    Text("While the app is open, a new warning or bar closure plays a sound and a strong vibration; a new advisory, watch or statement gives a light vibration. Silent mode is respected.")
                }
                #endif
                #if os(macOS)
                Section {
                    Picker("Alert notifications", selection: $notificationMode) {
                        ForEach(AlertNotificationMode.allCases, id: \.rawValue) { Text($0.title).tag($0.rawValue) }
                    }
                    .pickerStyle(.radioGroup)
                } footer: {
                    Text(AlertNotificationMode.footer)
                }
                #endif

                Section("Disclaimers") {
                    ForEach(Self.disclaimers, id: \.0) { item($0.0, $0.1) }
                }

                Section("Data sources") {
                    ForEach(Self.sources, id: \.0) { item($0.0, $0.1) }
                }

                Section("Privacy") {
                    OwnText(Self.privacy)
                    link("Privacy policy", AppLinks.privacy)
                }

                // Both off by default (user's choice, session 10); turning either off deletes its log. A device that
                // already had run-up logs starts with that one on (SharedStore.runUpLoggingEnabled).
                Section {
                    diagnosticToggle
                    if diagnosticLogging {
                        ShareLink(item: DiagnosticLogFile(), preview: SharePreview("Beach and Sea diagnostic log")) {
                            Label("Share diagnostic log", systemImage: "square.and.arrow.up")
                        }
                    }
                    runUpToggle
                } header: {
                    Text("Diagnostics")
                } footer: {
                    OwnText("When on, the app keeps a short log of what it and its widgets did in the last 7 days: refreshes, errors from NOAA's services, timing and memory use. Saved locations appear by number (Location 1, Location 2), not by name. It stays on this device unless you share it; turning it off deletes it. If something isn't working, please enable logging, reproduce the problem and send it to \(AppLinks.email).\n\nRun-up index log: when on, the app saves the sneaker-wave run-up index for each saved location after every refresh, with the buoy readings, tide and NWS alert names it came from, so you can compare them over time. It stays on this device unless you export it; turning it off deletes it.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("About and Disclaimers")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
    #endif

    private func item(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.headline)
            OwnText(text).font(.callout).foregroundStyle(.secondary)
        }
        .tvFocusable()
    }

    @ViewBuilder private func link(_ title: String, _ url: URL) -> some View {
        #if os(tvOS)
        // No web browser on Apple TV: show the address instead.
        LabeledContent(title, value: url.absoluteString.replacingOccurrences(of: "https://", with: ""))
        #else
        Link(destination: url) { Text(title).multilineTextAlignment(.leading) }
        #endif
    }
}

#if !os(tvOS)
/// The diagnostic log as a text file for the share sheet, written when shared: the last 7 days after a
/// header with the app version and system, so a report says what it came from.
struct DiagnosticLogFile: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .plainText) { _ in
            SentTransferredFile(try DiagnosticLog.exportFile(header: header))
        }
    }

    private static var header: String {
        let info = Bundle.main.infoDictionary
        let version = "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
        var sys = utsname()
        uname(&sys)
        let model = withUnsafeBytes(of: &sys.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        return "Beach and Sea \(version), \(model), \(os), time zone \(TimeZone.current.identifier)"
    }
}
#endif
