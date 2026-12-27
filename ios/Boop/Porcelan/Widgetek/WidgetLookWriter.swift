import BoopDesign
import BoopShared
import SwiftUI
import WidgetKit

/// Tells the widgets which character to draw (rebuild row 31, `mezo-r36n9.421.77`): the profile's sex field is copied
/// into the shared Keychain (`WidgetLookStore`) whenever it changes, and the widgets are redrawn.
@MainActor enum WidgetLookWriter {
    static func sync(sex: String?) {
        // a profile that has not loaded yet (nil) leaves the stored figure alone
        let look = WidgetLook.next(sex: sex, stored: WidgetLookStore.load())
        if WidgetLookStore.save(look) { WidgetCenter.shared.reloadAllTimelines() }
    }

    /// Sign-out: nothing of the account stays on the Home Screen, the character included.
    static func signedOut() {
        if WidgetLookStore.forgetFigure() { WidgetCenter.shared.reloadAllTimelines() }
    }
}

/// Kept in its own invisible view, like the other triggers of the root: it follows the figure and
/// the app coming to the front (the first run after an update writes the item once).
struct WidgetLookTriggers: View {
    let sex: String?
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        Color.clear
            .task(id: sex) { WidgetLookWriter.sync(sex: sex) }
            .onChange(of: scenePhase) { _, phase in if phase == .active { WidgetLookWriter.sync(sex: sex) } }
    }
}
