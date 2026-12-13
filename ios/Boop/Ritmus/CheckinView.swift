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
            if flow.saved != nil {
                if ZMLook.isOn { ZMCheckinDone(env: env, flow: flow, onClose: onClose).transition(.opacity) }   // Atlas · Zúzmara
                else { CheckinDone(env: env, flow: flow, motion: motion, onClose: onClose).transition(.opacity) }
            } else if ZMLook.isOn { zmQuestion }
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

    /// The same inputs in the Zúzmara look (+ the answers so far, for the window's weather).
    private var zmQuestion: some View {
        ZMCheckinQuestionScreen(
            questions: flow.questions, index: flow.index, value: flow.value, painGate: flow.painStage == .gate,
            picked: flow.picked, canGoBack: flow.canGoBack, canQuickExit: flow.canQuickExit && !flow.isCatchUp,
            saving: flow.saving, isLast: flow.isLast, trailingLabel: flow.momentLabel,
            subtitle: flow.isCatchUp ? "Ahogy akkor voltál." : nil,
            notice: flow.index == 0 ? flow.overwriteNotice : nil, problem: flow.saveProblem,
            answered: flow.run.values,
            onClose: onClose, onBack: { flow.back() }, onSetValue: { flow.setValue($0) },
            onNext: { Task { await flow.next() } }, onSkip: { Task { await flow.skip() } },
            onPain: { yes in Task { await flow.answerPain(yes) } }, onToggle: { flow.toggleOption($0) },
            onQuickExit: { Task { await flow.quickExit() } })
    }

    private var question: some View {
        CheckinQuestionScreen(
            questions: flow.questions, index: flow.index, value: flow.value, painGate: flow.painStage == .gate,
            picked: flow.picked, canGoBack: flow.canGoBack, canQuickExit: flow.canQuickExit && !flow.isCatchUp,
            saving: flow.saving, isLast: flow.isLast, trailingLabel: flow.momentLabel,
            subtitle: flow.isCatchUp ? "Ahogy akkor voltál." : nil,
            notice: flow.index == 0 ? flow.overwriteNotice : nil, problem: flow.saveProblem,
            onClose: onClose, onBack: { flow.back() }, onSetValue: { flow.setValue($0) },
            onNext: { Task { await flow.next() } }, onSkip: { Task { await flow.skip() } },
            onPain: { yes in Task { await flow.answerPain(yes) } }, onToggle: { flow.toggleOption($0) },
            onQuickExit: { Task { await flow.quickExit() } })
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
