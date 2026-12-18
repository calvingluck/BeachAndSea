import Foundation
import Testing
@testable import TideKit

private func fixture(_ name: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/\(name)", withExtension: nil))
    return try Data(contentsOf: url)
}

private func utc(_ s: String) -> Date { DateParsing.ymdhm(s)! }

// Southbeach, Yaquina Bay, OR
private let southbeach = TideStation(id: "9435380", name: "Southbeach", state: "OR", latitude: 44.62544, longitude: -124.04494, isReference: true)

@Suite struct SeaStateTests {
    @Test func ratioUnderTwoIsRough() {
        let s = SeaState(waveHeightFeet: 6.2, dominantPeriod: 9)
        #expect(s.condition == .rough)
        #expect(abs(s.ratio! - 1.4516) < 0.001)
    }

    @Test func ratioExactlyTwoIsOK() {
        #expect(SeaState(waveHeightFeet: 4, dominantPeriod: 8).condition == .ok)
    }

    @Test func longPeriodSwellIsOK() {
        #expect(SeaState(waveHeightFeet: 3, dominantPeriod: 12).condition == .ok)
    }

    @Test func overEightFeetIsRoughRegardlessOfPeriod() {
        #expect(SeaState(waveHeightFeet: 8.5, dominantPeriod: 20).condition == .rough)
        #expect(SeaState(waveHeightFeet: 8.0, dominantPeriod: 16).condition == .ok)
        #expect(SeaState(waveHeightFeet: 9, dominantPeriod: nil).condition == .rough)
    }

    @Test func zeroHeightIsCalmMissingIsUnknown() {
        #expect(SeaState(waveHeightFeet: 0, dominantPeriod: 5).condition == .calm)
        #expect(SeaState(waveHeightFeet: nil, dominantPeriod: 5).condition == .unknown)
        #expect(SeaState(waveHeightFeet: 3, dominantPeriod: nil).condition == .unknown)
    }

    @Test func usesSameRowPairFromBuoy() throws {
        let text = String(decoding: try fixture("46050.txt"), as: UTF8.self)
        let obs = NDBCParser.observations(text, stationID: "46050")
        let s = SeaState(observations: obs)
        // 3.9 m = 12.8 ft at 13 s → ratio 1.02 → Rough
        #expect(s.condition == .rough)
        #expect(abs(s.waveHeightFeet! - 12.795) < 0.01)
        #expect(s.dominantPeriod == 13)
    }
}

@Suite struct SolarTests {
    // London, 2026-06-21: sunrise 04:43 BST (03:43 UTC), sunset 21:21 BST (20:21 UTC)
    @Test func londonSolstice() throws {
        let lat = 51.5074, lon = -0.1278
        let rise = try #require(Solar.sunrise(after: utc("2026-06-21 00:00"), latitude: lat, longitude: lon))
        let set = try #require(Solar.sunset(after: utc("2026-06-21 12:00"), latitude: lat, longitude: lon))
        #expect(abs(rise.timeIntervalSince(utc("2026-06-21 03:43"))) < 120)
        #expect(abs(set.timeIntervalSince(utc("2026-06-21 20:21"))) < 120)
    }

    @Test func sunriseBeforeFindsSameMorning() throws {
        let lat = 51.5074, lon = -0.1278
        let rise = try #require(Solar.sunrise(before: utc("2026-06-21 10:00"), latitude: lat, longitude: lon))
        #expect(abs(rise.timeIntervalSince(utc("2026-06-21 03:43"))) < 120)
    }

    @Test func noonIsUpMidnightIsDown() {
        // Newport, OR solar noon ≈ 20:10 UTC
        #expect(Solar.isSunUp(at: utc("2026-11-22 20:10"), latitude: 44.6, longitude: -124.05))
        #expect(!Solar.isSunUp(at: utc("2026-11-23 08:00"), latitude: 44.6, longitude: -124.05))
    }
}

@Suite struct TideCurveTests {
    let events = [
        TideEvent(time: DateParsing.ymdhm("2026-11-22 06:00")!, height: 6, kind: .high),
        TideEvent(time: DateParsing.ymdhm("2026-11-22 12:00")!, height: 0, kind: .low),
    ]

    @Test func cosineInterpolation() {
        let c = TideCurve(events: events)
        #expect(c.isInterpolated)
        #expect(abs(c.height(at: utc("2026-11-22 06:00"))! - 6) < 1e-9)
        #expect(abs(c.height(at: utc("2026-11-22 09:00"))! - 3) < 1e-9)
        #expect(abs(c.height(at: utc("2026-11-22 12:00"))! - 0) < 1e-9)
        #expect(c.isRising(at: utc("2026-11-22 09:00")) == false)
        #expect(c.height(at: utc("2026-11-22 13:00")) == nil)
    }

    @Test func realSixMinuteData() throws {
        let pts = try COOPSParser.points(try fixture("six_9435380.json"))
        #expect(pts.count >= 480)
        let c = TideCurve(points: pts)
        #expect(abs(c.height(at: utc("2026-11-22 00:03"))! - (0.448 + 0.467) / 2) < 1e-6)
    }

