import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Porcelán — the evening close, all of it (Átépítés 10 · Esti zárás, `mezo-r36n9.421.33`). `EsteView` is the
/// shared door: it shows this face over `EsteFlow` (the questions, the close, the outbox; the recording logic stays in
/// `EsteView`), so every entry — Ma's first steps, Ma's evening card and path row, the bedtime notification, the bell's
/// evening card through the Napló, the Napló's evening row and a past evening's catch-up — lands here.
///
/// A wizard of full-screen pages (owner, 2026-12-21: „négy külön full screen oldal, kicsit mint a wizard"): the evening
/// questions (row 9's step page) → the day's goal (only when there is one) → the day's rating with *Mesélj* under it and
/// *Lezárom a napot* → the closed day, full screen, where Atlas's own goals show. Which wizard page shows is this view's
/// own state; everything it answers goes into the flow as before.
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

    @State private var step: PEsteText.Page = .goal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var pages: [PEsteText.Page] { PEsteText.pages(hasGoal: flow.goalText != nil) }
    private var current: PEsteText.Page { pages.contains(step) ? step : pages[0] }
    private var move: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.35) }
    private var catchUpDay: String? {
        flow.isCatchUp ? NaploDate.label(flow.date, today: env.today, calendar: env.calendar) : nil
    }

    var body: some View {
        Group {
            if flow.showsSummary {
                PEsteSummary(env: env, flow: flow, onResetVoice: {
                    onResetVoice()
                    withAnimation(move) { step = pages[0]; flow.reopen() }
                }, onClose: onClose)
                .transition(.opacity)
            } else if flow.phase == .questions {
                let run = flow.run
                PCheckinQuestion(
                    questions: run.questions, index: run.index, value: run.value, painGate: run.showsPainGate, picked: run.picked,
                    canGoBack: run.canGoBack, canQuickExit: run.canQuickExit, saving: false, isLast: run.isLast,
                    trailingLabel: PEsteText.questionsLabel(catchUp: flow.isCatchUp, clock: CheckinFlow.clock(env.clock(), env.calendar)),
                    onClose: onClose, onBack: { flow.back() }, onSetValue: { flow.setValue($0) },
                    onNext: { advanceQuestions { flow.next() } }, onSkip: { advanceQuestions { flow.skip() } },
                    onPain: { yes in if yes { flow.painYes() } else { advanceQuestions { flow.painNo() } } },
                    onToggle: { flow.togglePick($0) },
                    onQuickExit: { advanceQuestions { flow.quickExit() } })
                .transition(.opacity)
            } else {
                switch current {
                case .goal:
                    PEsteGoalPage(flow: flow, pages: pages, catchUpDay: catchUpDay, onClose: onClose,
                                  onBack: { withAnimation(move) { flow.editQuestions() } },
                                  onNext: { withAnimation(move) { step = .rate } })
                    .transition(.opacity)
                case .rate:
                    PEsteRatePage(env: env, flow: flow, pages: pages, catchUpDay: catchUpDay, voice: voice, micProblem: micProblem,
                                  onMic: onMic, onTyped: onTyped, onClose: onClose,
                                  onBack: { withAnimation(move) { if pages.count > 1 { step = .goal } else { flow.editQuestions() } } })
                    .transition(.opacity)
                }
            }
        }
        .animation(move, value: flow.showsSummary)
        .environment(\.pcSkin, .ma)
        #if DEBUG
        // stills: `-pEste goal` walks past the questions, `-pEste rate` also picks the goal's outcome and opens the
        // rating, `-pEste picked` also rates the day 4 of 5, `-pEste closed` closes the day (through the preview transport)
        .task {
            guard let want = UserDefaults.standard.string(forKey: "pEste"), !flow.showsSummary else { return }
            try? await Task.sleep(for: .milliseconds(500))
            var guardSteps = 0
            while flow.phase == .questions, guardSteps < 30 {
                if flow.run.showsPainGate { flow.painNo() } else { flow.next() }
                guardSteps += 1
            }
            step = pages[0]
            guard want != "goal" else { return }
            flow.pickOutcome("partial")
            step = .rate
            guard want != "rate" else { return }
            flow.pickBalance(PEsteText.balance(forRating: 4))
            if want == "closed" { await flow.closeDay() }
        }
        #endif
    }

    /// The last question answered: the wizard starts on its first page.
    private func advanceQuestions(_ answer: () -> Void) {
        let before = flow.phase
        withAnimation(move) {
            answer()
            if before == .questions && flow.phase == .page { step = pages[0] }
        }
    }
}

