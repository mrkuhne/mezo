import SwiftUI
import BoopCore
import BoopDesign

// The evening close's own parts (Átépítés 10 · Esti zárás, `mezo-r36n9.421.33`), composed from the kit: the goal's three
// outcomes, the day's 1–5 rating, Atlas's own goals, the closed day's rows.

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

    /// The wizard's pages after the questions: the day's goal (only when Ma has one), then the rating with *Mesélj*.
    enum Page: Equatable { case goal, rate }

    static func pages(hasGoal: Bool) -> [Page] { hasGoal ? [.goal, .rate] : [.rate] }

    /// A wizard page's overline: „A NAP CÉLJA", „A NAP MÉRLEGE"; „PÓTLÁS · TEGNAP · …" on a past day.
    static func pageOverline(_ page: Page, catchUpDay: String?) -> String {
        let name = page == .goal ? "A NAP CÉLJA" : "A NAP MÉRLEGE"
        return catchUpDay.map { "PÓTLÁS · \($0.uppercased()) · \(name)" } ?? name
    }

    /// The wizard's steps for VoiceOver: „1. lépés a 2-ből".
    static func pageSpoken(index: Int, count: Int) -> String { "\(index + 1). lépés \(mezoOf(count))" }

    /// The day's rating 1–5 over the stored balance 1–10 (the close keeps its 1–10 field): 1 → 2 … 5 → 10.
    static func balance(forRating r: Int) -> Int { max(1, min(5, r)) * 2 }

    /// The rating a stored balance shows as — the old close's 1–5 `dayRating` rule, (balance + 1) / 2: 7 → 4, 10 → 5.
    static func rating(forBalance b: Int?) -> Int? { b.map { max(1, min(5, ($0 + 1) / 2)) } }

    /// One rating button for VoiceOver: „1 az 5-ből, nagyon rossz" … „5 az 5-ből, nagyon jó".
    static func ratingSpoken(_ r: Int) -> String {
        "\(r) \(mezoOf(5))" + (r == 1 ? ", nagyon rossz" : r == 5 ? ", nagyon jó" : "")
    }

    /// The closed day's rows: row 11's rows, the balance shown on the 1–5 scale, and without the „Atlas céljai n / m"
    /// count when the goals are listed one by one under them.
    static func closedRows(for close: LedgerClose) -> [PNaploEvening.Row] {
        let listed = !(close.planGoals ?? []).isEmpty
        return PNaploEvening.rows(for: close).compactMap { r in
            if listed && r.label.hasPrefix("Atlas céljai") { return nil }
            if r.label == "A nap mérlege", let b = rating(forBalance: close.dayBalance) {
                return PNaploEvening.Row(symbol: r.symbol, label: r.label, value: "\(b) / 5")
            }
            return r
        }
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

/// The goal's *Sikerült · Részben · Nem*: three raised tiles, the chosen one pressed in with the hue's text.
struct PEsteOutcomes: View {
    let picked: String?
    /// On the goal's own page: tall tiles like the question pages' Nem / Igen.
    var tall = false
    let onPick: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            ForEach(EsteFlow.outcomes, id: \.id) { o in
                let on = picked == o.id
                Button { onPick(o.id) } label: {
                    Text(o.label).font(tall ? PCFont.display(20, .semibold, relativeTo: .title3)
                                            : .system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(on ? PCHue.recovery.text : PC.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity).frame(minHeight: tall && !typeSize.isAccessibilitySize ? 88 : 48)
                        .background {
                            let r: CGFloat = tall ? PC.tileRadius : 24
                            if on { PCPressed(radius: r) } else { PCRaised(radius: r) }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: tall ? PC.tileRadius : 24, style: .continuous))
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

/// „Értékeld a napot" 1–5: five raised round keys, the chosen one pressed in and filled in the hue, the ends' words
/// under them. Required to close, no skip.
struct PEsteRating: View {
    let rating: Int?
    let onPick: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let key: CGFloat = typeSize.isAccessibilitySize ? 52 : 58
        VStack(spacing: 10) {
            HStack(spacing: 0) {
                ForEach(1...5, id: \.self) { r in
                    let on = rating == r
                    Button { onPick(r) } label: {
                        Text("\(r)").font(PCFont.display(24, .semibold, relativeTo: .title2)).monospacedDigit()
                            .foregroundStyle(on ? PC.onAction : PC.ink)
                            .frame(width: key, height: key)
                            .background {
                                if on { Circle().fill(PCHue.recovery.strong) } else { PCRaised(radius: key / 2) }
                            }
                            .contentShape(Circle())
                    }
                    .buttonStyle(PCPress(tick: false))
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(PEsteText.ratingSpoken(r))
                    .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            HStack { Text("Nagyon rossz"); Spacer(); Text("Nagyon jó") }
                .font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink2)
                .padding(.horizontal, 6)
                .accessibilityHidden(true)
        }
        .sensoryFeedback(.selection, trigger: rating)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("A nap értékelése")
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
        let rows = PEsteText.closedRows(for: close)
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
