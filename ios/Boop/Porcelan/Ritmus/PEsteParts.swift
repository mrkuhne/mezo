import SwiftUI
import BoopCore
import BoopDesign

// The evening close's own parts (Átépítés 10 · Esti zárás, `mezo-r36n9.421.33`), composed from the kit: a step's head
// with its tick, the goal's three outcomes, Atlas's own goals, the balance dial, the closed day's rows.

/// The face's words that carry meaning (pure, tested in `PEsteTextTests`).
@MainActor
enum PEsteText {
    /// The scene card's overline: „LEZÁRVA · 21:33" once closed, „PÓTLÁS · TEGNAP" on a past day, else the minute.
    static func overline(closedLabel: String?, catchUpDay: String?) -> String {
        if let closedLabel { return closedLabel }
        if let catchUpDay { return "PÓTLÁS · \(catchUpDay.uppercased())" }
        return "ESTI ZÁRÁS · EGY PERC"
    }

    /// Top right of the evening questions: „ESTE · 21:04", or „PÓTLÁS · ESTE" on a past day.
    static func questionsLabel(catchUp: Bool, clock: String) -> String { catchUp ? "PÓTLÁS · ESTE" : "ESTE · \(clock)" }

    /// Step 1 once the questions are behind him.
    static func questionsDone(energy: Int?) -> String {
        energy.map { "Energia \($0) · a kérdések megvannak" } ?? "A kérdések megvannak"
    }

    /// A step's head for VoiceOver: „2. lépés: A nap célja, kész" (the tick is drawn, so it is spoken here).
    static func stepSpoken(_ n: Int, _ title: String, done: Bool, optional: Bool) -> String {
        "\(n). lépés: \(title)" + (done ? ", kész" : optional ? ", ha van kedved" : "")
    }

    /// Atlas's note is the calm offline line: the offline pill would say the same words again.
    static func noteSaysOffline(_ text: String) -> Bool { text == EsteFlow.offlineLine }

    /// The right side of one of Atlas's goals: what the data says, „még előtted" while it is still ahead, else nothing.
    static func goalResult(_ g: PlanGoalPayload) -> String {
        g.result.isEmpty ? (g.met == nil ? "még előtted" : "") : g.result
    }

    /// One of Atlas's goals for VoiceOver: the title, met or not, and the result.
    static func goalSpoken(_ g: PlanGoalPayload) -> String {
        let state = g.met == true ? "teljesült" : g.met == false ? "nem teljesült" : nil
        return [g.title, state, goalResult(g).isEmpty ? nil : goalResult(g)].compactMap { $0 }.joined(separator: ", ")
    }
}

