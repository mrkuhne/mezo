import SwiftUI
import BoopDesign

// ATLAS · Porcelán — „Hogy ment?", the closing note (Átépítés 19, `mezo-r36n9.421.42`). An extension of
// `ClosingNoteSheet`: the same draft, the same limit (`ClosingNotes.limit`, cut by `clean` only past it), the same
// hand-over (`onSave`; whoever presents it closes it, never a `dismiss` that could reach the ceremony). The canon's sheet:
// the title big on the left, the writing scene beside it, the field in a well, the one saving action bottom right.

extension ClosingNoteSheet {
    var porcelainFace: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 8) {
                    Text("Hogy ment?").font(PCFont.page).foregroundStyle(PC.ink)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .accessibilityAddTraits(.isHeader)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // The figure steps out while he types and at the accessibility sizes (`kanon.md` §6).
                    if !focused && !type.isAccessibilitySize {
                        PCHeadFigure("iras", height: 110, maxWidth: 110, melts: true)
                    }
                }
                TextField("", text: $draft, axis: .vertical)
                    .font(PCFont.body).foregroundStyle(PC.ink).lineLimit(type.isAccessibilitySize ? 2...3 : 4...10)
                    .focused($focused)
                    .accessibilityLabel("Írd ide, ha van mit.")
                    .overlay(alignment: .topLeading) {
                        if draft.isEmpty {
                            Text("Írd ide, ha van mit.").font(PCFont.body).foregroundStyle(PC.ink3)
                                .allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    .padding(16)
                    .background { PCPressed(radius: PC.wellRadius) }
                    .onChange(of: draft) {
                        if draft.utf16.count > ClosingNotes.limit { draft = ClosingNotes.clean(draft) }
                    }
            }
            .padding(.horizontal, PC.margin).padding(.top, 26).padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .background { PCGround(lean: .pale).ignoresSafeArea() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PCSheetFoot("Mentem") { onSave(draft) }
                .padding(.horizontal, PC.margin).padding(.vertical, 12)
        }
        .environment(\.pcSkin, .edzes)
        .pcSheetStyle([.medium, .large])
        .onAppear { focused = true }
    }
}
