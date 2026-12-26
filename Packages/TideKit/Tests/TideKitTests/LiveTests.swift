// Live tests use CoreLocation geocoding, which exists only on Apple platforms.
#if canImport(CoreLocation)
import CoreLocation
import Foundation
import Testing
@testable import TideKit

/// Hits the real NOAA/NWS services. Run with: LIVE=1 swift test --filter LiveTests
@Suite(.enabled(if: ProcessInfo.processInfo.environment["LIVE"] == "1"))
struct LiveTests {
    /// The small buoy files the app asks for first (1.0.1): there, current, and with 48 hours of history.
    @Test(arguments: [("46050", "txt", "WVHT"), ("46050", "spec", "SwH"), ("NWPO3", "txt", "WSPD")])
    func fiveDayBuoyFiles(id: String, type: String, field: String) async throws {
        let data = try await HTTPClient().data("https://www.ndbc.noaa.gov/data/5day2/\(id)_5day.\(type)")
        let obs = NDBCParser.observations(String(decoding: data, as: UTF8.self), stationID: id)
        let newest = try #require(obs.latest[field]?.time)
        #expect(Date.now.timeIntervalSince(newest) < 6 * 3600)
        let history = try #require(obs.history?[field])
        #expect(try #require(history.last).time.timeIntervalSince(try #require(history.first).time) > 40 * 3600)
    }

    @Test func southbeachEndToEnd() async throws {
        let st = TideStation(id: "9435380", name: "Southbeach", state: "OR", latitude: 44.62544, longitude: -124.04494, isReference: true)
        let snap = await SnapshotLoader().refresh(nil, favorite: Favorite(station: st))
        print("errors:", snap.errors)
        print("zones:", snap.sources?.marineZone ?? "-", snap.sources?.shoreZone ?? "-", snap.sources?.county ?? "-", snap.sources?.fireZone ?? "-")
        print("wave buoy:", snap.buoy?.waveStation?.id ?? "-", snap.buoy?.waveDistanceNM ?? 0, "wind:", snap.buoy?.windStation?.id ?? "-", snap.buoy?.windDistanceNM ?? 0)
        let d = snap.display(at: .now)
        print("height:", d.height ?? .nan, "rising:", d.rising ?? false, "next:", d.nextEvents.prefix(3).map { "\($0.kind) \($0.time) \($0.height)" })
        print("sea:", d.seaState)
        print("warnings:", d.warnings.map { "\($0.kind) \($0.title) \($0.detail ?? "") \($0.end?.description ?? "")" })
        print("bar:", d.bar?.name ?? "-", d.bar?.status ?? "-", d.bar?.distanceNM ?? 0)
        print("minus tides:", snap.tide?.minusTides.prefix(5).map { "\($0.lowTime) \($0.lowHeight) daylight \($0.daylightStart)-\($0.daylightEnd)" } ?? [])
        print("alerts:", snap.warnings?.alerts?.map(\.event) ?? [])
        print("swell buoy:", snap.buoy?.swellStation?.id ?? "-", snap.buoy?.swellDistanceNM ?? 0)
        print("model forecast:", ["pressure", "ww3SwellHeight", "ww3SwellPeriod", "apparentTemperature", "probabilityOfPrecipitation", "visibility"].map { "\($0) \(snap.seaForecast?.spans[$0]?.count ?? 0)" })
        print("run-up:", d.runUp.map { "\($0.source) now \($0.latest?.value ?? 0) pts \($0.points.count) fc \($0.forecast.count) peak \($0.forecastPeak?.value ?? 0)" } ?? "-")
        print("beach forecast:", snap.forecast?.beach?.place ?? "-", snap.forecast?.beach?.periods.first?.text ?? "-")
        print("log row:", RunUpLogEntry(snapshot: snap, now: .now).csvRow)
        print("run-up:", snap.buoy?.swell?.swellRunUpIndex.map { "swell \($0.value) (\($0.period)s \($0.heightFeet)ft)" } ?? "-", snap.buoy?.waves?.seaRunUpIndex.map { "sea \($0.value) (\($0.period)s \($0.heightFeet)ft)" } ?? "-")
        print("forecast:", snap.forecast?.marine?.periods.first.map { "\($0.name): \($0.text)" } ?? "-")
        #expect(snap.tide != nil)
        #expect(snap.sources?.shoreZone != nil)
        #expect(snap.warnings?.alerts != nil)
        #expect(snap.forecast?.marine?.periods.isEmpty == false)
    }

