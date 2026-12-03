import Foundation
import Testing
import RpgWorld
@testable import Rpg

/// Review focus 4: no request before a city; a failure is „no weather", never an error page.
@MainActor struct WeatherStoreTests {
    private final class Calls: @unchecked Sendable { var urls: [URL] = [] }
    private func defaults() -> UserDefaults {
        let d = UserDefaults(suiteName: "weather-\(UUID().uuidString)")!
        return d
    }

    @Test func testNoRequestWithoutCity() async {
        let calls = Calls()
        let store = WeatherStore(defaults: defaults(), allowed: { true }) { url in calls.urls.append(url); return Data() }
        await store.refresh(now: Date())
        #expect(calls.urls.isEmpty)
        #expect(store.current == nil)
        #expect(store.coord == nil)
    }

    @Test func testFailureFallsBackToClear() async {
        let d = defaults()
        let store = WeatherStore(defaults: d, allowed: { true }) { _ in throw URLError(.timedOut) }
        store.setCity("Példaváros")
        await store.refresh(now: Date())
        #expect(store.current == nil)          // nil = the scene draws clear weather
        #expect(store.failed)
    }

    @Test func geocodesOnceThenReadsTheForecastWithAnHourCache() async {
        let calls = Calls()
        let store = WeatherStore(defaults: defaults(), allowed: { true }) { url in
            calls.urls.append(url)
            if url.host() == "geocoding-api.open-meteo.com" {
                return Data(#"{"results":[{"name":"Példaváros","latitude":47.5,"longitude":19.0}]}"#.utf8)
            }
            return Data(#"{"current":{"weather_code":61,"wind_speed_10m":12}}"#.utf8)
        }
        store.setCity("Példaváros")
        let t0 = Date()
        await store.refresh(now: t0)
        #expect(store.current == .rain)
        #expect(store.coord == Coord(lat: 47.5, lon: 19.0))
        await store.refresh(now: t0.addingTimeInterval(30 * 60))     // inside the hour: no new request
        #expect(calls.urls.count == 2)
        await store.refresh(now: t0.addingTimeInterval(61 * 60))     // forecast again, no second geocode
        #expect(calls.urls.count == 3)
        #expect(calls.urls.filter { $0.host() == "geocoding-api.open-meteo.com" }.count == 1)
    }

    @Test func blockedBuildsNeverAsk() async {
        let calls = Calls()
        let store = WeatherStore(defaults: defaults(), allowed: { false }) { url in calls.urls.append(url); return Data() }
        store.setCity("Példaváros")
        await store.refresh(now: Date())
        #expect(calls.urls.isEmpty)
        #expect(store.current == nil)
    }

    @Test func wmoCodesMapOntoTheDrawnWeathers() {
        #expect(WeatherStore.weather(code: 0, wind: 5) == .clear)
        #expect(WeatherStore.weather(code: 3, wind: 5) == .cloudy)
        #expect(WeatherStore.weather(code: 45, wind: 5) == .fog)
        #expect(WeatherStore.weather(code: 81, wind: 5) == .rain)
        #expect(WeatherStore.weather(code: 73, wind: 5) == .snow)
        #expect(WeatherStore.weather(code: 95, wind: 5) == .storm)
        #expect(WeatherStore.weather(code: 1, wind: 45) == .wind)
    }

    @Test func clearingTheCityForgetsEverything() async {
        let store = WeatherStore(defaults: defaults(), allowed: { true }) { url in
            url.host() == "geocoding-api.open-meteo.com"
                ? Data(#"{"results":[{"name":"Példaváros","latitude":47.5,"longitude":19.0}]}"#.utf8)
                : Data(#"{"current":{"weather_code":0,"wind_speed_10m":3}}"#.utf8)
        }
        store.setCity("Példaváros")
        await store.refresh(now: Date())
        store.setCity("")
        #expect(store.coord == nil && store.current == nil && store.city.isEmpty)
    }
}
