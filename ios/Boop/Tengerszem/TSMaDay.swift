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
        TSPanel("A mai napod") {
            VStack(spacing: 10) {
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

/// One row of the day: a small tarn with the area's line icon (its pool = how far the day got), the name, the key
/// figure on the right, the details under it; the whole row is one button.
private struct TSMaDayRow<Detail: View>: View {
    let icon: String
    let tint: Color
    let iconTint: Color
    let level: Double?
    let seed: Double
    let title: String
    var badge: String? = nil
    var badgeTint: Color = TS.sageText
    var figure: String? = nil
    var unit: String? = nil
    let spoken: String
    let hint: String
    let action: () -> Void
    @ViewBuilder let detail: () -> Detail
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 14) {
                // round 3 (owner: replace the icons): the reference's thin line icon on a round glass pebble, with a
                // thin ring for how far the day got instead of the painted tarn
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
                .accessibilityHidden(true)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                VStack(alignment: .leading, spacing: 8) {
                    if typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 4) { titleLine; figureLine }
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            titleLine
                            Spacer(minLength: 8)
                            figureLine
                        }
                    }
                    detail()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(TS.ink3)
                    .padding(.top, 4)
                    .accessibilityHidden(true)
            }
            .padding(12)
            .frame(minHeight: TS.touch)
            .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
            .contentShape(Rectangle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityLabel(spoken)
        .accessibilityHint(hint)
    }

    private var titleLine: some View {
        HStack(spacing: 8) {
            Text(title).font(TSType.bodyStrong).foregroundStyle(TS.ink)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false).layoutPriority(2)
            if let badge { TSBadge(badge, tint: badgeTint) }
        }
    }

    @ViewBuilder private var figureLine: some View {
        if let figure {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(figure).font(TSType.numberS).foregroundStyle(TS.ink)
                    .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    .contentTransition(.numericText())
                    .animation(still ? nil : TSMotion.component, value: figure)
                if let unit { Text(unit).font(TSType.small).foregroundStyle(TS.ink2) }
            }
        }
    }
}

// MARK: - Étel

/// The Kaja slide as a row: the day's kcal against its target, the three macros with their bars, today's points.
private struct TSMaFoodRow: View {
    let day: Brief.Day
    let points: Int?
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        TSMaDayRow(icon: "fork.knife", tint: TS.ochre, iconTint: TS.ochreText,
                   level: Double(day.kcalSoFar) / Double(max(day.kcalTarget, 1)), seed: 1.3,
                   title: "Étel", badge: points.map { "\($0) pont" }, badgeTint: TS.ochreText,
                   figure: maThousands(day.kcalSoFar), unit: "/ \(maThousands(day.kcalTarget)) kcal",
                   spoken: "Étel: \(day.kcalSoFar) a \(day.kcalTarget) kilokalóriából. Fehérje \(day.proteinG) gramm, szénhidrát \(day.carbsG) gramm, zsír \(day.fatG) gramm\(points.map { ". \($0) pont" } ?? "")",
                   hint: "Megnyitja az Étel oldalt", action: onOpen) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                      : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
            layout {
                ForEach(TSMaMacro.of(day)) { m in
                    VStack(alignment: .leading, spacing: 4) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(m.name).font(TSType.small).foregroundStyle(TS.ink2).lineLimit(1).minimumScaleFactor(0.8)
                            Text("\(m.grams) g").font(TSType.small.weight(.semibold)).monospacedDigit().foregroundStyle(TS.ink)
                        }
                        TSLevel(m.fraction, tint: m.tint, height: 5)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

/// The three macro bars of the Kaja slide; the shares come from `maMacroFractions`, shared with the old slide.
private struct TSMaMacro: Identifiable {
    let id: String
    let name: String
    let grams: Int
    let fraction: Double
    let tint: Color

    static func of(_ d: Brief.Day) -> [TSMaMacro] {
        let f = maMacroFractions(d)
        return [TSMaMacro(id: "protein", name: "Fehérje", grams: d.proteinG, fraction: f.protein, tint: TS.rose),
                TSMaMacro(id: "carbs", name: "Szénhidrát", grams: d.carbsG, fraction: f.carbs, tint: TS.ochre),
                TSMaMacro(id: "fat", name: "Zsír", grams: d.fatG, fraction: f.fat, tint: TS.dusk)]
    }
}

// MARK: - Mozgás

/// The Sport slide as a row: today's workout (or the first sport), its time, length and state, and the steps.
private struct TSMaMoveRow: View {
    let day: Brief.Day
    let today: Bool
    let onOpen: () -> Void

    var body: some View {
        let it = MaSportItem(day)
        TSMaDayRow(icon: it?.gym == true ? "dumbbell" : "figure.walk", tint: TS.stone, iconTint: TS.stoneText,
                   level: day.steps.map { Double($0) / Double(max(day.stepsGoal, 1)) }, seed: 2.4,
                   title: "Mozgás", badge: it?.time, badgeTint: TS.stoneText,
                   figure: day.steps.map(maThousands), unit: day.steps == nil ? nil : "/ \(maThousands(day.stepsGoal)) lépés",
                   spoken: spoken(it), hint: "Megnyitja az Edzés fület", action: onOpen) {
            VStack(alignment: .leading, spacing: 4) {
                Text(it?.title ?? "Ma pihenőnap").font(TSType.label.weight(.medium)).foregroundStyle(TS.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let it, !it.detail.isEmpty {
                    Text(it.detail).font(TSType.small).foregroundStyle(TS.ink2)
                }
                if let it, it.done {
                    Label("Kész", systemImage: "checkmark").font(TSType.small.weight(.semibold)).foregroundStyle(TS.sageText)
                } else if it != nil, today {
                    // as on the old slide: the whole row is the button, it switches to the Edzés tab
                    TSBadge("Indítás", filled: true).padding(.top, 2)
                }
            }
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

/// The Egészség slide as a row: the health watch's verdict (in range / off) or why there is none yet.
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
        TSMaDayRow(icon: "waveform.path.ecg", tint: TS.rose, iconTint: TS.blushText,
                   level: summary.map { Double($0.normal) / Double(max($0.checked, 1)) }, seed: 3.1,
                   title: "Egészség",
                   figure: summary.map { "\($0.normal)/\($0.checked)" }, unit: summary == nil ? nil : "normál",
                   spoken: "Egészségfigyelő: \(headline). \(sub)", hint: "Megnyitja a Test fület", action: onOpen) {
            if waiting {
                VStack(alignment: .leading, spacing: 8) { TSBone(170, height: 14); TSBone(220, height: 11) }
                    .tsFog()
                    .accessibilityHidden(true)
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Text(headline).font(TSType.label.weight(.medium)).foregroundStyle(TS.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(sub).font(TSType.small).foregroundStyle(TS.ink2).lineLimit(3)
                }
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
        TSPanel("Idővonal") {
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
