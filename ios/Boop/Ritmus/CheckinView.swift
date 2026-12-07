import SwiftUI
import BoopCore
import BoopDesign

/// The full-screen check-in (spec §5.2; new look S6 `mezo-r36n9.288.10`, spec §11): a lit head in the item's tone, the
/// label and the question, and a large ring whose arc is the answer — swipe up or down on it (26 pt a step,
/// a soft haptic each), *Tovább* keeps it, *Kihagyom* leaves it out, "Most csak ennyi" (from the second item) saves
/// what is answered. After saving it turns into the payoff (`CheckinDone`). Presented as a full-screen cover at page
/// level (boop-ios.md §9).
struct CheckinView: View {
    let env: RitmusEnvironment
    let onClose: () -> Void
    @State private var flow: CheckinFlow
    @State private var motion = OrbMotion()
    @State private var swiping = false

    init(env: RitmusEnvironment, catchUp: CheckinFlow.CatchUp? = nil, onClose: @escaping () -> Void) {
        self.env = env; self.onClose = onClose
        _flow = State(initialValue: CheckinFlow(env: env, catchUp: catchUp))
    }

    var body: some View {
        Group {
            if flow.saved != nil { CheckinDone(env: env, flow: flow, motion: motion, onClose: onClose).transition(.opacity) }
            else { question }
        }
        .animation(.easeInOut(duration: 0.5), value: flow.saved != nil)
        .preferredColorScheme(.dark)
        .onDisappear { motion.stop() }
        .task {
            #if DEBUG
            if UserDefaults.standard.string(forKey: "previewOpen") == "checkinDone" { await flow.previewSave(); return }
            #endif
            await env.refreshPlans(flow.date)
            flow.refreshQuestions()
        }
    }

    // MARK: - The question

    private var q: CheckInQuestion { flow.current }
    private var look: (tone: VKHeroTone, ring: VKHue) { Self.look(for: q) }

