import SwiftUI
import BoopCore
import BoopDesign

/// The evening close, full screen (spec §5.4, approved spike `RitmusEste.swift`; new look S6 `mezo-r36n9.288.10`): a lit head, "ESTI ZÁRÁS · EGY PERC /
/// Zárjuk le a napot", four numbered steps that tick when answered — energy on ten living orbs, the goal of the day with
/// *Sikerült · Részben · Nem* and Boop's own goals, the day on five living orbs, *Mesélj* (voice or typed) — and
/// *Lezárom a napot*, enabled by the rating. Closed: "LEZÁRVA · 21:33 / Jó éjszakát", Boop's sentence, "A MAI NAPOD",
/// the bedtime line, *Kész* and *Módosítom*. Offline: saved on the phone, Boop's sentence later.
struct EsteView: View {
    let env: RitmusEnvironment
    let brief: Brief?
    let onClose: () -> Void
    @State private var flow: EsteFlow
    @State private var voice: VoiceRowPhase = .idle
    @State private var micProblem: String?
    /// The „Új kinézet" switch: the evening close's shared door (every caller builds this view), so with it on every
    /// entry shows the Porcelán face over the same flow and the same recording logic (Átépítés 10, `mezo-r36n9.421.33`).
    @AppStorage(PCLook.key) private var newLook = false
    private var porcelain: Bool { newLook && PorcelanLook.on }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The evening's colour: the sleep violet (S6) — the day is turning into the night.
    private static let hue = VK.alvas2

    init(env: RitmusEnvironment, brief: Brief?, date: String? = nil, onClose: @escaping () -> Void) {
        self.env = env; self.brief = brief; self.onClose = onClose
        _flow = State(initialValue: EsteFlow(env: env, brief: brief, date: date))
    }

    var body: some View {
        Group {
            if porcelain {
                PEsteFace(env: env, flow: flow, voice: voice, micProblem: micProblem, onMic: mic, onTyped: typed,
                          onResetVoice: { voice = .idle; micProblem = nil }, onClose: onClose)
            } else if !flow.showsSummary && flow.phase == .questions { questions.transition(.opacity) } else { page.transition(.opacity) }
        }
        // the new face moves its own pages (none under Reduce Motion); the old one keeps its fade
        .animation(porcelain ? (reduceMotion ? nil : .easeInOut(duration: 0.35)) : .easeInOut(duration: 0.45), value: flow.phase)
        .vkScheme()
        .onDisappear {
            if case .recording = voice, let recorder = env.recorder { Task { if let c = await recorder.stop() { recorder.discard(c) } } }
            // closed without closing the day: a kept recording goes
            flow.abandon()
        }
        .task { await flow.refresh() }
        .onChange(of: brief?.generatedAt) { flow.use(brief) }
        // the close reached the server (now, or later when the net came back): Boop's sentence can be asked for
        .task(id: flow.closed?.pending) {
            if flow.closed?.pending == false { await env.refreshCloseLine(flow.date) }
        }
    }

    /// The evening check-in (mezo-r36n9.340 spec §5.5): the server's 20:00 items without the day's balance, in the
    /// check-in's question style; "Most csak ennyi" goes on to the goal.
    private var questions: some View {
        let run = flow.run
        return CheckinQuestionScreen(
            questions: run.questions, index: run.index, value: run.value, painGate: run.showsPainGate, picked: run.picked,
            canGoBack: run.canGoBack, canQuickExit: run.canQuickExit, saving: false, isLast: run.isLast,
            trailingLabel: flow.isCatchUp ? "PÓTLÁS · ESTE" : "ESTE · \(CheckinFlow.clock(env.clock(), env.calendar))",
            onClose: onClose, onBack: { flow.back() }, onSetValue: { flow.setValue($0) },
            onNext: { flow.next() }, onSkip: { flow.skip() },
            onPain: { yes in if yes { flow.painYes() } else { flow.painNo() } }, onToggle: { flow.togglePick($0) },
            onQuickExit: { flow.quickExit() })
    }

