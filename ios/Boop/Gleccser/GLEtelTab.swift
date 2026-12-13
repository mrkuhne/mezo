import SwiftUI
import BoopCore
import BoopDesign

struct GLEtelTab: View {
    @Binding var start: KajaRoot.Week?
    var body: some View { KajaRoot(onClose: {}, start: start) }
}
