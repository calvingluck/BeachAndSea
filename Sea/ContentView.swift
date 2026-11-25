import SwiftUI
import TideKit
import TideUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @State private var selection: String?
    @State private var showingSearch = false

    var body: some View {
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
            .navigationTitle("Sea")
            .toolbar {
                ToolbarItem {
                    Button { showingSearch = true } label: { Label("Add Location", systemImage: "plus") }
                }
            }
            .refreshable { await model.refreshAll() }
        } detail: {
            if let id = selection, let fav = model.favorites.first(where: { $0.id == id }) {
                StationDetailView(favorite: fav)
            } else {
                ContentUnavailableView("Select a Location", systemImage: "water.waves")
            }
        }
        .sheet(isPresented: $showingSearch) {
            AddLocationView()
                .environment(model)
                #if os(macOS)
                .frame(minWidth: 460, minHeight: 520)
                #endif
        }
        .task { await model.refreshAll() }
    }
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
                    Label(w.kind.shortLabel, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
    }
}
