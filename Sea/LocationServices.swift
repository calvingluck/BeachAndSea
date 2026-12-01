import CoreLocation
import Foundation

enum LocationError: LocalizedError {
    case denied, notFound

    var errorDescription: String? {
        switch self {
        case .denied: "Location access is off for Beach and Sea. Turn it on in Settings → Privacy & Security → Location Services, or type a city or ZIP code."
        case .notFound: "That place wasn't found. Try a city and state (Newport, OR) or a ZIP code."
        }
    }
}

/// One-shot GPS fix, asking for permission the first time.
@MainActor
final class CurrentLocation: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation, Error>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func get() async throws -> CLLocation {
        finish(.failure(CancellationError()))
        return try await withCheckedThrowingContinuation { c in
            continuation = c
            proceed()
        }
    }

    /// For Siri, which runs without the app on screen: a fix from the last 5 minutes, else a new
    /// one within `timeout` seconds. Never asks for permission; nil if it isn't already granted.
    func quick(timeout: TimeInterval) async -> CLLocation? {
        switch manager.authorizationStatus {
        case .notDetermined, .denied, .restricted: return nil
        default: break
        }
        if let l = manager.location, -l.timestamp.timeIntervalSinceNow < 300, l.horizontalAccuracy < 1000 { return l }
        let timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(timeout))
            if !Task.isCancelled { self?.finish(.failure(CancellationError())) }
        }
        defer { timer.cancel() }
        return try? await get()
    }

    private func proceed() {
        guard continuation != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: finish(.failure(LocationError.denied))
        default: manager.requestLocation()
        }
    }

    private func finish(_ r: Result<CLLocation, Error>) {
        continuation?.resume(with: r)
        continuation = nil
    }

    // Core Location calls back on the main thread, where the manager was created.
    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        MainActor.assumeIsolated {
            if manager.authorizationStatus != .notDetermined { proceed() }
        }
    }

    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last else { return }
        MainActor.assumeIsolated { finish(.success(l)) }
    }

    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { finish(.failure(error)) }
    }
}

/// Apple's geocoder, for typed places and for naming the beach.
enum Geocode {
    static func find(_ text: String) async throws -> CLPlacemark {
        var q = text.trimmingCharacters(in: .whitespaces)
        // A bare 5-digit code could match another country.
        if q.range(of: #"^\d{5}(-\d{4})?$"#, options: .regularExpression) != nil { q = "\(q.prefix(5)), USA" }
        do {
            guard let p = try await CLGeocoder().geocodeAddressString(q).first, p.location != nil else { throw LocationError.notFound }
            return p
        } catch let e as CLError where e.code == .geocodeFoundNoResult || e.code == .geocodeFoundPartialResult {
            throw LocationError.notFound
        }
    }

    /// "Newport, OR", or nil if Apple has no town name there.
    static func name(latitude: Double, longitude: Double) async -> String? {
        guard let p = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: latitude, longitude: longitude)).first else { return nil }
        return p.locality.map { [$0, p.administrativeArea].compactMap { $0 }.joined(separator: ", ") }
    }
}
