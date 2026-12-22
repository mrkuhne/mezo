import SwiftUI
import BoopCore
import BoopDesign

/// **„A mai teendő"** (row 4, `mezo-r36n9.421.30`, owner round 2026-12-21: „A mai teendő", „Lapozva a tetején"): the
/// Szakértők page's hero. The day's cards one after the other in the page's one coloured card, „A heted"'s swipe deck
/// with the dots; an answer sinks into a stamp and the deck steps on to the next card. It replaces the old „Ma a
/// szakértőktől" sheet in the new look: the same cards, answers, decisions and the „Megtartom" habit wizard as
/// `SzakertokTodaySheet`. Drawn from today's cards alone, so it works while the page data is loading, failed or offline.
struct PSzkTodayHero: View {
    let store: SzakertokStore
    var onCheckin: (() -> Void)? = nil
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    @State private var keepWizard: SzWizardLaunch?
    /// Said by the kept habit's wizard as it closed: it is in, but the resting one is still awake.
    @State private var habitLine: String?
    @State private var current: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let today = store.today, !today.cards.isEmpty {
                PSzkDeck(items: today.cards, current: $current) { card in
                    PSzkCard(card: card, tint: .recovery,
                             decision: card.experimentId.flatMap { store.decisions[$0] },
                             builtIn: SzokasokFeature.enabled && szokasok != nil
                                ? card.experimentId.map { szokasok?.builtInExperiments.contains($0) ?? false } : nil,
                             onAnswer: { answer in
                                 if let id = card.claimId { Task { await store.answer(claimID: id, kind: answer) } }
                                 stepOn(from: card)
                             },
                             onTick: { did in
                                 Task { await store.tick(did: did) }
                                 if card.ask == nil { stepOn(from: card) }
                             },
                             onMeasure: { value in Task { await store.measure(value) }; stepOn(from: card) },
                             onFeedback: { id, answer in Task { await store.rate(predictionID: id, answer) } },
                             onDecide: { decide(card, $0); stepOn(from: card) },
                             onCheckin: onCheckin)
                }
            }
            if let line = habitLine ?? store.errorLine {
                Text(line).font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
            }
        }
        .fullScreenCover(item: $keepWizard) { l in
            if let szokasok {
                SzokasVarazslo(store: szokasok, draft: l.draft, onClose: { keepWizard = nil },
                               onSaved: { habitLine = szokasok.errorLine; if let id = l.experimentId { szokasok.markBuiltIn(id) } },
                               keepsDraft: l.keepsDraft)
            }
        }
    }

    /// After an answer the stamp shows a moment, then the deck moves to the next card (as „A heted").
    private func stepOn(from card: SzCardData) {
        guard let cards = store.today?.cards, let i = cards.firstIndex(where: { $0.id == card.id }), i + 1 < cards.count else { return }
        let next = cards[i + 1].id
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            if reduceMotion { current = next } else { withAnimation(PCMotion.component) { current = next } }
        }
    }

    /// The old sheet's decision: the call, and „Megtartom" opens the habit wizard pre-filled (spec §4.10).
    private func decide(_ card: SzCardData, _ decision: SzDecision) {
        if let id = card.experimentId { Task { await store.decide(experimentID: id, decision) } }
        if decision == .keep, SzokasokFeature.enabled, let szokasok, let title = card.title {
            let d = HabitDraft.kept(title: title, hints: [card.metricLabel, card.body].compactMap { $0 }, chains: szokasok.chains)
            keepWizard = SzWizardLaunch(draft: d, experimentId: card.experimentId, keepsDraft: szokasok.drafts?.load() == nil)
        }
    }
}

