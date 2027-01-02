import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Porcelán — the check-in, both steps (Átépítés 9 · Bejelentkezés, `mezo-r36n9.421.22`). `CheckinView` is the
/// shared door: it shows this face over `CheckinFlow`, so every entry (the „+" panel, a notification, Ma's expert
/// card, the Napló's moments and catch-ups) lands here and every write is the flow's.
struct PCheckinFace: View {
    let env: RitmusEnvironment
    let flow: CheckinFlow
    let onClose: () -> Void

    var body: some View {
        Group {
            if flow.saved != nil {
                PCheckinDone(env: env, flow: flow, onClose: onClose).transition(.opacity)
            } else {
                PCheckinQuestion(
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
        .environment(\.pcSkin, .ma)
        #if DEBUG
        // stills: `-pCheckinItem pain|painYes|craving|<key>` walks to that question (keeping the shown answers)
        .task {
            guard let want = UserDefaults.standard.string(forKey: "pCheckinItem") else { return }
            let key = want == "painYes" ? "pain" : want
            try? await Task.sleep(for: .milliseconds(600))
            while flow.saved == nil, flow.current.key != key, !flow.isLast {
                if flow.current.kind == .pain, flow.painStage == .gate { await flow.answerPain(false) } else { await flow.next() }
            }
            if want == "painYes", flow.current.key == "pain" { await flow.answerPain(true) }
        }
        #endif
    }
}

/// The payoff after a check-in (the old `CheckinDone`'s content): the four moments and the time with a round close;
/// the lead card in Ma's hue with the character acting out the mood the answers add up to, its name and why; Atlas's
/// line when it arrives; the charts (a dot opens that check-in with what the watch said); what was worked out, what
/// Atlas is learning, a proposal; „Mondj hozzá egy mondatot"; *Kész*.
struct PCheckinDone: View {
    let env: RitmusEnvironment
    let flow: CheckinFlow
    let onClose: () -> Void
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(KapacitasStore.self) private var kapacitas: KapacitasStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: UUID?
    @State private var note: CheckinNoteModel
    @State private var summary: CheckinSummaryModel?
    @State private var ringIn = false

    init(env: RitmusEnvironment, flow: CheckinFlow, onClose: @escaping () -> Void) {
        self.env = env; self.flow = flow; self.onClose = onClose
        _note = State(initialValue: CheckinNoteModel(env: env, flow: flow))
    }

    private var day: DayLedger { env.ledger.ledger(for: flow.date) }
    private var predicted: [Double] {
        guard let brief = morning?.brief, brief.date == flow.date else { return [] }
        return brief.energy.hourly
    }
    private var monday: String { CheckinDone.monday(env, date: flow.date) }

    var body: some View {
        ScrollView {
            VStack(spacing: PC.groupGap) {
                if let summary {
                    VStack(spacing: PC.gap) {
                        topRow(summary)
                        hero(summary)
                        atlasLine
                    }
                    VStack(spacing: PC.gap) {
                        PCheckinCharts(series: summary.series, dots: CheckinDone.dots(day, calendar: env.calendar),
                                       predicted: predicted, labels: CheckinDone.itemLabels, selected: $selected)
                        if let c = day.checkIns.first(where: { $0.id == selected }) {
                            VStack(spacing: 10) {
                                PCCheckInDetail(
                                    heading: "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
                                    pending: env.showsPending(c, date: flow.date), answers: CheckinDone.answers(c), note: c.note,
                                    snapshot: CheckinDone.figures(c))
                                // the server did not take it: a quiet row with Újra, not the "waiting for the net" look
                                if let refused = env.refusal(forCheckIn: c, date: flow.date) {
                                    PCheckinRefused { Task { await env.retry([refused]) } }
                                }
                            }
                            .transition(.opacity)
                        }
                    }
                    let cards = summary.infoCards
                    if !cards.isEmpty {
                        PCheckinInfo(cards: cards, choosing: summary.choosing, deciding: kapacitas?.deciding ?? [],
                                     chooseLighter: { lighter in Task { await summary.choose(lighter: lighter) } },
                                     acceptProposal: { p in Task { await kapacitas?.accept(p, monday: monday); refreshProposals() } },
                                     declineProposal: { p in Task { await kapacitas?.decline(p, monday: monday); refreshProposals() } })
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    PCVoiceRow(phase: note.voice, prompt: "Mondj hozzá egy mondatot", micEnabled: env.recorder != nil,
                               onMic: note.mic, onTyped: note.typed)
                    if let problem = note.micProblem ?? flow.saveProblem {
                        Text(problem).font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)
                    }
                }
                PCPrimaryButton("Kész", action: onClose).padding(.bottom, 24)
            }
            .padding(.horizontal, PC.margin)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: flow.line)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: selected)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { PCGround(lean: .cool) }
        .task {
            guard summary == nil, let saved = flow.saved else { return }
            let model = CheckinSummaryModel(env: env, checkIn: saved.checkIn, date: saved.date, brief: morning?.brief)
            summary = model
            refreshProposals()
            withAnimation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.6).delay(0.3)) { ringIn = true }
            await model.load()
            if let kapacitas, kapacitas.weeks[monday] == nil { await kapacitas.loadWeek(monday: monday); refreshProposals() }
        }
        .onChange(of: morning?.brief) { _, b in summary?.briefChanged(b) }
        .pcHaptic(.success, trigger: ringIn) { _, new in new && (summary?.celebrate ?? false) }
        .onDisappear { note.leave() }
    }