    private var page: some View {
        ScrollView {
            VStack(spacing: 0) {
                head
                VStack(spacing: 12) {
                    if flow.showsSummary { summary.transition(.opacity) } else { steps.transition(.opacity) }
                }
                .padding(.horizontal, 16).padding(.top, -40).padding(.bottom, 50)
            }
            .animation(.spring(response: 0.5, dampingFraction: 0.85), value: flow.showsSummary)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(VK.ground.ignoresSafeArea())
    }

    // MARK: - The sky

    private var head: some View {
        VStack(spacing: 0) {
                HStack {
                    VKCloseButton(symbol: "chevron.down", label: "Bezárom", action: onClose)
                    Spacer()
                    TimelineView(.everyMinute) { _ in
                        Text(CheckinFlow.clock(env.clock(), env.calendar)).font(.subheadline.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(VK.ink2)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 8)
                VStack(spacing: 8) {
                    Text(vkSentence(flow.showsSummary ? (flow.closedLabel ?? "LEZÁRVA")
                         : flow.isCatchUp ? "PÓTLÁS · \(NaploDate.label(flow.date, today: env.today, calendar: env.calendar).uppercased())"
                         : "ESTI ZÁRÁS · EGY PERC"))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    Text(flow.showsSummary ? "Jó éjszakát" : "Zárjuk le a napot").font(.title.weight(.bold)).foregroundStyle(VK.ink)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    if flow.showsSummary && flow.offline { VKOfflineChip().padding(.top, 6) }
                }
                .padding(.top, 22).padding(.bottom, 24).padding(.horizontal, 20)
                // the evening tea while he closes the day, the sleeper once it is closed; the cards overlap the head by 40
                PCHeadFigure(flow.showsSummary ? "alvas" : "este", height: 170, maxWidth: 250)
                Color.clear.frame(height: 40)
            }
            .background { VKHeroPanel(tone: .alvas) }
    }

    // MARK: - The four steps

    private var steps: some View {
        VStack(spacing: 12) {
            step(1, "ESTI BEJELENTKEZÉS", done: flow.stepsDone[0]) {
                HStack {
                    Text(flow.energy.map { "Energia \($0) · a kérdések megvannak" } ?? "A kérdések megvannak")
                        .font(.subheadline).foregroundStyle(VK.ink2)
                    Spacer()
                    Button("Módosítom") { flow.editQuestions() }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).frame(minHeight: 44)
                }
            }
            step(2, "A NAP CÉLJA", done: flow.stepsDone[1]) { goalStep }
            step(3, "A NAP MÉRLEGE", done: flow.stepsDone[2]) { balanceStep }
            step(4, "MESÉLJ", done: flow.stepsDone[3], optional: true) {
                VStack(alignment: .leading, spacing: 10) {
                    VKVoiceRecorderRow(phase: voice, prompt: "Mesélj a napodról", micEnabled: env.recorder != nil,
                                     onMic: mic, onTyped: typed)
                    if let micProblem {
                        Text(micProblem).font(.footnote).foregroundStyle(VK.worse).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            VStack(spacing: 8) {
                VKButton("Lezárom a napot") { Task { await flow.closeDay() } }
                    .frame(maxWidth: 280)
                    .disabled(!flow.canClose)
                Text("A napot a nap mérlege zárja le, a többi elhagyható.").font(.footnote).foregroundStyle(VK.ink3)
                    .multilineTextAlignment(.center)
                if let problem = flow.saveProblem {
                    Text(problem).font(.footnote).foregroundStyle(VK.worse).multilineTextAlignment(.center)
                }
            }
            .padding(.top, 6)
        }
    }

    @ViewBuilder private var goalStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let goal = flow.goalText {
                Text(goal).font(.title3.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    ForEach(EsteFlow.outcomes, id: \.id) { o in
                        let on = flow.outcome == o.id
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { flow.pickOutcome(o.id) }
                        } label: {
                            Text(o.label).font(.subheadline.weight(.semibold)).foregroundStyle(on ? VK.ground : VK.ink)
                                .lineLimit(1).minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity).frame(height: 42)
                                .background(Capsule().fill(on ? VK.fg : VK.fg.opacity(0.08)))
                                .overlay(Capsule().stroke(VK.fg.opacity(on ? 0 : 0.14)))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .sensoryFeedback(.selection, trigger: flow.outcome)
            } else {
                Text("Ma nem tűztél ki célt.").font(.subheadline).foregroundStyle(VK.ink2)
            }
            if !flow.planGoals.isEmpty {
                Rectangle().fill(VK.hairline).frame(height: 1)
                Text("Boop céljai · maguktól").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                ForEach(flow.planGoals, id: \.id) { g in boopGoal(g) }
            }
        }
    }

    private func boopGoal(_ g: PlanGoalPayload) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(g.met == true ? VK.fg : .clear)
                Circle().stroke(VK.fg.opacity(g.met == true ? 0 : 0.35), lineWidth: 1.2)
                if g.met == true { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(VK.ground) }
            }
            .frame(width: 22, height: 22)
            Text(g.title).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(g.result.isEmpty ? (g.met == nil ? "még előtted" : "") : g.result).font(.footnote).foregroundStyle(VK.ink3)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    /// „A nap mérlege" 1–10 on the check-in dial with the balance figure — required to close, no skip.
    private var balanceStep: some View {
        let look = CheckinPalette.look("day")
        let v = flow.balance ?? 5
        return VStack(spacing: 4) {
            Text("Milyen volt a napod összességében?").font(.subheadline).foregroundStyle(VK.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
            PCCheckinFigure(PCCheckinScene.scene("day", value: v), height: 150) {
                CheckinFigure(kind: look.figure, value: v, hue: look.strong)
                    .frame(height: 120).scaleEffect(0.85)
            }
            CheckinDial(value: v, label: "A nap mérlege", hue: look.hue, size: 190, low: "Nagyon rossz", high: "Nagyon jó",
                        chosen: flow.balance != nil) { k in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { flow.pickBalance(k) }
            }
            .opacity(flow.balance == nil ? 0.6 : 1)
            HStack { Text("Nagyon rossz"); Spacer(); Text("Nagyon jó") }
                .font(.footnote.weight(.medium)).foregroundStyle(VK.ink3).accessibilityHidden(true)
            if flow.balance == nil {
                Text("Húzd vagy koppints a tárcsán.").font(.footnote).foregroundStyle(VK.ink3).padding(.top, 4)
            }
        }
    }

    private func step<C: View>(_ n: Int, _ label: String, done: Bool, optional: Bool = false, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(done ? VK.fg : .clear)
                    Circle().stroke(VK.fg.opacity(done ? 0 : 0.35), lineWidth: 1.2)
                    if done { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(VK.ground) }
                    else { Text("\(n)").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink2) }
                }
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
                Text(vkSentence(label)).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                Spacer()
                if optional { Text("ha van kedved").font(.footnote).foregroundStyle(VK.ink3) }
            }
            content()
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).background { VKCardBackground() }
        .vkTint(Self.hue, strength: 0.16)
    }

