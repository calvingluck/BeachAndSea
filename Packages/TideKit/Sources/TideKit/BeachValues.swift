import Foundation

/// One value for the "Beach Value" Lock Screen widget (session 9): the user picks which.
/// On screen it uses the app's short labels; VoiceOver hears the words.
public enum BeachValue: String, CaseIterable, Sendable {
    case waveHeight, dominantPeriod, averagePeriod, ratio, runUp, swellHeight, swellPeriod
    case windSpeed, gust, windDirection
    case airTemperature, seaTemperature, feelsLike, pressure
    case tideNow, nextHigh, nextLow, nextTide
    case alerts

    /// The name in the widget's Edit Widget list.
    public var title: String {
        switch self {
        case .waveHeight: "Wave height (WVHT)"
        case .dominantPeriod: "Dominant wave period (DPD)"
        case .averagePeriod: "Average wave period (APD)"
        case .ratio: "DPD÷WVHT ratio"
        case .runUp: "Run-up index (experimental)"
        case .swellHeight: "Swell height (SwH)"
        case .swellPeriod: "Swell period (SwP)"
        case .windSpeed: "Wind speed (WSPD)"
        case .gust: "Wind gust (GST)"
        case .windDirection: "Wind direction (WDIR)"
        case .airTemperature: "Air temperature"
        case .seaTemperature: "Sea temperature"
        case .feelsLike: "Feels like"
        case .pressure: "Air pressure (PRES)"
        case .tideNow: "Tide now"
        case .nextHigh: "Next high tide"
        case .nextLow: "Next low tide"
        case .nextTide: "Next tide"
        case .alerts: "Active alerts"
        }
    }

    /// "swell height" from "Swell height (SwH)"; the DPD÷WVHT ratio in words.
    var spokenName: String {
        if self == .ratio { return "dominant wave period divided by wave height ratio" }
        let t = title.range(of: " (").map { String(title[..<$0.lowerBound]) } ?? title
        return t.lowercased()
    }

    /// The short label on the widget.
    public var label: String {
        switch self {
        case .waveHeight: "WVHT"
        case .dominantPeriod: "DPD"
        case .averagePeriod: "APD"
        case .ratio: "Ratio"
        case .runUp: "RU"
        case .swellHeight: "SwH"
        case .swellPeriod: "SwP"
        case .windSpeed: "WSPD"
        case .gust: "GST"
        case .windDirection: "WDIR"
        case .airTemperature: "Air"
        case .seaTemperature: "Sea"
        case .feelsLike: "Feels"
        case .pressure: "PRES"
        case .tideNow: "Tide"
        case .nextHigh: "High"
        case .nextLow: "Low"
        case .nextTide: "Tide"
        case .alerts: "Alerts"
        }
    }
}

/// What a Beach Value widget shows and says.
public struct BeachValueReading: Sendable, Equatable {
    public var label: String
    /// "6.2", "▼ 2.8", "NW", "3"; "—" when missing.
    public var value: String
    /// "ft", "s", "kt", "°F", "hPa", ""
    public var unit: String
    /// A second line where there is one: the tide time, "rough", "↑ rising", the degrees of WDIR.
    public var detail: String?
    /// Shown in red (rough ratio, any warning).
    public var alarming = false
    /// VoiceOver: "Southbeach, wave height 6.2 feet."
    public var spoken: String
}