    /// The byte scanner (used to keep the widget under its memory limit) gives exactly what the decoder did.
    @Test func scannedPointsMatchDecoder() throws {
        let data = try fixture("six_9435380.json")
        struct R: Decodable { struct P: Decodable { let t: String; let v: String }; let predictions: [P] }
        let decoded = try JSONDecoder().decode(R.self, from: data).predictions.compactMap { p -> TidePoint? in
            guard let t = DateParsing.ymdhm(p.t), let v = Double(p.v) else { return nil }
            return TidePoint(time: t, height: v)
        }
        let scanned = COOPSParser.scanPoints(data)
        #expect(scanned.count == decoded.count)
        #expect(scanned == decoded)
        // An unexpected layout (spaces around ":") isn't scanned, so the decoder handles it; empty values are skipped.
        let odd = Data(#"{ "predictions" : [ {"t":"2028-02-29 23:54" , "v" : "-1.5"}, {"t":"2026-01-01 00:00", "v":""} ] }"#.utf8)
        #expect(COOPSParser.scanPoints(odd).isEmpty)
        #expect(try COOPSParser.points(odd) == [TidePoint(time: utc("2028-02-29 23:54"), height: -1.5)])
    }

    @Test func gmtArithmeticMatchesCalendar() {
        for (y, m, d) in [(2024, 2, 29), (2025, 1, 1), (2026, 3, 1), (2026, 12, 31), (2100, 2, 28), (2000, 2, 29)] {
            for (h, mi) in [(0, 0), (13, 6), (23, 54)] {
                #expect(DateParsing.gmt(y, m, d, h, mi) == DateParsing.components(y, m, d, h, mi, 0, .gmt))
            }
        }
    }
}

@Suite struct MinusTideTests {
    /// Synthetic curve: −2.5 ft lows at three times on 2027-06-14 (Newport sunrise ≈ 12:3x UTC, sunset ≈ 04:0x UTC next day).
    func curve(lows: [String]) -> TideCurve {
        var events: [TideEvent] = [TideEvent(time: utc("2027-06-13 20:00"), height: 7, kind: .high)]
        for l in lows {
            let t = utc(l)
            events.append(TideEvent(time: t, height: -2.5, kind: .low))
            events.append(TideEvent(time: t + 3 * 3600, height: 7, kind: .high))
        }
        return TideCurve(events: events)
    }

    @Test func nightLowExcludedDaylightIncluded() throws {
        let c = curve(lows: ["2027-06-14 08:00", "2027-06-14 18:00"])
        let found = MinusTideFinder.find(in: c, latitude: southbeach.latitude, longitude: southbeach.longitude,
                                          from: utc("2027-06-13 00:00"), until: utc("2027-06-16 00:00"))
        #expect(found.count == 1)
        #expect(found[0].lowTime == utc("2027-06-14 18:00"))
        #expect(found[0].lowHeight == -2.5)
    }

    @Test func lowBeforeSunriseCountsIfStillBelowAfterSunrise() throws {
        // Low at 12:20 UTC (5:20 PDT) — before sunrise (~5:3x PDT) — but the tide stays ≤ −2 past sunrise.
        let c = curve(lows: ["2027-06-14 12:20"])
        let found = MinusTideFinder.find(in: c, latitude: southbeach.latitude, longitude: southbeach.longitude,
                                          from: utc("2027-06-13 00:00"), until: utc("2027-06-16 00:00"))
        let o = try #require(found.first)
        #expect(o.lowTime == utc("2027-06-14 12:20"))
        #expect(o.belowStart < o.daylightStart)
        let sunrise = try #require(Solar.sunrise(after: utc("2027-06-14 10:00"), latitude: southbeach.latitude, longitude: southbeach.longitude))
        #expect(abs(o.daylightStart.timeIntervalSince(sunrise)) <= TideCurve.step)
    }

    @Test func shallowLowNotCounted() {
        var events = [TideEvent(time: utc("2027-06-14 15:00"), height: 6, kind: .high),
                      TideEvent(time: utc("2027-06-14 19:00"), height: -1.9, kind: .low),
                      TideEvent(time: utc("2027-06-14 23:00"), height: 6, kind: .high)]
        events.sort { $0.time < $1.time }
        let found = MinusTideFinder.find(in: TideCurve(events: events), latitude: southbeach.latitude, longitude: southbeach.longitude,
                                          from: utc("2027-06-13 00:00"), until: utc("2027-06-16 00:00"))
        #expect(found.isEmpty)
    }
}

@Suite struct ParserTests {
    @Test func coopsHiLo() throws {
        let ev = try COOPSParser.events(try fixture("hilo_9435380.json"))
        #expect(ev.first == TideEvent(time: utc("2026-11-22 06:11"), height: 6.771, kind: .high))
        #expect(ev.contains { $0.kind == .low && $0.height < 0 })
    }

