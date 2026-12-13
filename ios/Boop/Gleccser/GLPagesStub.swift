import SwiftUI
import BoopCore
import BoopDesign

// Temporary hosts: the old pages inside the new shell, replaced one by one by the Gleccser pages.

struct GLNaploPage: View {
    let onTab: (VKTab) -> Void
    var onHeted: () -> Void = {}
    var body: some View { NaploPage(onTab: onTab, onHeted: onHeted) }
}