// MARK: - The wizard's frame

/// One wizard page: the question pages' top row (back · the steps · close), the overline and the title, the page's
/// figure, its content, and the buttons pinned at the bottom.
struct PEsteWizardPage<Content: View, Buttons: View>: View {
    let overline: String
    let title: String
    let figure: String
    let stepIndex: Int
    let stepCount: Int
    let onBack: () -> Void
    let onClose: () -> Void
    @ViewBuilder var content: Content
    @ViewBuilder var buttons: Buttons

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { geo in
            let short = geo.size.height < 700
            ScrollView {
                VStack(spacing: 0) {
                    header
                    if !typeSize.isAccessibilitySize {
                        PCCheckinFigure(figure, height: min(220, geo.size.height * (short ? 0.20 : 0.25))) {
                            PCSymbol("moon.stars.fill", size: 44).foregroundStyle(PCHue.recovery.strong)
                        }
                        .padding(.top, 6)
                        .accessibilityHidden(true)
                    }
                    content
                        .padding(.horizontal, PC.margin).padding(.top, 18)
                }
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            // what scrolls under the top row and the pinned button fades out (the large type sizes scroll)
            .scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
            .safeAreaInset(edge: .top, spacing: 0) { topBar }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                buttons
                    .padding(.horizontal, PC.margin).padding(.top, 8).padding(.bottom, 12)
            }
        }
        .background { PCGround(lean: .cool) }
        .overlay(alignment: .leading) {
            // a swipe to the right from the screen's left edge = back, as on the question pages
            Color.clear.frame(width: 24).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 20).onEnded { g in if g.translation.width > 60 { PCHaptics.play(.choice); onBack() } })
                .accessibilityHidden(true)
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                .frame(width: 96, alignment: .leading)
            Spacer(minLength: 4)
            if stepCount > 1 {
                PCheckinSteps(count: stepCount, index: stepIndex)
                    .accessibilityLabel(PEsteText.pageSpoken(index: stepIndex, count: stepCount))
            }
            Spacer(minLength: 4)
            PCRoundButton("chevron.down", label: "Bezárom", size: 40, action: onClose)
                .frame(width: 96, alignment: .trailing)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, PC.margin - 4).padding(.top, 8).padding(.bottom, 4)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text(overline).font(PCFont.label).tracking(1.6).foregroundStyle(PCHue.recovery.text)
                .multilineTextAlignment(.center)
            // a goal's long word at the largest sizes would break inside the word: it shrinks instead
            Text(title).font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                .multilineTextAlignment(.center)
                .lineLimit(4).minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 28).padding(.top, 14)
    }
}

// MARK: - The day's goal

/// „A nap célja": Ma's goal as the title, *Sikerült · Részben · Nem* under the target figure. Optional: *Tovább* always
/// goes on.
struct PEsteGoalPage: View {
    let flow: EsteFlow
    let pages: [PEsteText.Page]
    let catchUpDay: String?
    let onClose: () -> Void
    let onBack: () -> Void
    let onNext: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PEsteWizardPage(overline: PEsteText.pageOverline(.goal, catchUpDay: catchUpDay), title: flow.goalText ?? "",
                        figure: "cel", stepIndex: pages.firstIndex(of: .goal) ?? 0, stepCount: pages.count,
                        onBack: onBack, onClose: onClose) {
            VStack(spacing: 12) {
                Text("Sikerült ma?").font(PCFont.body).foregroundStyle(PC.ink2)
                PEsteOutcomes(picked: flow.outcome, tall: true) { id in
                    withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.75)) { flow.pickOutcome(id) }
                }
            }
        } buttons: {
            PCPrimaryButton("Tovább", action: onNext)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }
}

// MARK: - The day's rating and Mesélj

