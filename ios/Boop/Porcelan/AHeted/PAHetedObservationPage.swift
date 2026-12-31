import SwiftUI
import BoopCore
import BoopDesign

/// **One pattern of „Igaz ez rád?" on a page of its own** — what „Mire alapozom" opens, in place of the old sheet that
/// only repeated the card. The lead is how sure Atlas is (the card's own dial, the stage word, the three stages drawn);
/// under it the days one by one, the two kinds of day side by side, example days he can remember, since when and which
/// way it moves, and what an „Igaz" changes. The reasoning, the counting rule and the days without data sit behind three
/// rows; the card's three answers close the page. The card's own sentence is not repeated here (owner, 2026-12-31).
struct PAHetedObservationPage: View {
    let ask: AHetedAsk
    let store: AHetedStore
    /// Answering is open on the reviewed week only, and never offline.
    let canAnswer: Bool
    let onAnswer: (AHetedVerdict) -> Void
    let onUndo: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var obs: AHetedObservation
    @State private var door: Door?

    enum Door: String, Identifiable {
        case thinking, method, missing
        var id: String { rawValue }
    }

    init(ask: AHetedAsk, store: AHetedStore, canAnswer: Bool, onAnswer: @escaping (AHetedVerdict) -> Void,
         onUndo: @escaping () -> Void) {
        self.ask = ask; self.store = store; self.canAnswer = canAnswer; self.onAnswer = onAnswer; self.onUndo = onUndo
        _obs = State(initialValue: AHetedObservation(ask: ask))
    }

    private var hue: PCHue { ask.pcHue }
    private var weeks: [[AHetedObsDay?]] { aHetedObsWeeks(obs.days) }

