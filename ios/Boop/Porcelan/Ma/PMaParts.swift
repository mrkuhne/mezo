import SwiftUI
import BoopCore
import BoopDesign

// Ma in Porcelán — the day's three doors and the timeline. Same data and rules as the shipping Ma slides
// (`MaNapCarousel.swift`) and `MaTimeline`; every door is one raised tile that opens its main page.

/// Étel: energy so far against the day's target, and the three macros. Opens the Étel main page.
struct PMaEtelDoor: View {
    let day: Brief.Day
    /// Today's food score (today only).
    let points: Int?
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            PCTile {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        PCObject("pc-obj-etel", fallback: "fork.knife", hue: .food, size: 44, plinth: false)
                        if let points {
                            PCDial(value: Double(points), hue: .food, size: 40, valueText: "\(points)", accessibilityName: "Étel pont")
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        PCObject("pc-ico-flame", fallback: "flame.fill", hue: .food, size: 24, plinth: false)
                            .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
                        Text(maThousands(day.kcalSoFar)).font(PCFont.number(40, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                            .contentTransition(.numericText())
                        Text("/ \(maThousands(day.kcalTarget)) kcal").font(.system(.subheadline, design: .rounded).weight(.medium))
                            .foregroundStyle(PC.ink3)
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                    PCBar(fraction: Double(day.kcalSoFar) / Double(max(day.kcalTarget, 1)), hue: .food, height: 10)
                    HStack(alignment: .top, spacing: 14) {
                        macro("Fehérje", day.proteinG, Double(day.proteinG) / Double(max(day.proteinTarget, 1)), .protein)
                        macro("Szénhidrát", day.carbsG, Double(day.carbsG) / max(Double(day.kcalTarget) * 0.5 / 4, 1), .carbs)
                        macro("Zsír", day.fatG, Double(day.fatG) / max(Double(day.kcalTarget) * 0.3 / 9, 1), .fat)
                    }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Étel: \(day.kcalSoFar) a \(day.kcalTarget) kilokalóriából. Fehérje \(day.proteinG) gramm, szénhidrát \(day.carbsG) gramm, zsír \(day.fatG) gramm\(points.map { ". \($0) pont" } ?? "")")
        .accessibilityHint("Megnyitja az Étel oldalt")
        .accessibilityAddTraits(.isButton)
    }

    private func macro(_ name: String, _ grams: Int, _ fraction: Double, _ hue: PCHue) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(grams)").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                Text("g").font(.caption.weight(.medium)).foregroundStyle(PC.ink3)
            }
            PCBar(fraction: fraction, hue: hue, height: 6)
            Text(name).font(.caption2.weight(.semibold)).foregroundStyle(PC.ink3).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Mozgás: today's workout — or, with no gym session, the first sport — and the steps. Opens the Edzés page.
struct PMaMozgasDoor: View {
    let brief: Brief
    let today: Bool
    let onOpen: () -> Void

    private struct Item {
        let title: String; let detail: String; let time: String?; let done: Bool; let gym: Bool
        var count: Int? = nil; var minutes: Int? = nil
    }

    private var item: Item? {
        let d = brief.day
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            let detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: " · ")
            return Item(title: s.title, detail: detail, time: s.time ?? s.plannedTime, done: s.done, gym: true,
                        count: s.exercises.isEmpty ? nil : s.exercises.count, minutes: minutes)
        }
        if let sp = d.sport.first {
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            return Item(title: SportKind(wire: sp.sport).name, detail: minutes.map { "\($0) perc" } ?? "", time: sp.time,
                        done: sp.done, gym: false, minutes: minutes)
        }
        return nil
    }

    var body: some View {
        let d = brief.day
        let it = item
        Button(action: onOpen) {
            PCTile(padding: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        if it?.gym == false { PCGlyphSeat("figure.run", hue: .load, size: 34) }
                        else { PCObject("pc-obj-edzes", fallback: "dumbbell.fill", hue: .load, size: 38, plinth: false) }
                        Spacer(minLength: 0)
                        if let t = it?.time {
                            Text(t).font(PCFont.number(13, .semibold, relativeTo: .caption)).foregroundStyle(PC.ink3)
                        }
                    }
                    Text(it?.title ?? "Ma pihenőnap").font(PCFont.tile).foregroundStyle(PC.ink)
                        .lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
                    if let it, it.count != nil || it.minutes != nil {
                        HStack(spacing: 10) {
                            if let n = it.count { fact("list.bullet", "\(n)") }
                            if let m = it.minutes { fact("timer", "\(m)′") }
                        }
                    }
                    if let it, it.done {
                        Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(PC.better)
                    } else if it != nil, today {
                        Image(systemName: "play.fill").font(.footnote.weight(.bold)).foregroundStyle(PC.onAction)
                            .frame(width: 34, height: 34).background(Circle().fill(PC.action))
                    }
                    Spacer(minLength: 0)
                    if let steps = d.steps {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 4) {
                                Image(systemName: "figure.walk").font(.caption.weight(.bold)).foregroundStyle(PC.ink3)
                                Text(maThousands(steps)).font(.caption.weight(.semibold)).foregroundStyle(PC.ink2)
                            }
                            PCBar(fraction: Double(steps) / Double(max(d.stepsGoal, 1)), hue: .load, height: 6)
                        }
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
        .accessibilityHint("Megnyitja az Edzés oldalt")
        .accessibilityAddTraits(.isButton)
    }

    private func fact(_ symbol: String, _ value: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(.caption2.weight(.bold)).foregroundStyle(PC.ink3)
            Text(value).font(PCFont.number(13, .semibold, relativeTo: .caption)).foregroundStyle(PC.ink2)
        }
    }