/// „Értékeld a napot": 1–5 under the figure that acts the day out, *Mesélj a napodról* under it, and *Lezárom a napot*
/// (it waits for the rating; the rest is optional).
struct PEsteRatePage: View {
    let env: RitmusEnvironment
    let flow: EsteFlow
    let pages: [PEsteText.Page]
    let catchUpDay: String?
    let voice: VoiceRowPhase
    let micProblem: String?
    let onMic: () -> Void
    let onTyped: (String) -> Void
    let onClose: () -> Void
    let onBack: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let rating = PEsteText.rating(forBalance: flow.balance)
        PEsteWizardPage(overline: PEsteText.pageOverline(.rate, catchUpDay: catchUpDay), title: "Értékeld a napot",
                        figure: PCCheckinScene.scene("day", value: flow.balance ?? 6),
                        stepIndex: pages.firstIndex(of: .rate) ?? 0, stepCount: pages.count, onBack: onBack, onClose: onClose) {
            VStack(spacing: 22) {
                PEsteRating(rating: rating) { r in
                    withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.75)) {
                        flow.pickBalance(PEsteText.balance(forRating: r))
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    PCVoiceRow(phase: voice, prompt: "Mesélj a napodról", micEnabled: env.recorder != nil, onMic: onMic, onTyped: onTyped)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    if let micProblem { PEsteProblem(text: micProblem, centred: false) }
                }
            }
        } buttons: {
            VStack(spacing: 8) {
                PCPrimaryButton("Lezárom a napot") { Task { await flow.closeDay() } }
                    .disabled(!flow.canClose)
                    .opacity(flow.canClose ? 1 : 0.45)
                    .accessibilityHint(flow.canClose ? "" : "Előbb értékeld a napot.")
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                if let problem = flow.saveProblem { PEsteProblem(text: problem, centred: true) }
            }
        }
    }
}

// MARK: - The closed day

/// The closed day, full screen: the scene card (the sleeper, „Jó éjszakát"), Atlas's sentence, the day's rows, Atlas's
/// own goals one by one, the bedtime line, *Módosítom* and *Kész*. One coloured card.
struct PEsteSummary: View {
    let env: RitmusEnvironment
    let flow: EsteFlow
    let onResetVoice: () -> Void
    let onClose: () -> Void

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: PC.groupGap) {
                VStack(spacing: PC.gap) {
                    topRow
                    hero
                    if flow.writingLine {
                        PCWell { PCWriting("Atlas írja a mondatát a napodról", shape: .line) }
                    } else {
                        PCAtlasNote(text: flow.boopText)
                    }
                }
                if let close = flow.closed {
                    PEsteClosedDay(close: close, quote: flow.journalQuote,
                                   onRetry: { Task { await flow.retryVoice() } },
                                   onRetrySend: flow.sendFailed ? { Task { await flow.retrySend() } } : nil)
                    if let goals = close.planGoals, !goals.isEmpty { PEsteAtlasGoals(goals: goals) }
                }
                if let bedtime = flow.bedtimeLine {
                    PCWell(padding: 0) {
                        PCShelfRow(symbol: "bell.fill", hue: .lavender, title: bedtime)
                    }
                    .accessibilityElement(children: .combine)
                }
                HStack(spacing: 10) {
                    PCSecondaryButton("Módosítom", action: onResetVoice)
                    PCPrimaryButton("Kész", action: onClose)
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                Color.clear.frame(height: 1).id("foot")
            }
            .padding(.horizontal, PC.margin).padding(.bottom, 32)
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
        .background { PCGround(lean: .cool) }
    }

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

    /// The one coloured card: the closed label and „Jó éjszakát" on the left, the sleeper on the right.
    private var hero: some View {
        // „LEZÁRVA · 21:33"; offline, Atlas's note under the card says the day waits on the phone (the old offline chip's
        // words), so the card does not say it again
        let overline = flow.closedLabel ?? "LEZÁRVA"
        return PCSceneCard(hue: .recovery, scene: "alvas", object: "pc-obj-sleep", fallback: "moon.fill", height: 190) {
            VStack(alignment: .leading, spacing: 8) {
                Text(overline).font(PCFont.label).tracking(1.4).foregroundStyle(PCHue.recovery.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Jó éjszakát").font(PCFont.display(28, .semibold, relativeTo: .title))
                    .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }
}
