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
    static let text = "Not official and not for navigation. Always check NWS alerts, beach signs, lifeguards and Coast Guard bar reports, and never turn your back on the ocean."

    var body: some View {
        Text(Self.text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .tvFocusable()
    }
}

struct AboutView: View {
    #if !os(tvOS)
    @AppStorage(AlertFeedback.settingKey) private var alertFeedback = true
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

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Beach and Sea is a free, open-source app that shows tides, buoy readings, forecasts and beach-safety warnings for US coasts, using public data from NOAA.")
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
                    item("Not official", "Beach and Sea is not affiliated with or endorsed by NOAA or the National Weather Service. It shows their public data; it is not a source of official warnings.")
                    item("Not for navigation", "Tide times and heights are predictions. Conditions at your beach can differ from the nearest buoy, tide station or forecast point.")
                    item("Data can be late, missing or wrong", "Buoy readings get only automated checks before they are published, and stations go offline. Each reading shows its age.")
                    item("Always check official sources", "Read the National Weather Service's alerts, obey beach signs and lifeguards, and check Coast Guard bar reports before crossing a bar. Never turn your back on the ocean.")
                    item("Rules of thumb", "The DPD÷WVHT ratio, the sneaker-wave run-up index and the boat guide are rules of thumb from published research, not safety ratings. The run-up index is experimental.")
                    item("US coasts only", "Data comes from US government services and covers US coasts, including Alaska and Hawaii.")
                    item("No warranty", "The app is provided as is, without warranty of any kind. Use it at your own risk.")
                }

                Section("Data sources") {
                    item("Tide predictions", "NOAA Center for Operational Oceanographic Products and Services (CO-OPS), tidesandcurrents.noaa.gov")
                    item("Buoys and coastal stations", "NOAA National Data Buoy Center (NDBC), ndbc.noaa.gov")
                    item("Alerts, zones and forecasts", "NOAA National Weather Service (NWS), api.weather.gov")
                    item("Bar reports", "NWS Portland and the US Coast Guard, weather.gov/pqr/allbars")
                }

                Section("Privacy") {
                    Text("No account, no tracking, no ads, no analytics. Your location is used once, on your device, when you ask, to find the nearest beach; only the beach's position is sent to NOAA's services. Your locations and boat are stored only on your device. Diagnostic logging and the run-up index log are off unless you turn them on, and the logs stay on your device unless you share them. The privacy policy lists everything stored on your device.")
                    link("Privacy policy", AppLinks.privacy)
                }

                // Both off by default (user's choice, session 10); turning either off deletes its log. A device that
                // already had run-up logs starts with that one on (SharedStore.runUpLoggingEnabled).
                Section {
                    #if !os(tvOS)
                    Toggle("Diagnostic logging", isOn: Binding(
                        get: { diagnosticLogging },
                        set: { DiagnosticLog.isEnabled = $0; diagnosticLogging = $0 }))
                    if diagnosticLogging {
                        ShareLink(item: DiagnosticLogFile(), preview: SharePreview("Beach and Sea diagnostic log")) {
                            Label("Share diagnostic log", systemImage: "square.and.arrow.up")
                        }
                    }
                    #endif
                    Toggle("Run-up index log", isOn: Binding(
                        get: { runUpLogging },
                        set: { SharedStore.shared.setRunUpLogging($0); runUpLogging = $0; reloadWidgets() }))
                } header: {
                    Text("Diagnostics")
                } footer: {
                    #if os(tvOS)
                    Text("Run-up index log: when on, the app saves the sneaker-wave run-up index for each saved location after every refresh, with the buoy readings, tide and NWS alert names it came from, so you can compare them over time. It stays on this device; turning it off deletes it.")
                    #else
                    Text("When on, the app keeps a short log of what it and its widgets did in the last 7 days: refreshes, errors from NOAA's services, timing and memory use. Saved locations appear by number (Location 1, Location 2), not by name. It stays on this device unless you share it; turning it off deletes it. If something isn't working, please enable logging, reproduce the problem and send it to \(AppLinks.email).\n\nRun-up index log: when on, the app saves the sneaker-wave run-up index for each saved location after every refresh, with the buoy readings, tide and NWS alert names it came from, so you can compare them over time. It stays on this device unless you export it; turning it off deletes it.")
                    #endif
                }

                #if os(tvOS)
                Button("Done") { dismiss() }
                #endif
            }
            .formStyle(.grouped)
            .navigationTitle("About and Disclaimers")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        // The shared copy of the diagnostic log isn't needed once About closes.
        .onDisappear { DiagnosticLog.deleteExport() }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 600)
        #endif
    }

    private func item(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.headline)
            Text(text).font(.callout).foregroundStyle(.secondary)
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
