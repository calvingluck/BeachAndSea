import Foundation
import Testing
@testable import TideKit

/// The "Beach" row: the nearest airport's newest readings (Newport's reports of December 25, 2026).
@Suite struct CurrentWeatherTests {
    private func report(_ time: String, _ c: String, _ wind: String, _ gust: String, _ words: String) -> String {
        #"{"properties":{"timestamp":"\#(time)","textDescription":"\#(words)","temperature":{"value":\#(c)},"windSpeed":{"value":\#(wind)},"windGust":{"value":\#(gust)}}}"#
    }
    private func current(_ reports: String...) throws -> ObservedWeather.Current? {
        try NWSParser.currentWeather(Data("{\"features\":[\(reports.joined(separator: ","))]}".utf8))
    }

    @Test func newestReport() throws {
        let c = try current(report("2026-12-26T01:15:00+00:00", "9", "12.96", "null", "Clear"), report("2026-12-26T00:55:00+00:00", "9", "18.36", "null", ""))
        #expect(c?.text == "48°, 8 mph, Clear")
        #expect(c?.spoken == "Beach: 48 degrees, wind 8 miles per hour, clear.")
    }

    /// The newest report often has no words; the last ones within 90 minutes are used, older ones aren't.
    @Test func wordsFromAnEarlierReport() throws {
        let newest = report("2026-12-26T00:55:00+00:00", "9", "40", "56", "")
        #expect(try current(newest, report("2026-12-25T23:55:00+00:00", "10", "9", "null", "Light Rain"))?.text == "48°, 25 mph, gusts 35, Light Rain")
        #expect(try current(newest, report("2026-12-25T23:15:00+00:00", "10", "9", "null", "Light Rain"))?.text == "48°, 25 mph, gusts 35")
        #expect(try current(newest)?.spoken == "Beach: 48 degrees, wind 25 miles per hour, gusting 35.")
    }

    @Test func oldOrMissingReadings() throws {
        #expect(try current() == nil)
        let c = try #require(try current(report("2026-12-26T01:15:00+00:00", "9", "0", "null", "Clear")))
        #expect(c.spoken == "Beach: 48 degrees, wind calm, clear.")
        let w = ObservedWeather(stationID: "KONP", name: "Newport", latitude: 44.58, longitude: -124.06, observations: [], current: c)
        #expect(w.current(at: c.time + 3600) == c)
        #expect(w.current(at: c.time + 3 * 3600) == nil)
    }
}
