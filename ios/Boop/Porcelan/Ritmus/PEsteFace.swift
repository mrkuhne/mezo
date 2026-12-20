import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Porcelán — the evening close, all of it (Átépítés 10 · Esti zárás, `mezo-r36n9.421.33`). `EsteView` is the
/// shared door: with the switch on it shows this face over the same `EsteFlow` (same questions, same close, same outbox,
/// the same recording logic, which stays in `EsteView`), so every entry — Ma's first steps, the old Ma's evening card and
/// path row, the bedtime notification, the bell's evening card through the Napló, the Napló's evening row and a past
/// evening's catch-up — lands here. Three faces: the evening questions (row 9's step page), the four steps on one page,
/// and the closed day.
struct PEsteFace: View {
    let env: RitmusEnvironment
    let flow: EsteFlow
    let voice: VoiceRowPhase
    let micProblem: String?
    let onMic: () -> Void
    let onTyped: (String) -> Void
    /// *Módosítom* on the closed day: `EsteView` drops the old recording's state, the face re-opens the close.
    let onResetVoice: () -> Void
    let onClose: () -> Void

    var body: some View {
        Group {
            if !flow.showsSummary && flow.phase == .questions {
                let run = flow.run
                PCheckinQuestion(
                    questions: run.questions, index: run.index, value: run.value, painGate: run.showsPainGate, picked: run.picked,
                    canGoBack: run.canGoBack, canQuickExit: run.canQuickExit, saving: false, isLast: run.isLast,
                    trailingLabel: PEsteText.questionsLabel(catchUp: flow.isCatchUp, clock: CheckinFlow.clock(env.clock(), env.calendar)),
                    onClose: onClose, onBack: { flow.back() }, onSetValue: { flow.setValue($0) },
                    onNext: { flow.next() }, onSkip: { flow.skip() },
                    onPain: { yes in if yes { flow.painYes() } else { flow.painNo() } }, onToggle: { flow.togglePick($0) },
                    onQuickExit: { flow.quickExit() })
                .transition(.opacity)
            } else {
                PEstePage(env: env, flow: flow, voice: voice, micProblem: micProblem, onMic: onMic, onTyped: onTyped,
                          onResetVoice: onResetVoice, onClose: onClose)
                    .transition(.opacity)
            }
        }
        .environment(\.pcSkin, .ma)
        #if DEBUG
        // stills: `-pEste page` walks past the questions, `-pEste picked` also picks the goal and the balance,
        // `-pEste closed` closes the day (through the preview transport)
        .task {
            guard let want = UserDefaults.standard.string(forKey: "pEste"), !flow.showsSummary else { return }
            try? await Task.sleep(for: .milliseconds(500))
            var guardSteps = 0
            while flow.phase == .questions, guardSteps < 30 {
                if flow.run.showsPainGate { flow.painNo() } else { flow.next() }
                guardSteps += 1
            }
            guard want != "page" else { return }
            flow.pickOutcome("partial")
            flow.pickBalance(7)
            if want == "closed" { await flow.closeDay() }
        }
        #endif
    }
}