    private func refreshProposals() {
        summary?.proposals = kapacitas?.weeks[monday]?.proposals ?? []
    }

    // MARK: - The head

    /// The four moments (Reggel · Délben · Délután · Este; the one just saved fills in, all four glow), the moment's
    /// name and time, and the round close.
    private func topRow(_ s: CheckinSummaryModel) -> some View {
        let savedIndex = CheckinSummaryModel.slots.firstIndex(of: flow.saved?.checkIn.slot ?? "")
        return HStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(0..<4, id: \.self) { k in
                    let on = s.fourDone[k] && (k != savedIndex || ringIn)
                    Capsule().fill(on ? PCHue.recovery.strong : PC.ink3.opacity(0.25)).frame(width: 16, height: 6)
                }
            }
            .shadow(color: PCHue.recovery.strong.opacity(s.celebrate && ringIn ? 0.7 : 0), radius: 6)
            .accessibilityElement()
            .accessibilityLabel("\(s.fourDone.filter { $0 }.count) bejelentkezés kész a négyből")
            Text(s.overline).font(PCFont.label).tracking(1.4).foregroundStyle(PC.ink2)
                .lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            PCRoundButton("chevron.down", label: "Bezárom", size: 40, action: onClose)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.top, 8)
    }

    /// The one coloured card: the mood's name and why, the character acting it out.
    private func hero(_ s: CheckinSummaryModel) -> some View {
        PCSceneCard(hue: .recovery, scene: PCCheckinScene.mood(s.mood.rawValue) ?? "reggel", object: "pc-obj-reggel",
                    fallback: "sun.max.fill", height: 210) {
            VStack(alignment: .leading, spacing: 8) {
                Text(s.mood.title).font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(s.why).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                if flow.offline {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        PCSymbol("icloud.slash", size: 13).foregroundStyle(PC.ink2)
                        Text("Nincs net · a telefonon van, elküldöm, amint lesz")
                            .font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background { PCPressed(radius: 14) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Nincs net · a telefonon van, elküldöm, amint lesz")
                }
            }
        }
    }

    /// Atlas's sentence, in its own surface, once it is there.
    @ViewBuilder private var atlasLine: some View {
        let text: String? = switch flow.line {
        case .line(let s), .offline(let s): s
        case .waiting, .none: nil
        }
        if let text {
            PCAtlasNote(text: text).transition(.opacity)
        } else if flow.line == .waiting {
            PCWell { PCWriting("Atlas írja a válaszát", shape: .line) }.transition(.opacity)
        }
    }
}

/// The quiet row for a check-in the server did not take (the old `RefusedRow`'s words): a reading with its *Újra*.
struct PCheckinRefused: View {
    let onRetry: () -> Void
    var body: some View {
        PCWell(padding: 12) {
            HStack(spacing: 12) {
                Text("Nem sikerült elküldeni").font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                PCSecondaryButton("Újra", action: onRetry).accessibilityLabel("Újra küldöm")
            }
            .accessibilityElement(children: .contain)
        }
    }
}
