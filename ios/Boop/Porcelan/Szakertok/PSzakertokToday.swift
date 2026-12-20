import SwiftUI
import BoopCore
import BoopDesign

/// **„Ma a szakértőktől" in Porcelán** (row 4, `mezo-r36n9.421.30`): the same cards, answers, decisions and the
/// „Megtartom" habit wizard as `SzakertokTodaySheet`. The canon's sheet (title, round close, no scene: the experts
/// have their own faces); the cards are „A heted"'s question deck — raised cards in a swipe row with the dots, stacked
/// at the accessibility sizes; an answer sinks into a stamp.
struct PSzakertokTodaySheet: View {
    let store: SzakertokStore
    let onAll: () -> Void
    var onCheckin: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    @State private var keepWizard: SzWizardLaunch?
    @State private var current: String?

    var body: some View {
        PCSheetPage("Ma a szakértőktől", closeLabel: "Kész", onClose: { dismiss() }) {
            if let today = store.today {
                PAHetedDeck(items: today.cards, current: $current) { card in
                    PSzkCard(card: card,
                             decision: card.experimentId.flatMap { store.decisions[$0] },
                             builtIn: SzokasokFeature.enabled && szokasok != nil
                                ? card.experimentId.map { szokasok?.builtInExperiments.contains($0) ?? false } : nil,
                             onAnswer: { answer in
                                 if let id = card.claimId { Task { await store.answer(claimID: id, kind: answer) } }
                             },
                             onTick: { did in Task { await store.tick(did: did) } },
                             onMeasure: { value in Task { await store.measure(value) } },
                             onFeedback: { id, answer in Task { await store.rate(predictionID: id, answer) } },
                             onDecide: { decide(card, $0) },
                             onAll: onAll,
                             onCheckin: onCheckin)
                }
            }
            if let line = store.errorLine {
                Text(line).font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
            }
        }
        .fullScreenCover(item: $keepWizard) { l in
            if let szokasok {
                SzokasVarazslo(store: szokasok, draft: l.draft, onClose: { keepWizard = nil },
                               onSaved: { if let id = l.experimentId { szokasok.markBuiltIn(id) } },
                               keepsDraft: l.keepsDraft)
            }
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

/// One card of the day in Porcelán: a white raised card, the expert's face and Atlas's line on top, the big value,
/// the sentence, and its answers at the foot (or the stamp once answered). Every kind of `SzCardView`.
struct PSzkCard: View {
    let card: SzCardData
    var decision: SzDecision? = nil
    var builtIn: Bool? = nil
    var onAnswer: (SzAnswer) -> Void = { _ in }
    var onTick: (Bool) -> Void = { _ in }
    var onMeasure: (Double) -> Void = { _ in }
    var onFeedback: (String, SzFeedback) -> Void = { _, _ in }
    var onDecide: (SzDecision) -> Void = { _ in }
    var onAll: () -> Void = {}
    var onCheckin: (() -> Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var expert: SzExpertKey { card.expert }
    private var hue: PCHue { PSzk.hue(expert) }
    private func title(_ fallback: String) -> String { PSzk.voice(card.title ?? fallback) }

    var body: some View {
        PCTile {
            VStack(alignment: .leading, spacing: 14) { content }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .animation(reduceMotion ? nil : PCMotion.component, value: card.answered)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var content: some View {
        switch card.kind {
        case .confirm: confirm
        case .record: record
        case .tick: tick
        case .experimentOffer: offer
        case .experimentResult: result
        case .predictionNew: predictionNew
        case .predictionResult: predictionResult
        case .waiting: waiting
        case .weekly:
            PSzkHead(expert: .boop, line: title("A héted jóslata"))
            PSzWeeklyBlock(card: card, hue: .recovery, onFeedback: onFeedback)
        }
    }

    private func quote(_ s: String) -> some View {
        Text("„\(s)”").font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Experiment kinds

    @ViewBuilder private var tick: some View {
        PSzkHead(expert: expert, line: "Kísérlet · \(PSzk.name(expert))", trailing: card.metricLabel)
        PSzkBig(value: "\(card.dayIndex ?? 0)/\(card.totalDays ?? 14)", unit: "nap", hue: hue,
                spoken: "\(card.dayIndex ?? 0). nap a \(card.totalDays ?? 14)-ból")
        if let t = card.title { Text(t).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true) }
        if let days = card.days { PSzkDayBeads(days: days, hue: hue) }
        if let ask = card.body { Text(ask).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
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
        PSzkHead(expert: expert, line: "\(cap(PSzk.yours(expert))) javasolja")
        PSzkBig(value: "\(card.totalDays ?? 14)", unit: "napos próba", hue: hue)
        if let t = card.title { Text(t).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true) }
        if let body = card.body { Text(body).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
        if let metric = card.metricLabel { PSzkNote(symbol: "chart.line.uptrend.xyaxis", text: "Mérjük: \(metric)") }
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
        PSzkHead(expert: expert, line: "Kísérlet kész · \(PSzk.name(expert))", trailing: "\(card.totalDays ?? 14) nap")
        if let value = card.value {
            let parts = value.components(separatedBy: " vs ")
            PSzkBig(value: parts.first ?? value, unit: parts.count > 1 ? "vs \(parts[1])" : nil, hue: hue)
        } else {
            Text("Kevés adat").font(PCFont.number(32, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
        }
        if let body = card.body { Text(body).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true) }
        if let metric = card.metricLabel { Text(cap(metric)).font(PCFont.body).foregroundStyle(PC.ink2) }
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
        let tomorrow = card.note?.hasPrefix("Holnap") == true
        PSzkHead(expert: expert, line: title("\(cap(PSzk.yours(expert))) jósol"), trailing: tomorrow ? "holnapra" : nil)
        PSzkBig(value: card.value ?? "", unit: card.metricLabel, hue: hue, spoken: szSpokenThreshold(card.value, card.metricLabel))
        if let body = card.body { quote(body) }
        Spacer(minLength: 0)
        if let note = card.note { PSzkNote(symbol: "clock", text: note) }
    }

    @ViewBuilder private var predictionResult: some View {
        let hit = card.value == "Bejött" || card.verdict == "hit"
        PSzkHead(expert: expert, line: title("\(cap(PSzk.yours(expert))) jóslata"))
        PSzkStamp(text: card.value ?? "", good: hit)
        if let body = card.body { quote(body) }
        if let note = card.note { Text(note).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
        Spacer(minLength: 0)
        if let recent = card.recent, !recent.isEmpty {
            PCWell(padding: 12) {
                HStack(spacing: 10) {
                    PSzkHitBeads(recent: recent, hue: hue)
                    Spacer(minLength: 0)
                    Text(szRecordLine(recent)).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink2)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(szSentence(szRecordLabel(recent)))
        }
    }

    // MARK: Waiting

    @ViewBuilder private var waiting: some View {
        if card.ready {
            PSzkHead(expert: .boop, line: title("Holnap reggel érkezik"))
            Text(card.value ?? "Az első kísérlet és jóslat úton van").font(PCFont.display(24, .semibold, relativeTo: .title2))
                .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            if let body = card.body { Text(body).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
            Spacer(minLength: 0)
            if let status = card.dataStatus { PCWell(padding: 14) { PSzkDataBars(status: status, readyOnly: true) } }
        } else {
            PSzkHead(expert: .boop, line: title("A kísérlet és a jóslat adatra vár"))
            PSzkBig(value: card.value ?? "", unit: "nap", hue: .recovery)
            if let body = card.body { Text(body).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
            if let status = card.dataStatus { PCWell(padding: 14) { PSzkDataBars(status: status) } }
            Spacer(minLength: 0)
            if let onCheckin {
                PCPrimaryButton("Reggeli kérdés kitöltése", symbol: "arrow.right", compact: true, action: onCheckin)
                    .accessibilityHint("Megnyitja a reggeli kérdéseket")
            }
        }
    }

    // MARK: Opinion and record

    @ViewBuilder private var confirm: some View {
        PSzkHead(expert: expert, line: title("\(cap(PSzk.yours(expert))) szerint"))
        Text("„\(card.body ?? "")”").font(szPQuoteFont(card.body ?? "")).foregroundStyle(PC.ink)
            .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        if card.answered {
            PSzkStamp(text: "Rögzítve").transition(.opacity)
        } else {
            PSzkConfirmAnswers(onAnswer: onAnswer)
        }
    }

    @ViewBuilder private var record: some View {
        PSzkHead(expert: card.recent?.isEmpty == false ? expert : .boop, line: "Ma nincs új hír")
        if let recent = card.recent, !recent.isEmpty {
            PSzkBig(value: "\(recent.filter { $0 }.count)/\(recent.count)", unit: "bejött", hue: hue)
            Text("\(PSzk.name(expert)) mérlege: \(szRecordLabel(recent))").font(PCFont.body).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
            PSzkHitBeads(recent: recent, hue: hue, size: 13)
        } else {
            Text(PSzk.voice(card.title ?? "Hét szakértő figyel rád")).font(PCFont.display(24, .semibold, relativeTo: .title2))
                .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            if let body = card.body { Text(body).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
            PSzkCouncil(size: 30, label: nil)
        }
        Spacer(minLength: 0)
        PCPrimaryButton("Mind a szakértők", symbol: "arrow.right", compact: true, action: onAll)
            .accessibilityHint("Megnyitja a szakértők oldalát")
    }

    private func cap(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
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

/// The opinion's size by its length: short ones big, long ones a step down.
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
