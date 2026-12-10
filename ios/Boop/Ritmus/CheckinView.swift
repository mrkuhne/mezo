import SwiftUI
import BoopCore
import BoopDesign

/// The full-screen check-in (spec §5.2; mezo-r36n9.340 spec §5.7, the approved spike): a moving gradient ground in the
/// item's hues, the label and the question, a drawn figure acting the value out, and a big dial (drag or tap);
/// *Tovább* keeps it, *Kihagyom* leaves it out, the back arrow (or a swipe from the left edge) returns to the previous
/// answer, "Most csak ennyi" (from the second item) saves what is answered. Pain asks Nem / Igen first; Igen opens the
/// regions and the intensity. After saving it turns into the payoff (`CheckinDone`). Presented as a full-screen cover
/// at page level (boop-ios.md §9).
struct CheckinView: View {
    let env: RitmusEnvironment
    let onClose: () -> Void
    @State private var flow: CheckinFlow
    @State private var motion = OrbMotion()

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
        .vkScheme()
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
    private var look: CheckinLook { CheckinPalette.look(q.key) }
    private var painGate: Bool { q.kind == .pain && flow.painStage == .gate }
    private var showsChips: Bool { q.kind == .craving || (q.kind == .pain && !painGate) }

    private var question: some View {
        GeometryReader { geo in
            let dial = min(geo.size.width * 0.62, 290)
            ZStack {
                CheckinMeshGround(look: look)
                    .animation(.easeInOut(duration: 0.6), value: flow.index)
                VStack(spacing: 0) {
                    topBar
                    header
                        .id(flow.index).transition(.opacity)
                    CheckinFigure(kind: look.figure, value: painGate ? 1 : flow.value, hue: look.strong, variant: flow.picked.last)
                        .padding(.top, 8)
                        .id("fig\(flow.index)").transition(.scale(scale: 0.8).combined(with: .opacity))
                    Spacer(minLength: 0)
                    if painGate { gate } else { answerArea(dial: showsChips ? dial * 0.72 : dial) }
                    if let problem = flow.saveProblem {
                        Text(problem).font(.footnote).foregroundStyle(.white).multilineTextAlignment(.center)
                            .padding(.horizontal, 24).padding(.bottom, 6)
                    }
                }
                .animation(.easeInOut(duration: 0.45), value: flow.index)
                .animation(.easeInOut(duration: 0.35), value: flow.painStage)
            }
        }
        .environment(\.colorScheme, .dark)
        .overlay(alignment: .leading) {
            // a swipe to the right from the screen's left edge = back (as everywhere on iPhone)
            Color.clear.frame(width: 24).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 20).onEnded { g in
                    if g.translation.width > 60 { withAnimation(.easeInOut(duration: 0.45)) { flow.back() } }
                })
                .accessibilityHidden(true)
        }
    }

    private var topBar: some View {
        HStack {
            Group {
                if flow.canGoBack {
                    VKCloseButton(symbol: "chevron.left", label: "Vissza az előző kérdésre") {
                        withAnimation(.easeInOut(duration: 0.45)) { flow.back() }
                    }
                } else {
                    VKCloseButton(symbol: "chevron.down", label: "Bezárom", action: onClose)
                }
            }
            .frame(width: 110, alignment: .leading)
            Spacer(minLength: 4)
            HStack(spacing: 5) {
                ForEach(flow.questions.indices, id: \.self) { k in
                    Capsule().fill(k <= flow.index ? Color.white : Color.white.opacity(0.35))
                        .frame(width: k == flow.index ? 16 : 5, height: 5)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: flow.index)
            .accessibilityElement()
            .accessibilityLabel("\(flow.index + 1). kérdés a \(flow.questions.count)-ból")
            Spacer(minLength: 4)
            Group {
                if flow.isCatchUp {
                    Text(flow.momentLabel).font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1).minimumScaleFactor(0.8)
                } else if flow.canQuickExit {
                    Button { Task { await flow.quickExit() } } label: {
                        Text("Most csak ennyi").font(.footnote.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                            .padding(.horizontal, 12).frame(minHeight: 36).glassEffect(.regular.interactive(), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .disabled(flow.saving)
                } else {
                    Text(flow.momentLabel).font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.85)).fixedSize()
                }
            }
            .frame(width: 110, alignment: .trailing)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, 16).padding(.top, 8)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text(q.label.uppercased()).font(.subheadline.weight(.semibold)).tracking(1.2).foregroundStyle(.white.opacity(0.8))
            if flow.isCatchUp { Text("Ahogy akkor voltál.").font(.subheadline).foregroundStyle(.white.opacity(0.8)) }
            Text(q.question).font(.title.weight(.bold)).foregroundStyle(.white).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if flow.index == 0, let notice = flow.overwriteNotice {
                Text(notice).font(.subheadline).foregroundStyle(.white).multilineTextAlignment(.center)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Capsule().fill(.white.opacity(0.14)))
            }
        }
        .padding(.horizontal, 28).padding(.top, 16)
    }

    /// Pain first asks whether anything hurts.
    private var gate: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                VKButton("Nem", primary: false) { Task { await flow.answerPain(false) } }
                VKButton("Igen") { withAnimation(.easeInOut(duration: 0.35)) { Task { await flow.answerPain(true) } } }
            }
            .padding(.horizontal, 28)
            Spacer(minLength: 8)
            VKButton("Kihagyom", primary: false) { Task { await flow.skip() } }.frame(width: 160).padding(.bottom, 12)
        }
        .disabled(flow.saving)
    }

    private func answerArea(dial: CGFloat) -> some View {
        VStack(spacing: 0) {
            if showsChips {
                ChipFlow(spacing: 8) {
                    ForEach(q.options, id: \.id) { option in
                        VKChip(option.label, on: flow.isSelected(option.id)) {
                            withAnimation(.spring(response: 0.3)) { flow.toggleOption(option.id) }
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 6)
                .sensoryFeedback(.selection, trigger: flow.picked)
                if q.kind == .pain {
                    Text("Hol fáj? Aztán: mennyire?").font(.footnote).foregroundStyle(.white.opacity(0.75))
                }
            }
            CheckinDial(value: flow.value, label: q.label, hue: look.hue, size: dial) { flow.setValue($0) }
            HStack { Text(q.low); Spacer(); Text(q.high) }
                .font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.8))
                .padding(.horizontal, 40).padding(.top, -6)
                .accessibilityHidden(true)
            Spacer(minLength: 8)
            HStack(spacing: 10) {
                VKButton("Kihagyom", primary: false) { Task { await flow.skip() } }.frame(width: 140)
                VKButton(flow.isLast ? "Kész" : "Tovább") { Task { await flow.next() } }
            }
            .disabled(flow.saving)
            .padding(.horizontal, 20).padding(.bottom, 12)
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
