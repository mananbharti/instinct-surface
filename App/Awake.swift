import CoreLocation

/// Keeps the app running while a task runs, so the card can follow it.
///
/// Without a push server iOS suspends the app seconds after it closes. A location
/// session is the way Apple's ActivityKit guide gives for updating a card from the
/// background. It uses the coarsest accuracy, and the locations are never read.
@MainActor
final class Awake: NSObject, CLLocationManagerDelegate {
    var onChange: (() -> Void)?
    private(set) var isHolding = false
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        manager.pausesLocationUpdatesAutomatically = false
    }

    func ask() {
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
    }

    func hold() {
        guard !isHolding, [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus) else { return }
        manager.allowsBackgroundLocationUpdates = true
        manager.startUpdatingLocation()
        isHolding = true
    }

    func release() {
        guard isHolding else { return }
        manager.stopUpdatingLocation()
        isHolding = false
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            if ![.authorizedWhenInUse, .authorizedAlways].contains(self.manager.authorizationStatus) { release() }
            onChange?()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {}
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