    @Test func coopsError() {
        let data = Data(#"{"error": {"message":"No Predictions data was found."}}"#.utf8)
        #expect(throws: TideKitError.self) { try COOPSParser.points(data) }
    }

    @Test func coopsStations() throws {
        let s = try COOPSParser.stations(try fixture("stations.json"))
        let sb = try #require(s.first { $0.id == "9435380" })
        #expect(sb.isReference)
        #expect(sb.state == "OR")
        #expect(s.first { $0.id == "9436101" }?.isReference == false)
    }

    @Test func ndbcRealtime() throws {
        let obs = NDBCParser.observations(String(decoding: try fixture("46050.txt"), as: UTF8.self), stationID: "46050")
        #expect(obs.latest["GST"] == BuoyReading(value: 17.0, time: utc("2026-11-23 00:20")))
        #expect(obs.latest["WVHT"]?.value == 3.9)
        // PTDY only on the hour
        #expect(obs.latest["PTDY"] == BuoyReading(value: -0.9, time: utc("2026-11-23 00:00")))
        #expect(obs.wavePair?.time == utc("2026-11-23 00:20"))
        #expect(abs(obs.gustKnots!.value - 33.05) < 0.01)
        #expect(obs.latest["ATMP"] == nil || obs.latest["ATMP"]!.time < utc("2026-11-23 00:20"))
    }

    @Test func ndbcSpectralMerge() throws {
        let met = NDBCParser.observations(String(decoding: try fixture("46050.txt"), as: UTF8.self), stationID: "46050")
        let spec = NDBCParser.observations(String(decoding: try fixture("46050.spec"), as: UTF8.self), stationID: "46050")
        let m = met.merging(spec)
        #expect(m.latest["SwH"]?.value == 3.2)
        #expect(m.latest["SwP"]?.value == 12.9)
        #expect(m.swellDirection == "W")
        #expect(m.steepness == "SWELL")
        #expect(m.wavePair == met.wavePair)
    }

    @Test func ndbcActiveStationsOnlyMet() throws {
        let s = try NDBCParser.activeStations(try fixture("activestations.xml"))
        #expect(s.contains { $0.id == "46050" })
        #expect(!s.contains { $0.id == "13001" }) // met="n"
        let near = s.nearest(toLatitude: southbeach.latitude, longitude: southbeach.longitude, withinNM: 150, limit: 3)
        #expect(near.first?.0.id == "46050")
    }

    @Test func nwsAlerts() throws {
        let alerts = try NWSParser.alerts(try fixture("alerts_PZZ252.json"))
        #expect(Set(alerts.map(\.event)) == ["Gale Warning", "Small Craft Advisory"])
        let gale = try #require(alerts.first { $0.event == "Gale Warning" })
        #expect(gale.ends == DateParsing.iso8601("2026-11-24T16:00:00-08:00"))
        #expect(gale.onset == DateParsing.iso8601("2026-11-23T22:00:00-08:00"))
        #expect(gale.ends != nil && gale.ends! > utc("2026-11-24 23:00"))
    }
}

/// Lincoln City, Dec 10, 2026: the Hazardous Seas Warning showed twice in the app.
@Suite struct AlertDuplicateTests {
    @Test func oneMessagePerNWSEvent() throws {
        let alerts = try NWSParser.alerts(try fixture("alerts_PZZ253_duplicates.json"))
        // Left: warning 0028's extension (not the message it replaced), the advisory. Gone: the cancel,
        // warning 0026 that it cancelled, the upgraded watch.
        #expect(alerts.map { String($0.id.suffix(10)) } == ["7e5f.001.1", "7e5f.001.2"])
        let w = try #require(alerts.first)
        #expect(w.eventKey == "KPQR.SE.W.0028")
        #expect(w.ends == DateParsing.iso8601("2026-12-11T16:00:00-08:00"))
    }

    /// Without references (as when NWS leaves the replaced message in the active list), the newest message wins.
    @Test func newestMessageWithoutReferences() throws {
        var json = String(decoding: try fixture("alerts_PZZ253_duplicates.json"), as: UTF8.self)
        json = json.replacingOccurrences(of: "\"identifier\": \"urn:oid:2.49.0.1.840.0.72628.001.3\"", with: "\"identifier\": \"x\"")
        let alerts = try NWSParser.alerts(Data(json.utf8))
        #expect(alerts.filter { $0.event == "Hazardous Seas Warning" }.map { String($0.id.suffix(10)) } == ["7e5f.001.1"])
    }

    #if !os(tvOS)
    @Test func extensionKeepsTheNotificationKey() {
        let a = AlertNotifier.key("Hazardous Seas Warning", Date(timeIntervalSince1970: 1), eventKey: "KPQR.SE.W.0028")
        let b = AlertNotifier.key("Hazardous Seas Warning", Date(timeIntervalSince1970: 2), eventKey: "KPQR.SE.W.0028")
        #expect(a == b)
        #expect(a != AlertNotifier.key("Hazardous Seas Warning", Date(timeIntervalSince1970: 1), eventKey: "KPQR.SE.W.0026"))
    }
    #endif
}

@Suite struct BarTests {
    let now = DateParsing.components(2026, 11, 22, 17, 0, 0, TimeZone(identifier: "America/Los_Angeles")!)!

