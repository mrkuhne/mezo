import SwiftUI
import BoopCore
import BoopDesign

/// Test in the Menta look — placeholder until the page is built (same callbacks as `TestTab`).
struct MentaTestPage: View {
    let onSleep: () -> Void
    let onWeight: () -> Void
    var onTestadatok: () -> Void = {}

    var body: some View {
        MTPage(tab: .test) {
            MTEmpty(object: "scale", title: "Test — készül", text: "Az oldal a Menta arculatban épül.")
                .mtMargin()
        }
    }
}
