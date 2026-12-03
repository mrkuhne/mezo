import Foundation
import Observation
import RpgCore
import RpgWorld

/// The weather over the valley (spec §4.1): the city he types turns into coordinates once (Open-Meteo's geocoder), then
/// the current weather is read at most once an hour. Nothing is asked before a city; a failure means „no weather", which
/// the scene draws as clear sky. The city and its coordinates stay on the phone (UserDefaults), never on the server.
@MainActor @Observable
final class WeatherStore {
    private(set) var city: String
    private(set) var coord: Coord?
    /// nil = no weather (no city, blocked, or the service failed): the scene draws clear sky.
    private(set) var current: Weather?
    private(set) var failed = false

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let allowed: @Sendable () -> Bool
    @ObservationIgnored private let fetch: @Sendable (URL) async throws -> Data
    @ObservationIgnored private var fetchedAt: Date?
    static let cacheFor: TimeInterval = 60 * 60

    private enum Key { static let city = "rpg.weather.city", lat = "rpg.weather.lat", lon = "rpg.weather.lon" }

    /// - Parameter allowed: whether a request may leave the phone now. Tests are always blocked (`NetworkGuard`); the
    ///   demo build may ask, because Open-Meteo is not the account's server and the city is his own entry.
    init(defaults: UserDefaults = .standard,
         allowed: @escaping @Sendable () -> Bool = { NetworkGuard.forceBlocked ?? !RpgMode.testing },
         fetch: @escaping @Sendable (URL) async throws -> Data = { try await URLSession.shared.data(from: $0).0 }) {
        self.defaults = defaults; self.allowed = allowed; self.fetch = fetch
        city = defaults.string(forKey: Key.city) ?? ""
        if defaults.object(forKey: Key.lat) != nil {
            coord = Coord(lat: defaults.double(forKey: Key.lat), lon: defaults.double(forKey: Key.lon))
        }
    }

    /// A new city: the old coordinates and weather are forgotten; an empty one switches the weather off.
    func setCity(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != city else { return }
        city = trimmed; coord = nil; current = nil; fetchedAt = nil; failed = false
        defaults.removeObject(forKey: Key.lat); defaults.removeObject(forKey: Key.lon)
        if trimmed.isEmpty { defaults.removeObject(forKey: Key.city) } else { defaults.set(trimmed, forKey: Key.city) }
    }

    /// On appear and on return to the foreground. Cheap when nothing is due.
    func refresh(now: Date = Date()) async {
        guard !city.isEmpty, allowed() else { return }
        if let fetchedAt, now.timeIntervalSince(fetchedAt) < Self.cacheFor { return }
        do {
            let c: Coord
            if let coord { c = coord } else {
                c = try await geocode(city)
                coord = c
                defaults.set(c.lat, forKey: Key.lat); defaults.set(c.lon, forKey: Key.lon)
            }
            current = try await forecast(c)
            failed = false
        } catch {
            current = nil; failed = true
        }
        fetchedAt = now
    }

    private struct GeoResponse: Decodable { struct R: Decodable { let latitude: Double, longitude: Double }; let results: [R]? }
    private struct Forecast: Decodable { struct Cur: Decodable { let weather_code: Int; let wind_speed_10m: Double? }; let current: Cur }

    private func geocode(_ name: String) async throws -> Coord {
        var u = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        u.queryItems = [.init(name: "name", value: name), .init(name: "count", value: "1"), .init(name: "language", value: "hu"),
                        .init(name: "format", value: "json")]
        let r = try JSONDecoder().decode(GeoResponse.self, from: try await fetch(u.url!))
        guard let first = r.results?.first else { throw URLError(.cannotFindHost) }
        return Coord(lat: first.latitude, lon: first.longitude)
    }

    private func forecast(_ c: Coord) async throws -> Weather {
        var u = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        u.queryItems = [.init(name: "latitude", value: String(c.lat)), .init(name: "longitude", value: String(c.lon)),
                        .init(name: "current", value: "weather_code,wind_speed_10m"), .init(name: "timezone", value: "auto")]
        let f = try JSONDecoder().decode(Forecast.self, from: try await fetch(u.url!))
        return Self.weather(code: f.current.weather_code, wind: f.current.wind_speed_10m ?? 0)
    }

    /// WMO weather codes onto the seven drawn weathers; a dry sky with strong wind (≥ 40 km/h) is „Szél".
    static func weather(code: Int, wind: Double) -> Weather {
        switch code {
        case 45, 48: return .fog
        case 51...67, 80...82: return .rain
        case 71...77, 85, 86: return .snow
        case 95...99: return .storm
        default:
            if wind >= 40 { return .wind }
            return code >= 2 ? .cloudy : .clear
        }
    }
}