    @Test func parseFeed() throws {
        let r = try BarParser.reports(try fixture("AllBars.xml"))
        #expect(r.count == 16)
        let yaq = try #require(r.first { $0.name == "Yaquina Bay" })
        #expect(yaq.isRestricted(now: now))
        #expect(yaq.recreationalRestriction == "ALL")
        #expect(r.first { $0.name == "Chetco River" }?.isRestricted(now: now) == false)
        // "USCG Station Temporarily Unmanned", report from 2024
        #expect(r.first { $0.name == "Coquille River" }?.isRestricted(now: now) == false)
        #expect(r.first { $0.name == "Grays Harbor" }?.recreationalRestriction == "40FT")
    }

    @Test func everyFeedBarHasCoordinates() throws {
        let names = Set(try BarParser.reports(try fixture("AllBars.xml")).map(\.name))
        #expect(names == Set(Bar.all.map(\.name)))
    }

    @Test func nearestBarWithin40nm() {
        #expect(Bar.nearest(latitude: southbeach.latitude, longitude: southbeach.longitude, withinNM: 40)?.0.name == "Yaquina Bay")
        // Lincoln City is ~16 nm from Depoe Bay
        #expect(Bar.nearest(latitude: 45.0109, longitude: -124.0212, withinNM: 40)?.0.name == "Depoe Bay")
        // San Diego: nothing within 40 nm
        #expect(Bar.nearest(latitude: 32.71, longitude: -117.17, withinNM: 40) == nil)
    }
}

@Suite struct WarningTests {
    let now = DateParsing.iso8601("2026-11-22T17:00:00-08:00")!

    func alert(_ event: String, _ desc: String = "", onset: String = "2026-11-22T12:00:00-08:00", ends: String = "2026-11-25T12:00:00-08:00") -> NWSAlert {
        NWSAlert(id: event + desc, event: event, headline: event, nwsHeadline: nil, description: desc, severity: "Moderate",
                 onset: DateParsing.iso8601(onset), ends: DateParsing.iso8601(ends), zones: [])
    }

    @Test func smallCraftExcludedGaleKept() throws {
        let alerts = try NWSParser.alerts(try fixture("alerts_PZZ252.json"))
        let w = WarningRanker.warnings(alerts: alerts, bar: nil, now: now)
        #expect(w.map(\.kind) == [.gale])
    }

    @Test func countyAlertsAreAppOnly() {
        var a = alert("Flood Warning")
        a.zones = ["ORC041"]
        var s = StationSnapshot.ResolvedSources(resolvedAt: now, marineZone: "pzz253", shoreZone: "ORZ103")
        s.county = "ORC041"
        s.fireZone = "ORZ103"
        #expect(s.alertZones == ["ORZ103", "PZZ253", "ORC041"])
        #expect(a.isIn(s.alertZones) && !a.isIn(s.widgetZones))
        #expect(["High Wind Warning", "Wind Advisory", "Gale Watch", "Special Weather Statement", "Air Quality Alert"].map { alert($0).typeRank } == [0, 1, 2, 3, 4])
    }

    @Test func priorityOrder() {
        let bar = BarReport(name: "Yaquina Bay", time: now - 3600, status: "Restricted", restrictions: "Recreational:ALL / Uninspected Passenger Vessels:ALL", conditions: "")
        let w = WarningRanker.warnings(alerts: [
            alert("High Wind Warning"),
            alert("High Wind Watch"),
            alert("Gale Warning"),
            alert("High Surf Advisory"),
            alert("Small Craft Advisory"),
            alert("Beach Hazards Statement", "* WHAT...Sneaker waves possible."),
            alert("Beach Hazards Statement", "* WHAT...Hazardous logs."),
            alert("Rip Current Statement"),
        ], bar: bar, now: now)
        #expect(w.map(\.kind) == [.sneakerWave, .beachHazards, .gale, .highWind, .bar, .ripCurrent, .highSurfAdvisory])
        #expect(BeachWarning.Kind.allCases == [
            .tsunamiWarning, .tsunamiAdvisory, .tsunamiWatch, .sneakerWave, .beachHazards,
            .coastalFloodWarning, .highSurfWarning, .hurricaneForceWind, .storm, .gale, .highWind, .bar, .ripCurrent,
            .coastalFloodAdvisory, .highSurfAdvisory, .coastalFloodWatch, .coastalFloodStatement,
        ])
        // Saved raw values must not shift.
        #expect(BeachWarning.Kind.gale.rawValue == 9 && BeachWarning.Kind.bar.rawValue == 10 && BeachWarning.Kind.coastalFloodStatement.rawValue == 15)
        #expect(w[0].title == "Sneaker waves (Beach Hazards Statement)")
        #expect(w[4].title == "Yaquina Bay bar")
        #expect(w[4].detail == "Restricted – ALL recreational")
    }

    @Test func tsunamiOutranksEverything() {
        let w = WarningRanker.warnings(alerts: [alert("Beach Hazards Statement", "sneaker"), alert("Tsunami Advisory")], bar: nil, now: now)
        #expect(w.first?.kind == .tsunamiAdvisory)
    }

    @Test func endedAlertsDropped() {
        let w = WarningRanker.warnings(alerts: [alert("Gale Warning", ends: "2026-11-22T16:00:00-08:00")], bar: nil, now: now)
        #expect(w.isEmpty)
    }

