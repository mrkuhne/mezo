import SwiftUI
import BoopDesign

/// „Hogy ment?": the closing note (mezo-r36n9.240.7). It only hands the text over: whoever presents it closes it, with
/// its own flag, and never with a `dismiss` that could reach the ceremony. Closed any other way, the edit is dropped.
struct ClosingNoteSheet: View {
    let onSave: (String) -> Void
    @State private var draft: String
    @FocusState private var focused: Bool
    @Environment(\.dynamicTypeSize) private var type

    init(initial: String, onSave: @escaping (String) -> Void) {
        self.onSave = onSave
        _draft = State(initialValue: initial)
    }

    var body: some View {
        // It scrolls, so the field and the button can both be reached at the largest text sizes over the keyboard. There
        // the field is short and scrolls inside, and the page follows it as it grows: the line he types stays in sight.
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Hogy ment?").font(.title.weight(.bold)).foregroundStyle(VK.ink)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .accessibilityAddTraits(.isHeader)
                TextField("", text: $draft, axis: .vertical)
                    .font(.body).foregroundStyle(VK.ink).lineLimit(type.isAccessibilitySize ? 2...3 : 4...10)
                    .focused($focused)
                    .accessibilityLabel("Írd ide, ha van mit.")
                    .overlay(alignment: .topLeading) {
                        // The field's own hint is cut to one line.
                        if draft.isEmpty {
                            Text("Írd ide, ha van mit.").font(.body).foregroundStyle(VK.ink3)
                                .allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    .padding(16).background { VKCardBackground(radius: 20) }
                    .onChange(of: draft) {
                        // Only past the limit: `clean` also trims, and a space he is typing must stay.
                        if draft.utf16.count > ClosingNotes.limit { draft = ClosingNotes.clean(draft) }
                    }
            }
            .padding(.horizontal, 20).padding(.top, 30).padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VKWButton(title: "Mentem") { onSave(draft) }
                .padding(.horizontal, 20).padding(.vertical, 12)
                .background(VK.ground)
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(VK.ground).presentationCornerRadius(34).presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .onAppear { focused = true }
    }
}