/// One card of the day, every kind of `SzCardView`, in one structure (owner round 2026-12-21: „egységes struktúra",
/// few plain words): the expert's face and a small eyebrow (what it is · whose), one big sentence, at most one quieter
/// line, one status line, then the answers (or the stamp once answered).
struct PSzkCard: View {
    let card: SzCardData
    var tint: PCHue? = nil
    var decision: SzDecision? = nil
    var builtIn: Bool? = nil
    var onAnswer: (SzAnswer) -> Void = { _ in }
    var onTick: (Bool) -> Void = { _ in }
    var onMeasure: (Double) -> Void = { _ in }
    var onFeedback: (String, SzFeedback) -> Void = { _, _ in }
    var onDecide: (SzDecision) -> Void = { _ in }
    var onCheckin: (() -> Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var expert: SzExpertKey { card.expert }
    private var hue: PCHue { PSzk.hue(expert) }

    var body: some View {
        PCTile(tint: tint, lead: tint != nil) {
            VStack(alignment: .leading, spacing: 12) { content }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .animation(reduceMotion ? nil : PCMotion.component, value: card.answered)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var content: some View {
        switch card.kind {
        case .tick: tick
        case .experimentOffer: offer
        case .experimentResult: result
        case .predictionNew: predictionNew
        case .predictionResult: predictionResult
        case .confirm: confirm
        case .waiting: waiting
        case .record: record
        case .weekly:
            PSzkEyebrow(expert: .boop, text: "A heted jóslata")
            PSzWeeklyBlock(card: card, hue: .recovery, onFeedback: onFeedback)
        }
    }

    private func headline(_ raw: String) -> some View {
        let s = PSzk.voice(raw)
        return Text(s).font(szPQuoteFont(s)).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
    private func detail(_ s: String) -> some View {
        Text(PSzk.voice(s)).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Experiment kinds

    @ViewBuilder private var tick: some View {
        let total = card.totalDays ?? 14
        PSzkEyebrow(expert: expert, text: "Kísérlet · \(PSzk.name(expert))")
        headline(card.body ?? card.title ?? "Sikerült tegnap?")
        PSzkProgress(text: [card.title, PSzk.dayLine(card.dayIndex, of: total)].compactMap { $0 }.joined(separator: " · "),
                     done: card.dayIndex ?? 0, total: total, hue: hue)
        Spacer(minLength: 0)
        if card.answered {
            PSzkStamp(text: tickRecorded, good: tickMissed ? nil : true).transition(.opacity)
        } else {
            PSzkAnswers(answers: [.init(title: "Igen", hint: "A tegnap estét késznek jelöli") { onTick(true) },
                                  .init(title: "Nem", hint: "A tegnap estét kihagyottnak jelöli") { onTick(false) }])
        }
        if let ask = card.ask { PSzkAskRow(ask: ask, onValue: onMeasure) }
    }

    private var tickMissed: Bool {
        let n = card.dayIndex ?? 0
        if let days = card.days, n >= 1, days.indices.contains(n - 1), days[n - 1] == .missed { return true }
        return false
    }
    private var tickRecorded: String { tickMissed ? "Rögzítve · holnap újra" : "Rögzítve · \(card.dayIndex ?? 0). nap kész" }

    @ViewBuilder private var offer: some View {
        PSzkEyebrow(expert: expert, text: "Új kísérlet · \(PSzk.name(expert))")
        headline(card.title ?? "Próbáljunk ki valamit")
        if let body = card.body { detail(body) }
        PSzkNote(symbol: "calendar",
                 text: ["\(card.totalDays ?? 14) napos próba", card.metricLabel.map { "mérjük: \($0)" }].compactMap { $0 }
                    .joined(separator: " · "))
        Spacer(minLength: 0)
        if card.answered {
            PSzkStamp(text: decision == .dismiss ? "Rendben, később visszatérünk rá" : "Rögzítve · ma este indul",
                      good: decision == .dismiss ? nil : true).transition(.opacity)
        } else {
            PSzkAnswers(answers: [.init(title: "Belevágok", hint: "Elindítja a kéthetes kísérletet") { onDecide(.accept) },
                                  .init(title: "Most nem", hint: "Most nem indul el") { onDecide(.dismiss) }])
        }
    }

    @ViewBuilder private var result: some View {
        PSzkEyebrow(expert: expert, text: "Kísérlet vége · \(PSzk.name(expert))")
        headline(card.body ?? card.title ?? "Lezárult a kísérlet")
        detail(PSzk.compare(card.value, metric: card.metricLabel))
        Spacer(minLength: 0)
        if card.answered {
            PSzkStamp(text: resultRecorded, good: decision == .drop ? false : true).transition(.opacity)
        } else {
            let keep: PSzkAnswers.Answer = card.canExtend == true
                ? .init(title: "Még 7 nap", hint: "Még egy hétig mérjük") { onDecide(.extend) }
                : .init(title: "Megtartom", hint: "Megtartja a szokást") { onDecide(.keep) }
            PSzkAnswers(answers: [keep, .init(title: "Elengedem", hint: "Lezárja a kísérletet") { onDecide(.drop) }])
        }
    }

    private var resultRecorded: String {
        switch decision {
        case .keep: builtIn == true ? "Rögzítve · beépült a láncodba" : builtIn == false ? "Rögzítve" : "Rögzítve · beépül a rutinodba"
        case .drop: "Rögzítve · elengedtük"
        case .extend: "Rögzítve · még 7 napig mérünk"
        default: "Rögzítve"
        }
    }

    // MARK: Prediction kinds

    @ViewBuilder private var predictionNew: some View {
        PSzkEyebrow(expert: expert, text: "Új jóslat · \(PSzk.name(expert))")
        headline(card.body ?? szSpokenThreshold(card.value, card.metricLabel))
        Spacer(minLength: 0)
        if let note = card.note { PSzkNote(symbol: "clock", text: note) }
    }

    @ViewBuilder private var predictionResult: some View {
        let hit = card.value == "Bejött" || card.verdict == "hit"
        HStack(alignment: .center, spacing: 8) {
            PSzkEyebrow(expert: expert, text: "Kiderült · \(PSzk.name(expert))")
            PSzkVerdict(hit: hit)
        }
        if let body = card.body { headline(body) }
        if let note = card.note { detail(note) }
        Spacer(minLength: 0)
        if let recent = card.recent, !recent.isEmpty {
            PSzkNote(symbol: "target", text: "\(PSzk.name(expert)): \(szRecordLabel(recent))")
        }
    }

    // MARK: Opinion, waiting, a quiet day

    @ViewBuilder private var confirm: some View {
        PSzkEyebrow(expert: expert, text: "Vélemény · \(PSzk.name(expert))")
        headline("„\(card.body ?? "")”")
        Spacer(minLength: 0)
        if card.answered {
            PSzkStamp(text: "Rögzítve").transition(.opacity)
        } else {
            PSzkConfirmAnswers(onAnswer: onAnswer)
        }
    }

    @ViewBuilder private var waiting: some View {
        PSzkEyebrow(expert: .boop, text: "Atlas")
        if card.ready {
            // the server's own words: „ma" or „holnap reggel érkezik", first or a new one (`SzakertokFeedService`)
            headline(card.value ?? "Úton van a következő kísérlet")
            if let when = card.title { detail(when) }
            if let body = card.body { detail(body) }
        } else {
            headline("Még gyűjtöm hozzá az adatot")
            if let s = card.dataStatus {
                PSzkProgress(text: "\(s.best) nap \(PSzk.aBol(s.needed))", done: s.best, total: s.needed, hue: .recovery)
            }
            Spacer(minLength: 0)
            if let onCheckin {
                PCPrimaryButton("Reggeli kérdés kitöltése", symbol: "arrow.right", compact: true, action: onCheckin)
                    .accessibilityHint("Megnyitja a reggeli kérdéseket")
            }
        }
    }

    @ViewBuilder private var record: some View {
        PSzkEyebrow(expert: .boop, text: "Atlas")
        headline("Ma nincs új hír")
        detail("Ha egy szakértő kérdez vagy jósol valamit, itt látod először.")
        if let recent = card.recent, !recent.isEmpty {
            PSzkNote(symbol: "target", text: "\(PSzk.name(expert)): \(szRecordLabel(recent))")
        }
    }
}

/// „Így van" filled, „Már nem igaz" and „Nem tudom" raised; they wrap, never shrink.
struct PSzkConfirmAnswers: View {
    let onAnswer: (SzAnswer) -> Void
    var body: some View {
        PSzkAnswers(answers: [
            .init(title: "Így van", hint: "Megerősíti, hogy ez igaz rád") { onAnswer(.talal) },
            .init(title: "Már nem igaz", hint: "Jelzi, hogy ez már nem igaz, és leveszi a véleményt") { onAnswer(.nemIgaz) },
            .init(title: "Nem tudom", hint: "Nem dönt, a vélemény marad") { onAnswer(.nemTudom) },
        ])
    }
}

/// The headline's size by its length: short ones big, long ones a step down.
func szPQuoteFont(_ text: String) -> Font {
    switch text.count {
    case ..<70: PCFont.display(24, .semibold, relativeTo: .title2)
    case ..<120: PCFont.display(20, .semibold, relativeTo: .title3)
    default: PCFont.tile
    }
}

/// The tick card's missing measurement: 1–10 as ten raised round taps (one tap records), or the sleep hours as the
/// canon's stepper with one „Rögzítem".
struct PSzkAskRow: View {
    let ask: SzAskData
    let onValue: (Double) -> Void
    @State private var hours = 7.0

    var body: some View {
        PCWell(padding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Text(ask.label).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                switch ask.input {
                case .scale:
                    NKFlowRow(spacing: 8, rowSpacing: 8) {
                        ForEach(1...10, id: \.self) { n in
                            Button { onValue(Double(n)) } label: {
                                Text("\(n)").font(PCFont.number(16, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                                    .frame(width: 40, height: 40).background(PCRaised(radius: 20))
                                    .frame(minWidth: 44, minHeight: 44).contentShape(Circle())
                            }
                            .buttonStyle(PCPress())
                            .accessibilityLabel("\(n)")
                            .accessibilityHint("\(ask.label) A 10 a legjobb.")
                        }
                    }
                case .hours:
                    PCStepper(label: "Alvás", value: szHours(hours),
                              onDown: { hours = max(3, hours - 0.5) }, onUp: { hours = min(14, hours + 0.5) })
                        .accessibilityValue("\(szHours(hours)) óra")
                    PCPrimaryButton("Rögzítem", symbol: "checkmark", compact: true) { onValue(hours) }
                        .accessibilityHint("Elmenti az alvásod hosszát")
                }
            }
        }
    }
}
