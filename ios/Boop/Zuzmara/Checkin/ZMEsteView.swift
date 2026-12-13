import SwiftUI
import BoopCore
import BoopDesign

/// The evening close in Atlas · Zúzmara (mezo-r36n9.439, design record §3), driven by the very same `EsteFlow` as
/// `EsteView` (which mounts it when the look is on). The evening's check-in questions are `ZMCheckinQuestionScreen`
/// (night window). Then the page: a night window head („ESTI ZÁRÁS · EGY PERC", „Zárjuk le a napot") whose weather is
/// the day's — the day's balance as alpenglow, the connection as lit windows — four numbered steps on milk tiles
/// (the evening's energy on a ten-step frost track, the goal of the day with *Sikerült · Részben · Nem* and Atlas's own
/// goals, the day's balance on the frost dial, *Mesélj*), and *Lezárom a napot*, enabled by the rating. Closed: a starry
/// night with the day's weather, „LEZÁRVA · 21:33", „Jó éjszakát", Atlas's sentence, „A MAI NAPOD", the bedtime line,
/// *Kész* and *Módosítom*. Offline: saved on the phone; the *Újra* rows stay.
struct ZMEsteView: View {
    let env: RitmusEnvironment
    let flow: EsteFlow
    let onClose: () -> Void
    @State private var voice: VoiceRowPhase = .idle
    @State private var micProblem: String?
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if !flow.showsSummary && flow.phase == .questions { questions.transition(.opacity) } else { page.transition(.opacity) }
        }
        .animation(.easeInOut(duration: 0.45), value: flow.phase)
        .onDisappear {
            if case .recording = voice, let recorder = env.recorder { Task { if let c = await recorder.stop() { recorder.discard(c) } } }
        }
    }

    // MARK: - the evening check-in

    /// The server's 20:00 items without the day's balance, in the check-in's question style; "Most csak ennyi" goes on
    /// to the goal. The window is the night's.
    private var questions: some View {
        let run = flow.run
        return ZMCheckinQuestionScreen(
            questions: run.questions, index: run.index, value: run.value, painGate: run.showsPainGate, picked: run.picked,
            canGoBack: run.canGoBack, canQuickExit: run.canQuickExit, saving: false, isLast: run.isLast,
            trailingLabel: flow.isCatchUp ? "PÓTLÁS · ESTE" : "ESTE · \(CheckinFlow.clock(env.clock(), env.calendar))",
            answered: run.values, scene: .naplo,
            onClose: onClose, onBack: { flow.back() }, onSetValue: { flow.setValue($0) },
            onNext: { flow.next() }, onSkip: { flow.skip() },
            onPain: { yes in if yes { flow.painYes() } else { flow.painNo() } }, onToggle: { flow.togglePick($0) },
            onQuickExit: { flow.quickExit() })
    }

    // MARK: - the page

    private var page: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            ZStack {
                ZMGround()
                ScrollView {
                    VStack(spacing: 0) {
                        head(top: top)
                        VStack(spacing: ZM.gap + 2) {
                            if flow.showsSummary { summary.transition(.opacity) } else { steps.transition(.opacity) }
                        }
                        .padding(.horizontal, ZM.margin).padding(.top, 16).padding(.bottom, 40)
                    }
                    .animation(ZMMotion.resolve(ZMMotion.navigation, reduce: reduce), value: flow.showsSummary)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .ignoresSafeArea(edges: .top)
        }
    }

    // MARK: - the night window

    /// The day's weather for the night window: the day's merged answers, the evening's own on top, the balance as the
    /// glow; always night (moon and stars), the scene's own dusk.
    private var weather: ZMWeather {
        let day = env.ledger.ledger(for: flow.date)
        var answers = ZMDayWeather.answers(of: day.checkIns) ?? [:]
        if !flow.showsSummary { for (k, v) in flow.run.values { answers[k] = v } }
        if flow.showsSummary, let c = flow.closed {
            if let b = c.dayBalance { answers["day"] = b } else if let r = c.dayRating { answers["day"] = min(10, r * 2) }
        } else if let b = flow.balance { answers["day"] = b }
        var w = ZMDayWeather.weather(from: answers)
        w.dawn = 0.04   // the evening is night: moon and stars whatever the morning's rest was
        return w
    }

    private func head(top: CGFloat) -> some View {
        let closed = flow.showsSummary
        let height = top + (typeSize >= .accessibility1 ? 330 : closed ? 270 : 240)
        return ZMCheckinWindow(scene: .naplo, weather: weather, height: height, veil: 0.7) {
            VStack(spacing: 0) {
                HStack {
                    ZMCoinButton(.close, label: "Bezárom", action: onClose)
                    Spacer()
                    TimelineView(.everyMinute) { _ in
                        Text(CheckinFlow.clock(env.clock(), env.calendar)).font(.subheadline.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(.white).shadow(color: .black.opacity(0.4), radius: 3)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .padding(.horizontal, 16).padding(.top, 8)
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 6) {
                    ZMLabel(closed ? (flow.closedLabel ?? "LEZÁRVA")
                            : flow.isCatchUp ? "PÓTLÁS · \(NaploDate.label(flow.date, today: env.today, calendar: env.calendar))"
                            : "ESTI ZÁRÁS · EGY PERC", ink: .primary)
                        .foregroundStyle(.white.opacity(0.9))
                    Text(closed ? "Jó éjszakát" : "Zárjuk le a napot")
                        .font(.system(.largeTitle, weight: .light)).foregroundStyle(.white)
                        .lineLimit(2).minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                    if closed && flow.offline { ZMCheckinOfflineChip(onWindow: true).padding(.top, 4) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.bottom, 20)
            }
            .padding(.top, top)
        }
    }

    // MARK: - the four steps

    private var steps: some View {
        VStack(spacing: ZM.gap + 2) {
            step(1, "Esti bejelentkezés", done: flow.stepsDone[0]) { checkinStep }
            step(2, "A nap célja", done: flow.stepsDone[1]) { goalStep }
            step(3, "A nap mérlege", done: flow.stepsDone[2]) { balanceStep }
            step(4, "Mesélj", done: flow.stepsDone[3], optional: true) {
                VStack(alignment: .leading, spacing: 10) {
                    ZMCheckinVoiceRow(phase: voice, prompt: "Mesélj a napodról", micEnabled: env.recorder != nil,
                                      onMic: mic, onTyped: typed)
                    if let micProblem {
                        Text(micProblem).font(.footnote).foregroundStyle(ZM.watch).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            VStack(spacing: 8) {
                ZMCheckinButton(title: "Lezárom a napot", width: 280) { Task { await flow.closeDay() } }
                    .disabled(!flow.canClose)
                    .opacity(flow.canClose ? 1 : 0.5)
                Text("A napot a nap mérlege zárja le, a többi elhagyható.").font(.footnote).foregroundStyle(ZM.ink3)
                    .multilineTextAlignment(.center)
                if let problem = flow.saveProblem {
                    Text(problem).font(.footnote).foregroundStyle(ZM.watch).multilineTextAlignment(.center)
                }
            }
            .padding(.top, 6)
        }
    }

    private func step<C: View>(_ n: Int, _ label: String, done: Bool, optional: Bool = false, @ViewBuilder _ content: () -> C) -> some View {
        ZMTile(.milk, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(done ? ZM.glacier : .clear)
                        Circle().strokeBorder(done ? Color.clear : ZM.frost, lineWidth: 1.2)
                        if done { ZMGlyphView(.check, size: 13, weight: 2).foregroundStyle(ZM.onSlate) }
                        else { Text("\(n)").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(ZM.ink2) }
                    }
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)
                    ZMLabel(label, ink: .secondary)
                    Spacer()
                    if optional { Text("ha van kedved").font(.footnote).foregroundStyle(ZM.ink3) }
                }
                content()
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Step 1: the evening's energy on a ten-step frost track, the answers kept, *Módosítom*.
    private var checkinStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(flow.energy == nil ? "A kérdések megvannak" : "Energia · a kérdések megvannak").font(.subheadline).foregroundStyle(ZM.ink2)
                Spacer(minLength: 8)
                if let e = flow.energy { ZMNumeral("\(e)", size: 34) }
            }
            ZMCheckinTrack(value: flow.energy, height: 26)
            Button("Módosítom") { flow.editQuestions() }
                .font(.subheadline.weight(.semibold)).foregroundStyle(ZM.glacier).frame(minHeight: 44)
        }
    }

    @ViewBuilder private var goalStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let goal = flow.goalText {
                Text(goal).font(.system(.title3, weight: .semibold)).foregroundStyle(ZM.ink).fixedSize(horizontal: false, vertical: true)
                ZMCheckinSegment(options: EsteFlow.outcomes.map { ($0.id, $0.label) }, selection: flow.outcome) { flow.pickOutcome($0) }
            } else {
                Text("Ma nem tűztél ki célt.").font(.subheadline).foregroundStyle(ZM.ink2)
            }
            if !flow.planGoals.isEmpty {
                Rectangle().fill(ZM.hairline).frame(height: 1)
                ZMLabel("Atlas céljai · maguktól", ink: .secondary)
                ForEach(flow.planGoals, id: \.id) { g in atlasGoal(g) }
            }
        }
    }

    private func atlasGoal(_ g: PlanGoalPayload) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(g.met == true ? ZM.glacier : .clear)
                Circle().strokeBorder(g.met == true ? Color.clear : ZM.frost, lineWidth: 1.2)
                if g.met == true { ZMGlyphView(.check, size: 12, weight: 2).foregroundStyle(ZM.onSlate) }
            }
            .frame(width: 22, height: 22)
            Text(g.title).font(.subheadline).foregroundStyle(ZM.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(g.result.isEmpty ? (g.met == nil ? "még előtted" : "") : g.result).font(.footnote).foregroundStyle(ZM.ink3)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    /// „A nap mérlege" 1–10 on the frost dial with the balance figure — required to close, no skip.
    private var balanceStep: some View {
        let look = CheckinPalette.look("day")
        let v = flow.balance ?? 5
        return VStack(spacing: 6) {
            Text("Milyen volt a napod összességében?").font(.subheadline).foregroundStyle(ZM.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
            ZMCheckinTickDial(value: v, label: "A nap mérlege", size: 196, low: "Nagyon rossz", high: "Nagyon jó",
                              chosen: flow.balance != nil, figure: look.figure) { k in
                flow.pickBalance(k)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .opacity(flow.balance == nil ? 0.8 : 1)
            HStack(alignment: .top) { Text("Nagyon rossz"); Spacer(minLength: 12); Text("Nagyon jó") }
                .font(.footnote.weight(.medium)).foregroundStyle(ZM.ink2)
                .frame(width: 196 * 1.04).padding(.top, -14)
                .accessibilityHidden(true)
            if flow.balance == nil {
                Text("Húzd vagy koppints a tárcsán.").font(.footnote).foregroundStyle(ZM.ink3).padding(.top, 2)
            }
        }
    }

    // MARK: - closed

    private var summary: some View {
        VStack(spacing: ZM.gap + 2) {
            ZMTile(.tinted, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        ZMGlyphView(.atlas, size: 16, weight: 1.3).foregroundStyle(ZM.glacier)
                        ZMLabel("Atlas", ink: .accent)
                    }
                    Text(ZMCheckinDone.atlasWords(flow.boopText)).font(.zmVoiceLarge).foregroundStyle(ZM.ink)
                        .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)

            closedDay

            if let bedtime = flow.bedtimeLine {
                ZMTile(.milk, padding: 16) {
                    HStack(spacing: 12) {
                        ZMGlyphView(.bell, size: 20, weight: 1.5).foregroundStyle(ZM.glacier)
                        Text(bedtime).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
                .accessibilityElement(children: .combine)
            }

            HStack(spacing: 10) {
                ZMCheckinButton(title: "Kész", action: onClose)
                ZMCheckinButton(title: "Módosítom", primary: false) {
                    voice = .idle
                    micProblem = nil
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { flow.reopen() }
                }
            }
            .padding(.top, 6)
        }
    }

    /// „A MAI NAPOD": the closed day's rows as boxed figures and the journal line on one tile (the Zúzmara
    /// `ClosedDayCard`, the same rows and the same quote / *Újra* states).
    private var closedDay: some View {
        ZMTile(.milk, padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                ZMLabel("A mai napod", ink: .secondary)
                ForEach(flow.summaryRows, id: \.label) { row in
                    HStack {
                        Text(ZMCheckinDone.atlasWords(row.label)).font(.subheadline).foregroundStyle(ZM.ink2)
                        Spacer(minLength: 8)
                        ZMCheckinBoxed(text: row.value)
                    }
                    .accessibilityElement(children: .combine)
                }
                if let quote = flow.journalQuote {
                    Rectangle().fill(ZM.hairline).frame(height: 1)
                    switch quote {
                    case .text(let t):
                        Text("„\(t)”").font(.zmVoice).foregroundStyle(ZM.ink).fixedSize(horizontal: false, vertical: true)
                    case .waitingForTranscript:
                        Text("Hangfelvétel · szöveggé alakítom, amint lesz net").font(.subheadline).foregroundStyle(ZM.ink2)
                    case .transcriptFailed:
                        ZMCheckinRefusedRow(text: "Hangfelvétel · nem sikerült leírni") { Task { await flow.retryVoice() } }
                    }
                }
                if flow.sendFailed {
                    Rectangle().fill(ZM.hairline).frame(height: 1)
                    ZMCheckinRefusedRow(text: "A zárás · nem sikerült elküldeni") { Task { await flow.retrySend() } }
                }
            }
        }
    }

    // MARK: - Mesélj (the classic behaviour, unchanged)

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
