import SwiftUI
import BoopCore
import BoopDesign

/// „Indulás megnézése" from the account sheet: the welcome page, then the whole first run on invented data
/// (`IndulasSample`). Nothing is saved, no system dialog can open, the Rutin is not built; every page has a close
/// button and the last page's buttons close.
struct PIndulasReplay: View {
    let name: String
    let onClose: () -> Void
    @State private var welcome = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if welcome {
                PWelcomePage(onInvite: { welcome = false }, onAccount: { welcome = false })
                    .transition(.opacity)
            } else {
                PIndulasFlow(name: name, driver: IndulasSample(), start: .nem, buildsRutin: false, onDone: onClose)
                    .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: welcome)
        .environment(\.pcStepClose, PCStepClose(onClose))
    }
}
