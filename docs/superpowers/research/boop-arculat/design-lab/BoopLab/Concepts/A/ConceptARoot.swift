import SwiftUI

/// Placeholder until the concept is built.
struct ConceptARoot: View {
    @Environment(\.pal) private var pal
    var body: some View { Text("A").font(.largeTitle).foregroundStyle(pal.ink) }
}
