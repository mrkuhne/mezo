import SwiftUI
import BoopCore
import BoopDesign

// Ma under Tengerszem (mezo-r36n9.432): „A mai napod" — the old three-slide carousel as three rows seen at once
// (Étel · Mozgás · Egészség), and the Idővonal as a waterline. Every value the slides showed is here; each row opens
// what its slide opened.

/// „A mai napod": Étel, Mozgás and (today) Egészség, one tap each.
struct TSMaDayRows: View {
    let brief: Brief
    /// Today's Kaja points; nil on a past day.
    let kajaPoints: Int?
    let today: Bool
    /// nil on a past day (the Egészség row is today only anyway).
    let vitals: VitalsStore?
    let onKaja: () -> Void
    let onSport: () -> Void
    let onHealth: () -> Void

    var body: some View {
        TSPanel {
            VStack(spacing: TS.stack) {
                TSMaFoodRow(day: brief.day, points: kajaPoints, onOpen: onKaja)
                TSMaMoveRow(day: brief.day, today: today, onOpen: onSport)
                if today {
                    TSMaHealthRow(vitals: vitals, onOpen: onHealth)
                }
            }
        }
    }
}

// MARK: - The row frame

/// One row of the day: a round glass pebble with the area's line icon (its ring = how far the day got; a topic mark on
/// it when something needs attention) — the pebble IS the name — then the row's own graphics. The
/// whole row is one button; its VoiceOver label carries everything the graphics say.
private struct TSMaDayRow<Content: View>: View {
    let icon: String
    let tint: Color
    let level: Double?
    var mark: String? = nil
    var markTint: Color = TS.rose
    let spoken: String
    let hint: String
    let action: () -> Void
    /// The row's trailing anchor: a 52 pt gauge (all rows the same).
    var trailing: AnyView? = nil
    @ViewBuilder let content: () -> Content

    /// One gauge size for every row of the day.
    // gauge size lives at file scope (tsMaDayGauge): a static on the generic row cannot be named without Content

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: TS.stack) {
                // round 3: the reference's thin line icon on a round glass pebble, with a thin ring for how far the day got
                ZStack {
                    Color.clear.tsGlass(in: Circle(), .inner)
                    Circle().fill(tint.opacity(0.16)).padding(4)
                    Circle().stroke(TS.track, lineWidth: 2.5).padding(1.5)
                    Circle().trim(from: 0, to: min(max(level ?? 0, 0), 1))
                        .stroke(tint, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90)).padding(1.5)
                    Image(systemName: icon).font(.system(size: 19, weight: .light)).foregroundStyle(TS.ink)
                }
                .frame(width: 48, height: 48)
                .tsMark(mark, tint: markTint, size: 20)
                .accessibilityHidden(true)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                // an empty middle (no flags on Egészség) must still hold the row open, or the row shrinks and centres
                HStack(spacing: 0) { content(); Spacer(minLength: 0) }
                    .frame(maxWidth: .infinity, minHeight: tsMaDayGauge, alignment: .leading)
                if let trailing { trailing.frame(width: tsMaDayGauge, height: tsMaDayGauge) }
            }
            .padding(TS.stack)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: TS.touch)
            .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
            .contentShape(Rectangle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityLabel(spoken)
        .accessibilityHint(hint)
    }
}

// MARK: - Étel

/// The Kaja slide as a row: the points badge and the kcal gauge on one line, the three macros as icon + grams under it
/// on one grid. No words: the fork-and-knife pebble is „Étel".
private struct TSMaFoodRow: View {
    let day: Brief.Day
    let points: Int?
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let f = maMacroFractions(day)
        let grams: [(TSMacro, Int, Double)] = [(.protein, day.proteinG, f.protein), (.carbs, day.carbsG, f.carbs),
                                               (.fat, day.fatG, f.fat)]
        TSMaDayRow(icon: "fork.knife", tint: TS.ochre,
                   level: Double(day.kcalSoFar) / Double(max(day.kcalTarget, 1)),
                   spoken: "Étel: \(day.kcalSoFar) a \(day.kcalTarget) kilokalóriából. Fehérje \(day.proteinG) gramm, szénhidrát \(day.carbsG) gramm, zsír \(day.fatG) gramm\(points.map { ". \($0) pont" } ?? "")",
                   hint: "Megnyitja az Étel oldalt", action: onOpen,
                   trailing: AnyView(TSGauge(value: Double(day.kcalSoFar), range: 0...Double(max(day.kcalTarget, 1)), tint: TS.ochre,
                                             size: tsMaDayGauge, figure: maThousands(day.kcalSoFar), unit: "kcal"))) {
            VStack(alignment: .leading, spacing: 6) {
                if let points { TSBadge("\(points) pont", tint: TS.ochreText) }
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                                          : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
                layout {
                    ForEach(Array(grams.enumerated()), id: \.offset) { _, item in
                        TSIconValue(item.0.symbol, "\(item.1)", unit: "g", tint: item.0.tint, progress: item.2,
                                    label: item.0.title)
                    }
                }
            }
        }
    }
}

