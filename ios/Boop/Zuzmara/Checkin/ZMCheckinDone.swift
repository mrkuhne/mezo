import SwiftUI
import BoopCore
import BoopDesign

/// The payoff after a check-in in Atlas · Zúzmara (mezo-r36n9.439, design record §2) — the reference's large landscape
/// card. A big winter window with the weather the answers added up to; over its veil the mood title (the 15 states,
/// unchanged) and Atlas's weather report „<szó> · <miért>"; on its side the four answers that drive the weather
/// (Energia, Hangulat, Feszültség, Fejtisztaság) with their frost ticks; at its foot the four moments (Reggel · Délben ·
/// Délután · Este) — a done one shows that check-in's own weather, an undone one is dim. Below, all kept from the classic
/// payoff: Atlas's line when it arrives, the chart pager, the info pager, „Mondj hozzá egy mondatot" and *Kész*.
/// Boop's sun face does not appear: the window is the face.
struct ZMCheckinDone: View {
    let env: RitmusEnvironment
    let flow: CheckinFlow
    let onClose: () -> Void
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(KapacitasStore.self) private var kapacitas: KapacitasStore?
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selected: UUID?
    @State private var voice: VoiceRowPhase = .idle
    @State private var micProblem: String?
    @State private var summary: CheckinSummaryModel?
    @State private var ringIn = false
    /// The moment tab on the window (a slot id); nil = the one just saved.
    @State private var shownSlot: String?

    private static let slots: [(slot: String, name: String)] = [
        ("06:30", "Reggel"), ("10:00", "Délben"), ("14:00", "Délután"), ("20:00", "Este"),
    ]

    private var day: DayLedger { env.ledger.ledger(for: flow.date) }
    private var savedSlot: String { flow.saved?.checkIn.slot ?? "" }
    private var activeSlot: String { shownSlot ?? savedSlot }
    private var predicted: [Double] {
        guard let brief = morning?.brief, brief.date == flow.date else { return [] }
        return brief.energy.hourly
    }
    private func hour(_ date: Date) -> Double { EnergyCurveGeometry.hour(of: date, calendar: env.calendar) }

    /// The check-in of a moment of this day (the just-saved one stands in until the ledger shows it).
    private func checkIn(_ slot: String) -> LedgerCheckIn? {
        if slot == savedSlot, let saved = flow.saved?.checkIn { return saved }
        return day.checkIns.filter { $0.slot == slot }.max { $0.capturedAt < $1.capturedAt }
    }

