import Foundation
import Testing
@testable import TideKit

@Suite struct BoatTests {
    @Test func presetCapsizeScreening() {
        let csf = Boat.Preset.allCases.map { ($0, $0.boat.capsizeScreening ?? 0) }
        let expected: [Boat.Preset: Double] = [.dinghy: 2.86, .daysailer: 2.22, .cruiser: 1.92, .bluewater: 1.78, .largeYacht: 1.59]
        for (p, v) in csf { #expect(abs(v - expected[p]!) < 0.01, "\(p): \(v)") }
    }

    @Test func titles() {
        #expect(Boat.Preset.cruiser.boat.title == "30 ft cruiser")
        var b = Boat.Preset.cruiser.boat
        b.lengthFeet = 32
        #expect(b.title == "32 ft boat")
    }

    @Test func guideNumbers() {
        // WVHT 6.2 ft → largest ≈ 11.5 ft → at risk under ≈ 38 ft, overwhelmed under ≈ 19 ft.
        let g = BoatGuide(waveHeightFeet: 6.2, steepness: "STEEP", windWavePeriod: 5, averagePeriod: 8.5)
        #expect(abs(g.largestWaveFeet - 11.53) < 0.01)
        #expect(abs(g.minimumLengthFeet - 38.4) < 0.1)
        #expect(abs(g.overwhelmedLengthFeet - 19.2) < 0.1)
        #expect(g.breakingLikely == true)
        #expect(g.status(for: Boat.Preset.cruiser.boat) == .caution)     // 38%
        #expect(g.status(for: Boat.Preset.bluewater.boat) == .ok)        // 26%
        #expect(g.status(for: Boat.Preset.dinghy.boat) == .danger)       // 96%
        // Wind waves 5 s → 128 ft → boats 55.7–213 ft.
        #expect(g.bandWaveLengthFeet == 128)
        let band = g.followingSeaBoatLengths!
        #expect(abs(band.lowerBound - 55.65) < 0.1 && abs(band.upperBound - 213.3) < 0.1)
        #expect(g.inFollowingSeaBand(Boat.Preset.largeYacht.boat))
        #expect(!g.inFollowingSeaBand(Boat.Preset.cruiser.boat))
    }

    @Test func guideUsesAveragePeriodWithoutWindWaves() {
        let g = BoatGuide(waveHeightFeet: 3, steepness: "N/A", windWavePeriod: nil, averagePeriod: 6)
        #expect(g.steepness == nil && g.breakingLikely == nil)
        #expect(!g.bandPeriodIsWindWaves)
        #expect(abs(g.bandWaveLengthFeet! - 184.32) < 0.01)
    }

    @Test func boatStore() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = SharedStore(directory: dir)
        #expect(store.boat() == nil)
        store.saveBoat(Boat.Preset.bluewater.boat)
        #expect(store.boat() == Boat.Preset.bluewater.boat)
        store.saveBoat(nil)
        #expect(store.boat() == nil)
    }
}

@Suite struct SeaHistoryTests {
    @Test func historyKeeps48HoursAtHalfHourSpacing() {
        // 10-minute rows going back 60 hours, newest first.
        var lines = ["#YY  MM DD hh mm WDIR WSPD GST  WVHT   DPD   APD MWD   PRES  ATMP  WTMP  DEWP  VIS PTDY  TIDE",
                     "#yr  mo dy hr mn degT m/s  m/s     m   sec   sec degT   hPa  degC  degC  degC  nmi  hPa    ft"]
        let start = DateParsing.components(2026, 11, 26, 12, 0, 0, .gmt)!
        for i in 0..<(60 * 6) {
            let t = start - Double(i) * 600
            let c = Calendar(identifier: .gregorian).dateComponents(in: .gmt, from: t)
            lines.append(String(format: "%04d %02d %02d %02d %02d 210 %.1f 13.0 %@ MM MM MM 1016.8 MM MM MM MM MM MM",
                                c.year!, c.month!, c.day!, c.hour!, c.minute!, 10 + Double(i % 5) * 0.1, i % 3 == 0 ? "2.0" : "MM"))
        }
        let obs = NDBCParser.observations(lines.joined(separator: "\n"), stationID: "TEST")
        let wspd = obs.history?["WSPD"] ?? []
        #expect(!wspd.isEmpty)
        // Oldest first, spaced ≥ 25 min, within 48 h of the newest row.
        #expect(zip(wspd, wspd.dropFirst()).allSatisfy { $1.time.timeIntervalSince($0.time) >= 25 * 60 })
        #expect(start.timeIntervalSince(wspd.first!.time) <= 48 * 3600)
        #expect(wspd.last!.time == start)
        #expect(wspd.count >= 90 && wspd.count <= 97)
        #expect(obs.series("WSPD").first.map { abs($0.value - Units.knots(fromMetersPerSecond: wspd.first!.value)) < 0.001 } == true)
        // Sparse field (every 30 min) is still kept.
        #expect((obs.history?["WVHT"]?.count ?? 0) >= 90)
        // Untracked fields aren't.
        #expect(obs.history?["MWD"] == nil)
    }