/// The page under the questions: the four steps with *Lezárom a napot*, or — once the day is closed — Atlas's sentence,
/// the closed day's rows, the bedtime line, *Kész* and *Módosítom*. One coloured card: the scene card at the top (the
/// evening tea while he closes, the sleeper once it is closed).
struct PEstePage: View {
    let env: RitmusEnvironment
    let flow: EsteFlow
    let voice: VoiceRowPhase
    let micProblem: String?
    let onMic: () -> Void
    let onTyped: (String) -> Void
    let onResetVoice: () -> Void
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var spring: Animation? { reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.85) }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: PC.groupGap) {
                VStack(spacing: PC.gap) {
                    topRow
                    hero
                    if flow.showsSummary { PCAtlasNote(text: flow.boopText).transition(.opacity) }
                }
                if flow.showsSummary { summary.transition(.opacity) } else { steps.transition(.opacity) }
                Color.clear.frame(height: 1).id("foot")
            }
            .padding(.horizontal, PC.margin).padding(.bottom, 32)
            .animation(spring, value: flow.showsSummary)
        }
        #if DEBUG
        // stills: `-pEsteScroll YES` shows the page's foot
        .task {
            guard UserDefaults.standard.bool(forKey: "pEsteScroll") else { return }
            try? await Task.sleep(for: .seconds(2))
            proxy.scrollTo("foot", anchor: .bottom)
        }
        #endif
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { PCGround(lean: .cool) }
    }

    // MARK: - The head

    private var topRow: some View {
        HStack {
            PCRoundButton("chevron.down", label: "Bezárom", size: 40, action: onClose)
            Spacer()
            TimelineView(.everyMinute) { _ in
                Text(CheckinFlow.clock(env.clock(), env.calendar)).font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .monospacedDigit().foregroundStyle(PC.ink2)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.top, 8)
    }

    /// The one coloured card: the overline and the title on the left, the evening tea (or the sleeper) on the right.
    private var hero: some View {
        let closed = flow.showsSummary
        let overline = PEsteText.overline(closedLabel: closed ? (flow.closedLabel ?? "LEZÁRVA") : nil,
                                          catchUpDay: flow.isCatchUp ? NaploDate.label(flow.date, today: env.today, calendar: env.calendar) : nil)
        return PCSceneCard(hue: .recovery, scene: closed ? "alvas" : "este", object: closed ? "pc-obj-sleep" : "pc-obj-tegnap",
                           fallback: closed ? "moon.fill" : "sunset.fill", height: 190) {
            VStack(alignment: .leading, spacing: 8) {
                Text(overline).font(PCFont.label).tracking(1.4).foregroundStyle(PCHue.recovery.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(closed ? "Jó éjszakát" : "Zárjuk le a napot").font(PCFont.display(28, .semibold, relativeTo: .title))
                    .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                // offline, Atlas's own note under the card already says the day waits on the phone for the net
                if closed && flow.offline && !PEsteText.noteSaysOffline(flow.boopText) { PEsteOfflinePill() }
            }
        }
    }

    // MARK: - The four steps

    private var steps: some View {
        VStack(spacing: PC.groupGap) {
            PEsteStep(n: 1, title: "Esti bejelentkezés", done: flow.stepsDone[0]) {
                PCWell(padding: 12) {
                    HStack(spacing: 12) {
                        Text(PEsteText.questionsDone(energy: flow.energy)).font(PCFont.body).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        PCRoundButton("pencil", label: "Módosítom a kérdéseket", size: 40) { flow.editQuestions() }
                    }
                }
            }
            PEsteStep(n: 2, title: "A nap célja", done: flow.stepsDone[1]) { goalStep }
            PEsteStep(n: 3, title: "A nap mérlege", done: flow.stepsDone[2]) {
                PEsteBalance(balance: flow.balance) { k in
                    withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.75)) { flow.pickBalance(k) }
                }
            }
            PEsteStep(n: 4, title: "Mesélj", done: flow.stepsDone[3], optional: true) {
                VStack(alignment: .leading, spacing: 10) {
                    PCVoiceRow(phase: voice, prompt: "Mesélj a napodról", micEnabled: env.recorder != nil, onMic: onMic, onTyped: onTyped)
                    if let micProblem { PEsteProblem(text: micProblem, centred: false) }
                }
            }
            VStack(spacing: 10) {
                PCPrimaryButton("Lezárom a napot") { Task { await flow.closeDay() } }
                    .disabled(!flow.canClose)
                    .opacity(flow.canClose ? 1 : 0.45)
                    .accessibilityHint(flow.canClose ? "" : "Előbb add meg a nap mérlegét.")
                Text("A napot a nap mérlege zárja le, a többi elhagyható.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                if let problem = flow.saveProblem { PEsteProblem(text: problem, centred: true) }
            }
        }
    }

    @ViewBuilder private var goalStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let goal = flow.goalText {
                Text(goal).font(PCFont.display(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                PEsteOutcomes(picked: flow.outcome) { id in
                    withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.75)) { flow.pickOutcome(id) }
                }
            } else {
                Text("Ma nem tűztél ki célt.").font(PCFont.body).foregroundStyle(PC.ink2)
            }
            if !flow.planGoals.isEmpty { PEsteAtlasGoals(goals: flow.planGoals) }
        }
    }

    // MARK: - The closed day

    private var summary: some View {
        VStack(spacing: PC.groupGap) {
            if let close = flow.closed {
                PEsteClosedDay(close: close, quote: flow.journalQuote,
                               onRetry: { Task { await flow.retryVoice() } },
                               onRetrySend: flow.sendFailed ? { Task { await flow.retrySend() } } : nil)
            }
            if let bedtime = flow.bedtimeLine {
                PCWell(padding: 0) {
                    PCShelfRow(symbol: "bell.fill", hue: .lavender, title: bedtime)
                }
                .accessibilityElement(children: .combine)
            }
            HStack(spacing: 10) {
                PCSecondaryButton("Módosítom") {
                    onResetVoice()
                    withAnimation(spring) { flow.reopen() }
                }
                PCPrimaryButton("Kész", action: onClose)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }
}
