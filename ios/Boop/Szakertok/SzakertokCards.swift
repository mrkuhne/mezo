import SwiftUI
import BoopCore
import BoopDesign

// The cards of the „Szakértők” row (mezo-r36n9.362), built like the Heti tanulás scene under it. S1 drew the
// „Így van?” question (CONFIRM) and the quiet fallback (RECORD); S2 adds the experiment's tick (with the one-tap row
// for the missing measurement), the offer and the result; S3 adds the two prediction cards and the best expert's record.

// MARK: - Pieces

/// The hero's pill label, in mixed case so the possessive reads: „Boop · a Szomnológusod szerint”.
/// One chip never breaks a word: it wraps between words, and a word that is still too wide for the line is shrunk.
struct SzLabel: View {
    let text: String
    var body: some View {
        Text(text).font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(VK.ink)
            .lineLimit(3).minimumScaleFactor(0.6)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10).padding(.vertical, 6).background(.black.opacity(0.28), in: .rect(cornerRadius: 14, style: .continuous))
    }
}

/// The header chips. They flow side by side at normal sizes and stack at the accessibility sizes, so no chip is ever
/// squeezed into breaking a word (the spike's known defect).
struct SzHeader: View {
    let labels: [String]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                                  : AnyLayout(NKFlowRow(spacing: 8, rowSpacing: 8))
        layout { ForEach(labels, id: \.self) { SzLabel(text: $0) } }
            .padding(.trailing, typeSize.isAccessibilitySize ? 40 : 56)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
    }
}

/// The big value of a card, like the hero's „−30 kcal”.
struct SzBig: View {
    let value: String
    var unit: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(value).font(.system(size: 54, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(VK.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
                .layoutPriority(1)
            if let unit { Text(unit).font(.title2.weight(.medium)).foregroundStyle(VK.ink2) }
        }
        .padding(.trailing, 76)   // clear of the object's corner
        .accessibilityElement(children: .combine)
    }
}

/// A recorded answer: the buttons give way to this.
struct SzRecorded: View {
    let text: String
    let expert: SzExpertKey
    var body: some View {
        Label(text, systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(expert.light)
            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
            .accessibilityElement(children: .combine)
    }
}

/// The experiment's days as dots: filled = done, ring = missed, lit ring = waiting, dashed = past and unanswered,
/// faint = still to come. At the accessibility sizes they wrap into two rows of seven.
struct SzDayDots: View {
    let days: [SzDayState]
    let expert: SzExpertKey
    var size: CGFloat = 14
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let rows = typeSize.isAccessibilitySize && days.count > 7 ? [Array(days.prefix(7)), Array(days.dropFirst(7))] : [days]
        VStack(spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 0) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, d in dot(d).frame(maxWidth: .infinity) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(szDaysLabel(days))
    }

    @ViewBuilder private func dot(_ d: SzDayState) -> some View {
        ZStack {
            switch d {
            case .done: Circle().fill(expert.light).shadow(color: expert.hue.opacity(0.7), radius: 5)
            case .missed: Circle().strokeBorder(VK.ink2, lineWidth: 1.5)
            case .pending: Circle().strokeBorder(expert.light, lineWidth: 2).overlay(Circle().fill(expert.light.opacity(0.25)))
            case .open: Circle().strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 2.5]))
            case .future: Circle().fill(VK.track)
            }
        }
        .frame(width: size, height: size)
    }
}

/// „14 napból 5 kész, 1 kihagyva, a 6. nap válaszra vár” — the dot row read as one sentence.
func szDaysLabel(_ days: [SzDayState]) -> String {
    let done = days.filter { $0 == .done }.count, missed = days.filter { $0 == .missed }.count
    var s = "\(days.count) napból \(done) kész, \(missed) kihagyva"
    if let i = days.firstIndex(of: .pending) { s += ", a \(i + 1). nap válaszra vár" }
    return s
}