    private var shown: LedgerCheckIn? { checkIn(activeSlot) }
    private var weather: ZMWeather { shown.map { ZMDayWeather.weather(from: $0.values) } ?? .calm }

    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            ZStack {
                ZMGround()
                ScrollView {
                    VStack(spacing: 18) {
                        if let summary {
                            hero(summary, top: top, width: geo.size.width)
                            VStack(spacing: 18) {
                                atlasCard
                                    .padding(.horizontal, ZM.margin)
                                ZMCheckinChartPager(series: summary.series, dots: dots, predicted: predicted, labels: CheckinDone.itemLabels,
                                                    selected: $selected)
                                if let c = day.checkIns.first(where: { $0.id == selected }) {
                                    VStack(spacing: 10) {
                                        detail(c)
                                        // the server did not take it: a quiet row with Újra, not the "waiting for the net" look
                                        if let refused = env.refusal(forCheckIn: c, date: flow.date) {
                                            ZMTile(.milk, padding: 14) { ZMCheckinRefusedRow { Task { await env.retry([refused]) } } }
                                        }
                                    }
                                    .padding(.horizontal, ZM.margin)
                                    .transition(.opacity)
                                }
                                let cards = summary.infoCards
                                if !cards.isEmpty {
                                    ZMCheckinInfoPager(cards: cards, choosing: summary.choosing, deciding: kapacitas?.deciding ?? [],
                                                       chooseLighter: { lighter in Task { await summary.choose(lighter: lighter) } },
                                                       acceptProposal: { p in Task { await kapacitas?.accept(p, monday: monday); refreshProposals() } },
                                                       declineProposal: { p in Task { await kapacitas?.decline(p, monday: monday); refreshProposals() } })
                                }
                            }
                        } else {
                            Color.clear.frame(height: geo.size.height)
                        }
                        sentence.padding(.horizontal, ZM.margin)
                        ZMCheckinButton(title: "Kész", width: 220, action: onClose).padding(.bottom, 34)
                    }
                    .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: flow.line)
                    .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: selected)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .ignoresSafeArea(edges: .top)
        }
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

    // MARK: - the window

    private func hero(_ s: CheckinSummaryModel, top: CGFloat, width: CGFloat) -> some View {
        let tall = typeSize >= .accessibility1
        let height = top + (tall ? 520 : 440)
        let mood = moodOf(shown, fallback: s)
        let w = weather
        return ZMCheckinWindow(scene: .ma, weather: w, height: height, veil: 0.78) {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    ZMLabel(shown.map { Self.overline($0, env: env) } ?? s.overline, ink: .primary)
                        .foregroundStyle(.white).shadow(color: .black.opacity(0.4), radius: 3)
                    Spacer()
                    ZMCoinButton(.close, label: "Bezárom", action: onClose)
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .padding(.horizontal, 16).padding(.top, 8)
                HStack(alignment: .top) {
                    Spacer(minLength: 0)
                    answersColumn.frame(width: min(150, width * 0.40))
                }
                .padding(.horizontal, 16).padding(.top, 14)
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 8) {
                    if flow.offline { ZMCheckinOfflineChip(onWindow: true) }
                    Text(mood.title).font(.system(.largeTitle, design: .serif).weight(.medium)).foregroundStyle(.white)
                        .lineLimit(2).minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        ZMWeatherGlyph(ZMDayWeather.kind(w), size: 18, weight: 1.5).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
                        Text(report(mood: mood, summary: s, weather: w)).font(.subheadline).foregroundStyle(.white.opacity(0.92))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    momentTabs.padding(.top, 8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18).padding(.bottom, 16)
            }
            .padding(.top, top)
        }
        .animation(ZMMotion.resolve(ZMMotion.weather, reduce: reduce), value: activeSlot)
    }

    /// „Szeles délután · 8-as feszültség, magasabb a heti 5-ös átlagodnál." — Atlas's weather report.
    private func report(mood: CheckinMood, summary s: CheckinSummaryModel, weather w: ZMWeather) -> String {
        let why = activeSlot == savedSlot ? s.why : whyOf(shown, mood: mood)
        return "\(ZMDayWeather.word(w)) · \(why)"
    }

    private func moodOf(_ c: LedgerCheckIn?, fallback s: CheckinSummaryModel) -> CheckinMood {
        guard let c, c.slot != savedSlot else { return s.mood }
        return CheckinMood.pick(values: c.values, painIntensity: c.pain == true ? c.painIntensity : nil, slot: c.slot)
    }

    private func whyOf(_ c: LedgerCheckIn?, mood: CheckinMood) -> String {
        guard let c else { return "" }
        return CheckinMood.why(mood: mood, values: c.values, painIntensity: c.pain == true ? c.painIntensity : nil,
                               painRegions: c.painRegions, cravingKinds: c.cravingKinds)
    }

    private static func overline(_ c: LedgerCheckIn, env: RitmusEnvironment) -> String {
        "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))"
    }

    /// The four answers that drive the weather, on the window's side, each with its frost ticks.
    private var answersColumn: some View {
        let values = shown?.values ?? [:]
        return VStack(alignment: .trailing, spacing: 9) {
            ForEach([("energy", "Energia"), ("mood", "Hangulat"), ("stress", "Feszültség"), ("mental", "Fejtisztaság")], id: \.0) { key, name in
                let v = values[key]
                VStack(alignment: .trailing, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(name).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.9)).lineLimit(1).minimumScaleFactor(0.8)
                        Text(v.map(String.init) ?? "–").font(.system(.title3, weight: .light).monospacedDigit())
                            .foregroundStyle(.white).contentTransition(.numericText())
                        if v != nil { ZMGlyphView(.check, size: 11, weight: 2).foregroundStyle(.white.opacity(0.9)) }
                    }
                    ZMCheckinTrack(value: v, height: 11, lit: .white, dim: .white.opacity(0.3))
                        .frame(width: 112)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(name): \(v.map { "\($0) a 10-ből" } ?? "nincs megadva")")
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(zmCheckinSlate(0.30)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.18), lineWidth: 1))
        .animation(ZMMotion.resolve(ZMMotion.numeric, reduce: reduce), value: activeSlot)
    }

    /// The four moments of the day at the window's foot; a done one is a tab, an undone one dims.
    private var momentTabs: some View {
        HStack(spacing: 4) {
            ForEach(Self.slots, id: \.slot) { m in
                let done = checkIn(m.slot) != nil || (m.slot == "20:00" && day.close != nil)
                let on = m.slot == activeSlot
                Button {
                    guard checkIn(m.slot) != nil else { return }
                    withAnimation(ZMMotion.resolve(ZMMotion.weather, reduce: reduce)) { shownSlot = m.slot }
                } label: {
                    Text(m.name).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(on ? Color(red: 0.17, green: 0.28, blue: 0.38) : Color.white.opacity(done ? 0.95 : 0.45))
                        .frame(maxWidth: .infinity).frame(minHeight: 40)
                        .background { if on { Capsule().fill(.white.opacity(0.92)) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(checkIn(m.slot) == nil)
                .accessibilityLabel(done ? "\(m.name) · kész" : "\(m.name) · még nincs meg")
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(3)
        .background(Capsule().fill(zmCheckinSlate(0.36)))
        .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 1))
        .sensoryFeedback(.selection, trigger: shownSlot)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    // MARK: - below the window

    /// Atlas's short line when it arrives (the classic „Boop" card, relabelled).
    @ViewBuilder private var atlasCard: some View {
        let text: String? = switch flow.line {
        case .line(let s), .offline(let s): s
        case .waiting, .none: nil
        }
        if let text {
            ZMTile(.tinted, padding: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        ZMGlyphView(.atlas, size: 16, weight: 1.3).foregroundStyle(ZM.glacier)
                        ZMLabel("Atlas", ink: .accent)
                    }
                    Text(Self.atlasWords(text)).font(.zmVoice).foregroundStyle(ZM.ink)
                        .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            .transition(.opacity)
        }
    }

    /// The server's sentence names the companion Boop; in this look the companion is Atlas.
    static func atlasWords(_ s: String) -> String { s.replacingOccurrences(of: "Boop", with: "Atlas") }

    private var sentence: some View {
        ZMTile(.milk, padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                ZMCheckinVoiceRow(phase: voice, prompt: "Mondj hozzá egy mondatot", micEnabled: env.recorder != nil,
                                  onMic: mic, onTyped: typed)
                if let problem = micProblem ?? flow.saveProblem {
                    Text(problem).font(.footnote).foregroundStyle(ZM.watch).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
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
        ZMCheckinDetail(
            heading: "\(CheckinDone.slotName(c.slot)) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
            pending: env.showsPending(c, date: flow.date), answers: CheckinDone.answers(c), note: c.note,
            snapshot: CheckinDone.figures(c))
    }

    // MARK: - the sentence (the classic recording / transcript / outbox behaviour, unchanged)

    /// The row shows "Elmentve" only once the phone has kept the sentence.
    private func typed(_ text: String) {
        Task { if await flow.addNote(text) { voice = .saved(text: text, typed: true) } }
    }

    /// One tap to talk, one to stop. The phone's transcript becomes the note right away; a recording it could not write
    /// down waits as a `voice` item and becomes the note once the server has written it.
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
}
