import SwiftUI
import BoopCore
import BoopDesign

/// The „miért?" page of one Test hint.
struct SportWhySheet: View {
    let why: SportWhy
    var body: some View {
        PSportWhyPage(why: why)
    }
}