/// The one-tap row of a tick card: the measurement the day after has no value for yet. 1–10 as ten round taps, or the
/// sleep hours as a stepper with one „Rögzítem” button. Wraps at the accessibility sizes, so no tap shrinks.
struct SzAskRow: View {
    let ask: SzAskData
    let expert: SzExpertKey
    let onValue: (Double) -> Void
    @State private var hours = 7.0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(ask.label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            switch ask.input {
            case .scale:
                NKFlowRow(spacing: 8, rowSpacing: 8) {
                    ForEach(1...10, id: \.self) { n in
                        Button { onValue(Double(n)) } label: {
                            Text("\(n)").font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(VK.ink)
                                .frame(minWidth: 40, minHeight: 40)
                                .background(Circle().fill(Color.black.opacity(0.22)))
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(n)")
                        .accessibilityHint("\(ask.label) A 10 a legjobb.")
                    }
                }
            case .hours:
                HStack(spacing: 10) {
                    stepButton("minus", delta: -0.5, label: "Fél órával kevesebb")
                    Text(szHours(hours)).font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(VK.ink)
                        .frame(minWidth: 72).accessibilityLabel("\(szHours(hours)) óra")
                    stepButton("plus", delta: 0.5, label: "Fél órával több")
                    Button { onValue(hours) } label: {
                        Text("Rögzítem").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ground)
                            .padding(.horizontal, 16).frame(minHeight: 40).background(Capsule().fill(VK.fg))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Elmenti az alvásod hosszát")
                }
            }
        }
    }

    private func stepButton(_ icon: String, delta: Double, label: String) -> some View {
        Button { hours = min(14, max(3, hours + delta)) } label: {
            Image(systemName: icon).font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                .frame(width: 40, height: 40).background(Circle().fill(Color.black.opacity(0.22)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// „7,5” — hours with the decimal comma.
func szHours(_ h: Double) -> String { String(format: "%.1f", h).replacingOccurrences(of: ".", with: ",") }

/// An expert's recent predictions: filled = came true, hollow = did not.
struct SzHitDots: View {
    let recent: [Bool]
    let expert: SzExpertKey
    var size: CGFloat = 12
    var body: some View {
        HStack(spacing: size * 0.4) {
            ForEach(Array(recent.enumerated()), id: \.offset) { _, hit in
                Group {
                    if hit { Circle().fill(expert.light) } else { Circle().strokeBorder(expert.light.opacity(0.8), lineWidth: 1.5) }
                }
                .frame(width: size, height: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(szRecordLabel(recent))
    }
}

/// One small bar per measured value: filled = days with data, out of the days needed. Stacks label above bar at the
/// accessibility sizes; each row reads as one sentence („alvás: 14 napból 2, 4 kell”).
struct SzDataBars: View {
    let status: SzDataStatus
    let expert: SzExpertKey
    /// The ready card: only the values that reached the need, each full with a check (an unreached value is left out
    /// rather than drawn full).
    var readyOnly = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var shown: [SzDataMetric] { readyOnly ? status.metrics.filter { $0.covered >= status.needed } : status.metrics }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(shown) { m in
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                          : AnyLayout(HStackLayout(spacing: 10))
                layout {
                    Text(m.label).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
                        .frame(minWidth: typeSize.isAccessibilitySize ? 0 : 92, alignment: .leading)
                    bar(m)
                    if m.covered >= status.needed {
                        Image(systemName: "checkmark.circle.fill").font(.footnote.weight(.bold)).foregroundStyle(expert.light)
                    } else {
                        Text("\(m.covered)/\(status.needed)").font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(VK.ink2)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(m.spoken(needed: status.needed))
            }
        }
    }

    private func bar(_ m: SzDataMetric) -> some View {
        let fraction = status.needed > 0 ? min(1, Double(m.covered) / Double(status.needed)) : 0
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.black.opacity(0.28))
                Capsule().fill(expert.light).frame(width: max(fraction > 0 ? 8 : 0, geo.size.width * fraction))
            }
        }
        .frame(height: 8).frame(maxWidth: .infinity)
    }
}

/// The frame every Szakértők scene shares (the Ma row and the page): the expert's painted sky with its glossy object
/// top right, placed like the Heti tanulás target, rounded and hairlined.
struct SzSceneCard<Content: View>: View {
    let expert: SzExpertKey
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) { content() }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { SzSky(expert: expert) }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(VK.fg.opacity(0.10)))
            .environment(\.colorScheme, .dark)   // the sky stays night in the light look, so its words stay light
            .accessibilityElement(children: .contain)
    }
}

/// The expert's painted sky: its 3 × 3 mesh, a glow and the glossy object in the top right corner.
struct SzSky: View {
    let expert: SzExpertKey
    var body: some View {
        ZStack(alignment: .topTrailing) {
            MeshGradient(width: 3, height: 3, points: [
                [0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.55, 0.45], [1, 0.5], [0, 1], [0.5, 1], [1, 1],
            ], colors: expert.sky)
            Circle().fill(expert.hue.opacity(0.35)).frame(width: 220).blur(radius: 60).offset(x: 60, y: -20)
            Image(expert.art).resizable().scaledToFit().frame(width: 130, height: 130)
                .rotationEffect(.degrees(-8)).shadow(color: expert.hue.opacity(0.5), radius: 30)
                .offset(x: 30, y: 26)
        }
        .accessibilityHidden(true)
    }
}

/// A scene's second line under the big value, clear of the object's corner.
struct SzSubtitle: View {
    let text: String
    var body: some View {
        Text(text).font(.title3.weight(.semibold)).foregroundStyle(VK.ink).minimumScaleFactor(0.6)
            .padding(.trailing, 64).layoutPriority(-1)
    }
}

/// A scene's quiet sentence.
struct SzNote: View {
    let text: String
    var body: some View {
        Text(text).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
    }
}

/// A big headline in place of a number („Az első kísérlet és jóslat úton van”).
struct SzHeadline: View {
    let text: String
    var body: some View {
        Text(text).font(.system(.title, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
            .minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4).padding(.trailing, 64)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - The card

struct SzCardView: View {
    let card: SzCardData
    /// What he decided in this run about the card's experiment, for the „Rögzítve” line.
    var decision: SzDecision? = nil
    /// For a kept experiment while Szokások is on: true once it is saved into a chain, false if not (yet); nil = Szokások off.
    var builtIn: Bool? = nil
    var onAnswer: (SzAnswer) -> Void = { _ in }
    var onTick: (Bool) -> Void = { _ in }
    var onMeasure: (Double) -> Void = { _ in }
    /// „Hasznos” / „Nem hasznos” on the WEEKLY card's result half (mezo-r36n9.457).
    var onFeedback: (String, SzFeedback) -> Void = { _, _ in }
    var onDecide: (SzDecision) -> Void = { _ in }
    var onAll: () -> Void = {}
    /// Opens the morning check-in (nil = no button).
    var onCheckin: (() -> Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var expert: SzExpertKey { card.expert }

    var body: some View {
        SzSceneCard(expert: expert) { content }
            .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.2), value: card.answered)
    }

    private func note(_ t: String) -> some View { SzNote(text: t) }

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
            SzHeader(labels: ["Boop · a héted jóslata"])
            SzWeeklyBlock(card: card, onFeedback: onFeedback)
        }
    }

    // MARK: Experiment kinds

    private func subtitle(_ t: String) -> some View { SzSubtitle(text: t) }

    /// Two answers: a white and a dark button side by side when they fit, stacked when they do not.
    @ViewBuilder private func pair(_ first: (String, String, () -> Void), _ second: (String, String, () -> Void)) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { pairButton(first, primary: true); pairButton(second, primary: false) }
            VStack(spacing: 10) { pairButton(first, primary: true); pairButton(second, primary: false) }
        }
        .transition(.opacity)
    }

