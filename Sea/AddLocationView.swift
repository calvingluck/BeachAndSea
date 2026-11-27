import CoreLocation
import SwiftUI
import TideKit

/// Adds a location from GPS or a typed city/ZIP: finds the nearest beach, then picks the tide
/// station, buoys, zones and bar by distance from that beach.
struct AddLocationView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var gps = CurrentLocation()
    @State private var searching = false
    @State private var error: String?
    @State private var match: Match?
    @State private var name = ""
    @State private var stationID = ""
    @State private var sources: StationSnapshot.ResolvedSources?
    @State private var sourcesError: String?

    struct Match: Equatable {
        /// What the user searched for.
        var from: String
        var beach: Coast.Beach
        var tideChoices: [TideStation]
    }

    private var station: TideStation? { match?.tideChoices.first { $0.id == stationID } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button { search { try await fromGPS() } } label: {
                        Label("Use My Current Location", systemImage: "location.fill")
                    }
                    HStack {
                        TextField("City, State or ZIP Code", text: $query)
                            .autocorrectionDisabled()
                            .submitLabel(.search)
                            .onSubmit(find)
                        Button("Find", action: find)
                            .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } footer: {
                    Text("The app finds the beach nearest to that point. Only the beach is saved, not your position.")
                }
                .disabled(searching)

                if searching { ProgressView("Finding the nearest beach…") }
                if let error { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red) }
                if let match { results(match) }
                Section {
                    BoatEditor()
                } header: {
                    Text("My boat")
                } footer: {
                    Text("One boat for all your locations. The Sea widget and Boat guide check conditions against it.")
                }
                #if os(tvOS)
                // Apple TV doesn't show the toolbar's Add/Cancel buttons in a sheet.
                Section {
                    Button(addTitle, action: add).disabled(station == nil || searching)
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                #endif
            }
            .formStyle(.grouped)
            .navigationTitle("Add Location")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(addTitle, action: add)
                        .disabled(station == nil || searching)
                }
            }
        }
        .task(id: match) { await resolveSources() }
    }

    private var addTitle: String { station.flatMap(model.upgradable) == nil ? "Add" : "Update" }

    @ViewBuilder private func results(_ m: Match) -> some View {
        Section("Location") {
            TextField("Name", text: $name)
            LabeledContent("Searched from") { SpokenText(m.from) }
            LabeledContent("Nearest beach") { SpokenText(String(format: "%.3f, %.3f · %.0f mi away", m.beach.latitude, m.beach.longitude, m.beach.distanceNM * 1.15078)) }
        }
        Section {
            Picker("Tide station", selection: $stationID) {
                ForEach(m.tideChoices) { s in
                    Text(s.displayName + distance(m.beach, s.latitude, s.longitude)).tag(s.id)
                }
            }
            if let s = sources {
                row("Wave buoy", s.waveBuoy, s.waveBuoyDistanceNM)
                row("Wind station", s.windBuoy, s.windBuoyDistanceNM)
                row("Swell buoy", s.swellBuoy, s.swellBuoyDistanceNM)
                LabeledContent("Marine zone") { SpokenText(s.marineZone ?? "—") }
                LabeledContent("Shore zone") { SpokenText(s.shoreZone ?? "—") }
            } else if let sourcesError {
                Text("Couldn't look up buoys and zones: \(sourcesError). You can still add the location; it will retry.")
                    .foregroundStyle(.secondary)
            } else {
                ProgressView("Finding buoys and zones…")
            }
            let bar = Bar.nearest(latitude: m.beach.latitude, longitude: m.beach.longitude, withinNM: BarClient.maxDistanceNM)
            LabeledContent("Nearest bar") { SpokenText(bar.map { String(format: "%@ · %.0f nm", $0.0.name, $0.1) } ?? "None within 40 nm") }
        } header: {
            Text("Sources, by distance from the beach")
        } footer: {
            if let old = station.flatMap(model.upgradable) {
                Text("This updates your saved \(old.displayName) station, keeping its widgets and run-up log.")
            }
        }
    }

    private func row(_ label: String, _ b: BuoyStation?, _ d: Double?) -> some View {
        LabeledContent(label) {
            SpokenText(b.map { b in
                (b.name == b.id ? b.id : "\(b.id) \(b.name)") + (d.map { String(format: " · %.0f nm", $0) } ?? "")
            } ?? "None within 150 nm")
        }
    }

    private func distance(_ b: Coast.Beach, _ lat: Double, _ lon: Double) -> String {
        String(format: " · %.0f nm", Geo.distanceNM(lat1: b.latitude, lon1: b.longitude, lat2: lat, lon2: lon))
    }

    // MARK: Actions

    private func find() {
        guard !searching, !query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        search {
            let p = try await Geocode.find(query)
            guard let l = p.location else { throw LocationError.notFound }
            let label = [p.locality ?? p.name, p.administrativeArea].compactMap { $0 }.joined(separator: ", ")
            return (l, label.isEmpty ? query : label)
        }
    }

    private func fromGPS() async throws -> (CLLocation, String) { (try await gps.get(), "Current location") }

    private func search(_ locate: @escaping () async throws -> (CLLocation, String)) {
        searching = true
        error = nil
        match = nil
        sources = nil
        sourcesError = nil
        Task {
            defer { searching = false }
            do {
                let (loc, label) = try await locate()
                await model.loadStationsIfNeeded()
                guard !model.allStations.isEmpty else {
                    error = "Couldn't load NOAA's tide stations: \(model.stationListError ?? "no connection")"
                    return
                }
                let c = loc.coordinate
                let beach = await Task.detached { Coast.shared.nearestBeach(latitude: c.latitude, longitude: c.longitude) }.value
                guard let beach, let best = model.allStations.best(forLatitude: beach.latitude, longitude: beach.longitude) else {
                    error = "No U.S. beach with a NOAA tide station was found near there."
                    return
                }
                var choices = model.allStations.nearest(toLatitude: beach.latitude, longitude: beach.longitude, limit: 8).map(\.0)
                if !choices.contains(best) { choices.insert(best, at: 0) }
                name = await Geocode.name(latitude: beach.latitude, longitude: beach.longitude) ?? best.displayName
                stationID = best.id
                match = Match(from: label, beach: beach, tideChoices: choices)
            } catch is CancellationError {
            } catch { self.error = error.localizedDescription }
        }
    }

    /// Preview of what will be chosen; `AppModel` resolves again when the location is added.
    private func resolveSources() async {
        guard let m = match, let st = m.tideChoices.first else { return }
        let fav = Favorite(station: st, place: Place(id: "preview", name: "", latitude: m.beach.latitude, longitude: m.beach.longitude))
        do {
            let r = try await SnapshotLoader().resolveSources(for: fav, previous: nil, now: .now)
            if match == m { sources = r }
        } catch {
            if match == m { sourcesError = error.localizedDescription }
        }
    }

    private func add() {
        guard let m = match, let station else { return }
        let n = name.trimmingCharacters(in: .whitespaces)
        model.addLocation(name: n.isEmpty ? station.displayName : n, beach: m.beach, station: station)
        dismiss()
    }
}
