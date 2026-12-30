import SwiftUI
import BoopCore
import BoopDesign

/// **The recipe workshop in Porcelán** (row 14b): he says what he would like, Atlas answers and the plan takes shape
/// under the talk; „Átnézem" opens the same review. The models belong to `RecipeWorkshopSheet`, which hands them in.
struct PRecipeWorkshop: View {
    @Bindable var model: WorkshopModel
    @Binding var reviewing: RecipeImportModel?
    let profile: SensitivityProfile?
    let starters: [String]
    let makeReview: (WorkshopDraft) -> RecipeImportModel
    let onSaved: (Recipe) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var leaving = false
    @FocusState private var typing: Bool

    var body: some View {
        Group {
            if let reviewing {
                PCSheetPage("Új recept", onClose: { if !reviewing.saving { leaving = true } }) {   // a save on its way finishes first
                    PCSecondaryButton("Vissza a beszélgetéshez", symbol: "chevron.left") { self.reviewing = nil }.disabled(reviewing.saving)
                    PRecipeReview(model: reviewing, profile: profile)
                } foot: {
                    PRecipeReviewFoot(model: reviewing, onSaved: onSaved)
                }
            } else {
                talk
            }
        }
        .environment(\.pcSkin, .etel)
        .pRecipeTypingRoom()
        .interactiveDismissDisabled(reviewing != nil || model.draft != nil)
        .modifier(PRecipeLeaveGuard(asking: $leaving) { dismiss() })
    }

    private var talk: some View {
        ScrollViewReader { scroll in
            PCSheetPage("Mit főzzünk?", scene: "fozes", figureShown: !typing && model.messages.isEmpty,
                        onClose: { if model.draft != nil { leaving = true } else { dismiss() } }) {
                if model.messages.isEmpty {
                    PCSheetNote("A szabályaid és a kamrád szerint találok ki receptet.")
                    ForEach(starters, id: \.self) { s in
                        Button { Task { await model.send(s) } } label: {
                            PCTile(padding: 16, radius: PC.tileRadius) {
                                Text(s).font(PCFont.bodyStrong).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .buttonStyle(PCPress())
                    }
                }
                ForEach(Array(model.messages.enumerated()), id: \.offset) { _, m in bubble(m) }
                if model.busy {
                    HStack(spacing: 10) { ProgressView().tint(PC.ink2); Text("Atlas gondolkodik…").font(PCFont.body).foregroundStyle(PC.ink2) }
                        .accessibilityElement(children: .combine)
                }
                if let d = model.draft, !model.busy { plan(d) }
                Color.clear.frame(height: 1).id("end").accessibilityHidden(true)
            } foot: {
                ask
            }
            .onChange(of: model.messages.count) { _, _ in withAnimation(reduceMotion ? nil : PCMotion.component) { scroll.scrollTo("end", anchor: .bottom) } }
            .onChange(of: model.busy) { _, busy in if !busy { withAnimation(reduceMotion ? nil : PCMotion.component) { scroll.scrollTo("end", anchor: .bottom) } } }
        }
    }

    @ViewBuilder private func bubble(_ m: WorkshopChatMessage) -> some View {
        if m.fromUser {
            HStack {
                Spacer(minLength: 40)
                Text(m.text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16).padding(.vertical, 11).background { PCPressed(radius: 20, tint: .food) }
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("Te: \(m.text)")
        } else {
            PCAtlasNote(text: pRecipeText(m.text))
        }
    }

    /// The recipe as it stands: its name, what goes in, and the way to the review.
    private func plan(_ d: WorkshopDraft) -> some View {
        PCTile(tint: .food, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(d.name).font(PCFont.display(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text("\(d.servings) adag").font(PCFont.body).foregroundStyle(PC.ink2)
                }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(d.lines.enumerated()), id: \.offset) { _, l in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(l.name).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 6)
                                Text("\(PRecipeAmount.show(l.amount)) \(l.unit)").font(PCFont.number(15, .medium, relativeTo: .subheadline)).foregroundStyle(PC.ink2)
                            }
                            if l.source != "pantry" { PRecipePill(text: "nincs a kamrádban") }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                PCPrimaryButton("Átnézem és mentem") { typing = false; reviewing = makeReview(d) }
            }
        }
    }

    private var ask: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let problem = model.problem {
                Text(pRecipeText(problem)).font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .bottom, spacing: 10) {
                TextField("", text: $model.input, prompt: Text(model.draft == nil ? "Mit szeretnél enni?" : "Mit változtassak?").foregroundStyle(PC.ink3), axis: .vertical)
                    .lineLimit(1...4).font(PCFont.body).foregroundStyle(PC.ink).tint(PC.action).focused($typing).submitLabel(.send)
                    .onSubmit { send() }
                    .padding(.horizontal, 18).padding(.vertical, 12).frame(minHeight: 48).background { PCPressed(radius: 24) }
                    .accessibilityLabel("Üzenet Atlasnak")
                PCRoundButton("arrow.up", label: "Küldés", filled: model.canSend, size: 48, action: send).disabled(!model.canSend)
            }
        }
    }

    private func send() { guard model.canSend else { return }; typing = false; Task { await model.send() } }
}
