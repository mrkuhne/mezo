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

    /// The evening's colour: the sleep violet (S6) — the day is turning into the night.
    private static let hue = VK.alvas2

    init(env: RitmusEnvironment, brief: Brief?, date: String? = nil, onClose: @escaping () -> Void) {
        self.env = env; self.brief = brief; self.onClose = onClose
        _flow = State(initialValue: EsteFlow(env: env, brief: brief, date: date))
    }

    var body: some View {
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
                .padding(.top, 22).padding(.bottom, 64).padding(.horizontal, 20)
            }
            .background { VKHeroPanel(tone: .alvas) }
    }

    // MARK: - The four steps

    private var steps: some View {
        VStack(spacing: 12) {
            step(1, "HOGY VAGY MOST?", done: flow.stepsDone[0]) {
                VKLevelRow(hue: VK.terheles, value: flow.energy, size: 24) { k in
                    _ = k // Task 10 replaces this step with the evening check-in screens
                }
            }
            step(2, "A NAP CÉLJA", done: flow.stepsDone[1]) { goalStep }
            step(3, "MILYEN VOLT A NAP?", done: flow.stepsDone[2]) { ratingRow }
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
                Text("A napot az értékelés zárja le, a többi elhagyható.").font(.footnote).foregroundStyle(VK.ink3)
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

    private var flowRating5: Int? { flow.balance.map { ($0 + 1) / 2 } }

    private var ratingRow: some View {
        HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { k in
                let on = k <= (flowRating5 ?? 0)
                VStack(spacing: 6) {
                    Circle().fill(on ? AnyShapeStyle(Self.hue.opacity(0.4 + 0.6 * Double(k) / 5)) : AnyShapeStyle(VK.track))
                        .frame(width: 38, height: 38)
                        .overlay(Circle().strokeBorder(VK.fg.opacity(k == flowRating5 ? 0.9 : 0), lineWidth: 1.5))
                        .shadow(color: on ? Self.hue.opacity(0.5) : .clear, radius: k == flowRating5 ? 10 : 5)
                        .scaleEffect(k == flowRating5 ? 1.12 : 1)
                    Text(["Nehéz", "", "Rendben", "", "Remek"][k - 1]).font(.caption).foregroundStyle(VK.ink3)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { flow.pickBalance(k * 2) } }
                .accessibilityElement()
                .accessibilityLabel(EsteFlow.ratingWords[k - 1])
                .accessibilityAddTraits(k == flowRating5 ? [.isButton, .isSelected] : .isButton)
            }
        }
        .sensoryFeedback(.selection, trigger: flowRating5)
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
