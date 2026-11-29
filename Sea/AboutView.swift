import SwiftUI
import TideKit

enum AppLinks {
    static let website = URL(string: "https://calvingluck.github.io/BeachAndSea/")!
    static let support = URL(string: "https://calvingluck.github.io/BeachAndSea/#support")!
    static let privacy = URL(string: "https://calvingluck.github.io/BeachAndSea/privacy.html")!
    static let source = URL(string: "https://github.com/calvingluck/BeachAndSea")!
    static let email = "BeachAndSea@gluck.cc"
}

/// The short safety line shown under the alerts and in the About screen.
struct SafetyNote: View {
    var body: some View {
        Text("Not official and not for navigation. Always check NWS alerts, beach signs, lifeguards and Coast Guard bar reports, and never turn your back on the ocean.")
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
    // iPhone and iPad have this in Settings → Apps → Beach & Sea; the Mac has no such page.
    @AppStorage(AlertNotificationMode.key, store: UserDefaults(suiteName: SharedStore.appGroup))
    private var notificationMode = AlertNotificationMode.standard.rawValue
    #endif
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Beach & Sea is a free, open-source app that shows tides, buoy readings, forecasts and beach-safety warnings for US coasts, using public data from NOAA.")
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
                    item("Not official", "Beach & Sea is not affiliated with or endorsed by NOAA or the National Weather Service. It shows their public data; it is not a source of official warnings.")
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
                    Text("No account, no tracking, no ads, no analytics. Your location is used once, on your device, when you ask, to find the nearest beach; only the beach's position is sent to NOAA's services. Your locations and boat are stored only on your device.")
                    link("Privacy policy", AppLinks.privacy)
                }

                #if os(tvOS)
                Button("Done") { dismiss() }
                #endif
            }
            .formStyle(.grouped)
            .navigationTitle("About & Disclaimers")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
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