    private func pairButton(_ b: (title: String, hint: String, action: () -> Void), primary: Bool) -> some View {
        Button(action: b.action) {
            Text(b.title).font(.subheadline.weight(.semibold)).foregroundStyle(primary ? VK.ground : VK.ink)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(primary ? AnyShapeStyle(VK.fg) : AnyShapeStyle(Color.black.opacity(0.22))))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(b.title)
        .accessibilityHint(b.hint)
    }

    /// „Kísérlet · Szomnológus” + the measured value, the big „6/14 nap”, the 14 dots, yesterday's question, Igen / Nem.
    @ViewBuilder private var tick: some View {
        SzHeader(labels: ["Kísérlet · \(expert.name)"] + (card.metricLabel.map { [$0] } ?? []))
        SzBig(value: "\(card.dayIndex ?? 0)/\(card.totalDays ?? 14)", unit: "nap")
        subtitle(card.title ?? "")
        if let days = card.days { SzDayDots(days: days, expert: expert) }
        if let ask = card.body { note(ask) }
        Spacer(minLength: 0)
        if card.answered {
            SzRecorded(text: tickRecorded, expert: expert).transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .leading)))
        } else {
            pair(("Igen", "A tegnap estét késznek jelöli", { onTick(true) }),
                 ("Nem", "A tegnap estét kihagyottnak jelöli", { onTick(false) }))
        }
        if let ask = card.ask { SzAskRow(ask: ask, expert: expert, onValue: onMeasure) }
    }

    private var tickRecorded: String {
        let n = card.dayIndex ?? 0
        if let days = card.days, n >= 1, days.indices.contains(n - 1), days[n - 1] == .missed { return "Rögzítve · holnap újra" }
        return "Rögzítve · \(n). nap kész"
    }

    /// „Boop · a Szomnológusod javasolja” + the 14-day trial and what it measures; Belevágok / Most nem.
    @ViewBuilder private var offer: some View {
        SzHeader(labels: ["Boop · \(expert.yours) javasolja"])
        SzBig(value: "\(card.totalDays ?? 14)", unit: "napos próba")
        subtitle(card.title ?? "")
        if let body = card.body { note(body) }
        if let metric = card.metricLabel {
            Label("Mérjük: \(metric)", systemImage: "chart.line.uptrend.xyaxis").font(.subheadline.weight(.medium))
                .foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
        if card.answered {
            SzRecorded(text: decision == .dismiss ? "Rendben, később visszatérünk rá" : "Rögzítve · ma este indul", expert: expert)
                .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .leading)))
        } else {
            pair(("Belevágok", "Elindítja a kéthetes kísérletet", { onDecide(.accept) }),
                 ("Most nem", "Most nem indul el", { onDecide(.dismiss) }))
        }
    }

    /// „Kísérlet kész · Szomnológus” + the big `7,4 vs 6,6` and one sentence; Megtartom / Elengedem (or Még 7 nap).
    @ViewBuilder private var result: some View {
        SzHeader(labels: ["Kísérlet kész · \(expert.name)", "\(card.totalDays ?? 14) nap"])
        if let value = card.value {
            let parts = value.components(separatedBy: " vs ")
            SzBig(value: parts.first ?? value, unit: parts.count > 1 ? "vs \(parts[1])" : nil)
        } else {
            Text("Kevés adat").font(.system(size: 40, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                .minimumScaleFactor(0.6).lineLimit(1).padding(.trailing, 76)
        }
        if let body = card.body { subtitle(body) }
        if let metric = card.metricLabel { note(metric.prefix(1).uppercased() + metric.dropFirst()) }
        Spacer(minLength: 0)
        if card.answered {
            SzRecorded(text: resultRecorded, expert: expert).transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .leading)))
        } else {
            let keep: (String, String, () -> Void) = card.canExtend == true
                ? ("Még 7 nap", "Még egy hétig mérjük", { onDecide(.extend) })
                : ("Megtartom", "Megtartja a szokást", { onDecide(.keep) })
            pair(keep, ("Elengedem", "Lezárja a kísérletet", { onDecide(.drop) }))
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

    /// „Boop · az Edződ jósol” + the big threshold („< 6 óra alvás”), the sentence and when it turns out. No buttons.
    @ViewBuilder private var predictionNew: some View {
        let tomorrow = card.note?.hasPrefix("Holnap") == true
        SzHeader(labels: [card.title ?? "Boop · \(expert.yours) jósol"] + (tomorrow ? ["holnapra"] : []))
        SzBig(value: card.value ?? "", unit: card.metricLabel)
        if let body = card.body { subtitle("„\(body)”") }
        Spacer(minLength: 0)
        if let note = card.note {
            Label(note, systemImage: "clock").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// „Boop · az Edződ jóslata” + the big „Bejött” / „Nem jött be”, what was said and measured, and the last five.
    @ViewBuilder private var predictionResult: some View {
        SzHeader(labels: [card.title ?? "Boop · \(expert.yours) jóslata"])
        SzBig(value: card.value ?? "")
        if let body = card.body { subtitle("„\(body)”") }
        if let note = card.note { self.note(note) }
        Spacer(minLength: 0)
        if let recent = card.recent, !recent.isEmpty {
            HStack(spacing: 12) {
                SzHitDots(recent: recent, expert: expert, size: 14)
                Text(szRecordLine(recent)).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(szRecordLabel(recent))
        }
    }

    // MARK: Waiting

    /// „Boop · a kísérlet és a jóslat adatra vár” + the big „2/4 nap”, one sentence and a bar per measured value. Once
    /// the data is enough (`ready`): „Boop · holnap reggel érkezik”, the headline, when it comes, the values that are
    /// ready (all full, checked) and no button.
    @ViewBuilder private var waiting: some View {
        if card.ready {
            SzHeader(labels: [card.title ?? "Boop · holnap reggel érkezik"])
            SzHeadline(text: card.value ?? "Az első kísérlet és jóslat úton van")
            if let body = card.body { note(body) }
            Spacer(minLength: 0)
            if let status = card.dataStatus { SzDataBars(status: status, expert: expert, readyOnly: true) }
        } else {
            waitingForData
        }
    }

    @ViewBuilder private var waitingForData: some View {
        SzHeader(labels: [card.title ?? "Boop · a kísérlet és a jóslat adatra vár"])
        SzBig(value: card.value ?? "", unit: "nap")
        if let body = card.body { note(body) }
        if let status = card.dataStatus { SzDataBars(status: status, expert: expert) }
        Spacer(minLength: 0)
        if let onCheckin {
            Button(action: onCheckin) {
                Label("Reggeli kérdés kitöltése", systemImage: "arrow.right").font(.subheadline.weight(.semibold))
                    .foregroundStyle(VK.ground).frame(maxWidth: .infinity, minHeight: 46).background(Capsule().fill(VK.fg))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Megnyitja a reggeli kérdéseket")
        }
    }

    // MARK: Kinds

    /// „Boop · a Táplálkozód szerint” + the opinion + three answers.
    @ViewBuilder private var confirm: some View {
        SzHeader(labels: [card.title ?? "Boop · \(expert.yours) szerint"])
        // Real opinions run to 150+ characters: the size follows the length, and the quote shrinks to fit the card
        // instead of pushing the header and the answers out of it (phone walk 2026-12-11).
        Text("„\(card.body ?? "")”")
            .font(szQuoteFont(card.body ?? "")).foregroundStyle(VK.ink)
            .minimumScaleFactor(0.55)
            .padding(.top, 4).padding(.trailing, 64)
            .layoutPriority(-1)
        Spacer(minLength: 0)
        if card.answered {
            SzRecorded(text: "Rögzítve", expert: expert).transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .leading)))
        } else {
            NKFlowRow(spacing: 8, rowSpacing: 8) {
                answerButton("Így van", .talal, primary: true, hint: "Megerősíti, hogy ez igaz rád")
                answerButton("Már nem igaz", .nemIgaz, primary: false, hint: "Jelzi, hogy ez már nem igaz, és leveszi a véleményt")
                answerButton("Nem tudom", .nemTudom, primary: false, hint: "Nem dönt, a vélemény marad")
            }
            .transition(.opacity)
        }
    }

    /// The quiet fallback: nothing new today. From S3 on, the best expert's record („Edző mérlege: 4/5 bejött”) when one
    /// exists, else the seven experts as small orbs. One button to the page.
    @ViewBuilder private var record: some View {
        SzHeader(labels: ["Boop · ma nincs új hír"])
        if let recent = card.recent, !recent.isEmpty {
            SzBig(value: "\(recent.filter { $0 }.count)/\(recent.count)", unit: "bejött")
            subtitle("\(expert.name) mérlege: \(szRecordLabel(recent))")
            SzHitDots(recent: recent, expert: expert, size: 14)
        } else {
            Text(card.title ?? "Hét szakértő figyel rád")
                .font(.system(.title, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 4).padding(.trailing, 64)
            if let body = card.body { note(body) }
            HStack(spacing: -8) {
                ForEach(SzExpertKey.council) { SzExpertOrb(expert: $0, size: 30) }
            }
            .accessibilityHidden(true)
        }
        Spacer(minLength: 0)
        Button(action: onAll) {
            Label("Mind a szakértők", systemImage: "arrow.right").font(.subheadline.weight(.semibold))
                .foregroundStyle(VK.ground).frame(maxWidth: .infinity, minHeight: 46).background(Capsule().fill(VK.fg))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja Boop szakértőinek oldalát")
    }

    private func answerButton(_ title: String, _ answer: SzAnswer, primary: Bool, hint: String) -> some View {
        Button { onAnswer(answer) } label: {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(primary ? VK.ground : VK.ink)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 18).frame(minHeight: 46)
                .background(Capsule().fill(primary ? AnyShapeStyle(VK.fg) : AnyShapeStyle(Color.black.opacity(0.22))))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }
}

/// The opinion quote's size by its length: short ones stay hero-big, long ones drop a step or two.
func szQuoteFont(_ text: String) -> Font {
    switch text.count {
    case ..<70: .system(.title, design: .rounded).weight(.bold)
    case ..<120: .system(.title2, design: .rounded).weight(.bold)
    default: .system(.title3, design: .rounded).weight(.bold)
    }
}
