import SwiftUI
import BoopCore
import BoopDesign

/// Step 4, Köszönés: Atlas greets at sunrise. Same behaviour as the classic `HelloStep`: no button — the flow lets the
/// moment breathe (a spinner under the text), then marks onboarding done and the shell opens.
struct ZMHelloStep: View {
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            let h: CGFloat = type.isAccessibilitySize ? 170 : (geo.size.height < 720 ? 250 : 340)
            VStack(spacing: 0) {
                Color.clear.frame(height: h)
                    .overlay(alignment: .bottom) { ZMOnbStepDots(current: 4, total: 4).padding(.bottom, 12) }
                ScrollView {
                    VStack(spacing: 10) {
                        ZMGlyphView(.atlas, size: 30, weight: 1.5).zmInk(.accent).padding(.top, 4)
                        ZMLabel("Minden megvan", ink: .accent)
                        Text("Szia, Atlas vagyok").font(.largeTitle.weight(.light)).zmInk(.primary)
                            .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                        Text("Innentől én viszem a reggeleidet.").font(.subheadline.weight(.medium)).zmInk(.secondary)
                            .multilineTextAlignment(.center)
                        Text("Holnap reggeltől én kezdem a napod: az alvásodból, a naptáradból és a tervedből mondom meg, mire figyelj. Ez a kis jégkristály vagyok én — itt találsz, ha kérdeznél.")
                            .font(.zmVoice).lineSpacing(3).zmInk(.primary).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true).padding(.top, 8)
                        ProgressView().tint(ZM.glacier).padding(.top, 18)
                    }
                    .padding(.horizontal, 28).padding(.top, 20).padding(.bottom, 24)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(alignment: .top) {
                ZMOnbWindowArt(stage: .koszones)
                    .frame(height: h + top)
                    .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30, style: .continuous))
                    .shadow(color: ZM.milkShade, radius: 8, y: 3)
                    .ignoresSafeArea(edges: .top)
            }
        }
        .background { ZMGround().ignoresSafeArea() }
    }
}
