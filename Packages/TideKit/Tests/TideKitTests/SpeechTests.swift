import Foundation
import Testing
@testable import TideKit

/// A fixed scene in Pacific time: Thursday Nov 26, 2026 at noon.
private enum Scene {
    static let tz = TimeZone(identifier: "America/Los_Angeles")!
    static let speech = Speech(locale: Locale(identifier: "en_US"), timeZone: tz)
    static func time(_ day: Int, _ h: Int, _ m: Int) -> Date {
        var c = DateComponents(year: 2026, month: 11, day: day, hour: h, minute: m)
        c.timeZone = tz
        return Calendar(identifier: .gregorian).date(from: c)!
    }
    static let now = time(26, 12, 0)

    static func snapshot(warnings: [BeachWarning], waveAge: TimeInterval = 38 * 60, minusTide: Bool = false) -> StationSnapshot {
        let st = TideStation(id: "9435380", name: "Southbeach", state: "OR", latitude: 44.625, longitude: -124.045, isReference: true)
        var s = StationSnapshot(station: st)
        let events = [
            TideEvent(time: time(26, 7, 0), height: 6.8, kind: .high),
            TideEvent(time: time(26, 13, 7), height: 2.8, kind: .low),
            TideEvent(time: time(26, 19, 19), height: 9.2, kind: .high),
            TideEvent(time: time(27, 1, 31), height: -0.5, kind: .low),
        ]
        let minus = minusTide ? [MinusTideOpportunity(lowTime: time(30, 7, 12), lowHeight: -2.3, belowStart: time(30, 6, 30), belowEnd: time(30, 8, 0),
                                                      daylightStart: time(30, 7, 0), daylightEnd: time(30, 8, 0))] : []
        s.tide = .init(fetchedAt: now, events: events, curve: TideCurve(events: events), minusTides: minus, minusTideSearchEnd: now + 92 * 86400)
        let t = now - waveAge
        let obs = BuoyObservations(stationID: "46050", latest: [
            "WVHT": .init(value: 1.9, time: t), "DPD": .init(value: 9, time: t),
            "WDIR": .init(value: 315, time: t), "WSPD": .init(value: 7.7, time: t), "GST": .init(value: 11.3, time: t),
        ], wavePair: .init(heightMeters: 1.9, dominantPeriod: 9, time: t))
        let buoy = BuoyStation(id: "46050", name: "Stonewall Bank", latitude: 44.679, longitude: -124.535, type: "buoy")
        s.buoy = .init(fetchedAt: now, waveStation: buoy, waveDistanceNM: 21, windStation: buoy, windDistanceNM: 21, waves: obs, wind: obs)
        s.warnings = .init(fetchedAt: now, items: warnings, bar: nil)
        return s
    }

    static let threeWarnings = [
        BeachWarning(id: "1", kind: .sneakerWave, title: "Sneaker waves (Beach Hazards Statement)", start: now - 3600, end: time(27, 14, 55)),
        BeachWarning(id: "2", kind: .gale, title: "Gale Warning", start: time(26, 17, 0), end: time(27, 11, 0)),
        BeachWarning(id: "3", kind: .bar, title: "Yaquina Bay bar", detail: "Restricted – ALL recreational", start: now - 1800),
    ]
}

