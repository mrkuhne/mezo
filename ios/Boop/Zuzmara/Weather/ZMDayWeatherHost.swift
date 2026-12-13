import SwiftUI
import BoopCore
import BoopDesign

/// Puts a day's inner weather on every `ZMWindow` below (round 2 §1): the shell wraps each page's stack in it with the
/// page's shown day, so all five windows follow the shared selected day — today or a past one. No check-in that day:
/// nil, a calm sky. `live` is false for a hidden tab, whose windows then hold still.
struct ZMDayWeatherHost: ViewModifier {
    let day: String
    let live: Bool
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?

    func body(content: Content) -> some View {
        content
            .environment(\.zmWeather, weather)
            .environment(\.zmWeatherLive, live)
    }

    private var weather: ZMWeather? {
        #if DEBUG
        if let o = ZMDayWeather.reviewOverride { return o }
        #endif
        guard let ritmus else { return nil }
        return ZMDayWeather.weather(of: ritmus.ledger.ledger(for: day).checkIns)
    }
}

#if DEBUG
extension ZMDayWeather {
    /// Simulator review: `-zmWeather "sun=0.2,clouds=0.9,wind=0.8,fog=0.3,dawn=0.5,…"` replaces every day's weather.
    static let reviewOverride: ZMWeather? = UserDefaults.standard.string(forKey: "zmWeather").flatMap(ZMWeather.init(parsing:))
}
#endif
