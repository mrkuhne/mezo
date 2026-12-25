import BoopDesign
import BoopShared
import SwiftUI
import WidgetKit

/// Tells the widgets which look to wear (rebuild row 31, `mezo-r36n9.421.77`): the „Új kinézet" switch and the
/// profile's sex field are copied into the shared Keychain (`WidgetLookStore`) whenever either changes, and the
/// widgets are redrawn. The running workout's card gets the switch with its own state (`WorkoutActivityController`).
@MainActor enum WidgetLookWriter {
    static func sync(sex: String?) {
        // the character belongs to the new look: with the switch off nothing of the profile is stored
        let look = WidgetLook(porcelan: PCLook.on, sex: PCLook.on ? sex : nil)
        if WidgetLookStore.save(look) { WidgetCenter.shared.reloadAllTimelines() }
    }
}

/// Kept in its own invisible view, like the other triggers of the root: it follows the stored switch, the figure and
/// the app coming to the front (the first run after an update writes the item once).
struct WidgetLookTriggers: View {
    let sex: String?
    @AppStorage(PCLook.key) private var stored = false
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        Color.clear
            .task(id: sex) { WidgetLookWriter.sync(sex: sex) }
            .onChange(of: stored) { WidgetLookWriter.sync(sex: sex) }
            .onChange(of: scenePhase) { _, phase in if phase == .active { WidgetLookWriter.sync(sex: sex) } }
    }
}
