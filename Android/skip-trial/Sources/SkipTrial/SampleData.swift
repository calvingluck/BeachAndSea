import Foundation
import TideKit

// MARK: - Sample data for previews

public extension StationSnapshot {
    static func preview(now: Date = .now, rough: Bool = true, warnings: Bool = true) -> StationSnapshot {
        let st = TideStation(id: "9435380", name: "Southbeach", state: "OR", latitude: 44.625, longitude: -124.045, isReference: true)
        var s = StationSnapshot(station: st)
        // From a day back: the Beach graph shows 24 hours before "now".
        let base = now - 2 * 3600 - 4 * 6.2 * 3600
        let highs: [Double] = [6.8, 9.2, 7.2], lows: [Double] = [2.8, -0.5, 3.1]
        var ev: [TideEvent] = []
        for i in 0..<16 {
            let isHigh = i % 2 == 0
            let h = isHigh ? highs[(i / 2) % 3] : lows[(i / 2) % 3]
            ev.append(TideEvent(time: base + Double(i) * 6.2 * 3600, height: h, kind: isHigh ? .high : .low))
        }
        let curve = TideCurve(events: ev)
        s.tide = .init(fetchedAt: now, events: ev, curve: curve,
                       minusTides: [MinusTideOpportunity(lowTime: now + 40 * 86400, lowHeight: -2.3, belowStart: now + 40 * 86400 - 2400, belowEnd: now + 40 * 86400 + 2400, daylightStart: now + 40 * 86400 - 1200, daylightEnd: now + 40 * 86400 + 2400)],
                       minusTideSearchEnd: now + 92 * 86400)
        let t = now - 38 * 60
        let obs = BuoyObservations(stationID: "46050", latest: [
            "WVHT": .init(value: rough ? 1.9 : 0.9, time: t), "DPD": .init(value: rough ? 9 : 12, time: t), "APD": .init(value: 6.8, time: t),
            "MWD": .init(value: 295, time: t), "WDIR": .init(value: 310, time: t), "WSPD": .init(value: 7.7, time: t), "GST": .init(value: 11.3, time: t),
            "PRES": .init(value: 1014.2, time: t), "PTDY": .init(value: -1.3, time: t), "ATMP": .init(value: 16, time: t), "WTMP": .init(value: 13.3, time: t),
            "DEWP": .init(value: 11, time: t), "SwH": .init(value: 1.5, time: t), "SwP": .init(value: 12.9, time: t), "WWH": .init(value: 1.0, time: t), "WWP": .init(value: 6.7, time: t),
        ], latestText: ["SwD": .init(value: "W", time: t), "WWD": .init(value: "SW", time: t), "STEEPNESS": .init(value: "AVERAGE", time: t)],
           wavePair: .init(heightMeters: rough ? 1.9 : 0.9, dominantPeriod: rough ? 9 : 12, time: t))
        let buoy = BuoyStation(id: "46050", name: "Stonewall Bank", latitude: 44.679, longitude: -124.535, type: "buoy")
        s.buoy = .init(fetchedAt: now, waveStation: buoy, waveDistanceNM: 21, windStation: buoy, windDistanceNM: 21, waves: obs, wind: obs)
        s.warnings = .init(fetchedAt: now, items: warnings ? [
            BeachWarning(id: "1", kind: .sneakerWave, title: "Sneaker waves (Beach Hazards Statement)", start: now - 3600, end: now + 30 * 3600),
            BeachWarning(id: "4", kind: .highWind, title: "High Wind Warning", start: now - 600, end: now + 9 * 3600),
            BeachWarning(id: "5", kind: .coastalFloodAdvisory, title: "Coastal Flood Advisory", start: now - 600, end: now + 20 * 3600),
            BeachWarning(id: "2", kind: .gale, title: "Gale Warning", start: now + 5 * 3600, end: now + 23 * 3600),
            BeachWarning(id: "3", kind: .bar, title: "Yaquina Bay bar", detail: "Restricted – ALL recreational", start: now - 1800),
        ] : [], bar: nil)
        return s
    }
}
