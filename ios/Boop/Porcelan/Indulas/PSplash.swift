import SwiftUI
import BoopCore
import BoopDesign

/// The moment before the session is known, in Atlas · Porcelán (Zárás Z3, `mezo-r36n9.421.76`): the ground and the
/// Atlas mark, nothing to read and nothing to tap.
struct PSplash: View {
    var body: some View {
        ZStack {
            PCGround(lean: .pale).ignoresSafeArea()
            PCAtlasMark(size: 72)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
    }
}

/// Signed in, but the server does not answer: the same words and the same one action as the old page. The character
/// stands in when the person's profile is known; otherwise the Atlas mark, dimmed.
struct POffline: View {
    @Environment(Session.self) private var session
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var busy = false

    var body: some View {
        ZStack {
            PCGround(lean: .pale).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    if PCFigure.shows("nincsnet", sex: sex, typeSize: typeSize) {
                        PCCheckinFigure("nincsnet", height: 250) { mark }
                    } else {
                        mark.padding(.top, typeSize.isAccessibilitySize ? 0 : 60)
                    }
                    Text("Nem érem el a szervert.").font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10).accessibilityAddTraits(.isHeader)
                    Text("A belépésed megvan, csak most nem jön válasz. Nézd meg a netet, és próbáld újra.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    PCPrimaryButton(busy ? "Pillanat…" : "Újra próbálom") {
                        guard !busy else { return }
                        busy = true
                        Task { await session.retry(); busy = false }
                    }
                    .padding(.top, 14)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, PC.margin + 8)
                .padding(.top, typeSize.isAccessibilitySize ? 24 : 120)   // at the largest text the action stays near
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var mark: some View {
        PCAtlasMark(size: 70).saturation(0.3).opacity(0.8).accessibilityHidden(true)
    }
}
