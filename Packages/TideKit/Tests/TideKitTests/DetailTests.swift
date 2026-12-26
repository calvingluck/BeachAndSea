import Foundation
import Testing
@testable import TideKit

/// The detail screens' wording, approved by the user on December 25, 2026.
@Suite struct DetailTests {
    @Test func ranksMatchTheWidgetOrder() {
        let kinds = BeachWarning.Kind.allCases
        let ranks = kinds.map(\.rank)
        #expect(ranks == ranks.sorted())
        #expect(Set(ranks) == Set(1...DetailText.ranks.count))
    }

    @Test func spokenRank() {
        let s = Scene.speech
        #expect(s.rank(.gale) == "This alert is number 5 of 8 in the order the widgets use, after tsunami, sneaker waves, beach hazards, and coastal flood or high surf warnings.")
        #expect(s.rank(.tsunamiWarning) == "This alert is number 1 of 8 in the order the widgets use, the most important.")
        #expect(s.rank(.sneakerWave) == "This alert is number 2 of 8 in the order the widgets use, after tsunami.")
        #expect(s.rank(.beachHazards).hasSuffix("after tsunami and sneaker waves."))
    }

    @Test func temperatureLevels() {
        for (f, i) in [(80.0, 0), (76.4, 1), (69.5, 1), (60, 2), (57, 3), (49.4, 4)] {
            let now = DetailText.temperatureLevels(seaF: f).firstIndex { $0.isNow }
            #expect(now == i)
        }
        let unknown = DetailText.temperatureLevels(seaF: nil).filter(\.isNow)
        #expect(unknown.isEmpty)
        #expect(Scene.speech.temperatureLevel(DetailText.temperatureLevels(seaF: 57)[3]) == "50 to 59 degrees, cold shock, now.")
        #expect(Scene.speech.temperatureLevel(DetailText.temperatureLevels(seaF: 57)[0]) == "77 degrees and up, no note.")
    }

    @Test func windAndWaves() {
        let s = Scene.speech
        #expect(s.gustLimit(.reef, knots: 18) == "Reef, from 18 knots. Make the sails smaller.")
        #expect(s.gustLimit(.lowerSails, knots: 27) == "Lower sails, from 27 knots. Take the mainsail down; use a small storm jib or motor.")
        #expect(s.waveTrain("Swell", height: 11.2, period: 16, direction: "W") == "Swell, 11.2 feet, 16 seconds, from the west.")
        #expect(s.waveTrain("Wind waves", height: 6.9, period: 6, direction: "SSW") == "Wind waves, 6.9 feet, 6 seconds, from the south-southwest.")
    }

    @Test func tideLines() {
        let d = Scene.snapshot(warnings: []).display(at: Scene.now)
        #expect(Scene.speech.tideNow(d) == "Tide 3.1 feet and falling.")
        let next = d.nextEvents.first.map { Scene.speech.tideEvent($0, now: Scene.now) }
        #expect(next == "Low tide 2.8 feet at 1:07 PM.")
    }

    private func alert(_ event: String, _ text: String = "") -> NWSAlert {
        NWSAlert(id: event, event: event, headline: "", nwsHeadline: nil, description: text, severity: "Moderate", onset: nil, ends: nil, zones: [])
    }

    @Test func alertMeanings() {
        let named = ["Tsunami Warning", "Tsunami Advisory", "Tsunami Watch", "Beach Hazards Statement", "High Surf Warning", "High Surf Advisory",
                     "Coastal Flood Warning", "Coastal Flood Advisory", "Gale Warning", "Storm Warning", "Hurricane Force Wind Warning",
                     "High Wind Warning", "Small Craft Advisory", "Hazardous Seas Warning", "Rip Current Statement", "Gale Watch"]
        for event in named { #expect(DetailText.meaning(of: alert(event)) != nil, "\(event)") }
        #expect(DetailText.meaning(of: alert("Dense Fog Advisory")) == nil)
        #expect(DetailText.meaning(of: alert("Hurricane Force Wind Warning"))?.first?.contains("64 knots or more") == true)
        #expect(DetailText.meaningTitle(of: alert("Gale Warning")) == "What a Gale Warning means")
    }

    /// The Beach Hazards text mentions sneaker waves only sometimes; High Surf keeps its own meaning too.
    @Test func sneakerWaveMeanings() {
        let beach = alert("Beach Hazards Statement", "sneaker waves possible."), surf = alert("High Surf Advisory", "Sneaker waves possible.")
        #expect(DetailText.meaning(of: beach) == DetailText.sneakerWaves)
        #expect(DetailText.meaningTitle(of: beach) == "What sneaker waves are")
        #expect(DetailText.meaningTitle(of: alert("Beach Hazards Statement", "Tidal overflow flooding.")) == "What a Beach Hazards Statement means")
        #expect(DetailText.meaning(of: surf)?.count == 4)
        #expect(DetailText.meaningTitle(of: surf) == "What a High Surf Advisory means")
    }

    @Test func meaningsAreSpokenInWords() {
        let spoken = DetailText.meaning(of: alert("High Wind Warning"))?.map(Speech.ownText).joined(separator: " ") ?? ""
        #expect(spoken.contains("40 miles per hour"))
        #expect(!spoken.contains("mph"))
    }
}
