import BoopDesign
import SwiftUI

/// „Pihenő vége": what rings on a locked phone when the rest ends (spec D5, the approved shot 11).
struct RestEndSheet: View {
    let hue: Hue
    let userKey: String
    var onChanged: () -> Void = {}
    private let alarms: AlarmScheduling
    @State var mode: RestEndMode
    @State var denied = false
    @Environment(\.dismiss) var dismissSheet

    init(hue: Hue, userKey: String, alarms: AlarmScheduling = SystemAlarmScheduler(), onChanged: @escaping () -> Void = {}) {
        self.hue = hue; self.userKey = userKey; self.alarms = alarms; self.onChanged = onChanged
        _mode = State(initialValue: RestEndMode.load(userKey: userKey))
    }

    var body: some View {
        // Átépítés 17: the Porcelán face (`Porcelan/EdzesAloldalak/PEdzesSettings.swift`), same state and writes.
        porcelainFace.pcSheetStyle([.large]).environment(\.pcSkin, .edzes)
    }

    func choose(_ m: RestEndMode) {
        guard m != mode else { return }
        guard m == .alarm else { denied = false; commit(.vibrate); return }
        Task {
            var auth = await alarms.authorization()
            if auth == .notDetermined { auth = await alarms.requestAuthorization() }
            if auth == .allowed { denied = false; commit(.alarm) } else { denied = true; commit(.vibrate) }
        }
    }

    private func commit(_ m: RestEndMode) {
        mode = m
        RestEndMode.save(m, userKey: userKey)
        onChanged()
    }
}
