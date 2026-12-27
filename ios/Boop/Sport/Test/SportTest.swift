import SwiftUI
import BoopCore
import BoopDesign

/// The „miért?" page of one Test hint, in the new look.
struct SportWhySheet: View {
    let why: SportWhy
    var body: some View {
        PSportWhyPage(why: why)
    }
}
