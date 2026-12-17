import SwiftUI
import BoopCore
import BoopDesign

/// The payoff after a check-in (mezo-r36n9.340 spec §5.4, §5.7 — the approved spike): Boop acting out the mood the
/// answers add up to on the Ma page's top band, with the four moments and the time; Boop's line when it arrives; the
/// chart pager (opens on Energia; tap a dot → that check-in's answers and what the watch said); the info pager;
/// "Mondj hozzá egy mondatot" (voice or typed — the check-in's note) and *Kész*.
struct CheckinDone: View {
    let env: RitmusEnvironment
    let flow: CheckinFlow
    let motion: OrbMotion
    let onClose: () -> Void
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(KapacitasStore.self) private var kapacitas: KapacitasStore?
    @State private var selected: UUID?
    @State private var voice: VoiceRowPhase = .idle
    @State private var micProblem: String?
    @State private var summary: CheckinSummaryModel?
    @State private var ringIn = false

    private var day: DayLedger { env.ledger.ledger(for: flow.date) }
    private var predicted: [Double] {
        guard let brief = morning?.brief, brief.date == flow.date else { return [] }
        return brief.energy.hourly
    }
    private func hour(_ date: Date) -> Double { EnergyCurveGeometry.hour(of: date, calendar: env.calendar) }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                if let summary {
                    hero(summary)
                    boopCard.padding(.horizontal, 16)
                    CheckinChartPager(series: summary.series, dots: dots, predicted: predicted, labels: Self.itemLabels,
                                      selected: $selected)
                    if let c = day.checkIns.first(where: { $0.id == selected }) {
                        VStack(spacing: 10) {
                            detail(c)
                            // the server did not take it: a quiet row with Újra, not the "waiting for the net" look
                            if let refused = env.refusal(forCheckIn: c, date: flow.date) {
                                RefusedRow { Task { await env.retry([refused]) } }
                                    .padding(.horizontal, 18).padding(.vertical, 12).background { VKCardBackground(radius: 20) }
                            }
                        }
                        .padding(.horizontal, 16)
                        .transition(.opacity)
                    }
                    let cards = summary.infoCards
                    if !cards.isEmpty {
                        CheckinInfoPager(cards: cards, choosing: summary.choosing, deciding: kapacitas?.deciding ?? [],
                                         chooseLighter: { lighter in Task { await summary.choose(lighter: lighter) } },
                                         acceptProposal: { p in Task { await kapacitas?.accept(p, monday: monday); refreshProposals() } },
                                         declineProposal: { p in Task { await kapacitas?.decline(p, monday: monday); refreshProposals() } })
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    VKVoiceRecorderRow(phase: voice, prompt: "Mondj hozzá egy mondatot", micEnabled: env.recorder != nil,
                                     onMic: mic, onTyped: typed)
                    if let problem = micProblem ?? flow.saveProblem {
                        Text(problem).font(.footnote).foregroundStyle(VK.worse).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading).background { VKCardBackground() }
                .padding(.horizontal, 16)
                VKButton("Kész", action: onClose).frame(maxWidth: 220).padding(.bottom, 30)
            }
            .animation(.easeInOut(duration: 0.3), value: flow.line)
            .animation(.easeInOut(duration: 0.3), value: selected)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(VK.ground.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .task {
            guard summary == nil, let saved = flow.saved else { return }
            let model = CheckinSummaryModel(env: env, checkIn: saved.checkIn, date: saved.date, brief: morning?.brief)
            summary = model
            refreshProposals()
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6).delay(0.3)) { ringIn = true }
            await model.load()
            if let kapacitas, kapacitas.weeks[monday] == nil { await kapacitas.loadWeek(monday: monday); refreshProposals() }
        }
        .onChange(of: morning?.brief) { _, b in summary?.briefChanged(b) }
        .sensoryFeedback(.success, trigger: ringIn) { _, new in new && (summary?.celebrate ?? false) }
        .onDisappear {
            if case .recording = voice, let recorder = env.recorder { Task { if let c = await recorder.stop() { recorder.discard(c) } } }
        }
    }

    // MARK: - Hero: Boop's mood

    private func hero(_ s: CheckinSummaryModel) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                fourPills(s)
                Text(s.overline).font(.caption.weight(.semibold)).tracking(1.2).foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer()
                VKCloseButton(symbol: "chevron.down", label: "Bezárom", action: onClose)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            PCCheckinFigure(PCCheckinScene.mood(s.mood.rawValue) ?? "", height: 200) {
                BoopMoodView(mood: s.mood, size: 104)
                    .frame(height: 160)
            }
            Text(s.mood.title).font(.title.weight(.bold)).foregroundStyle(.white).multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(s.why).font(.subheadline).foregroundStyle(.white.opacity(0.88)).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 24)
            if flow.offline { VKOfflineChip().padding(.top, 6) }
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 22)
        .frame(maxWidth: .infinity)
        .background { VKHeroPanel(tone: s.mood.heroTone) }
    }

    /// Reggel · Délben · Délután · Este as tiny pills; the one just saved fills in, all four → a soft glow.
    private func fourPills(_ s: CheckinSummaryModel) -> some View {
        let savedIndex = CheckinSummaryModel.slots.firstIndex(of: flow.saved?.checkIn.slot ?? "")
        return HStack(spacing: 3) {
            ForEach(0..<4, id: \.self) { k in
                let on = s.fourDone[k] && (k != savedIndex || ringIn)
                Capsule().fill(on ? Color.white : Color.white.opacity(0.3)).frame(width: 14, height: 6)
            }
        }
        .shadow(color: .white.opacity(s.celebrate && ringIn ? 0.8 : 0), radius: 6)
        .accessibilityElement()
        .accessibilityLabel("\(s.fourDone.filter { $0 }.count) bejelentkezés kész a négyből")
    }

    private var monday: String {
        var cal = env.calendar
        cal.firstWeekday = 2
        guard let d = env.dayDate(flow.date), let start = cal.dateInterval(of: .weekOfYear, for: d)?.start else { return flow.date }
        return env.day(of: start)
    }

    private func refreshProposals() {
        summary?.proposals = kapacitas?.weeks[monday]?.proposals ?? []
    }

    /// Today's answers per chart item, with their check-in ids (tap → detail).
    private var dots: [String: [CheckinChartDot]] {
        var out: [String: [CheckinChartDot]] = [:]
        for c in day.checkIns.sorted(by: { $0.capturedAt < $1.capturedAt }) {
            for (key, v) in c.values { out[key, default: []].append(CheckinChartDot(id: c.id, hour: hour(c.capturedAt), value: v)) }
        }
        return out
    }

    private func detail(_ c: LedgerCheckIn) -> some View {
        VKCheckInDetail(
            heading: "\(Self.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
            pending: env.showsPending(c, date: flow.date), answers: Self.answers(c), note: c.note, snapshot: Self.figures(c))
    }

    @ViewBuilder private var boopCard: some View {
        let text: String? = switch flow.line {
        case .line(let s), .offline(let s): s
        case .waiting, .none: nil
        }
        if let text {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    VKBoopDot(size: 24)
                    Text("Boop").font(.headline).foregroundStyle(VK.ink)
                }
                Text(text).font(.body).lineSpacing(3).foregroundStyle(VK.ink.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20).frame(maxWidth: .infinity, alignment: .leading).background { VKCardBackground() }
            .vkTint(VK.terheles, strength: 0.16)
            .accessibilityElement(children: .combine)
            .transition(.opacity)
        }
    }

    // MARK: - The sentence

    /// The row shows "Elmentve" only once the phone has kept the sentence.
    private func typed(_ text: String) {
        Task { if await flow.addNote(text) { voice = .saved(text: text, typed: true) } }
    }

    /// One tap to talk, one to stop. The phone's transcript becomes the note right away; a recording it could not write
    /// down waits as a `voice` item and becomes the note once the server has written it (spec §7.2, Task 10 ruling).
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
                case .transcript(let raw)?:
                    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    voice = await flow.addNote(text) ? .saved(text: text, typed: false) : .idle
                case .recording(let name)?:
                    switch await flow.addVoiceNote(fileName: name) {
                    case .transcribed(let text): voice = .saved(text: text.isEmpty ? nil : text, typed: false)
                    case .waiting: voice = .saved(text: nil, typed: false)
                    case .failed: voice = .idle
                    }
                case nil:
                    voice = .idle
                }
            }
        default: break
        }
    }

    /// The recording's seconds.
    private func tick() {
        Task {
            while case .recording(let s) = voice {
                try? await Task.sleep(for: .seconds(1))
                if case .recording = voice { voice = .recording(seconds: s + 1) }
            }
        }
    }

    // MARK: - Copy

    /// Every item's label as its question screen shows it (energy … the day's balance).
    static let itemLabels: [String: String] = Dictionary(uniqueKeysWithValues:
        ["energy", "mood", "stress", "body", "mental", "motivation", "hunger", "craving", "digestion", "connection", "rested",
         "soreness", "pain", "day"].compactMap { k in CheckInQuestions.question(for: k).map { (k, $0.label) } })
    static var coreLabels: [String: String] { itemLabels }
    static let coreOrder = ["energy", "mood", "stress", "body", "mental"]

    /// The asked items in ask order (rows from the web carry none: their answered items), the question of the day as
    /// "A nap kérdése"; an asked item without an answer is "—".
    static func answers(_ c: LedgerCheckIn) -> [CheckInDetailAnswer] {
        var keys = c.askedItems
        if keys.isEmpty {
            keys = coreOrder.filter { c.values[$0] != nil } + c.values.keys.filter { !coreOrder.contains($0) }.sorted()
            if c.pain != nil { keys.append("pain") }
        }
        return keys.map { key in
            let value: String? = key == "pain"
                ? (c.pain == false ? "Nem" : c.painIntensity.map(String.init))
                : c.values[key].map(String.init)
            let chosen = key == "pain" ? (c.pain == true ? c.painRegions : []) : key == "craving" ? c.cravingKinds : []
            let labels = optionLabels(key)
            let detail = chosen.isEmpty ? nil : chosen.map { labels[$0] ?? $0 }.joined(separator: ", ")
            return CheckInDetailAnswer(label: itemLabels[key] ?? key, value: value, detail: detail)
        }
    }

    /// The Hungarian labels of an item's chips (pain regions, craving kinds).
    private static func optionLabels(_ key: String) -> [String: String] {
        guard let q = CheckInQuestions.question(for: key) else { return [:] }
        return Dictionary(uniqueKeysWithValues: q.options.map { ($0.id, $0.label) })
    }

    /// What the watch said at that check-in (any dot: its own snapshot); steps grouped like everywhere in Boop.
    static func figures(_ c: LedgerCheckIn) -> CheckInSnapshotFigures {
        guard let s = c.snapshot else { return CheckInSnapshotFigures() }
        return CheckInSnapshotFigures(hr: s.hrBpm, hrv: s.hrvMs, hrvUsual: s.hrvUsualMs, steps: s.steps.map(grouped),
                                      sleepMinutes: s.sleepMinutes)
    }

    /// The slot's moment name: "Reggel", "Délben", "Délután"; the evening slot "Este".
    static func slotName(_ slot: String) -> String {
        if let m = CheckInMoment.allCases.first(where: { $0.slotId == slot }) { return CheckinFlow.momentName(m) }
        return slot == "20:00" ? "Este" : slot
    }
}
