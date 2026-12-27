import SwiftUI
import BoopDesign

/// „Hogy ment?": the closing note (mezo-r36n9.240.7). It only hands the text over: whoever presents it closes it, with
/// its own flag, and never with a `dismiss` that could reach the ceremony. Closed any other way, the edit is dropped.
struct ClosingNoteSheet: View {
    let onSave: (String) -> Void
    @State var draft: String
    @FocusState var focused: Bool
    @Environment(\.dynamicTypeSize) var type

    init(initial: String, onSave: @escaping (String) -> Void) {
        self.onSave = onSave
        _draft = State(initialValue: initial)
    }

    var body: some View {
        porcelainFace
    }

}