// MARK: - Mozgás

/// The Sport slide as a row: the workout's name and its time, the steps as their own gauge. A tap on a workout still to
/// do asks „Elindítod az edzést?"; a rest day, a sport or a finished workout opens the Edzés tab directly.
private struct TSMaMoveRow: View {
    let day: Brief.Day
    let today: Bool
    let onOpen: () -> Void
    @State private var asking = false

    var body: some View {
        let it = MaSportItem(day)
        let ask = it != nil && today && it?.done == false && it?.gym == true
        let steps = day.steps
        TSMaDayRow(icon: it?.gym == true ? "dumbbell" : "figure.walk", tint: TS.stone,
                   level: steps.map { Double($0) / Double(max(day.stepsGoal, 1)) },
                   spoken: spoken(it), hint: ask ? "Megkérdezi, elindítod-e az edzést" : "Megnyitja az Edzés fület",
                   action: { if ask { asking = true } else { onOpen() } },
                   trailing: steps.map { AnyView(TSGauge(value: Double($0), range: 0...Double(max(day.stepsGoal, 1)), tint: TS.stone,
                                                         size: tsMaDayGauge, figure: maThousands($0), symbol: "shoeprints.fill")) }) {
            // main line: the workout's name (a finished one carries a small check, read out by the row's label)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(it?.title ?? "Ma pihenőnap").font(TSType.bodyStrong).foregroundStyle(TS.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let it, it.done {
                    Image(systemName: "checkmark").font(TSType.small.weight(.semibold)).foregroundStyle(TS.sageText)
                }
            }
        }
        .confirmationDialog("Elindítod az edzést?", isPresented: $asking, titleVisibility: .visible) {
            // both lead to the Edzés tab: the old „Indítás" badge was only the row's tap, there is no separate start call here
            Button("Indítom") { onOpen(); TSWorkoutStart.request() }
            Button("Megnézem") { onOpen() }
            Button("Mégse", role: .cancel) {}
        }
    }

    private func spoken(_ it: MaSportItem?) -> String {
        var parts = ["Mozgás"]
        if let it {
            parts.append("\(it.title)\(it.time.map { ", \($0)" } ?? "")\(it.detail.isEmpty ? "" : ", \(it.detail)")\(it.done ? ", kész" : "")")
        } else {
            parts.append("ma pihenőnap")
        }
        if let steps = day.steps { parts.append("\(steps) lépés a \(day.stepsGoal)-ből") }
        return parts.joined(separator: ". ")
    }
}


// MARK: - Egészség

/// The Egészség slide as a row: the heart pebble is the name, the „normal of checked" gauge is the verdict; a pulse mark
/// sits on the pebble when a value is out of its band. Before there is a summary, the one short reason stays.
private struct TSMaHealthRow: View {
    let vitals: VitalsStore?
    let onOpen: () -> Void
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(MorningStore.self) private var morning: MorningStore?

    var body: some View {
        let today = vitals.flatMap { $0.today.isEmpty ? nil : $0.today } ?? testDay(Date())
        let summary = maHealthSummary(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: morning?.brief, today: today),
                                      load: testLoad(vitals))
        let gap = MaHealthGap(vitals)
        let headline = summary.map { bodySummaryText($0).headline } ?? gap.headline
        let sub = summary.map(maHealthSub) ?? gap.sub
        let waiting = summary == nil && gap == .loading
        let off = summary.map { $0.normal < $0.checked } ?? false
        TSMaDayRow(icon: "heart", tint: TS.rose,
                   level: summary.map { Double($0.normal) / Double(max($0.checked, 1)) },
                   mark: off ? "waveform.path.ecg" : nil, markTint: TS.rose,
                   spoken: "Egészségfigyelő: \(headline). \(sub)", hint: "Megnyitja a Test fület", action: onOpen,
                   trailing: AnyView(TSGauge(value: summary.map { Double($0.normal) }, range: 0...Double(max(summary?.checked ?? 1, 1)),
                                             tint: TS.rose, size: tsMaDayGauge,
                                             figure: summary.map { "\($0.normal)/\($0.checked)" } ?? "–")
                       .tsFogIf(waiting))) {
            // middle: the metrics that are off today as small marks (the summary exposes only those, no invented data);
            // before there is a summary, the one short reason stays
            if let summary, !summary.off.isEmpty {
                HStack(spacing: TS.stack) {
                    ForEach(Array(summary.off.enumerated()), id: \.offset) { _, f in
                        Image(systemName: Self.symbol(f.item)).font(.system(size: 17, weight: .regular))
                            .foregroundStyle(TS.blushText)
                    }
                }
                .accessibilityHidden(true)
            } else if summary == nil, !waiting {
                Text(headline).font(TSType.small).foregroundStyle(TS.ink2).lineLimit(2)
            }
        }
        // the scale's values count too: read the Súly snapshot once the page has settled (never at launch itself)
        .task(id: suly != nil) {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await suly?.load()
        }
    }
}