    @Test func duplicatesCollapsedPerKind() {
        let w = WarningRanker.warnings(alerts: [alert("Gale Warning", "a"), alert("Gale Warning", "b", onset: "2026-11-23T12:00:00-08:00")], bar: nil, now: now)
        #expect(w.count == 1)
        #expect(w[0].start == DateParsing.iso8601("2026-11-22T12:00:00-08:00"))
    }
}

@Suite struct SnapshotTests {
    @Test func warningsHideMinusTide() {
        var snap = StationSnapshot(station: southbeach)
        let now = utc("2027-06-01 00:00")
        let opp = MinusTideOpportunity(lowTime: now + 86400, lowHeight: -2.3, belowStart: now + 80000, belowEnd: now + 90000, daylightStart: now + 85000, daylightEnd: now + 90000)
        snap.tide = .init(fetchedAt: now, events: [], curve: TideCurve(points: []), minusTides: [opp], minusTideSearchEnd: now + 92 * 86400)
        #expect(snap.display(at: now).showMinusTide)
        #expect(snap.display(at: now).minusTide == opp)

        snap.warnings = .init(fetchedAt: now, items: [BeachWarning(id: "x", kind: .sneakerWave, title: "Sneaker", end: now + 3600)], bar: nil)
        #expect(!snap.display(at: now).showMinusTide)
        // After the warning ends, the minus tide comes back
        #expect(snap.display(at: now + 7200).showMinusTide)
    }

    @Test func storeRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = SharedStore(directory: dir)
        store.saveFavorites([Favorite(station: southbeach, overrides: .init(waveBuoyID: "46050"))])
        #expect(store.favorites().first?.overrides.waveBuoyID == "46050")
        var snap = StationSnapshot(station: southbeach)
        snap.errors["buoy"] = "x"
        store.save(snap)
        #expect(store.snapshot(for: southbeach.id)?.errors["buoy"] == "x")
        try? FileManager.default.removeItem(at: dir)
    }
}

@Suite struct AppDetailTests {
    @Test func zoneForecastPeriods() throws {
        let f = try NWSParser.zoneForecast(try fixture("forecast_PZZ253.json"), zone: "PZZ253")
        #expect(f.zone == "PZZ253")
        #expect(f.updated != nil)
        #expect(f.periods.count == 10)
        #expect(f.periods[0].name == "Today")
        #expect(f.periods[0].text.hasPrefix("SE wind 15 to 20 kt"))
    }

    @Test func alertsKeepInstructionAndAllEvents() throws {
        let alerts = try NWSParser.alerts(try fixture("alerts_PZZ252.json"))
        #expect(Set(alerts.map(\.event)) == ["Gale Warning", "Small Craft Advisory"])
        #expect(alerts.first { $0.event == "Gale Warning" }?.instruction?.hasPrefix("A Gale Warning means") == true)
    }

    @Test func buoyLinesLabeledInFeet() throws {
        let obs = NDBCParser.observations(String(decoding: try fixture("46050.txt"), as: UTF8.self), stationID: "46050")
        let lines = BuoyFields.lines(obs)
        let wvht = try #require(lines.first { $0.code == "WVHT" })
        #expect(wvht.label == "Wave Height")
        #expect(wvht.unit == "ft")
        #expect(lines.first?.code == "WVHT")
        // No raw-code fallbacks for the standard .txt columns.
        #expect(lines.allSatisfy { $0.label != $0.code })
    }

    @Test func runUpIndex() throws {
        #expect(abs(RunUpIndex(heightFeet: 6, period: 17)!.value - 41.64) < 0.01)
        #expect(abs(RunUpIndex(heightFeet: 3, period: 20)!.value - 34.64) < 0.01)
        #expect(RunUpIndex(heightFeet: 0, period: 12) == nil)
        #expect(RunUpIndex(heightFeet: 4, period: nil) == nil)
        // Long, small swell outranks short, choppy seas of twice the height.
        #expect(RunUpIndex(heightFeet: 3, period: 20)!.value > RunUpIndex(heightFeet: 6, period: 9)!.value)

        let met = NDBCParser.observations(String(decoding: try fixture("46050.txt"), as: UTF8.self), stationID: "46050")
        let spec = NDBCParser.observations(String(decoding: try fixture("46050.spec"), as: UTF8.self), stationID: "46050")
        let obs = met.merging(spec)
        #expect(obs.swellRunUpIndex != nil)
        // 12.8 ft at 13 s
        #expect(abs(try #require(obs.seaRunUpIndex).value - 13 * 12.795.squareRoot()) < 0.05)
    }

    @Test func alertLinkUsesZone() {
        #expect(Links.alerts(zone: "pzz252")?.absoluteString
                == "https://marine.weather.gov/showsigwx.php?warnzone=PZZ252&warncounty=marine")
    }
}