/// One numbered step: the tick (a number pressed in until it is answered, then filled in the hue with a tick), the
/// step's name, then its content. Flat on the table: only its controls are raised.
struct PEsteStep<Content: View>: View {
    let n: Int
    let title: String
    let done: Bool
    var optional = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ZStack {
                    if done {
                        Circle().fill(PCHue.recovery.strong)
                        Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(PC.onAction)
                    } else {
                        Circle().fill(PC.ink3.opacity(0.001)).background { PCPressed(radius: 14) }
                        Text("\(n)").font(.system(.footnote, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(PC.ink2)
                    }
                }
                .frame(width: 28, height: 28)
                Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Spacer(minLength: 8)
                // „ha van kedved" is not repeated here: the sentence row under it says it (spoken in the label)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(PEsteText.stepSpoken(n, title, done: done, optional: optional))
            .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The goal's *Sikerült · Részben · Nem*: three raised tiles, the chosen one pressed in with the hue's text.
struct PEsteOutcomes: View {
    let picked: String?
    let onPick: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            ForEach(EsteFlow.outcomes, id: \.id) { o in
                let on = picked == o.id
                Button { onPick(o.id) } label: {
                    Text(o.label).font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(on ? PCHue.recovery.text : PC.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity).frame(minHeight: 48)
                        .background { if on { PCPressed(radius: 24) } else { PCRaised(radius: 24) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(PCPress(tick: false))
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .sensoryFeedback(.selection, trigger: picked)
    }
}

/// „Atlas céljai · maguktól": the day plan's own goals, ticked from data. A reading, so a pressed-in well.
struct PEsteAtlasGoals: View {
    let goals: [PlanGoalPayload]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Atlas céljai · maguktól").font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink2)
                .padding(.leading, 4)
            VStack(spacing: 0) {
                ForEach(Array(goals.enumerated()), id: \.element.id) { k, g in
                    if k > 0 { PCRule(inset: 52) }
                    HStack(spacing: 12) {
                        ZStack {
                            if g.met == true {
                                Circle().fill(PCHue.recovery.strong)
                                Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(PC.onAction)
                            } else {
                                Circle().stroke(PC.ink3.opacity(0.5), lineWidth: 1.4)
                            }
                        }
                        .frame(width: 22, height: 22)
                        Text(g.title).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Text(PEsteText.goalResult(g)).font(PCFont.footnote).foregroundStyle(PC.ink2)
                            .multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(PEsteText.goalSpoken(g))
                }
            }
            .padding(.vertical, 4)
            .background { PCPressed(radius: PC.tileRadius) }
        }
    }
}

/// „A nap mérlege" 1–10: row 9's dial on its plinth, the ends' words under it; until the first touch it waits, dimmed,
/// with how to set it. Required to close, no skip.
struct PEsteBalance: View {
    let balance: Int?
    let onPick: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 10) {
            Text("Milyen volt a napod összességében?").font(PCFont.body).foregroundStyle(PC.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
            PCheckinDial(value: balance ?? 5, label: "A nap mérlege", low: "Nagyon rossz", high: "Nagyon jó",
                         size: typeSize.isAccessibilitySize ? 170 : 200, chosen: balance != nil, onChange: onPick)
                .opacity(balance == nil ? 0.6 : 1)
                .padding(.vertical, 8)
            HStack { Text("Nagyon rossz"); Spacer(); Text("Nagyon jó") }
                .font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink2)
                .padding(.horizontal, 24)
                .accessibilityHidden(true)
            if balance == nil {
                Text("Húzd vagy koppints a tárcsán.").font(PCFont.footnote).foregroundStyle(PC.ink2)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The closed day: row 11's evening rows (`PNaploEvening.rows`, the same rows, values and icons as the Napló's past day),
/// pressed in, then the evening's line under a rule — with *Újra* on a recording that could not be written down — and,
/// when the server refused the close, its *Újra*. No title over it (kanon §10, read-only summary rows).
struct PEsteClosedDay: View {
    let close: LedgerClose
    let quote: EsteFlow.Quote?
    let onRetry: () -> Void
    let onRetrySend: (() -> Void)?

    var body: some View {
        let rows = PNaploEvening.rows(for: close)
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.label) { k, r in
                if k > 0 { PCRule(inset: 66) }
                PNaploRow(symbol: r.symbol, hue: .recovery, title: r.label, value: r.value, valueColor: r.value == "–" ? PC.ink3 : PC.ink)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(r.label): \(r.value == "–" ? "nincs adat" : r.value)")
            }
            if let quote {
                PCRule(inset: 18)
                Group {
                    switch quote {
                    case .text(let t):
                        Text("„\(t)”").font(.system(.body, design: .rounded)).foregroundStyle(PC.ink).lineSpacing(3)
                    case .waitingForTranscript:
                        Text("Hangfelvétel · szöveggé alakítom, amint lesz net").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    case .transcriptFailed:
                        retryRow("Hangfelvétel · nem sikerült leírni", action: onRetry)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18).padding(.vertical, 12)
            }
            if let onRetrySend {
                PCRule(inset: 18)
                retryRow("A zárás · nem sikerült elküldeni", action: onRetrySend)
                    .padding(.horizontal, 18).padding(.vertical, 10)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background { PCPressed(radius: PC.tileRadius) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("A napod")
    }

    private func retryRow(_ text: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Text(text).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            PCSecondaryButton("Újra", action: action).accessibilityLabel("Újra küldöm")
        }
        .accessibilityElement(children: .contain)
    }
}

/// „Nincs net · a telefonon van, elküldöm, amint lesz" on the closed day's scene card (the old offline chip's words).
struct PEsteOfflinePill: View {
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            PCSymbol("icloud.slash", size: 13).foregroundStyle(PC.ink2)
            Text("Nincs net · a telefonon van, elküldöm, amint lesz").font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background { PCPressed(radius: 14) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Nincs net · a telefonon van, elküldöm, amint lesz")
    }
}

/// A problem line in the worse colour (a save that the phone could not keep, a microphone that would not start).
struct PEsteProblem: View {
    let text: String
    let centred: Bool
    var body: some View {
        Text(text).font(PCFont.footnote).foregroundStyle(PC.worseText)
            .multilineTextAlignment(centred ? .center : .leading)
            .frame(maxWidth: .infinity, alignment: centred ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }
}