public extension Speech {
    func reading(_ v: BeachValue, _ d: StationSnapshot.Display) -> BeachValueReading {
        let name = d.stationName
        func r(_ value: String?, _ unit: String, detail: String? = nil, alarming: Bool = false, spoken: String?) -> BeachValueReading {
            guard let value else {
                return BeachValueReading(label: v.label, value: "—", unit: "", spoken: sentence("\(name), \(v.spokenName) not available"))
            }
            return BeachValueReading(label: v.label, value: value, unit: unit, detail: detail, alarming: alarming,
                                     spoken: sentence("\(name), \(spoken ?? "")"))
        }
        func n(_ x: Double?, _ digits: Int) -> String? { x.map { number($0, maxFraction: digits) } }
        func feet1(_ x: Double?) -> String? { x.map { $0.formatted(.number.precision(.fractionLength(1)).locale(locale)) } }
        func temp(_ x: BuoyReading?, _ words: String) -> BeachValueReading {
            r(n(x?.value, 0), "°F", spoken: x.map { "\(words) \(number($0.value, maxFraction: 0)) degrees" })
        }
        func event(_ e: TideEvent?) -> BeachValueReading {
            guard let e else { return r(nil, "", spoken: nil) }
            let arrow = e.kind == .high ? "▲" : "▼"
            return r("\(arrow) \(feet1(e.height)!)", "ft", detail: clock(e.time),
                     spoken: "\(e.kind == .high ? "high" : "low") tide \(feet(e.height)) \(at(e.time, now: d.date))")
        }
        let wind = d.wind, waves = d.waves
        switch v {
        case .waveHeight:
            let h = d.seaState.waveHeightFeet ?? waves?.waveHeightFeet?.value
            return r(feet1(h), "ft", spoken: h.map { "wave height \(feet($0))" })
        case .dominantPeriod:
            let p = d.seaState.dominantPeriod
            return r(n(p, 0), "s", spoken: p.map { "dominant wave period \(number($0, maxFraction: 0)) seconds" })
        case .averagePeriod:
            let p = waves?.averagePeriod?.value
            return r(n(p, 1), "s", spoken: p.map { "average wave period \(number($0, maxFraction: 1)) seconds" })
        case .ratio:
            let rough = d.seaState.isRough
            return r(d.seaState.ratio.map { $0.formatted(.number.precision(.fractionLength(2)).locale(locale)) }, "",
                     detail: rough ? "rough" : nil, alarming: rough,
                     spoken: d.seaState.ratio != nil ? ratio(d.seaState) : nil)
        case .runUp:
            let last = d.runUp?.latest
            return r(last.map { number($0.value, maxFraction: 0) + (d.runUp?.isRising == true ? "↑" : "") }, "",
                     detail: "exp.", spoken: runUp(d))
        case .swellHeight:
            let h = d.swell?.swellHeightFeet?.value ?? waves?.swellHeightFeet?.value
            return r(feet1(h), "ft", spoken: h.map { "swell height \(feet($0))" })
        case .swellPeriod:
            let p = d.swell?.swellPeriod?.value ?? waves?.swellPeriod?.value
            return r(n(p, 0), "s", spoken: p.map { "swell period \(number($0, maxFraction: 0)) seconds" })
        case .windSpeed:
            let k = wind?.windSpeedKnots?.value
            return r(n(k, 0), "kt", spoken: k.map { "wind speed \(number($0, maxFraction: 0)) knots" })
        case .gust:
            let k = wind?.gustKnots?.value
            return r(n(k, 0), "kt", spoken: k.map { "wind gust \(number($0, maxFraction: 0)) knots" })
        case .windDirection:
            let deg = wind?.windDirection?.value
            return r(deg.map { Units.compass($0) }, "", detail: deg.map { "\(number($0, maxFraction: 0))°" },
                     spoken: deg.map { "wind from the \(Self.compass($0)), \(number($0, maxFraction: 0)) degrees" })
        case .airTemperature: return temp(wind?.airTempF ?? waves?.airTempF, "air temperature")
        case .seaTemperature: return temp(waves?.waterTempF ?? wind?.waterTempF, "sea temperature")
        case .feelsLike: return temp(d.feelsLikeNow, "feels like")
        case .pressure:
            let p = wind?.pressureHPa?.value ?? waves?.pressureHPa?.value
            return r(n(p, 0), "hPa", spoken: p.map { "air pressure \(number($0, maxFraction: 0)) hectopascals" })
        case .tideNow:
            guard let h = d.height else { return r(nil, "", spoken: nil) }
            let arrow = d.rising.map { $0 ? "↑ " : "↓ " } ?? ""
            return r(arrow + feet1(h)!, "ft", detail: d.rising.map { $0 ? "rising" : "falling" },
                     spoken: "tide \(feet(h))" + (d.rising.map { $0 ? " and rising" : " and falling" } ?? ""))
        case .nextHigh: return event(d.nextEvents.first { $0.kind == .high })
        case .nextLow: return event(d.nextEvents.first { $0.kind == .low })
        case .nextTide: return event(d.nextEvents.first)
        case .alerts:
            let count = d.warnings.count + d.otherAlerts.count
            let list = warnings(d, length: .brief).joined(separator: ". ")
            return r("\(count)", "", alarming: d.warnings.contains { $0.isRed },
                     spoken: count == 0 ? "no beach warnings" : "\(count) active \(count == 1 ? "alert" : "alerts"). \(list)")
        }
    }
}
