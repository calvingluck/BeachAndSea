import Foundation

/// Human-readable web pages for each data source (opened from the app).
public enum Links {
    /// NOAA tide predictions page for a CO-OPS station.
    public static func tideStation(_ id: String) -> URL? {
        URL(string: "https://tidesandcurrents.noaa.gov/noaatidepredictions.html?id=\(id)")
    }

    /// NDBC station page (latest observations, plots, history).
    public static func buoy(_ id: String) -> URL? {
        URL(string: "https://www.ndbc.noaa.gov/station_page.php?station=\(id.lowercased())")
    }

    /// NWS marine forecast for a marine zone (e.g. PZZ253), including the forecast text.
    public static func marineForecast(_ zone: String) -> URL? {
        URL(string: "https://forecast.weather.gov/shmrn.php?mz=\(zone.lowercased())")
    }

    /// forecast.weather.gov's 7-day forecast page for a point (the MapClick page), by latitude and longitude.
    public static func pointForecast(latitude: Double, longitude: Double) -> URL? {
        URL(string: String(format: "https://forecast.weather.gov/MapClick.php?lat=%.4f&lon=%.4f", latitude, longitude))
    }

    /// Full text of every active alert for a zone, marine (PZZ252) or land (ORZ102).
    public static func alerts(zone: String) -> URL? {
        URL(string: "https://marine.weather.gov/showsigwx.php?warnzone=\(zone.uppercased())&warncounty=marine")
    }

    /// Same page for alerts issued by county, e.g. ORZ103 + ORC041.
    public static func alerts(zone: String, county: String) -> URL? {
        URL(string: "https://marine.weather.gov/showsigwx.php?warnzone=\(zone.uppercased())&warncounty=\(county.uppercased())")
    }

    /// NWS Portland's page of USCG bar observations (the source of `BarClient.feedURL`).
    public static let bars = URL(string: "https://www.weather.gov/pqr/allbars")

    // Boat guide sources
    /// Claughton & Handley 1984, "An investigation into the stability of sailing yachts in large breaking waves".
    public static let southamptonCapsize = URL(string: "https://eprints.soton.ac.uk/43259/")
    /// US Naval Academy Hydromechanics Lab history: the USYRU/SNAME capsize tests in breaking waves.
    public static let usnaCapsizeTests = URL(string: "https://www.usna.edu/Hydromechanics/_files/documents/NAHL_Document_Archive/ATTC_2010_-_NAHL_History_Paper.pdf")
    /// IMO MSC.1/Circ.1228 (2007), guidance to the master for avoiding dangerous situations in adverse weather.
    public static let imoCirc1228 = URL(string: "https://personales.gestion.unican.es/martinji/Archivos/MSC.1-Circ.1228E.pdf")
    public static let ndbcSteepness = URL(string: "https://www.ndbc.noaa.gov/faq/measdes.shtml")
}
