import SwiftUI
import TideKit
import TideUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @State private var selection: String?
    @State private var showingSearch = false
    @State private var showingAbout = false

    var body: some View {
        main
            .sheet(isPresented: $showingAbout) { AboutView() }
            .sheet(isPresented: $showingSearch) {
                AddLocationView()
                    .environment(model)
                    #if os(macOS)
                    .frame(minWidth: 460, minHeight: 520)
                    #endif
            }
            .onChange(of: model.openRequest) { _, id in
                guard let id, model.favorites.contains(where: { $0.id == id }) else { return }
                selection = id
                model.openRequest = nil
            }
            .onChange(of: selection) { _, id in
                if let id { SharedStore.shared.saveLastOpened(id) }
            }
            #if !os(tvOS)
            // Each location's "Pause … for 24 hours" and "Turn off … alerts" notification buttons.
            .onChange(of: model.favorites, initial: true) { _, favs in AlertNotifications.registerActions(for: favs) }
            #endif
            .task {
                #if DEBUG
                await seedForTesting()
                #endif
                // A notification tapped while the app wasn't running arrives before this view.
                if let id = model.openRequest, model.favorites.contains(where: { $0.id == id }) {
                    selection = id
                    model.openRequest = nil
                }
                #if !os(tvOS)
                if !model.favorites.isEmpty { AlertNotifications.requestPermission() }
                #endif
                await model.refreshAll(first: selection)
            }
            // beachandsea://location?id=… from the Apple TV Top Shelf.
            .onOpenURL { url in
                guard url.scheme == "beachandsea",
                      let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "id" })?.value,
                      model.favorites.contains(where: { $0.id == id }) else { return }
                selection = id
                #if os(tvOS)
                path = NavigationPath([id])
                #endif
            }
    }

    #if DEBUG
    /// Simulator testing only: `-seedLocation <lat> <lon> <name>` adds that location on a fresh
    /// install and opens it, as Add Location would. Not in release builds.
    private func seedForTesting() async {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-seedLocation"), args.count > i + 3,
              let lat = Double(args[i + 1]), let lon = Double(args[i + 2]) else { return }
        if model.favorites.isEmpty {
            await model.loadStationsIfNeeded()
            let beach = await Task.detached { Coast.shared.nearestBeach(latitude: lat, longitude: lon) }.value
            guard let beach, let station = model.allStations.best(forLatitude: beach.latitude, longitude: beach.longitude) else { return }
            model.addLocation(name: args[i + 3], beach: beach, station: station)
        }
        selection = model.favorites.first?.id
        #if os(tvOS)
        if let id = selection { path = NavigationPath([id]) }
        #endif
    }
    #endif

    #if os(tvOS)
    @State private var path = NavigationPath()
    @State private var topShelf: TopShelfStatus?

    /// What the Top Shelf extension did last time, to tell why the Top Shelf might be empty.
    private var topShelfText: String {
        guard SharedStore.shared.usesAppGroup else {
            return "The App Group isn't available, so the Top Shelf can't see your locations. Check Signing & Capabilities in Xcode."
        }
        guard let s = topShelf else {
            return "The Top Shelf hasn't run yet. Move Beach and Sea to the top row of the Home Screen and highlight it."
        }
        var text = "Last updated \(s.ran.formatted(date: .abbreviated, time: .shortened)): \(s.cards) card\(s.cards == 1 ? "" : "s") for \(s.locations) location\(s.locations == 1 ? "" : "s")."
        if !s.problems.isEmpty { text += " " + s.problems.joined(separator: ". ") + "." }
        return text
    }

    /// Apple TV: a full-screen list; select a location to open it. Press and hold to remove one.
    private var main: some View {
        NavigationStack(path: $path) {
            List {
                ForEach(model.favorites) { fav in
                    NavigationLink(value: fav.id) {
                        FavoriteRow(favorite: fav, snapshot: model.snapshots[fav.id])
                    }
                    .contextMenu {
                        Button("Remove \(fav.displayName)", role: .destructive) {
                            if let i = model.favorites.firstIndex(where: { $0.id == fav.id }) { model.removeFavorites(at: [i]) }
                        }
                    }
                }
                Button { showingSearch = true } label: { Label("Add Location", systemImage: "plus") }
                    .accessibilityInputLabels(["Add Location", "Add", "New location"])
                Button { showingAbout = true } label: { Label("About and Disclaimers", systemImage: "info.circle") }
                    .accessibilityInputLabels(["About and Disclaimers", "About", "Info", "Disclaimers"])
                Section("Top Shelf") {
                    Text(topShelfText).font(.caption).foregroundStyle(.secondary).tvFocusable()
                }
            }
            .navigationTitle("Beach and Sea")
            .onAppear { topShelf = SharedStore.shared.topShelfStatus() }
            .task {
                // The extension usually runs a few seconds after the locations change.
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(5))
                    topShelf = SharedStore.shared.topShelfStatus()
                }
            }
            .navigationDestination(for: String.self) { id in
                if let fav = model.favorites.first(where: { $0.id == id }) { StationDetailView(favorite: fav) }
            }
        }
    }
    #else
    private var main: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(model.favorites) { fav in
                    FavoriteRow(favorite: fav, snapshot: model.snapshots[fav.id])
                        .tag(fav.id)
                }
                .onDelete { model.removeFavorites(at: $0) }
                .onMove { model.moveFavorites(from: $0, to: $1) }
            }
            .overlay {
                if model.favorites.isEmpty {
                    ContentUnavailableView {
                        Label("No Locations", systemImage: "mappin.and.ellipse")
                    } description: {
                        Text("Add a location to show its tides and sea conditions in widgets.")
                    } actions: {
                        Button("Add Location") { showingSearch = true }
                    }
                }
            }
            .navigationTitle("Beach and Sea")
            .toolbar {
                ToolbarItem {
                    Button { showingSearch = true } label: { Label("Add Location", systemImage: "plus") }
                    .accessibilityInputLabels(["Add Location", "Add", "New location"])
                }
                ToolbarItem {
                    Button { showingAbout = true } label: { Label("About and Disclaimers", systemImage: "info.circle") }
                    .accessibilityInputLabels(["About and Disclaimers", "About", "Info", "Disclaimers"])
                }
            }
            .refreshable { await model.refreshAll(first: selection) }
            #if os(macOS)
            // Wide enough for full location names and warning labels.
            .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 420)
            #endif
        } detail: {
            if let id = selection, let fav = model.favorites.first(where: { $0.id == id }) {
                // A stack of its own for the "Right now" screens; a new location starts at its page.
                NavigationStack { StationDetailView(favorite: fav) }.id(fav.id)
            } else {
                ContentUnavailableView("Select a Location", systemImage: "water.waves")
            }
        }
    }
    #endif
}

struct FavoriteRow: View {
    let favorite: Favorite
    let snapshot: StationSnapshot?

    var body: some View {
        let d = snapshot?.display(at: .now)
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(favorite.displayName).font(.headline).lineLimit(1)
                Spacer()
                if d?.seaState.isRough == true {
                    Text("ROUGH").font(.caption2.weight(.heavy)).foregroundStyle(.red)
                }
            }
            HStack(spacing: 6) {
                if let h = d?.height {
                    Text("\(d?.rising == true ? "▲" : "▼") \(Fmt.feet(h)) ft").monospacedDigit()
                }
                if let w = d?.warnings.first {
                    HStack(spacing: 3) {
                        SeverityBadge(w)
                        Text(w.kind.shortLabel)
                    }
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        // One VoiceOver stop: "Southbeach. Rough seas. Tide 3.1 feet, falling. Sneaker waves warning."
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken: d.map { Speech().listRow($0) } ?? favorite.displayName))
    }
}