@Suite struct SpeechTests {
    @Test func fullSummary() {
        let d = Scene.snapshot(warnings: Scene.threeWarnings).display(at: Scene.now)
        #expect(Scene.speech.summary(d) == """
            Southbeach. Sneaker waves, from a Beach Hazards Statement, until tomorrow at 2:55 PM. \
            Gale Warning from 5:00 PM until tomorrow at 11:00 AM. Yaquina Bay bar restricted, all recreational. \
            Seas rough: waves 6.2 feet every 9 seconds. Sneaker-wave run-up index, experimental, from the whole sea: 22. \
            Dominant wave period divided by wave height ratio, 1.44, rough. \
            Wind from the northwest at 15 knots, gusting 22. \
            Tide 3.1 feet and falling. Low tide 2.8 feet at 1:07 PM. High tide 9.2 feet at 7:19 PM. \
            Buoy readings updated 38 minutes ago.
            """)
    }

    /// The user's rule: read every alert, including ones the widgets don't show, so nobody has to
    /// open the app to hear them.
    @Test func briefSummaryReadsEveryAlert() {
        let d = Scene.snapshot(warnings: Scene.threeWarnings).display(at: Scene.now)
        #expect(Scene.speech.summary(d, length: .brief) == """
            Southbeach. Sneaker waves, from a Beach Hazards Statement, until tomorrow at 2:55 PM. \
            Gale Warning from 5:00 PM until tomorrow at 11:00 AM. Yaquina Bay bar restricted, all recreational. \
            Seas rough: waves 6.2 feet every 9 seconds. Sneaker-wave run-up index, experimental, from the whole sea: 22. \
            Dominant wave period divided by wave height ratio, 1.44, rough. \
            Wind from the northwest at 15 knots, gusting 22. \
            Tide 3.1 feet and falling. Low tide 2.8 feet at 1:07 PM.
            """)
    }

    @Test func staleDataIsAlwaysSpoken() {
        let d = Scene.snapshot(warnings: [], waveAge: 4 * 3600).display(at: Scene.now)
        let brief = Scene.speech.summary(d, length: .brief)
        #expect(brief.hasSuffix("Buoy readings are 4 hours old and may be out of date."))
        #expect(Scene.speech.summary(d).hasSuffix("Buoy readings are 4 hours old and may be out of date."))
    }

    @Test func noWarningsMentionsMinusTideAndBoat() {
        let d = Scene.snapshot(warnings: [], minusTide: true).display(at: Scene.now)
        let s = Scene.speech.summary(d, boat: Boat.Preset.cruiser.boat)
        #expect(s.hasPrefix("Southbeach. No beach warnings. Seas rough"))
        #expect(s.contains("Next daylight minus tide: minus 2.3 feet on Monday at 7:12 AM."))
        // Largest wave 1.86 × 6.2 ft ≈ 11.6 ft = 39% of 30 ft → caution.
        #expect(s.contains("For your 30 ft cruiser: caution, largest waves about 11.6 feet."))
        // Warnings take the minus tide's place, as on the widgets.
        let warned = Scene.snapshot(warnings: Scene.threeWarnings, minusTide: true).display(at: Scene.now)
        #expect(!Scene.speech.summary(warned).contains("minus tide"))
    }

    @Test func missingDataIsSaidPlainly() {
        var snap = Scene.snapshot(warnings: [])
        snap.buoy = nil
        snap.tide = nil
        let s = Scene.speech.summary(snap.display(at: Scene.now))
        #expect(s == "Southbeach. No beach warnings. No wave data. No tide data.")
    }

    @Test func numbersAndTimes() {
        let sp = Scene.speech
        #expect(sp.feet(6.24) == "6.2 feet")
        #expect(sp.feet(6.0) == "6 feet")
        #expect(sp.feet(1.0) == "1 foot")
        #expect(sp.feet(-0.46) == "minus 0.5 feet")
        #expect(sp.feet(-0.04) == "0 feet")
        #expect(sp.at(Scene.time(26, 15, 14), now: Scene.now) == "at 3:14 PM")
        #expect(sp.at(Scene.time(27, 3, 0), now: Scene.now) == "tomorrow at 3:00 AM")
        #expect(sp.at(Scene.time(29, 9, 30), now: Scene.now) == "on Sunday at 9:30 AM")
        #expect(sp.at(Scene.time(26, 9, 30) + 14 * 86400, now: Scene.now) == "on December 10 at 9:30 AM")
    }

    @Test func dataAge() {
        let sp = Scene.speech, now = Scene.now
        #expect(sp.updated(now - 30, now: now) == "updated just now")
        #expect(sp.updated(now - 38 * 60, now: now) == "updated 38 minutes ago")
        #expect(sp.updated(now - 95 * 60, now: now) == "updated 2 hours ago")
        #expect(sp.updated(now - 3 * 86400, now: now) == "updated 3 days ago")
        #expect(sp.updated(nil, now: now) == "no data")
    }

    @Test func termsAndCompass() {
        #expect(Speech.term("WVHT") == "wave height")
        #expect(Speech.term("DPD") == "dominant wave period")
        #expect(Speech.term("DPD÷WVHT") == "dominant wave period divided by wave height")
        #expect(Speech.term("≤−2") == "2 feet below low water or lower")
        #expect(Speech.term("DEWP") == "dew point")
        #expect(Speech.term("XYZ") == "XYZ")
        // Every field the app shows has plain words.
        for f in BuoyFields.all { #expect(Speech.terms[f.code] != nil, "\(f.code)") }
        #expect(Speech.compass(315) == "northwest")
        #expect(Speech.compass(200) == "south-southwest")
        #expect(Speech.compass(359) == "north")
    }

    @Test func calmWindAndNoGust() {
        var snap = Scene.snapshot(warnings: [])
        let t = Scene.now - 600
        snap.buoy?.wind = BuoyObservations(stationID: "X", latest: ["WSPD": .init(value: 4, time: t), "WDIR": .init(value: 90, time: t)], wavePair: nil)
        #expect(Scene.speech.summary(snap.display(at: Scene.now)).contains("Wind from the east at 8 knots."))
        snap.buoy?.wind = BuoyObservations(stationID: "X", latest: ["WSPD": .init(value: 0, time: t)], wavePair: nil)
        #expect(Scene.speech.summary(snap.display(at: Scene.now)).contains("Wind calm."))
    }
}

@Suite struct VoiceOverTextTests {
    let sp = Scene.speech
    let now = Scene.now

    /// The snapshot plus an app-only Small Craft Advisory, 24 h of history and a forecast.
    func richDisplay(waveAge: TimeInterval = 38 * 60) -> StationSnapshot.Display {
        var s = Scene.snapshot(warnings: Scene.threeWarnings, waveAge: waveAge)
        s.sources = .init(resolvedAt: now, marineZone: "PZZ253", shoreZone: "ORZ103")
        s.warnings?.alerts = [
            NWSAlert(id: "sca", event: "Small Craft Advisory", headline: "", nwsHeadline: nil, description: "", severity: "Minor",
                     onset: now - 3600, ends: Scene.time(26, 22, 0), zones: ["PZZ253"]),
        ]
        func hist(_ f: (Double) -> Double) -> [BuoyReading] {
            stride(from: 24.0, through: 0.5, by: -0.5).map { h in BuoyReading(value: f(h), time: now - waveAge - (h - 0.5) * 3600) }
        }
        var obs = s.buoy!.waves!
        obs.history = [
            "WVHT": hist { 1.4 + 0.5 * (1 - $0 / 24) },          // 4.6 → 6.2 ft
            "WSPD": hist { 5.2 + 4 * (1 - $0 / 24) },             // ≈10 → 18 kt
            "ATMP": hist { 13 + 4 * (1 - $0 / 24) },              // ≈55 → 63 °F
        ]
        obs.latest["ATMP"] = .init(value: 16.1, time: now - waveAge)
        obs.latest["WTMP"] = .init(value: 14.4, time: now - waveAge)
        obs.latest["PRES"] = .init(value: 1017, time: now - waveAge)
        obs.latest["PTDY"] = .init(value: -0.6, time: now - waveAge)
        s.buoy?.waves = obs
        s.buoy?.wind = obs
        func span(_ h0: Double, _ h1: Double, _ v: Double) -> SeaForecast.Span { .init(start: now + h0 * 3600, end: now + h1 * 3600, value: v) }
        s.seaForecast = SeaForecast(fetchedAt: now, gridURL: "", latitude: 0, longitude: 0, spans: [
            "waveHeight": [span(0, 12, 2.7), span(12, 24, 3.4)],                       // 11.2 ft from midnight
            "windSpeed": [span(0, 6, 33), span(6, 12, 65), span(12, 24, 40)],          // 35 kt at 6 PM
            "windGust": [span(0, 6, 50), span(6, 12, 74), span(12, 24, 55)],           // 40 kt
            "windDirection": [span(0, 24, 202)],                                        // SSW
            "temperature": [span(0, 12, 12.2), span(12, 24, 15.6)],                    // 54–60 °F
        ])
        return s.display(at: now)
    }

    @Test func titleForm() {
        #expect(Speech.title("Sneaker waves (Beach Hazards Statement)") == "Sneaker waves, from a Beach Hazards Statement")
        #expect(Speech.title("Sneaker waves (High Surf Advisory)") == "Sneaker waves, from a High Surf Advisory")
        #expect(Speech.title("Rip waves (Advisory)") == "Rip waves, from an Advisory")
        #expect(Speech.title("Gale Warning") == "Gale Warning")
    }

    @Test func appOnlyAlertsAreReadToo() {
        let d = richDisplay()
        #expect(d.otherAlerts.map(\.event) == ["Small Craft Advisory"])
        let brief = sp.summary(d, length: .brief)
        #expect(brief.contains("Yaquina Bay bar restricted, all recreational. Small Craft Advisory until 10:00 PM. Seas rough"))
    }

    @Test func alertAndWarningLines() {
        let d = richDisplay()
        #expect(sp.warningLine(d.warnings[0], now: now) == "Sneaker waves, from a Beach Hazards Statement, until tomorrow at 2:55 PM.")
        #expect(sp.warningLine(d.warnings[1], now: now) == "Gale Warning, from 5:00 PM until tomorrow at 11:00 AM.")
        #expect(sp.warningLine(d.warnings[2], now: now) == "Yaquina Bay bar restricted, all recreational.")
        #expect(sp.alertLine(d.otherAlerts[0], now: now) == "Small Craft Advisory, until 10:00 PM.")
    }

    @Test func seaGraphs() {
        let d = richDisplay()
        let boat = Boat.Preset.cruiser.boat
        #expect(sp.graph(.waves, d, boat: boat) == """
            Southbeach waves. Sneaker waves, from a Beach Hazards Statement, until tomorrow at 2:55 PM. \
            Yaquina Bay bar restricted, all recreational. Wave height 6.2 feet, dominant period 9 seconds. \
            Past 24 hours: rose from 4.6 to 6.2 feet. Forecast: up to 11.2 feet tomorrow at 12:00 AM. \
            Dominant wave period divided by wave height ratio, 1.44, rough. \
            For your 30 ft cruiser: caution, largest waves about 11.6 feet.
            """)
        // The Sea widgets no longer show the run-up index (session 12), so the Waves and Sea reports don't say it.
        #expect(!sp.seaWidget(d, boat: boat).contains("run-up"))
        // The small Waves widget shows neither the ratio nor the run-up index, so it doesn't say them.
        #expect(!sp.graph(.waves, d, boat: boat, small: true).contains("ratio"))
        #expect(sp.graph(.wind, d, boat: boat) == """
            Southbeach wind. Gale Warning, from 5:00 PM until tomorrow at 11:00 AM. Small Craft Advisory, until 10:00 PM. \
            From the northwest at 15 knots, gusting 22. Past 24 hours: 10 to 18 knots. \
            Forecast: up to 35 knots, gusting 40, from the south-southwest at 6:00 PM. \
            For your 30 ft cruiser: danger, gusts up to 40 knots at 6:00 PM.
            """)
        #expect(sp.graph(.weather, d, boat: boat) == """
            Southbeach weather. Air temperature 61 degrees. Past 24 hours: 56 to 62 degrees. Forecast: low 54, high 60 degrees. \
            Sea temperature 58 degrees, cold shock: swimming impossible within minutes. Air pressure 1017 hectopascals, falling 0.6 over 3 hours.
            """)
        // An 80 ft yacht reefs from 29 knots and lowers sail from 44.
        var hot = d
        hot.seaForecast?.spans["heatIndex"] = [.init(start: now + 3 * 3600, end: now + 4 * 3600, value: (96 - 32) * 5 / 9)]
        #expect(sp.graph(.weather, hot, boat: boat).contains("Forecast: low 54, high 60 degrees. Heat index: extreme caution, up to 96 degrees at "))
        #expect(sp.graph(.wind, d, boat: Boat.Preset.largeYacht.boat).hasSuffix("For your 80 ft large sailing yacht: reef, gusts up to 40 knots at 6:00 PM."))
        #expect(sp.graph(.weather, d, boat: boat, airOnly: true) == """
            Southbeach air temperature 61 degrees. Past 24 hours: 56 to 62 degrees. Forecast: low 54, high 60 degrees.
            """)
        #expect(sp.graph(.weather, d, boat: boat).hasSuffix("Sea temperature 58 degrees, cold shock: swimming impossible within minutes. Air pressure 1017 hectopascals, falling 0.6 over 3 hours."))
        #expect(sp.seaWidget(d, boat: nil).hasPrefix("Southbeach sea conditions. Wave height 6.2 feet"))
    }

    @Test func staleGraphAndNote() {
        let d = richDisplay(waveAge: 4 * 3600)
        #expect(sp.graph(.waves, d, boat: nil).hasSuffix("Wave readings are 4 hours old and may be out of date."))
        #expect(sp.staleNote(d) == "Note: buoy readings for Southbeach are 4 hours old.")
        #expect(sp.staleNote(richDisplay()) == nil)
    }

    @Test func tideChartAndListRow() {
        let d = richDisplay()
        #expect(sp.tideChart(d) == """
            Tide chart, 24 hours ago to 24 hours ahead. Now 3.1 feet and falling. \
            Low 2.8 feet at 1:07 PM, high 9.2 feet at 7:19 PM, low minus 0.5 feet tomorrow at 1:31 AM. \
            Sneaker-wave run-up index, experimental, from the whole sea: 22.
            """)
        #expect(sp.listRow(d) == "Southbeach. Rough seas. Tide 3.1 feet, falling. Sneaker waves warning. 3 more alerts.")
    }

    @Test func readingsInLongForm() {
        #expect(Speech.reading("WVHT", value: "6.2", unit: "ft") == "Wave height, 6.2 feet")
        #expect(Speech.reading("DPD", value: "9", unit: "s") == "Dominant wave period, 9 seconds")
        #expect(Speech.reading("PTDY", value: "-0.02", unit: "inHg") == "Pressure change over 3 hours, minus 0.02 inches of mercury")
        #expect(Speech.reading("WDIR", value: "NW 315", unit: "°T") == "Wind direction, northwest 315 degrees true")
        #expect(sp.ratio(SeaState(waveHeightFeet: 6.2, dominantPeriod: 9)) == "Dominant wave period divided by wave height ratio, 1.45, rough.")
        #expect(sp.ratio(SeaState(waveHeightFeet: 3, dominantPeriod: 12)) == "Dominant wave period divided by wave height ratio, 4, not rough.")
    }

    // MARK: Session 7: run-up index, forecast ratio, feels like, rain, fog, thunder

    /// Hourly swell readings rising from 10 s to 16 s, 4.5 to 5.5 ft.
    private func swellDisplay(swell: Bool = true) -> StationSnapshot.Display {
        var s = Scene.snapshot(warnings: [])
        var obs = s.buoy!.waves!
        var hist: [String: [BuoyReading]] = [:]
        for h in stride(from: 24.0, through: 0, by: -1) {
            let t = Scene.now - h * 3600
            let p = h > 6 ? 10.0 : 16.0, ht = h > 6 ? 4.5 : 5.5
            if swell {
                hist["SwH", default: []].append(.init(value: ht / 3.28084, time: t))
                hist["SwP", default: []].append(.init(value: p, time: t))
            }
            hist["WVHT", default: []].append(.init(value: (ht + 1) / 3.28084, time: t))
            hist["DPD", default: []].append(.init(value: p, time: t))
        }
        obs.history = hist
        s.buoy!.waves = obs
        s.buoy!.swell = swell ? obs : nil
        return s.display(at: Scene.now)
    }

    @Test func runUpFromSwellThenWholeSea() {
        // 16 s × √5.5 ft ≈ 38 for the last 6 hours, 10 s × √4.5 ft ≈ 21 before that.
        let d = swellDisplay()
        let r = try! #require(d.runUp)
        #expect(r.source == .swell)
        #expect(Scene.speech.runUp(d) == "Sneaker-wave run-up index, experimental, from swell: 38, about the same as 6 hours ago")
        var earlier = d
        earlier.date = Scene.now - 3600   // latest is then 1 h ago (38); 6 h before that it was 21
        #expect(Scene.speech.runUp(earlier) == "Sneaker-wave run-up index, experimental, from swell: 38, up from 21 in the last 6 hours")
        let sea = swellDisplay(swell: false)
        #expect(sea.runUp?.source == .sea)
        #expect(Scene.speech.runUp(sea)?.contains("from the whole sea") == true)
    }

    @Test func runUpRiseRule() {
        let base = Scene.now
        let s = RunUpSeries(source: .swell, points: [.init(value: 25, time: base - 6 * 3600), .init(value: 36, time: base)])
        #expect(s.isRising && s.change == 11)
        let flat = RunUpSeries(source: .swell, points: [.init(value: 31, time: base - 6 * 3600), .init(value: 36, time: base)])
        #expect(!flat.isRising && !flat.isFalling)
        let falling = RunUpSeries(source: .sea, points: [.init(value: 86, time: base - 6 * 3600), .init(value: 45, time: base)])
        #expect(falling.isFalling)
    }

    @Test func forecastExtras() {
        var d = richDisplay()
        func span(_ h0: Double, _ h1: Double, _ v: Double) -> SeaForecast.Span { .init(start: now + h0 * 3600, end: now + h1 * 3600, value: v) }
        d.seaForecast?.spans["apparentTemperature"] = [span(0, 14, 13), span(14, 15, 10), span(15, 24, 12)]   // 50°F at 2 AM
        d.seaForecast?.spans["probabilityOfPrecipitation"] = [span(0, 9, 10), span(9, 12, 80), span(12, 24, 30)]
        d.seaForecast?.spans["visibility"] = [span(0, 14, 16000), span(14, 20, 800), span(20, 24, 16000)]
        d.seaForecast?.spans["weather"] = [span(0, 24, 0)]
        d.seaForecast?.spans["probabilityOfThunder"] = [span(0, 24, 12)]
        #expect(sp.weatherForecastExtras(d) == [
            "Feels like as low as 50 degrees tomorrow at 2:00 AM",
            "Chance of rain up to 80 percent at 9:00 PM",
            "Fog, visibility under 1 mile, tomorrow from 2:00 AM to 8:00 AM",
            "Chance of thunder 12 percent",
        ])
        d.seaForecast?.spans["weather"] = [span(14, 20, 1)]
        #expect(sp.weatherForecastExtras(d)[2] == "Fog tomorrow from 2:00 AM to 8:00 AM")
        // Under 20% rain and 10% thunder aren't spoken.
        d.seaForecast?.spans["probabilityOfPrecipitation"] = [span(0, 24, 15)]
        d.seaForecast?.spans["probabilityOfThunder"] = [span(0, 24, 5)]
        #expect(sp.weatherForecastExtras(d).count == 2)
    }

    @Test func forecastRatioLine() {
        var d = richDisplay()
        func span(_ h0: Double, _ h1: Double, _ v: Double) -> SeaForecast.Span { .init(start: now + h0 * 3600, end: now + h1 * 3600, value: v) }
        d.seaForecast?.spans["waveHeight"] = [span(0, 12, 2.0), span(12, 24, 10 / 3.28084)]
        d.seaForecast?.spans["wavePeriod"] = [span(0, 24, 9)]
        #expect(sp.forecastRatio(d) == "Forecast ratio: down to 0.9, rough, tomorrow at 12:00 AM")
    }

    @Test func modelForecastsAndRunUpForecast() throws {
        let csv = """
        time,depth,latitude,longitude,shgt,sper
        UTC,m,degrees_north,degrees_east,meters,seconds
        2026-11-26T21:00:00Z,0.0,44.5,235.5,2.0,14.0
        2026-11-26T22:00:00Z,0.0,44.5,235.5,2.6,17.0
        """
        let rows = try ModelForecastParser.rows(Data(csv.utf8))
        let h = ModelForecastParser.spans(rows, column: "shgt", step: 3600) { $0 }
        #expect(h.map(\.value) == [2.0, 2.6])
        #expect(ModelForecastClient.point(44.68, -124.54) == "%5B(44.68)%5D%5B(235.46)%5D")
        // The swell run-up forecast: 17 s × √(2.6 m = 8.5 ft) ≈ 50, at 2 PM Pacific.
        let d = swellDisplay()
        var withFc = d
        withFc.seaForecast = SeaForecast(fetchedAt: Scene.now, gridURL: "", latitude: 44.68, longitude: -124.54, spans: [
            "ww3SwellHeight": h, "ww3SwellPeriod": ModelForecastParser.spans(rows, column: "sper", step: 3600) { $0 }])
        #expect(sp.runUpForecast(withFc) == "Forecast run-up index: up to 50 at 2:00 PM")
    }

    @Test func tidePoolPlanning() {
        let low = Scene.time(30, 10, 27)
        var m = MinusTideOpportunity(lowTime: low, lowHeight: -2.2, belowStart: low - 3600, belowEnd: low + 3600,
                                     daylightStart: low - 2400, daylightEnd: low + 2400, daylightLowTime: low, daylightLowHeight: -2.2)
        #expect(sp.tidePool(m) == "Ideal tides will be minus 2.2 feet during daylight hours on November 30, 2026 at 10:27 AM.")
        // The lowest point before sunrise: the sentence gives the lowest moment with the sun up instead.
        m.lowTime = low - 3000; m.lowHeight = -2.6; m.daylightLowTime = low - 2400; m.daylightLowHeight = -2.4
        #expect(sp.tidePool(m) == "Ideal tides will be minus 2.4 feet during daylight hours on November 30, 2026 at 9:47 AM.")
        #expect(sp.tidePoolNone() == "No tides of minus 2 feet or lower during daylight within the next 3 months. Maybe consider dock fouling instead.")
    }

    @Test func fogParsedFromWeather() throws {
        let json = """
        {"properties": {"weather": {"values": [
          {"validTime": "2026-11-27T10:00:00+00:00/PT6H", "value": [{"coverage": "areas", "weather": "fog", "intensity": null}]},
          {"validTime": "2026-11-27T16:00:00+00:00/PT2H", "value": [{"coverage": "chance", "weather": "rain", "intensity": "light"}]}
        ]}, "probabilityOfPrecipitation": {"values": [{"validTime": "2026-11-27T10:00:00+00:00/PT6H", "value": 40}]}}}
        """
        let f = try NWSParser.seaForecast(Data(json.utf8), gridURL: "", latitude: 0, longitude: 0, now: now)
        #expect(f.spans["weather"]?.map(\.value) == [1, 0])
        #expect(f.spans["probabilityOfPrecipitation"]?.first?.value == 40)
    }
}

@Suite struct TopicTests {
    @Test func gustLevelsMatchApprovedTable() {
        let table: [(Boat.Preset, [Double])] = [(.dinghy, [11, 17, 22]), (.daysailer, [15, 22, 28]), (.cruiser, [18, 27, 34]),
                                                 (.bluewater, [22, 33, 42]), (.largeYacht, [29, 44, 56])]
        for (p, want) in table { #expect(GustLevel.limits(lengthFeet: p.boat.lengthFeet).map(\.1) == want, "\(p)") }
        let cruiser = Boat.Preset.cruiser.boat
        #expect(GustLevel(gustKnots: 17.4, boat: cruiser) == nil)
        #expect(GustLevel(gustKnots: 18, boat: cruiser) == .reef)
        #expect(GustLevel(gustKnots: 30, boat: cruiser) == .lowerSails)
        #expect(GustLevel(gustKnots: 35, boat: cruiser) == .danger)
    }

    @Test func observedRainAndFog() throws {
        let json = """
        {"features":[
         {"properties":{"timestamp":"2026-11-28T10:55:00+00:00","textDescription":"Light Rain","visibility":{"value":16090},"precipitationLastHour":{"value":null},"presentWeather":[{"weather":"rain"}]}},
         {"properties":{"timestamp":"2026-11-28T09:55:00+00:00","textDescription":"Fog/Mist","visibility":{"value":400},"precipitationLastHour":{"value":null},"presentWeather":[{"weather":"fog_mist"}]}},
         {"properties":{"timestamp":"2026-11-28T11:55:00+00:00","textDescription":"Cloudy","visibility":{"value":16090},"precipitationLastHour":{"value":null},"presentWeather":[]}}
        ]}
        """
        let obs = try NWSParser.observations(Data(json.utf8))
        #expect(obs.map(\.rain) == [false, true, false])
        #expect(obs.map(\.fog) == [true, false, false])
        let w = ObservedWeather(stationID: "KONP", name: "Newport", latitude: 44.58, longitude: -124.06, observations: obs)
        let t0 = obs[0].time
        let rain = w.spans(from: t0 - 86400, to: t0 + 86400) { $0.rain }
        #expect(rain.count == 1 && rain[0].start == t0 + 3600 && rain[0].end == t0 + 7200)
        let stations = [NWSParser.Station(id: "AS531", name: "Yachats", latitude: 44.63, longitude: -124.06),
                        NWSParser.Station(id: "KCVO", name: "Corvallis", latitude: 44.50, longitude: -123.28),
                        NWSParser.Station(id: "KONP", name: "Newport", latitude: 44.58, longitude: -124.06)]
        #expect(NWSParser.nearestAirport(stations, latitude: 44.63, longitude: -124.06)?.id == "KONP")
        #expect(NWSParser.nearestAirport(Array(stations.prefix(2)), latitude: 44.63, longitude: -124.06) == nil)
    }

    @Test func feelsLikeFollowsNWSRules() {
        // NWS wind chill chart: 40°F with 20 mph wind feels like 30°F.
        #expect(abs(FeelsLike.fahrenheit(airF: 40, windKnots: 20 / 1.150779, dewPointF: 30) - 30) < 0.6)
        // Calm (3 mph or less) or above 50°F: the air temperature.
        #expect(FeelsLike.fahrenheit(airF: 40, windKnots: 2, dewPointF: 30) == 40)
        #expect(FeelsLike.fahrenheit(airF: 60, windKnots: 25, dewPointF: 50) == 60)
        // From 80°F: the heat index.
        #expect(FeelsLike.fahrenheit(airF: 95, windKnots: 5, dewPointF: 75) > 100)
    }

    @Test func heatIndexMatchesNWSExamples() {
        // weather.gov/ama/heatindex: 100°F at 55% RH → 124°F; 100°F at 15% → 96°F (±1.3).
        func dew(_ t: Double, _ rh: Double) -> Double {
            let c = (t - 32) * 5 / 9, g = log(rh / 100) + 17.625 * c / (243.04 + c)
            return 243.04 * g / (17.625 - g) * 9 / 5 + 32
        }
        #expect(abs(HeatIndex.fahrenheit(airF: 100, dewPointF: dew(100, 55))! - 124) < 1.5)
        #expect(abs(HeatIndex.fahrenheit(airF: 100, dewPointF: dew(100, 15))! - 96) < 1.5)
        #expect(HeatIndex.fahrenheit(airF: 70, dewPointF: 60) == nil)
        #expect(HeatLevel(heatIndexF: 79) == nil)
        #expect(HeatLevel(heatIndexF: 80) == .caution)
        #expect(HeatLevel(heatIndexF: 103) == .danger)
        #expect(HeatLevel(heatIndexF: 125) == .extremeDanger)
    }

    @Test func seaTempNotes() {
        #expect(SeaTempRisk(seaF: 78) == nil)
        #expect(SeaTempRisk(seaF: 72)?.note == "gasp risk")
        #expect(SeaTempRisk(seaF: 65)?.note == "cold water")
        #expect(SeaTempRisk(seaF: 54)?.note == "cold shock")
        #expect(SeaTempRisk(seaF: 48)?.note == "severe cold shock")
    }

    @Test func alertsByTopic() {
        #expect(SeaGraph.wind.includes(event: "Small Craft Advisory"))
        #expect(!SeaGraph.wind.includes(event: "Small Craft Advisory for Hazardous Seas"))
        #expect(SeaGraph.waves.includes(event: "Hazardous Seas Warning"))
        #expect(SeaGraph.weather.includes(event: "Dense Fog Advisory"))
        for e in ["Winter Storm Warning", "Ice Storm Warning", "Dust Storm Warning", "Wind Chill Advisory", "Extreme Cold Warning"] {
            #expect(SeaGraph.weather.includes(event: e) && !SeaGraph.wind.includes(event: e), "\(e)")
        }
        #expect(SeaGraph.wind.includes(event: "Storm Watch") && SeaGraph.wind.includes(event: "High Wind Watch"))
        #expect(SeaGraph.weather.includes(event: "Special Marine Warning") && SeaGraph.wind.includes(event: "Special Marine Warning"))
        #expect(SeaGraph.allCases.allSatisfy { $0.includes(event: "Tsunami Warning") })
        #expect(SeaGraph.allCases.allSatisfy { $0.warningKinds.contains(.tsunamiWarning) })
    }
}

@Suite struct ClockTests {
    @Test func followsTwentyFourHourSetting() {
        let tz = TimeZone(identifier: "America/Los_Angeles")!
        var c = Locale.Components(locale: Locale(identifier: "en_US"))
        c.hourCycle = .zeroToTwentyThree
        let h24 = Speech(locale: Locale(components: c), timeZone: tz)
        let h12 = Speech(locale: Locale(identifier: "en_US"), timeZone: tz)
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let evening = cal.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 18, minute: 5))!
        let midnight = cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 0, minute: 0))!
        print("CLOCK", h24.clock(evening), "|", h24.clock(midnight), "|", h12.clock(evening), "|", h12.clock(midnight))
        #expect(h24.clock(evening) == "18:05")
        #expect(h24.clock(midnight) == "00:00")
        #expect(h12.clock(evening) == "6:05 PM")
    }
}

@Suite struct NOAATextTests {
    @Test func abbreviationsSpokenInWords() {
        #expect(Speech.spokenNOAA("S wind 25 to 35 kt. Gusts to 45 KT.") == "south wind 25 to 35 knots. Gusts to 45 knots.")
        #expect(Speech.spokenNOAA("out 60 NM. Within 10 nm of shore") == "out 60 nautical miles. Within 10 nautical miles of shore")
        // Words that merely contain the letters are left alone.
        #expect(Speech.spokenNOAA("Kitimat market Knight") == "Kitimat market Knight")
    }
}

@Suite struct AbbreviationTests {
    @Test func appTextInWords() {
        #expect(Speech.spokenAbbreviations("Wave buoy: 46050 · 20 nm") == "Wave buoy: 46050 · 20 nautical miles")
        #expect(Speech.spokenAbbreviations("Observed 11:02 (51m ago)") == "Observed 11:02 (51 minutes ago)")
        #expect(Speech.spokenAbbreviations("(1m ago) 3h ago") == "(1 minute ago) 3 hours ago")
        #expect(Speech.spokenAbbreviations("Wind WSW 250°T, swell 13s W") == "Wind west-southwest 250 degrees true, swell 13 seconds west")
        #expect(Speech.spokenAbbreviations("NWPO3 46050 N/A") .hasPrefix("NWPO3 46050"))
        #expect(Speech.spokenAbbreviations("SW wind 25 to 35 kt") == "southwest wind 25 to 35 knots")
        #expect(Speech.spokenAbbreviations("Swell buoy: 46050 STONEWALL BANK - 20NM West of Newport, OR · 20 nm")
                == "Swell buoy: 46050 STONEWALL BANK - 20 nautical miles West of Newport, Oregon · 20 nautical miles")
        #expect(Speech.spokenAbbreviations("gusts 15KT") == "gusts 15 knots")
    }
}

/// The app's own sentences: full names, no letters (user-approved wording, December 23, 2026).
@Suite struct OwnTextTests {
    @Test func approvedSentences() {
        let nws = "Always check National Weather Service alerts, beach signs"
        #expect(Speech.ownText("Always check National Weather Service (NWS) alerts, beach signs") == nws)
        #expect(Speech.ownText("NWS sneaker-wave alert now: none.") == "National Weather Service sneaker-wave alert now: none.")
        #expect(Speech.ownText("It never replaces an NWS alert") == "It never replaces a National Weather Service alert")
        #expect(Speech.ownText("Unlike the dominant wave period ÷ wave height ratio (DPD÷WVHT), this index")
                == "Unlike the dominant wave period divided by wave height ratio, this index")
        #expect(Speech.ownText("The dominant wave period ÷ wave height ratio (DPD÷WVHT), the") == "The dominant wave period divided by wave height ratio, the")
        #expect(Speech.ownText("(dominant wave period, DPD, in seconds) (wave height, WVHT, in feet)")
                == "(dominant wave period, in seconds) (wave height, in feet)")
        #expect(Speech.ownText("National Data Buoy Center (NDBC) steepness: AVERAGE.") == "National Data Buoy Center steepness: AVERAGE.")
        #expect(Speech.ownText("The International Maritime Organization (IMO) warns") == "The International Maritime Organization warns")
        #expect(Speech.ownText("Forecast peak in the next 24 h: WVHT 9.5 ft at") == "Forecast peak in the next 24 hours: wave height 9.5 feet at")
        #expect(Speech.ownText("the significant wave height (WVHT 6.2 ft), which") == "the significant wave height (6.2 feet), which")
        #expect(Speech.ownText("NOAA Global Forecast System (GFS) pressure (via the Pacific Islands Ocean Observing System, PacIOOS)")
                == "National Oceanic and Atmospheric Administration Global Forecast System pressure (via the Pacific Islands Ocean Observing System)")
    }

    /// NOAA's own text keeps its abbreviations.
    @Test func noaaTextUnchanged() {
        #expect(Speech.spokenAbbreviations("THE NWS HAS ISSUED") == "THE NWS HAS ISSUED")
    }
}

@Suite struct RightNowTests {
    @Test func approvedLines() {
        let d = Scene.snapshot(warnings: Scene.threeWarnings).display(at: Scene.now)
        let r = Scene.speech.rightNow(d)
        #expect(r.seas == "Seas rough: waves 6.2 feet every 9 seconds.")
        #expect(r.tide == "Tide 3.1 feet and falling. Low tide 2.8 feet at 1:07 PM.")
        #expect(r.wind == "Wind from the northwest at 15 knots, gusting 22.")
        #expect(r.seaTemperature == nil || r.seaTemperature!.hasPrefix("Sea temperature "))
    }

}

/// Siri's answer (user-approved wording, session 9).
@Suite struct SiriReportTests {
    @Test func nearestBeachReplacesTheName() {
        let d = Scene.snapshot(warnings: []).display(at: Scene.now)
        let r = Scene.speech.report(d, boat: nil, pick: .nearest(miles: 3.2))
        #expect(r.hasPrefix("Nearest beach: Southbeach, 3 miles away. No beach warnings. Seas rough"))
    }

    @Test func topicReports() {
        let d = Scene.snapshot(warnings: Scene.threeWarnings).display(at: Scene.now)
        let waves = Scene.speech.report(.waves, d, boat: nil, pick: .nearest(miles: 3))
        #expect(waves.hasPrefix("Nearest beach: Southbeach, 3 miles away. Waves. Sneaker waves, from a Beach Hazards Statement"))
        #expect(Scene.speech.report(.wind, d, boat: nil, pick: .lastOpened)
            .hasPrefix("Couldn't get your location. Southbeach, the last one you opened. Wind. "))
        #expect(Scene.speech.report(.sea, d, boat: nil, pick: .named).hasPrefix("""
            Southbeach. Sneaker waves, from a Beach Hazards Statement, until tomorrow at 2:55 PM. \
            Gale Warning from 5:00 PM until tomorrow at 11:00 AM. Yaquina Bay bar restricted, all recreational. Sea conditions. Wave height
            """))
    }

    @Test func distances() {
        #expect(Speech.milesAway(0.3) == "under a mile away")
        #expect(Speech.milesAway(0.6) == "1 mile away")
        #expect(Speech.milesAway(12.4) == "12 miles away")
    }

    @Test func withoutLocation() {
        let d = Scene.snapshot(warnings: []).display(at: Scene.now)
        #expect(Scene.speech.report(d, boat: nil, pick: .lastOpened)
            .hasPrefix("Couldn't get your location. Southbeach, the last one you opened. No beach warnings."))
        #expect(Scene.speech.report(d, boat: nil, pick: .firstSaved)
            .hasPrefix("Couldn't get your location. Southbeach, your first saved location. No beach warnings."))
        #expect(Scene.speech.report(d, boat: nil, pick: .named).hasPrefix("Southbeach. No beach warnings."))
        #expect(Scene.speech.report(d, boat: nil, pick: .named) == Scene.speech.summary(d, length: .brief))
    }
}

/// Which alerts notify, by the setting (user-approved, session 9).
@Suite struct AlertNotificationTests {
    @Test func levels() {
        let m = AlertNotificationMode.self
        #expect(m.standard.level(isWarning: true, severity: .statement) == .urgent)   // sneaker waves in a statement
        #expect(m.standard.level(isWarning: false, severity: .advisory) == .quiet)
        #expect(m.standard.level(isWarning: false, severity: .statement) == .none)
        #expect(m.allUrgent.level(isWarning: false, severity: .statement) == .urgent)
        #expect(m.warningsOnly.level(isWarning: false, severity: .advisory) == .none)
        #expect(m.warningsOnly.level(isWarning: true, severity: .warning) == .urgent)
    }

    #if !os(tvOS)
    @Test func itemsUseTheReadAloudLines() {
        let d = Scene.snapshot(warnings: Scene.threeWarnings).display(at: Scene.now)
        let items = AlertNotifier.items(d, speech: Scene.speech)
        #expect(items.map(\.line).contains("Sneaker waves, from a Beach Hazards Statement, until tomorrow at 2:55 PM."))
        #expect(items.first { $0.id.hasPrefix("v3|bar|") }?.isWarning == true)
        #expect(items.allSatisfy { !$0.line.isEmpty })
    }

    /// 1.0.1: a bar notifies on its status, not the wording of its limit.
    @Test func barKeyIsStatusOnly() {
        let a = AlertNotifier.barKey("Depoe Bay bar", "Restricted – 30' recreational")
        #expect(a == AlertNotifier.barKey("Depoe Bay bar", "Restricted – 30 feet recreational"))
        #expect(a == AlertNotifier.barKey("Depoe Bay bar", "Restricted"))
        #expect(a != AlertNotifier.barKey("Depoe Bay bar", "Closed"))
        #expect(a != AlertNotifier.barKey("Yaquina Bay bar", "Restricted – 30' recreational"))
        let d = Scene.snapshot(warnings: Scene.threeWarnings).display(at: Scene.now)
        #expect(AlertNotifier.items(d, speech: Scene.speech).contains { $0.id == "v3|bar|Yaquina Bay bar|Restricted" })
    }

    /// Keys saved before 1.0.1 count as the same bar status, so the update brings no repeat notification.
    @Test func oldBarKeysMigrate() {
        let old: Set = ["v3|bar|Yaquina Bay bar|Restricted – ALL recreational", "v3|bar|Depoe Bay bar|Closed",
                   "v3|Gale Warning|KPQR.GL.W.0012"]
        #expect(AlertNotifier.migrated(old) == ["v3|bar|Yaquina Bay bar|Restricted", "v3|bar|Depoe Bay bar|Closed",
                                                "v3|Gale Warning|KPQR.GL.W.0012"])
    }
    #endif
}

/// Beach Value wording (user-approved, session 9).
@Suite struct BeachValueTests {
    @Test func spoken() {
        let d = Scene.snapshot(warnings: []).display(at: Scene.now)
        #expect(Scene.speech.reading(.waveHeight, d).spoken == "Southbeach, wave height 6.2 feet.")
        #expect(Scene.speech.reading(.nextLow, d).spoken == "Southbeach, low tide 2.8 feet at 1:07 PM.")
        #expect(Scene.speech.reading(.alerts, d).spoken == "Southbeach, no beach warnings.")
        #expect(Scene.speech.reading(.swellHeight, d).spoken.hasSuffix("not available.") || Scene.speech.reading(.swellHeight, d).spoken.contains("swell height"))
    }

    @Test func everyValueHasALabel() {
        for v in BeachValue.allCases { #expect(!v.label.isEmpty && !v.spokenName.isEmpty) }
    }
}

/// Widgets reload only when a refresh brought new data (1.0.1).
@Suite struct LoadTimesTests {
    @Test func loadTimesChangeOnlyWithNewData() {
        let a = Scene.snapshot(warnings: [])
        var b = a
        b.errors["buoy"] = "The request timed out."
        #expect(a.loadTimes == b.loadTimes)
        b.buoy?.fetchedAt += 1800
        #expect(a.loadTimes != b.loadTimes)
    }
}