@Suite struct RunUpLogTests {
    func snapshot(now: Date, sneaker: Bool, waveTime: Date) -> StationSnapshot {
        var s = StationSnapshot(station: TideStation(id: "9435380", name: "Southbeach, Yaquina", state: "OR", latitude: 44.6, longitude: -124.0, isReference: true))
        let buoy = BuoyStation(id: "46097", name: "46097", latitude: 0, longitude: 0, type: "buoy")
        let spec = BuoyStation(id: "46050", name: "Stonewall Bank", latitude: 0, longitude: 0, type: "buoy")
        let waves = BuoyObservations(stationID: "46097", latest: [:], wavePair: .init(heightMeters: 3.3, dominantPeriod: 9, time: waveTime))
        let swell = BuoyObservations(stationID: "46050", latest: ["SwH": .init(value: 2.9, time: waveTime), "SwP": .init(value: 10, time: waveTime)], wavePair: nil)
        s.buoy = .init(fetchedAt: now, waveStation: buoy, waveDistanceNM: 11, windStation: buoy, windDistanceNM: 11, waves: waves, wind: waves,
                       swellStation: spec, swellDistanceNM: 20, swell: swell)
        let alert = NWSAlert(id: "a", event: sneaker ? "Beach Hazards Statement" : "Gale Warning", headline: "", nwsHeadline: nil,
                             description: sneaker ? "Sneaker waves possible" : "", severity: "Moderate", onset: now - 3600, ends: now + 3600, zones: [])
        s.warnings = .init(fetchedAt: now, items: WarningRanker.warnings(alerts: [alert], bar: nil, now: now), bar: nil, alerts: [alert])
        return s
    }

    @Test func entryAndCSV() {
        let now = utc("2026-12-01 18:00")
        let e = RunUpLogEntry(snapshot: snapshot(now: now, sneaker: true, waveTime: now - 1200), now: now)
        #expect(e.nwsSneaker == true)
        #expect(e.swellBuoy == "46050")
        #expect(abs(e.swell!.value - 10 * Units.feet(fromMeters: 2.9).squareRoot()) < 0.01)
        let fields = RunUpLogEntry.csvFields(e.csvRow)
        #expect(fields.count == RunUpLogEntry.csvHeader.split(separator: ",").count)
        #expect(fields[1] == "Southbeach, Yaquina, OR")
        #expect(fields[13] == "yes")
        #expect(fields[14] == "Beach Hazards Statement")
    }

    /// An alert issued ahead of time counts only from its start to its end (session 13).
    @Test func countsAlertsOnlyWhileInEffect() {
        let issued = utc("2026-12-01 15:00"), start = utc("2026-12-02 04:00"), end = utc("2026-12-02 22:00")
        var s = snapshot(now: issued, sneaker: false, waveTime: issued - 600)
        let alert = NWSAlert(id: "b", event: "Beach Hazards Statement", headline: "", nwsHeadline: nil,
                             description: "Sneaker waves possible", severity: "Moderate", onset: start, ends: end, zones: [])
        s.warnings = .init(fetchedAt: issued, items: WarningRanker.warnings(alerts: [alert], bar: nil, now: issued), bar: nil, alerts: [alert])
        let before = RunUpLogEntry(snapshot: s, now: issued)
        #expect(before.nwsSneaker == false)
        #expect(before.nwsAlerts.isEmpty)
        let during = RunUpLogEntry(snapshot: s, now: start + 60)
        #expect(during.nwsSneaker == true)
        #expect(during.nwsAlerts == ["Beach Hazards Statement"])
        let after = RunUpLogEntry(snapshot: s, now: end)
        #expect(after.nwsSneaker == false)
        #expect(after.nwsAlerts.isEmpty)
    }

    @Test func appendsOnlyWhenSomethingChanges() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = SharedStore(directory: dir)
        let t0 = utc("2026-12-01 18:00")
        #expect(store.appendRunUpLog(snapshot(now: t0, sneaker: false, waveTime: t0 - 600), now: t0))
        // Same observations 15 min later (e.g. the widget refreshing too): no new row.
        #expect(!store.appendRunUpLog(snapshot(now: t0 + 900, sneaker: false, waveTime: t0 - 600), now: t0 + 900))
        // Alert changes: new row.
        #expect(store.appendRunUpLog(snapshot(now: t0 + 1200, sneaker: true, waveTime: t0 - 600), now: t0 + 1200))
        // New buoy observation: new row.
        #expect(store.appendRunUpLog(snapshot(now: t0 + 2400, sneaker: true, waveTime: t0 + 1800), now: t0 + 2400))
        let rows = store.runUpLogRows(for: "9435380")
        #expect(rows.count == 3)
        #expect(rows.map { $0["nws_sneaker_alert"] } == ["no", "yes", "yes"])
        #expect(rows[0]["station"] == "Southbeach, Yaquina, OR")
        let text = try String(contentsOf: store.runUpLogURL(for: "9435380"), encoding: .utf8)
        #expect(text.hasPrefix(RunUpLogEntry.csvHeader + "\n"))
    }
}