    @Test func derivedWindFile() {
        let text = """
        #YY  MM DD hh mm CHILL  HEAT   ICE WSPD10 WSPD20
        #yr  mo dy hr mn  degC  degC cm/hr    m/s    m/s
        2026 11 26 13 50    MM    MM    MM     12     13
        2026 11 26 13 40    MM    MM    MM     11     12
        """
        let obs = NDBCParser.observations(text, stationID: "46097")
        #expect(obs.latest["WSPD10"]?.value == 12)
        #expect(abs((obs.windSpeed20mKnots?.value ?? 0) - 25.27) < 0.01)
        #expect(obs.history?["WSPD10"]?.count == 1)  // 10 min apart: one point per 25 min
    }

    @Test func gridValidTime() {
        let (s, e) = NWSParser.validTime("2026-11-26T08:00:00+00:00/P1DT6H")!
        #expect(e.timeIntervalSince(s) == 30 * 3600)
        let (_, e2) = NWSParser.validTime("2026-11-26T08:00:00+00:00/PT1H")!
        #expect(e2.timeIntervalSince(s) == 3600)
        #expect(NWSParser.validTime("garbage") == nil)
    }

    @Test func gridForecastSeries() throws {
        let json = """
        {"properties": {
          "waveHeight": {"uom": "wmoUnit:m", "values": [{"validTime": "2026-11-26T08:00:00+00:00/PT3H", "value": 2.4384}]},
          "windSpeed": {"uom": "wmoUnit:km_h-1", "values": [{"validTime": "2026-11-26T08:00:00+00:00/PT2H", "value": 50.004}]},
          "temperature": {"uom": "wmoUnit:degC", "values": [{"validTime": "2026-11-26T08:00:00+00:00/PT1H", "value": 10}]}
        }}
        """
        let now = DateParsing.components(2026, 11, 26, 9, 0, 0, .gmt)!
        let f = try NWSParser.seaForecast(Data(json.utf8), gridURL: "x", latitude: 0, longitude: 0, now: now)
        let wv = f.series("WVHT", from: now, to: now + 86400)
        #expect(wv.count == 2)            // 09:00 and 10:00 of the 08:00–11:00 span
        #expect(abs(wv[0].value - 8.0) < 0.01)
        #expect(abs(f.series("WSPD", from: now, to: now + 86400)[0].value - 27.0) < 0.01)
        #expect(f.series("ATMP", from: now, to: now + 86400).isEmpty)   // ended at 09:00
        #expect(f.series("APD", from: now, to: now + 86400).isEmpty)    // never forecast
    }
}

@Suite struct HistoryRefetchTests {
    @Test func oldSnapshotsWithoutHistoryRefetch() {
        let t = Date.now
        let old = BuoyObservations(stationID: "46097", latest: ["WSPD": .init(value: 5, time: t)], wavePair: nil)
        var data = StationSnapshot.BuoyData(fetchedAt: t, waveStation: nil, waveDistanceNM: nil, windStation: nil, windDistanceNM: nil, waves: old, wind: old)
        #expect(SnapshotLoader.lacksHistory(data))
        let parsed = NDBCParser.observations("#YY  MM DD hh mm WDIR\n#yr mo dy hr mn degT\n", stationID: "X")
        #expect(parsed.history != nil)   // empty but present, so it doesn't refetch every time
        data.waves = parsed
        data.wind = parsed
        #expect(!SnapshotLoader.lacksHistory(data))
        #expect(!SnapshotLoader.lacksHistory(nil))
    }
}
