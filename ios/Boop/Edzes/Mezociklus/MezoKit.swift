import SwiftUI
import BoopCore
import BoopDesign

// The Mezociklus tab's shared pieces (mezo-r36n9.177): the weeks as little bars, the „how much got done" ring, the
// tags, and the one place the tab's sheets and pages are presented — so the room and the simulator preview run the
// same wiring. Look: the accepted spike (`spike/boop-mezociklus`, round 2).

// MARK: - Graphics

/// The weeks as little bars — the shape of a mezociklus at a glance. A rest week is a dashed outline.
struct MezoMiniCurve: View {
    let loads: [Double]
    var lit = false
    var current: Int?
    var height: CGFloat = 34

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(loads.enumerated()), id: \.offset) { i, load in
                let rest = load < 0.35
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(rest ? AnyShapeStyle(Color.clear)
                               : AnyShapeStyle(i + 1 == current ? VK.terheles : (lit ? VK.terheles.opacity(0.85) : VK.ink.opacity(0.4))))
                    .overlay(rest ? RoundedRectangle(cornerRadius: 2.5)
                        .stroke(VK.ink3, style: StrokeStyle(lineWidth: 1, dash: [2, 2])) : nil)
                    .frame(height: CGFloat(max(load, 0.1)) * height)
            }
        }
        .frame(height: height, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// The body-map heat of a card.
func mezoHeat(_ m: MezoCard) -> [NKBodyHeat] {
    m.heat.map { NKBodyHeat(muscle: $0.key, level: $0.value) }.sorted { $0.muscle < $1.muscle }
}

/// „6 hét · felső-alsó".
func mezoLine(_ m: MezoCard) -> String {
    [m.weeks > 0 ? "\(m.weeks) hét" : nil, m.split].compactMap { $0 }.joined(separator: " · ")
}

// MARK: - Routes

/// A full page opened from the tab.
enum MezoCover: Identifiable, Hashable {
    case list
    case detail(MezoCard)
    /// A closed run's zárójelentés (`blockId`).
    case report(String)

    var id: String {
        switch self {
        case .list: "list"
        case .detail(let c): "detail-\(c.id)"
        case .report(let id): "report-\(id)"
        }
    }

    static func == (a: MezoCover, b: MezoCover) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// A card is a navigation value (its page is pushed, mezo-r36n9.358); it is identified by its id.
extension MezoCard: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// A sheet over the tab, about the running one.
enum MezoSheet: Identifiable {
    case restart(MezoCard), close(MezoCard)
    var id: String {
        switch self {
        case .restart(let c): "restart-\(c.id)"
        case .close(let c): "close-\(c.id)"
        }
    }
}

/// What the tab and the preview hold to drive the flow.
struct MezoFlowState {
    var cover: MezoCover?
    var sheet: MezoSheet?
    /// „Mentés a sablonba" waiting for its confirmation.
    var saveRunning: MezoCard?
}

/// The builder for a mezociklus that is not the running one — a template, a planned run, a closed run's template.
/// A closed run with no template yet gets one first (the server materializes it; nothing starts).
@MainActor func mezoEditor(for card: MezoCard, plan: PlanClient) async -> BlockBuilderModel? {
    switch card.kind {
    case .template:
        return card.templateId.map { BlockBuilderModel(client: plan, source: .template(id: $0)) }
    case .planned:
        return card.blockId.map { BlockBuilderModel(client: plan, source: .run(id: $0)) }
    case .closed:
        if let t = card.templateId { return BlockBuilderModel(client: plan, source: .template(id: t)) }
        guard let id = card.blockId, let t = try? await plan.rerun(id: id) else { return nil }
        return BlockBuilderModel(client: plan, source: .template(id: t))
    case .running, .paused:
        return BlockBuilderModel(client: plan)
    }
}

extension View {
    /// The tab's sheets, pages and the save confirmation. `onChanged` runs after anything that changed the server's
    /// mezociklusok (the room re-reads its block and week).
    func mezoFlow(_ state: Binding<MezoFlowState>, model: MezociklusokModel?, plan: PlanClient?, hue: Hue,
                  toast: Binding<String?>, onNewBlock: (() -> Void)? = nil, onYear: (() -> Void)? = nil,
                  onChanged: @escaping () -> Void) -> some View {
        modifier(MezoFlowModifier(state: state, model: model, plan: plan, hue: hue, toast: toast, onNewBlock: onNewBlock,
                                  onYear: onYear, onChanged: onChanged))
    }
}

private struct MezoFlowModifier: ViewModifier {
    @Binding var state: MezoFlowState
    let model: MezociklusokModel?
    let plan: PlanClient?
    let hue: Hue
    @Binding var toast: String?
    let onNewBlock: (() -> Void)?
    let onYear: (() -> Void)?
    let onChanged: () -> Void

    /// A page of the room cannot rise over the cover that is still going down.
    private func afterCover(_ f: (() -> Void)?) {
        state.cover = nil
        guard let f else { return }
        Task { try? await Task.sleep(for: .milliseconds(450)); f() }
    }

    func body(content: Content) -> some View {
        content
            .sheet(item: $state.sheet) { sheet in
                Group {
                    if let model {
                        switch sheet {
                        case .restart(let card):
                            MezoRestartSheet(card: card, model: model, hue: hue,
                                             onDone: { state.sheet = nil; toast = "Újraindítva · 1. hét"; onChanged() },
                                             onCancel: { state.sheet = nil })
                        case .close(let card):
                            MezoCloseSheet(card: card, model: model, hue: hue,
                                           onClosed: { closed in
                                               state.sheet = nil
                                               onChanged()
                                               // The sheet must be gone before a cover can come up over the room.
                                               Task { try? await Task.sleep(for: .milliseconds(450)); state.cover = .report(closed.id) }
                                           },
                                           onCancel: { state.sheet = nil })
                        }
                    }
                }
                .vkSheetStyle([.large])
            }
            .navigationDestination(item: $state.cover) { cover in
                Group { if let model, let plan {
                    switch cover {
                    case .list:
                        MezoHomePage(model: model, plan: plan, hue: hue, canCreate: onNewBlock != nil,
                                     onBack: { state.cover = nil },
                                     onStarted: { message in state.cover = nil; toast = message; onChanged() },
                                     onChanged: onChanged,
                                     onNewBlock: { afterCover(onNewBlock) },
                                     onYear: { afterCover(onYear) })
                            .vkZoomPage("mezo-all")
                    case .detail(let card):
                        MezoDetailPage(card: card, model: model, plan: plan, hue: hue,
                                       onBack: { state.cover = nil },
                                       onStarted: { message in state.cover = nil; toast = message; onChanged() },
                                       onDeleted: { text in state.cover = nil; toast = text; onChanged() })
                    case .report(let id):
                        MezoReportPage(blockId: id, plan: plan, hue: hue) { state.cover = nil }
                    }
                } }
                .vkPage()
            }
            .confirmationDialog("Felülírod a sablont?", isPresented: Binding(
                get: { state.saveRunning != nil }, set: { if !$0 { state.saveRunning = nil } }), titleVisibility: .visible,
                                presenting: state.saveRunning) { card in
                Button("Mentés a sablonba") {
                    Task {
                        if await model?.saveToTemplate(running: card) == true { toast = "A sablon frissült" }
                        else { toast = model?.lastError ?? MezociklusokModel.message(.server) }
                    }
                }
                Button("Mégse", role: .cancel) {}
            } message: { card in
                Text("A „\(card.title)” sablon a mostani állapottal íródik felül. A későbbi indítások már így jönnek.")
            }
    }
}

/// „a 6-ból", „az 5-ből", „a 4-ből" — the article and the suffix follow the number's sound.
func mezoOf(_ n: Int) -> String { "\(evesNumArticle(n)) \(n)-\(evesBolBol(n))" }