@Suite struct LocationTests {
    func beach(_ lat: Double, _ lon: Double) throws -> Coast.Beach { try #require(Coast.shared.nearestBeach(latitude: lat, longitude: lon)) }

    @Test(arguments: [
        // name, point, expected beach longitude/latitude window, max nm
        ("Newport", 44.637, -124.053, 44.5...44.8, -124.12 ... -124.03, 3.0),
        ("Corvallis", 44.565, -123.262, 44.2...44.9, -124.15 ... -124.0, 45),
        ("Lincoln City", 44.958, -124.018, 44.8...45.1, -124.1 ... -123.98, 3),
        ("Astoria", 46.188, -123.831, 45.9...46.4, -124.1 ... -123.7, 12),
        ("Eugene", 44.052, -123.087, 43.7...44.5, -124.25 ... -124.05, 60),
        ("Portland", 45.515, -122.678, 45.2...46.3, -124.05 ... -123.8, 65),
        ("Toledo (on the tidal Yaquina River)", 44.617, -123.937, 44.5...44.8, -124.12 ... -124.0, 8),
        ("Waldport", 44.424, -124.066, 44.3...44.5, -124.12 ... -124.05, 3),
        ("Seattle", 47.606, -122.332, 47.4...47.8, -122.6 ... -122.3, 4),
        ("Honolulu", 21.307, -157.858, 21.2...21.4, -157.95 ... -157.8, 3),
        ("Adak (near the dateline)", 51.88, -176.65, 51.7...52.1, -177.0 ... -176.3, 15),
    ]) func nearestBeach(_ name: String, _ lat: Double, _ lon: Double, _ lats: ClosedRange<Double>, _ lons: ClosedRange<Double>, _ maxNM: Double) throws {
        let b = try beach(lat, lon)
        print(name, b)
        #expect(lats.contains(b.latitude) && lons.contains(b.longitude) && b.distanceNM <= maxNM, "\(name) \(b)")
    }

    @Test func inlandLakeShoreIsNotABeach() throws {
        // Chicago is on Lake Michigan; the nearest ocean is hundreds of miles away.
        #expect(try beach(41.88, -87.63).distanceNM > 400)
    }

    @Test func pointInWaterIsItsOwnBeach() throws {
        #expect(try beach(44.6, -124.2) == Coast.Beach(latitude: 44.6, longitude: -124.2, distanceNM: 0))
    }

    @Test func prefersNearbyReferenceStation() {
        let uscg = TideStation(id: "9435385", name: "Yaquina USCG", state: "OR", latitude: 44.6267, longitude: -124.055, isReference: false)
        let far = TideStation(id: "far", name: "Far", state: "OR", latitude: 45.0, longitude: -124.0, isReference: true)
        #expect([uscg, southbeach, far].best(forLatitude: 44.64, longitude: -124.06)?.id == "9435380")
        #expect([uscg, far].best(forLatitude: 44.64, longitude: -124.06)?.id == "9435385")
        #expect([far].best(forLatitude: 20, longitude: 0) == nil)
    }

    @Test func oldFavoritesAndSnapshotsStillDecode() throws {
        let json = #"[{"station":{"id":"9435380","name":"Southbeach","state":"OR","latitude":44.6,"longitude":-124,"isReference":true},"overrides":{}}]"#
        let f = try #require(try JSONDecoder().decode([Favorite].self, from: Data(json.utf8)).first)
        #expect(f.id == "9435380" && f.place == nil && f.latitude == 44.6)
        let snap = try JSONDecoder().decode(StationSnapshot.self, from: Data(#"{"station":{"id":"9435380","name":"Southbeach","state":"OR","latitude":44.6,"longitude":-124,"isReference":true},"errors":{}}"#.utf8))
        #expect(snap.key == "9435380")
    }

    @Test func placeKeysSnapshotAndLog() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = SharedStore(directory: dir)
        store.save(StationSnapshot(station: southbeach, place: Place(id: "A", name: "Nye Beach", latitude: 44.64, longitude: -124.06)))
        #expect(store.snapshot(for: "A")?.display(at: .now).stationName == "Nye Beach")
        #expect(store.snapshot(for: "9435380") == nil)
    }
}

@Suite struct DiagnosticLogTests {
    @Test func refreshLine() {
        #expect(SnapshotLoader.logLine("Lincoln City, OR", fetched: ["tide", "forecast"], errors: ["forecast": "HTTP 503"], seconds: 2.84)
                == "Refresh Lincoln City, OR: tide, forecast in 2.8 s; failed: forecast (HTTP 503)")
        #expect(SnapshotLoader.logLine("Southbeach", fetched: [], errors: ["buoy": "old"], seconds: 0) == "Refresh Southbeach: nothing due in 0.0 s")
    }

    @Test func locationLabels() {
        let favs = ["A", "B"].map { Favorite(station: southbeach, place: Place(id: $0, name: "Mom's house", latitude: 44.6, longitude: -124.0)) }
        #expect(DiagnosticLog.label(for: "B", in: favs) == "Location 2")
        #expect(DiagnosticLog.label(for: "Z", in: favs) == "a location not in the saved list")
    }

    /// 1.0.1: the shared file's name starts with the local date and time.
    @Test func exportNameHasDateAndTime() throws {
        let la = TimeZone(identifier: "America/Los_Angeles")!
        let d = try #require(DateParsing.components(2026, 12, 12, 13, 44, 0, la))
        #expect(DiagnosticLog.exportName(at: d, timeZone: la) == "20261212_1344 Beach and Sea diagnostic log.txt")
        let morning = try #require(DateParsing.components(2027, 1, 5, 7, 3, 0, la))
        #expect(DiagnosticLog.exportName(at: morning, timeZone: la) == "20270105_0703 Beach and Sea diagnostic log.txt")
    }
}

@Suite struct LocationAlertsTests {
    @Test func pauseOffAndResume() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let suite = "test.\(UUID().uuidString)"
        defer { UserDefaults().removePersistentDomain(forName: suite) }
        let store = SharedStore(directory: dir, defaultsSuite: suite)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let id = "A"
        #expect(store.locationAlerts(for: id, now: now) == .on)
        store.setLocationAlerts(.paused(until: now + 86_400), for: id)
        #expect(store.locationAlerts(for: id, now: now) == .paused(until: now + 86_400))
        #expect(store.locationAlerts(for: id, now: now + 86_401) == .on)
        store.setLocationAlerts(.off, for: id)
        #expect(store.locationAlerts(for: id, now: now + 999_999) == .off)
        store.setLocationAlerts(.on, for: id)
        #expect(store.locationAlerts(for: id, now: now) == .on)
    }
}

