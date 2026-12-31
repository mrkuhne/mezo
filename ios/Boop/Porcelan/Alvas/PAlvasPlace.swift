import CoreLocation
import Observation
import BoopCore

/// Where he is, for the hour of darkness on the sleep page (`mezo-r36n9.595`). Asked only from the card, never at
/// launch; the approximate place is enough, it is kept rounded on this phone and is sent nowhere.
@MainActor @Observable
final class PAlvasPlace: NSObject {
    enum Permission: Equatable { case notAsked, granted, refused }
    private(set) var permission: Permission
    private(set) var place: NightPlace?

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let fixed: Bool
    private static let key = "alvas.place"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        #if DEBUG
        // review launches never raise the system's question: `-previewPlace ask|refused`, otherwise a known place
        if defaults.string(forKey: "preview") != nil {
            fixed = true
            let mode = defaults.string(forKey: "previewPlace")
            permission = mode == "ask" ? .notAsked : mode == "refused" ? .refused : .granted
            super.init()
            place = mode == nil ? Self.preview : nil
            return
        }
        #endif
        fixed = false
        permission = .notAsked
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyReduced
        manager.delegate = self   // the system answers with the present permission at once
        take(manager.authorizationStatus)
        if permission == .granted { place = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(NightPlace.self, from: $0) } }
    }

    /// His tap on the card: the system asks, and with a yes the hour of darkness appears.
    func ask() {
        #if DEBUG
        if fixed { permission = .granted; place = Self.preview; return }
        #endif
        manager.requestWhenInUseAuthorization()
    }

    /// The card opened: a fresh place where it is allowed, the kept one stands until it comes.
    func refresh() {
        guard !fixed, permission == .granted else { return }
        manager.requestLocation()
    }

    private func take(_ status: CLAuthorizationStatus) {
        permission = switch status {
        case .notDetermined: .notAsked
        case .authorizedAlways, .authorizedWhenInUse: .granted
        default: .refused
        }
        // a permission taken back takes the kept place with it
        if permission == .refused { place = nil; defaults.removeObject(forKey: Self.key) }
    }

    private func keep(_ new: NightPlace) {
        guard new != place else { return }
        place = new
        defaults.set(try? JSONEncoder().encode(new), forKey: Self.key)
    }

    #if DEBUG
    private static let preview = NightPlace(latitude: 47.5, longitude: 19.0)
    #endif
}

extension PAlvasPlace: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            let before = permission
            take(status)
            if permission == .granted, before != .granted || place == nil { self.manager.requestLocation() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let c = locations.last?.coordinate else { return }
        let new = NightPlace(latitude: c.latitude, longitude: c.longitude)
        Task { @MainActor in keep(new) }
    }

    /// Without a place the row stays away; the kept one is still good.
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
