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
        if PorcelanLook.on { porcelainFace.pcSheetStyle([.large]).environment(\.pcSkin, .edzes) } else { classicFace }
    }

    private var classicFace: some View {
        VKSheetFrame(tone: .terheles, eyebrow: "Edzés · beállítások", title: "Pihenő vége", scene: "szunet") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Mi szóljon, ha lezárt telefonnál lejár a pihenő?")
                    .font(.subheadline).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // One card holding both choices.
                VKGlassCard(padding: 6) {
                    VStack(spacing: 0) {
                        card(.vibrate, "Rezgés és rövid hang", "Alapból ez. Némított telefonon csak rezeg.")
                        Rectangle().fill(VK.hairline).frame(height: 1).padding(.horizontal, 12)
                        card(.alarm, "Ébresztő", "Mint egy időzítő: egész képernyő, némításon is szól. Zsebben is észreveszed.")
                    }
                }
                if denied {
                    Text("Az ébresztő nincs engedélyezve — a Beállításokban kapcsolhatod be.")
                        .font(.footnote).foregroundStyle(VK.terheles2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Ha nyitva van az edzés a képernyőn, nem szól semmi — ott látod a számlálót.")
                    .font(.footnote).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, 4)
            }
        }
        .vkSheetStyle([.large])
    }

    private func card(_ m: RestEndMode, _ title: String, _ sub: String) -> some View {
        let on = mode == m
        return Button { choose(m) } label: {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle().strokeBorder(on ? VK.terheles : VK.ink3, lineWidth: 2).frame(width: 28, height: 28)
                    if on { Circle().fill(VK.terheles).frame(width: 14, height: 14) }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).foregroundStyle(VK.ink)
                    Text(sub).font(.subheadline).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .frameProbe("restend.\(title)")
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