    private var question: some View {
        ZStack(alignment: .top) {
            VK.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    topBar
                    header
                }
                .padding(.bottom, 26)
                .background { VKHeroPanel(tone: look.tone).animation(.easeInOut(duration: 0.6), value: flow.index) }
                Spacer(minLength: 12)
                answerArea
                Spacer(minLength: 12)
                if let problem = flow.saveProblem {
                    Text(problem).font(.footnote).foregroundStyle(VK.worse).multilineTextAlignment(.center)
                        .padding(.horizontal, 24).padding(.bottom, 10)
                }
                buttons
            }
        }
    }

    private var topBar: some View {
        HStack {
            VKCloseButton(symbol: "chevron.down", label: "Bezárom", action: onClose)
            Spacer()
            HStack(spacing: 6) {
                ForEach(flow.questions.indices, id: \.self) { k in
                    Capsule().fill(k <= flow.index ? VK.ink : VK.ink3).frame(width: k == flow.index ? 22 : 7, height: 7)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: flow.index)
            .accessibilityElement()
            .accessibilityLabel("\(flow.index + 1). kérdés a \(flow.questions.count)-ból")
            Spacer()
            Group {
                if flow.isCatchUp {
                    Text(flow.momentLabel).font(.footnote.weight(.medium)).foregroundStyle(VK.ink2).lineLimit(1).minimumScaleFactor(0.8)
                } else if flow.canQuickExit {
                    Button { Task { await flow.quickExit() } } label: {
                        Text("Most csak ennyi").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1)
                            .padding(.horizontal, 12).frame(minHeight: 36).glassEffect(.regular.interactive(), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .disabled(flow.saving)
                } else {
                    Text(flow.momentLabel).font(.footnote.weight(.medium)).foregroundStyle(VK.ink2).fixedSize()
                }
            }
            .frame(width: 130, alignment: .trailing)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .padding(.horizontal, 16).padding(.top, 8)
    }

    private var header: some View {
        VStack(spacing: 10) {
            Text(q.label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            if flow.isCatchUp { Text("Ahogy akkor voltál.").font(.subheadline).foregroundStyle(VK.ink2) }
            Text(q.question).font(.title.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let why = q.why {
                HStack(alignment: .top, spacing: 8) {
                    VKBoopDot(size: 16).padding(.top, 2)
                    Text(why).font(.subheadline).foregroundStyle(VK.ink.opacity(0.82)).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 6)
            }
            if flow.index == 0, let notice = flow.overwriteNotice {
                Text(notice).font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Capsule().fill(.white.opacity(0.08)))
            }
        }
        .padding(.horizontal, 28).padding(.top, 26)
        .id(flow.index).transition(.opacity)
    }

    @ViewBuilder private var answerArea: some View {
        switch q.kind {
        case .pain where flow.painStage == .gate:
            HStack(spacing: 12) {
                VKButton("Nem", primary: false) { Task { await flow.answerPain(false) } }
                VKButton("Igen") { Task { await flow.answerPain(true) } }
            }
            .padding(.horizontal, 28)
        case .pain:
            VStack(spacing: 14) {
                chips
                dial(size: 150)
                hint("Mennyire fáj? · húzd fel vagy le")
            }
        case .craving:
            VStack(spacing: 14) {
                dial(size: 170)
                hint(hintText)
                chips
            }
        case .scale:
            VStack(spacing: 8) {
                dial(size: 200)
                hint(hintText)
            }
        }
    }

    private var hintText: String {
        flow.previous.map { "Húzd fel vagy le · legutóbb \($0) volt" } ?? "Húzd fel vagy le"
    }

    private func hint(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(VK.ink3).padding(.top, 4)
    }

    /// The ring is the answer: swipe up or down on it, the arc follows (26 pt a step, a soft haptic each).
    private func dial(size: CGFloat) -> some View {
        let v = flow.value
        return ZStack {
            VKRing(spec: VKRingSpec(value: max(0.02, Double(v) / 10), hue: look.ring), size: size, stroke: 16, sweeps: false)
            VStack(spacing: 0) {
                Text("\(v)").font(.system(size: size * 0.32, weight: .light)).monospacedDigit().foregroundStyle(VK.ink)
                    .contentTransition(.numericText(value: Double(v)))
                Text("a 10-ből").font(.footnote.weight(.medium)).foregroundStyle(VK.ink3)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .allowsHitTesting(false)
        }
        .frame(width: size * 1.36, height: size * 1.2)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { g in
                    if !swiping { swiping = true; flow.beginSwipe() }
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { _ = flow.swipe(dy: g.translation.height) }
                }
                .onEnded { _ in swiping = false; flow.endSwipe() }
        )
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.45), trigger: v)
        .accessibilityElement()
        .accessibilityLabel("\(q.label): \(v) a 10-ből")
        .accessibilityAdjustableAction { direction in
            flow.beginSwipe()
            _ = flow.swipe(dy: direction == .increment ? -CheckinFlow.stepHeight : CheckinFlow.stepHeight)
            flow.endSwipe()
        }
    }

    /// Pain regions / craving kinds: one tap toggles.
    private var chips: some View {
        ChipFlow(spacing: 8) {
            ForEach(q.options, id: \.id) { option in
                VKChip(option.label, on: flow.isSelected(option.id)) { flow.toggleOption(option.id) }
            }
        }
        .padding(.horizontal, 24)
        .sensoryFeedback(.selection, trigger: flow.painRegions + flow.cravingKinds)
    }

    @ViewBuilder private var buttons: some View {
        HStack(spacing: 10) {
            if q.kind == .pain && flow.painStage == .gate {
                VKButton("Kihagyom", primary: false) { Task { await flow.skip() } }
            } else {
                VKButton("Kihagyom", primary: false) { Task { await flow.skip() } }.frame(width: 140)
                VKButton(flow.isLast ? "Kész" : "Tovább") { Task { await flow.next() } }
            }
        }
        .disabled(flow.saving)
        .padding(.horizontal, 20).padding(.bottom, 20)
    }

    /// The item's light and ring in the new look (S6): energia the load's orange, test the recovery green,
    /// fejtisztaság the sleep violet; hangulat, feszültség and the question of the day Ma's warm lighting.
    static func look(for q: CheckInQuestion) -> (tone: VKHeroTone, ring: VKHue) {
        switch q.key {
        case "energy": (.terheles, .terheles)
        case "body": (.regeneracio, .regeneracio)
        case "mental": (.alvas, .alvas)
        case "stress": (.naplo, VKHue(strong: VK.fat, light: Color(red: 0.70, green: 0.82, blue: 1.0)))
        default: (.ma, VKHue(strong: VK.protein, light: Color(red: 1.0, green: 0.70, blue: 0.78)))
        }
    }
}

/// Lays chips out in rows, wrapping to the width, each row centred.
struct ChipFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = self.rows(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.minX + (bounds.width - row.width) / 2
            for i in row.items {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: .unspecified)
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var items: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].items.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width, !rows[rows.count - 1].items.isEmpty {
                rows.append(Row())
            }
            let r = rows.count - 1
            rows[r].width += rows[r].items.isEmpty ? size.width : size.width + spacing
            rows[r].height = max(rows[r].height, size.height)
            rows[r].items.append(i)
        }
        return rows.filter { !$0.items.isEmpty }
    }
}