    private var accessibility: String {
        let d = brief.day
        var parts = ["Mozgás"]
        if let it = item { parts.append("\(it.title)\(it.time.map { ", \($0)" } ?? "")\(it.detail.isEmpty ? "" : ", \(it.detail)")\(it.done ? ", kész" : "")") }
        else { parts.append("ma pihenőnap") }
        if let steps = d.steps { parts.append("\(steps) lépés a \(d.stepsGoal)-ből") }
        return parts.joined(separator: ". ")
    }
}

/// Egészség: how many of the watched values sit in their usual range. Opens the Test page. Today only.
struct PMaEgeszsegDoor: View {
    let vitals: VitalsStore?
    let suly: SulyStore?
    let brief: Brief?
    let onOpen: () -> Void

    var body: some View {
        let today = vitals?.today.isEmpty == false ? vitals!.today : testDay(Date())
        let summary = maHealthSummary(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: brief, today: today),
                                      load: testLoad(vitals))
        let headline = summary.map { bodySummaryText($0).headline } ?? gapHeadline
        let sub = summary.map(maHealthSub) ?? gapSub
        let loading = if summary == nil, case .loading = gap { true } else { false }
        Button(action: onOpen) {
            PCTile(padding: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        PCObject("pc-ico-heart", fallback: "heart.fill", hue: .recovery, size: 38, plinth: false)
                        Spacer(minLength: 0)
                    }
                    if let summary {
                        let allIn = summary.normal >= summary.checked
                        PCDial(value: Double(summary.normal), max: Double(max(summary.checked, 1)), hue: allIn ? .recovery : .load,
                               size: 84, valueText: "\(summary.normal)/\(summary.checked)", accessibilityName: "Egészségfigyelő")
                            .frame(maxWidth: .infinity)
                    } else if loading {
                        VStack(alignment: .leading, spacing: 8) { PCBone(height: 14); PCBone(width: 90, height: 10) }
                    } else {
                        Text(headline).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészségfigyelő: \(headline). \(sub)")
        .accessibilityHint("Megnyitja a Test oldalt")
        .accessibilityAddTraits(.isButton)
    }

    /// Why there is no summary: still loading, no Health data, no measurement from last night yet, or still learning.
    private enum Gap { case loading, unavailable, noMeasurement, learning(have: Int) }

    private var gap: Gap {
        guard let vitals, vitals.loaded else { return .loading }
        if vitals.unavailable { return .unavailable }
        let watched = VitalKind.watched.compactMap { vitals.readings[$0] }
        if watched.contains(where: { $0.normal != nil }) { return .noMeasurement }
        if let have = watched.compactMap(\.calibrating?.have).max() { return .learning(have: have) }
        return .unavailable
    }

    private var gapHeadline: String {
        switch gap {
        case .loading: "Betöltöm…"
        case .unavailable: "Nem látom az Egészség adataidat"
        case .noMeasurement: "Az éjszakáról még nincs mérés"
        case .learning: "Még tanulom a szokásodat"
        }
    }

    private var gapSub: String {
        switch gap {
        case .loading: "Az Egészség adataidat olvasom."
        case .unavailable: "Ha az óra és az Egészség app adatot ad, itt látod."
        case .noMeasurement: "Ha az óra szinkronizált, itt látod, a szokásos tartományban vagy-e."
        case .learning(let have): "\(have)/\(vitalsDaysNeeded) nap — egy hét után látom, mi a szokásos."
        }
    }
}

// MARK: - Timeline

/// The day in clock order, on a rail: flat text, because nothing here opens anything (read-only is never raised).
struct PMaTimeline: View {
    let entries: [TimelineEntry]
    var brief: Brief?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Idővonal")
            if entries.isEmpty {
                Text("Ma még nem történt semmi.").font(PCFont.body).foregroundStyle(PC.ink2)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                        row(e, first: i == 0, last: i == entries.count - 1)
                    }
                }
            }
        }
    }

    private func row(_ e: TimelineEntry, first: Bool, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(e.time).font(PCFont.number(13, .semibold, relativeTo: .caption)).foregroundStyle(PC.ink3)
                .frame(width: 44, alignment: .trailing).padding(.top, 11)
            // the rail and its bead
            ZStack(alignment: .top) {
                Rectangle().fill(PC.hairline).frame(width: 2)
                    .padding(.top, first ? 18 : 0).padding(.bottom, last ? 30 : 0)
                seat(e)
            }
            .frame(width: 36)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(e.title).font(PCFont.bodyStrong).foregroundStyle(e.planned ? PC.ink2 : PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if e.planned { Text("terv").pcLabel() }
                    Spacer(minLength: 4)
                    if let s = score(e) {
                        Text("\(s)").font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PCHue.sleep.text)
                    }
                }
                if let m = meal(e) {
                    Text("\(m.kcal) kcal · \(m.proteinG) g fehérje").font(.caption).foregroundStyle(PC.ink2)
                } else if !e.detail.isEmpty {
                    Text(e.detail).font(.caption).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 9).padding(.bottom, 18)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(e.time), \(e.title)\(e.planned ? ", tervezett" : ""). \(e.detail)")
    }

    private func seat(_ e: TimelineEntry) -> some View {
        let hue = e.kind.pcHue
        return Image(systemName: e.kind.pcSymbol)
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .foregroundStyle(e.planned ? PC.ink3 : hue.text)
            .frame(width: 36, height: 36)
            .background {
                if e.planned {
                    Circle().fill(PC.ground).overlay(Circle().strokeBorder(PC.ink3.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
                } else {
                    Circle().fill(PC.tile).overlay(Circle().fill(hue.soft)).overlay(Circle().strokeBorder(PC.rim, lineWidth: 1))
                }
            }
            .accessibilityHidden(true)
    }

    private func meal(_ e: TimelineEntry) -> Brief.Meal? {
        guard e.kind == .meal, let brief, let i = Int(e.id.dropFirst("meal-".count)), brief.day.meals.indices.contains(i) else { return nil }
        return brief.day.meals[i]
    }

    /// The night's Alvás score on the sleep entry.
    private func score(_ e: TimelineEntry) -> Int? {
        guard e.kind == .sleep else { return nil }
        return dailyScores(brief).first { $0.kind == .alvas }?.percent.map { min($0, 100) }
    }
}

extension TimelineEntry.Kind {
    var pcSymbol: String {
        switch self {
        case .sleep: "moon.fill"
        case .checkin: "checkmark"
        case .meal: "fork.knife"
        case .workout: "dumbbell.fill"
        case .sport: "figure.run"
        case .bedtime: "bed.double.fill"
        }
    }
    var pcHue: PCHue {
        switch self {
        case .sleep, .bedtime: .sleep
        case .checkin: .recovery
        case .meal: .food
        case .workout, .sport: .load
        }
    }
}