extension TSMaHealthRow {
    /// A line icon per measured item.
    fileprivate static func symbol(_ item: BodyItem) -> String {
        switch item {
        case .vital(let k):
            switch k {
            case .restingHr: "heart"
            case .hrv: "waveform.path.ecg"
            case .respRate: "lungs"
            case .spo2: "drop"
            case .wristTemp: "thermometer.medium"
            case .steps: "shoeprints.fill"
            case .activeKcal: "flame"
            }
        case .sleep: "moon"
        case .sparse(let k):
            switch k {
            case .bodyFat: "percent"
            case .leanMass: "figure.strengthtraining.traditional"
            case .vo2max: "lungs.fill"
            }
        }
    }
}

private extension View {
    /// The loading fog only while `on`.
    @ViewBuilder func tsFogIf(_ on: Bool) -> some View {
        if on { tsFog() } else { self }
    }
}


// MARK: - Idővonal

/// The day's chronology as a waterline: the time, a thin line with a pebble for each event (filled when it happened,
/// hollow when it is still ahead), the title and its detail. The sleep carries its Alvás score.
struct TSMaTimeline: View {
    let entries: [TimelineEntry]
    /// The Alvás score shown on the sleep entry (capped at 100), as the old timeline did.
    let sleepScore: Int?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var big: Bool { typeSize.isAccessibilitySize }
    private let timeWidth: CGFloat = 46

    var body: some View {
        TSPanel {
            if entries.isEmpty {
                Text("Ma még nem történt semmi.").font(TSType.label).foregroundStyle(TS.ink2)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                        item(e, index: i, first: i == 0, last: i == entries.count - 1)
                    }
                }
            }
        }
    }

    private func item(_ e: TimelineEntry, index: Int, first: Bool, last: Bool) -> some View {
        let mark = TSMaMark(e.kind)
        let score = e.kind == .sleep ? sleepScore : nil
        return HStack(alignment: .top, spacing: 12) {
            if !big {
                Text(e.time).font(TSType.small).monospacedDigit().foregroundStyle(TS.ink2)
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .frame(width: timeWidth, alignment: .trailing)
            }
            TSPebble(seed: index).fill(e.planned ? TS.ground : mark.fill)
                .overlay { TSPebble(seed: index).stroke(mark.fill, lineWidth: 1.5) }
                .frame(width: 13, height: 12)
                .padding(.top, 4)
                .frame(width: 16, alignment: .top)
            VStack(alignment: .leading, spacing: 3) {
                if big {
                    Text(e.time).font(TSType.small).monospacedDigit().foregroundStyle(TS.ink2)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: mark.symbol).font(.subheadline).foregroundStyle(mark.ink)
                    Text(e.title).font(TSType.bodyStrong).foregroundStyle(e.planned ? TS.ink2 : TS.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let score { TSBadge("\(score)", tint: TS.duskText) }
                }
                if !e.detail.isEmpty {
                    Text(e.detail).font(TSType.small).foregroundStyle(TS.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, last ? 0 : 20)
            Spacer(minLength: 0)
        }
        .background(alignment: .topLeading) { rail(first: first, last: last) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(e, score: score))
    }

    /// The waterline through the pebbles: up to this one (unless it is the first), on from it (unless it is the last).
    private func rail(first: Bool, last: Bool) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(first ? Color.clear : TS.hairline).frame(width: 1.5, height: 4)
            Color.clear.frame(width: 1.5, height: 12)
            Rectangle().fill(last ? Color.clear : TS.hairline).frame(width: 1.5).frame(maxHeight: .infinity)
        }
        .padding(.leading, (big ? 0 : timeWidth + 12) + 8 - 0.75)
        .accessibilityHidden(true)
    }

    private func spoken(_ e: TimelineEntry, score: Int?) -> String {
        var parts = [e.time, e.title]
        if !e.detail.isEmpty { parts.append(e.detail) }
        if e.planned { parts.append("tervezett") }
        if let score { parts.append("pontszám \(score)") }
        return parts.joined(separator: ", ")
    }
}

/// An event kind's line icon and colours in the Tengerszem palette (fill for the pebble, the text partner for the icon).
private struct TSMaMark {
    let symbol: String
    let fill: Color
    let ink: Color

    init(_ kind: TimelineEntry.Kind) {
        switch kind {
        case .sleep: symbol = "moon"; fill = TS.dusk; ink = TS.duskText
        case .bedtime: symbol = "bed.double"; fill = TS.dusk; ink = TS.duskText
        case .checkin: symbol = "checkmark.circle"; fill = TS.moss; ink = TS.sageText
        case .meal: symbol = "fork.knife"; fill = TS.ochre; ink = TS.ochreText
        case .workout: symbol = "dumbbell"; fill = TS.stone; ink = TS.stoneText
        case .sport: symbol = "figure.run"; fill = TS.stone; ink = TS.stoneText
        }
    }
}

/// One gauge size for every Ma day row (round 6, R6).
private let tsMaDayGauge: CGFloat = 52