    @Test func seaWidgetData() async throws {
        let st = TideStation(id: "9435380", name: "Southbeach", state: "OR", latitude: 44.62544, longitude: -124.04494, isReference: true)
        let now = Date.now
        let snap = await SnapshotLoader().refresh(nil, favorite: Favorite(station: st), now: now)
        print("errors:", snap.errors)
        let waves = try #require(snap.buoy?.waves)
        let wind = try #require(snap.buoy?.wind)
        print("wave buoy", waves.stationID, "WVHT points", waves.history?["WVHT"]?.count ?? 0, "DPD", waves.history?["DPD"]?.count ?? 0)
        print("wind", wind.stationID, "WSPD points", wind.history?["WSPD"]?.count ?? 0, "WSPD10", wind.latest["WSPD10"]?.value ?? -1, "hist", wind.history?["WSPD10"]?.count ?? 0)
        #expect((waves.history?["WVHT"]?.count ?? 0) > 20)
        #expect((wind.history?["WSPD"]?.count ?? 0) > 20)
        let f = try #require(snap.seaForecast)
        print("grid", f.gridURL, "at", f.latitude, f.longitude)
        for k in ["WVHT", "DPD", "WSPD", "GST", "WDIR", "ATMP"] {
            let s = f.series(k, from: now, to: now + 86400)
            print(k, s.count, s.prefix(3).map { String(format: "%.1f", $0.value) })
            #expect(s.count >= 20, "\(k)")
        }
        if let g = BoatGuide(observations: waves) {
            print(String(format: "WVHT %.1f largest %.1f need %.0f overwhelmed %.0f steep %@ band %@", g.waveHeightFeet, g.largestWaveFeet, g.minimumLengthFeet, g.overwhelmedLengthFeet, g.steepness ?? "-", g.followingSeaBoatLengths.map { "\(Int($0.lowerBound))-\(Int($0.upperBound))" } ?? "-"))
        }
        // Size of what the widget reads on every refresh.
        let data = try JSONEncoder().encode(snap)
        print("snapshot bytes", data.count)
        if let dir = ProcessInfo.processInfo.environment["RENDER_DIR"] {
            try data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("live-snapshot.json"))
        }
    }

    @Test func observedWeatherNearBeaches() async throws {
        for (name, lat, lon) in [("Southbeach", 44.63, -124.06), ("Lincoln City", 44.9583, -124.017), ("Cannon Beach", 45.89, -123.96)] {
            let w = try await NWSClient().observedWeather(latitude: lat, longitude: lon, since: .now - 25 * 3600)
            print(name, w.stationID, w.name, w.observations.count, "obs; rain", w.observations.filter(\.rain).count, "fog", w.observations.filter(\.fog).count)
            #expect(!w.observations.isEmpty)
            if name == "Southbeach" {
                let again = try await NWSClient().latestWeather(w, now: .now)
                #expect(again.current != nil && again.observations.count >= w.observations.count - 1)
            }
        }
    }

    @Test func subordinateStation() async throws {
        let st = TideStation(id: "9436101", name: "Taft, Siletz Bay", state: "OR", latitude: 44.9255, longitude: -124.0178, isReference: false)
        let tide = try await SnapshotLoader().loadTide(st, now: .now)
        print("Taft interpolated:", tide.curve.isInterpolated, "points:", tide.curve.points.count, "minus:", tide.minusTides.count)
        #expect(tide.curve.isInterpolated)
    }

    /// Typed place → Apple geocoder → nearest beach → sources, as AddLocationView does it.
    @Test(arguments: ["97365, USA", "Lincoln City, OR", "Corvallis, OR", "Cannon Beach, OR", "Bandon, OR", "Santa Cruz, CA"])
    func locationEndToEnd(_ query: String) async throws {
        let loc = try #require(try await CLGeocoder().geocodeAddressString(query).first?.location).coordinate
        let beach = try #require(Coast.shared.nearestBeach(latitude: loc.latitude, longitude: loc.longitude))
        let st = try #require(try await COOPSClient().stations().best(forLatitude: beach.latitude, longitude: beach.longitude))
        let fav = Favorite(station: st, place: Place(id: "x", name: query, latitude: beach.latitude, longitude: beach.longitude))
        let s = try await SnapshotLoader().resolveSources(for: fav, previous: nil, now: .now)
        print("LOC", query, beach, st.displayName, "wave", s.waveBuoy?.id ?? "-", "wind", s.windBuoy?.id ?? "-", "swell", s.swellBuoy?.id ?? "-",
              s.marineZone ?? "-", s.shoreZone ?? "-", Bar.nearest(latitude: beach.latitude, longitude: beach.longitude, withinNM: 40)?.0.name ?? "-")
        #expect(s.marineZone != nil && s.shoreZone != nil && s.waveBuoy != nil)
    }
}

#endif
