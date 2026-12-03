import UserNotifications
import SwiftUI
import RpgDesign

/// The city the valley's weather and sun follow (spec §4.1). Stored on this phone only; nothing is asked before he
/// types one. The credit line is Open-Meteo's licence condition.
struct CityField: View {
    @Environment(WeatherStore.self) private var weather: WeatherStore?
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NKMono("A VÖLGY IDŐJÁRÁSA")
            Text("Add meg a városodat, és a völgyben a te napkeltéd, naplementéd és időjárásod lesz. A város csak ezen a telefonon marad.")
                .nkFont(14.5).foregroundStyle(.white.opacity(0.72)).fixedSize(horizontal: false, vertical: true)
            TextField("", text: $text, prompt: Text("Város").foregroundStyle(.white.opacity(0.4)))
                .nkFont(17).foregroundStyle(.white).textInputAutocapitalization(.words).autocorrectionDisabled()
                .submitLabel(.done).onSubmit { weather?.setCity(text) }
                .padding(.horizontal, 16).frame(minHeight: 50)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.08)))
                .accessibilityLabel("Város")
            if let weather, !weather.city.isEmpty, weather.failed {
                Text("Most nem érem el az időjárást. A völgyben addig derült idő van.")
                    .nkFont(13.5).foregroundStyle(.white.opacity(0.6)).fixedSize(horizontal: false, vertical: true)
            }
            Text("Időjárás: Open-Meteo.com (CC BY 4.0)").nkFont(12.5).foregroundStyle(.white.opacity(0.5))
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading).nkGlass()
        .onAppear { text = weather?.city ?? "" }
        .onDisappear { weather?.setCity(text) }
    }
}

/// The notifications' main switch (#173): off at first; the rest end of a running workout always rings.
struct NotificationSwitchRow: View {
    @State private var on = NotificationSwitch.isOn()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NKMono("ÉRTESÍTÉSEK")
            Toggle(isOn: $on) {
                Text("Emlékeztetők ebből az appból").nkFont(17, .medium).foregroundStyle(.white)
            }
            .tint(.orange)
            Text("Kikapcsolva csak a pihenő vége szól edzés közben. A Boop app emlékeztetői ettől függetlenül szólnak.")
                .nkFont(14).foregroundStyle(.white.opacity(0.65)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading).nkGlass()
        .onChange(of: on) { _, v in
            NotificationSwitch.set(v)
            // the moment he asks for reminders is the moment iOS asks too (never at launch)
            if v { Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) } }
        }
    }
}