/// Session 13: the wind buoy should report gusts as well as wind speed.
@Suite struct WindBuoyTests {
    @Test func windReport() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let fresh = BuoyReading(value: 15, time: now - 1800), old = BuoyReading(value: 15, time: now - 86400)
        #expect(SnapshotLoader.windReport(BuoyObservations(stationID: "a", latest: ["WSPD": fresh, "GST": fresh], wavePair: nil), now: now) == .both)
        #expect(SnapshotLoader.windReport(BuoyObservations(stationID: "b", latest: ["WSPD": fresh], wavePair: nil), now: now) == .either)
        #expect(SnapshotLoader.windReport(BuoyObservations(stationID: "c", latest: ["WSPD": fresh, "GST": old], wavePair: nil), now: now) == .either)
        #expect(SnapshotLoader.windReport(BuoyObservations(stationID: "d", latest: [:], wavePair: nil), now: now) == .none)
    }
}

/// Session 13: Oregon place names marked with their pronunciation for read aloud and VoiceOver.
@Suite struct PronunciationTests {
    @Test func marksWholeNamesOnly() {
        let t = "Sneaker waves near YAQUINA BAY and Depoe Bay. La Grande, Grande Ronde, Yaquinas."
        let found = Pronunciation.marks(in: t).map { (String(t[$0.range]), $0.ipa) }
        #expect(found.map(\.0) == ["YAQUINA", "Depoe", "Grande"])
        #expect(found[0].1 == "jəˈkwɪnə")
        #expect(Pronunciation.marks(in: "Depoe Bay.").map { String("Depoe Bay."[$0.range]) } == ["Depoe"])
        #expect(Pronunciation.table.allSatisfy { !$0.ipa.contains("ː") && !$0.ipa.contains("ˌ") })
    }
}

/// Session 13: the user's spoken-text rules.
@Suite struct SpokenRulesTests {
    @Test func rules() {
        #expect(Speech.spokenAbbreviations("Sun Night") == "Sunday night")
        #expect(Speech.spokenAbbreviations("SAT.") == "Saturday.")
        #expect(Speech.spokenAbbreviations("Sun and clouds") == "Sun and clouds")
        #expect(Speech.spokenAbbreviations("* WHAT...Sneaker waves possible.") == "What? Sneaker waves possible.")
        #expect(Speech.spokenAbbreviations("* WHERE...Coast.") == "Where? Coast.")
        #expect(Speech.spokenAbbreviations("CAPE FOULWEATHER to Florence") == "CAPE Foul weather to Florence")
        #expect(Speech.spokenAbbreviations("Southbeach, OR") == "Southbeach, Oregon")
        #expect(Speech.spokenAbbreviations("Depoe Bay OR") == "Depoe Bay Oregon")
        #expect(Speech.spokenAbbreviations("WINDS 10 OR 15 KT") == "WINDS 10 OR 15 knots")
        #expect(Speech.spokenAbbreviations("rain or snow") == "rain or snow")
        #expect(Speech.spokenAbbreviations("OOI Newport Shelf") == "O O I Newport Shelf")
    }
}

/// Code review, session 13: an NWS update (new id, same alert) must not notify again.
@Suite struct NotificationKeyTests {
    #if !os(tvOS)
    @Test func sameAlertAcrossUpdates() {
        let onset = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(AlertNotifier.key("Gale Warning", onset) == AlertNotifier.key("Gale Warning", onset))
        #expect(AlertNotifier.key("Gale Warning", onset) != AlertNotifier.key("Gale Warning", onset + 86400))
        #expect(AlertNotifier.key("Gale Warning", onset) != AlertNotifier.key("Storm Warning", onset))
        #expect(AlertNotifier.key("Gale Warning", onset).hasPrefix("v3|"))
    }
    #endif

    @Test func deadline() async {
        let fast = await SnapshotLoader.within(1) { 5 }
        #expect(fast == .some(5))
        let slow: Int?? = await SnapshotLoader.within(0.1) { try? await Task.sleep(for: .seconds(5)); return 1 }
        #expect(slow == .none)
    }
}
