import SwiftUI
import BoopCore
import BoopDesign

// The „less text" helpers of the Zúzmara main pages (mezo-r36n9.439): a title or sentence the graphic already says is
// taken off the screen but stays for VoiceOver.

extension View {
    /// A section whose visible title was dropped (the content says what it is): VoiceOver still enters it by name.
    func zmSilentTitle(_ title: String) -> some View {
        accessibilityElement(children: .contain).accessibilityLabel(title)
    }
}