    var body: some View {
        PCPage(tab: PAHeted.tab) {
            HStack(spacing: 10) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular) { dismiss() }
                Spacer(minLength: 0)
            }
            .frame(height: 48)
        } content: {
            Text(ask.title).font(PCFont.display(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            lead
            if !weeks.isEmpty { daysCard }
            if !obs.compare.isEmpty { compareCard }
            if !obs.examples.isEmpty { examples }
            if obs.since != nil || obs.trend.compactMap({ $0 }).count > 1 { sinceCard }
            PCAtlasNote(title: "Ha igaznak jelölöd", text: obs.ifTrue ?? "Beépítem a tanácsaimba. Ha nem rólad szól, nem hozom elő többet.")
            if obs.hasDoors { doors }
            answers
        }
        .navigationBarBackButtonHidden()
        .environment(\.pcSkin, PAHeted.tab.skin)
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
        .sheet(item: $door) { d in doorSheet(d).pcSheetStyle() }
        #if DEBUG
        .task { if let sample = AHetedObservationPreview.sample(ask, monday: store.reviewed) { obs = sample } }
        #endif
    }

    // MARK: Lead: how sure Atlas is

    private var stageLine: String {
        switch obs.stage {
        case .guess: "\(waitNumberWord(obs.need)) ellenőrzött alkalom után mondom meg, mennyire biztos."
        case .forming: "Többször igaz, mint nem, de még nem építenék rá."
        case .reliable: "Elég sokszor láttam ahhoz, hogy építsek rá."
        }
    }

    private var lead: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: 18))
        return PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: hue, lead: true) {
            layout {
                Group {
                    if obs.tested > 0 {
                        PCDial(value: Double(obs.hits), max: Double(obs.tested), hue: hue, size: 116,
                               valueText: "\(obs.hits)/\(obs.tested)", parts: obs.tested, accessibilityName: "Ennyiszer volt igaz")
                    } else {
                        PCDial(value: nil, hue: hue, size: 116, accessibilityName: "Ennyiszer volt igaz")
                    }
                }
                .environment(\.pcGroove, PC.grooveInWell)
                VStack(alignment: .leading, spacing: 8) {
                    Text(obs.stage.word).font(PCFont.display(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    stages
                    if obs.collecting {
                        PCWaitLine([PCWaitCount(have: obs.tested, need: obs.need, unit: "alkalom")], sentence: stageLine, hue: hue)
                    } else {
                        Text(stageLine).font(PCFont.body).foregroundStyle(PC.ink2).lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mennyire biztos: \(obs.stage.word), a három fokozat közül a \(obs.stage.rawValue + 1).")
        .accessibilityValue((obs.tested > 0 ? "\(obs.tested) alkalomból \(obs.hits)-szer volt igaz. " : "") + stageLine)
    }

    /// Sejtés · Alakul · Megbízható as three short bars, lit up to where it stands.
    private var stages: some View {
        HStack(spacing: 4) {
            ForEach(AHetedObsStage.allCases, id: \.rawValue) { s in
                Capsule().fill(s.rawValue <= obs.stage.rawValue ? hue.strong : PC.ink3.opacity(0.22)).frame(width: 26, height: 6)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: The days, one by one

    private var daysSpoken: String {
        let c = aHetedObsCounts(obs.days)
        var parts = ["Az utolsó \(weeks.count) hét napjai."]
        if c.causeAll > 0 { parts.append("\(obs.causeWord): \(c.causeAll) napból \(c.causeHit) alkalommal \(obs.effectWord).") }
        if c.otherAll > 0 { parts.append("Más napokon: \(c.otherAll) napból \(c.otherHit) alkalommal.") }
        return parts.joined(separator: " ")
    }

    private var daysCard: some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 14) {
                PCCardHead(fallback: "calendar", hue: hue, name: "A napok", end: .none)
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        ForEach(0..<7, id: \.self) { i in
                            Text(PAHetedMarks.short[i]).font(.caption2.weight(.semibold)).foregroundStyle(PC.ink3)
                                .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity)
                        }
                    }
                    ForEach(weeks.indices, id: \.self) { w in
                        HStack(spacing: 6) {
                            ForEach(0..<7, id: \.self) { i in dayMark(weeks[w][i]).frame(maxWidth: .infinity, minHeight: 26) }
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(daysSpoken)
                legend
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Size says whether the cause happened that day, tone whether the effect showed; a thin ring is a day without data.
    @ViewBuilder private func dayMark(_ day: AHetedObsDay?) -> some View {
        if let day, let cause = day.cause, let effect = day.effect {
            let tone = effect ? hue.strong : hue.strong.opacity(0.28)
            if cause {
                RoundedRectangle(cornerRadius: 7, style: .continuous).fill(tone).frame(width: 24, height: 24)
            } else {
                Circle().fill(tone).frame(width: 9, height: 9)
            }
        } else {
            Circle().strokeBorder(PC.ink3.opacity(0.3), lineWidth: 1).frame(width: 7, height: 7)
        }
    }

    private var legend: some View {
        let items = HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(hue.strong.opacity(0.28)).frame(width: 14, height: 14)
            Text("Nagy jel: \(obs.causeWord)")
        }
        let tones = HStack(spacing: 6) {
            Circle().fill(hue.strong).frame(width: 10, height: 10)
            Text("Sötét: \(obs.effectWord)")
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) { items; tones }
            VStack(alignment: .leading, spacing: 6) { items; tones }
        }
        .font(PCFont.footnote).foregroundStyle(PC.ink2)
        .accessibilityHidden(true)
    }

    // MARK: The two kinds of day, side by side

    private var compareCard: some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 14) {
                PCCardHead(fallback: "chart.bar.fill", hue: hue, name: "A különbség",
                           status: obs.effectWord.isEmpty ? nil : obs.effectWord.prefix(1).uppercased() + obs.effectWord.dropFirst(),
                           end: .none)
                ForEach(obs.compare) { row in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(row.label).font(PCFont.body).foregroundStyle(PC.ink)
                            Spacer(minLength: 8)
                            Text(row.value).font(PCFont.number(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)
                        }
                        PCBar(fraction: row.fraction, hue: hue, height: 10)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(row.label): \(row.value)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Days he can remember

    private var examples: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Példanapok")
            PCCarousel(items: obs.examples, pageWidthFraction: 0.72) { e in
                PCWell(padding: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(aHetedObsDayLabel(e.date, weekday: true)).font(PCFont.bodyStrong).foregroundStyle(hue.text)
                            .fixedSize(horizontal: false, vertical: true)
                        ForEach(e.lines, id: \.self) { l in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                PCSymbol(l.symbol, size: 14).foregroundStyle(PC.ink3).frame(width: 18).accessibilityHidden(true)
                                Text(l.text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 0)
                        HStack(spacing: 6) {
                            Circle().fill(e.supports ? PC.better : PC.ink3).frame(width: 7, height: 7).accessibilityHidden(true)
                            Text(e.supports ? "Erre utal" : "Ellenpélda").font(PCFont.label).foregroundStyle(PC.ink2)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Since when, and which way it moves

    private var sinceStatus: String? {
        let parts = [obs.since.map { "\(aHetedObsDayLabel($0)) óta" }, aHetedObsTrendWord(obs.trend)].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    private var sinceCard: some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 14) {
                PCCardHead(fallback: "clock.fill", hue: hue, name: "Mióta figyelem", status: sinceStatus, end: .none)
                if obs.trend.compactMap({ $0 }).count > 1 {
                    PCSpark(values: obs.trend, hue: hue).frame(height: 64).accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mióta figyelem" + (sinceStatus.map { ": \($0)" } ?? ""))
    }

    // MARK: Behind doors

    private var doors: some View {
        PCTray {
            if obs.reasoning != nil || obs.alternative != nil || obs.origin != nil {
                doorRow(.thinking, symbol: "sparkles", title: "Atlas gondolatmenete")
            }
            if !obs.method.isEmpty { doorRow(.method, symbol: "function", title: "Hogyan számolok") }
            if obs.missing != nil { doorRow(.missing, symbol: "calendar.badge.exclamationmark", title: "Hiányzó napok") }
        }
    }

    private func doorRow(_ d: Door, symbol: String, title: String) -> some View {
        Button { door = d } label: { PCShelfRow(symbol: symbol, hue: hue, title: title, opens: true) }
            .buttonStyle(PCPress())
    }

    @ViewBuilder private func doorSheet(_ d: Door) -> some View {
        switch d {
        case .thinking:
            PCSheetPage("Atlas gondolatmenete", onClose: { door = nil }) {
                if let r = obs.reasoning { doorText("Miért gondolom", r) }
                if let a = obs.alternative { doorText("Mi lehet más magyarázat", a) }
                if let o = obs.origin { PCSheetNote(o) }
            }
        case .method:
            PCSheetPage("Hogyan számolok", onClose: { door = nil }) {
                PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(obs.method, id: \.self) { m in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Circle().fill(hue.strong).frame(width: 6, height: 6).accessibilityHidden(true)
                                Text(m).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        case .missing:
            PCSheetPage("Hiányzó napok", onClose: { door = nil }) {
                if let m = obs.missing { doorText(nil, m) }
            }
        }
    }

    private func doorText(_ label: String?, _ text: String) -> some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 10) {
                if let label {
                    Text(label).font(PCFont.label).foregroundStyle(hue.text).textCase(.uppercase).tracking(0.6)
                        .accessibilityAddTraits(.isHeader)
                }
                Text(text).font(PCFont.body).foregroundStyle(PC.ink).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: The answer, where the evidence is

    private static let choices: [(String, AHetedVerdict)] = [("Igaz", .yes), ("Figyeljük", .watch), ("Nem rólam szól", .no)]

    @ViewBuilder private var answers: some View {
        if let v = store.verdicts[ask.id] {
            PAHetedStamp(verdict: v, kind: ask.kind, canUndo: store.pending.contains(ask.id), undo: onUndo)
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { ForEach(Self.choices, id: \.0) { c in choice(c) } }
                VStack(spacing: 8) { ForEach(Self.choices, id: \.0) { c in choice(c) } }
            }
            .disabled(!canAnswer)
            .opacity(canAnswer ? 1 : 0.5)
        }
    }

    private func choice(_ c: (String, AHetedVerdict)) -> some View {
        PAHetedChoicePill(title: c.0, primary: c.1 == .yes) { onAnswer(c.1) }
    }
}

/// One answer of an „Igaz ez rád?" card: a raised pill, „Igaz" / „Igen" filled. The card and the pattern's own page
/// wear the same one.
struct PAHetedChoicePill: View {
    let title: String
    let primary: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold)).lineLimit(1).fixedSize()
                .foregroundStyle(primary ? PC.onAction : PC.actionText)
                .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44)
                .background {
                    if primary {
                        Capsule().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                    } else {
                        PCRaised(radius: 22)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(PCPress(primary ? .primary : .tap))
    }
}