    // MARK: - Closed

    private var summary: some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    VKBoopDot(size: 24)
                    Text("Boop").font(.headline).foregroundStyle(VK.ink)
                }
                Text(flow.boopText).font(.body).lineSpacing(3).foregroundStyle(VK.ink.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20).frame(maxWidth: .infinity, alignment: .leading).background { VKCardBackground() }
            .vkTint(VK.terheles, strength: 0.16)
            .accessibilityElement(children: .combine)

            ClosedDayCard(rows: flow.summaryRows, quote: flow.journalQuote,
                          onRetry: { Task { await flow.retryVoice() } },
                          onRetrySend: flow.sendFailed ? { Task { await flow.retrySend() } } : nil)

            if let bedtime = flow.bedtimeLine {
                HStack(spacing: 12) {
                    VKGlyphDisc(icon: "bell.fill", hue: Self.hue, size: 34)
                    Text(bedtime).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }
                .padding(16).background { VKCardBackground(radius: 20) }
                .vkTint(Self.hue, at: .leading, strength: 0.13, radius: 20)
                .accessibilityElement(children: .combine)
            }

            HStack(spacing: 10) {
                VKButton("Kész", action: onClose)
                VKButton("Módosítom", primary: false) {
                    voice = .idle
                    micProblem = nil
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { flow.reopen() }
                }
            }
            .padding(.top, 6)
        }
    }

    // MARK: - Mesélj

    private func typed(_ text: String) {
        guard flow.typed(text) else { return }
        voice = .saved(text: text.trimmingCharacters(in: .whitespacesAndNewlines), typed: true)
    }

    /// One tap to talk, one to stop: the phone's transcript, or the recording kept for the upload.
    private func mic() {
        guard let recorder = env.recorder else { return }
        switch voice {
        case .idle:
            micProblem = nil
            Task {
                do { try await recorder.start(); voice = .recording(seconds: 0); tick() }
                catch { voice = .idle; micProblem = MicCopy.line(for: error) }
            }
        case .recording:
            voice = .transcribing
            Task {
                switch await recorder.stop() {
                case .transcript(let text)?:
                    flow.recorded(.transcript(text))
                    voice = .saved(text: text, typed: false)
                case .recording(let name)?:
                    flow.recorded(.recording(fileName: name))
                    voice = .saved(text: nil, typed: false)
                case nil:
                    voice = .idle
                }
            }
        default: break
        }
    }

    private func tick() {
        Task {
            while case .recording(let s) = voice {
                try? await Task.sleep(for: .seconds(1))
                if case .recording = voice { voice = .recording(seconds: s + 1) }
            }
        }
    }

}
