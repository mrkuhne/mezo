import SwiftUI
import BoopCore
import BoopDesign

/// The Étel tab: the food page as a main page. The page's own state, stores and every sub-page stay `KajaRoot`'s;
/// as a tab root it has no back, follows the shell's shared day and wears the Gleccser composition (`GLEtelPage`).
struct GLEtelTab: View {
    @Binding var start: KajaRoot.Week?
    var body: some View { KajaRoot(onClose: {}, asTab: true, startLink: $start) }
}
