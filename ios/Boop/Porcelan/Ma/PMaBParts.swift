import SwiftUI
import BoopCore
import BoopDesign

// Ma variant B (mezo-r36n9.532): the day's four doors as equal tiles, and the door to the day's timeline. One skeleton
// for all four: the clay icon, the name, then ONE value with one measure. Same data and rules as before; what does not
// fit one value is behind the door and spoken on the tile.

/// The shared skeleton. The whole tile is the button; a corner action (ticking a habit) sits over it as its own button.
private struct PMaDoorTile<Value: View>: View {
    let icon: String
    let fallback: String
    let hue: PCHue
    let name: String
    let spoken: String
    let hint: String
    /// A state mark in the corner (nothing to tap).
    var done = false
    let onOpen: () -> Void
    @ViewBuilder var value: Value

    var body: some View {
        Button(action: onOpen) {
            PCTile(padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 0) {
                        PCObject(icon, fallback: fallback, hue: hue, size: 52, plinth: false)
                        Spacer(minLength: 0)
                        if done { Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(PC.better) }
                    }
                    Text(name).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    value
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 134, maxHeight: .infinity, alignment: .top)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }
}

private func pmaValue(_ text: String) -> some View {
    Text(text).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
}

/// A door on a day that could not be read: its picture and its name, nothing claimed.
struct PMaBareTile: View {
    let icon: String
    let fallback: String
    let hue: PCHue
    let name: String
    let hint: String
    let onOpen: () -> Void

    var body: some View {
        PMaDoorTile(icon: icon, fallback: fallback, hue: hue, name: name, spoken: name, hint: hint, onOpen: onOpen) {
            EmptyView()
        }
    }
}

// MARK: - Étel

/// Energy so far as the number, the bar toward the day's target. Macros and the food score are on the Étel page.
struct PMaEtelTile: View {
    let day: Brief.Day
    let points: Int?
    let onOpen: () -> Void

    /// The narrow form: the eaten amount keeps its unit, the goal stands under it as its own line.
    private var eaten: some View {
        Text("\(Text(maThousands(day.kcalSoFar)).font(PCFont.number(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)) \(Text("kcal").font(PCFont.body).foregroundStyle(PC.ink2))")
            .lineLimit(1).minimumScaleFactor(0.8).contentTransition(.numericText())
    }
    private var goal: some View {
        Text("cél: \(maThousands(day.kcalTarget)) kcal").font(PCFont.body).foregroundStyle(PC.ink2)
            .lineLimit(1).minimumScaleFactor(0.8)
    }

    var body: some View {
        PMaDoorTile(icon: "pc-obj-etel", fallback: "fork.knife", hue: .food, name: "Étel",
                    spoken: "Étel: \(day.kcalSoFar) a \(day.kcalTarget) kilokalóriából. Szénhidrát \(day.carbsG) gramm, fehérje \(day.proteinG) gramm, zsír \(day.fatG) gramm\(points.map { ". \($0) pont" } ?? "")",
                    hint: "Megnyitja az Étel oldalt", onOpen: onOpen) {
            // eaten against the goal, one unit; when the tile is narrow: „1 520 kcal” over „cél: 2 400 kcal”
            ViewThatFits(in: .horizontal) {
                Text("\(Text(maThousands(day.kcalSoFar)).font(PCFont.number(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)) \(Text("/ \(maThousands(day.kcalTarget)) kcal").font(PCFont.body).foregroundStyle(PC.ink2))")
                    .fixedSize().contentTransition(.numericText())
                VStack(alignment: .leading, spacing: 0) { eaten; goal }
            }
            PCBar(fraction: Double(day.kcalSoFar) / Double(max(day.kcalTarget, 1)), hue: .food, height: 8)
        }
    }
}

// MARK: - Mozgás

/// Today's workout — or, with no gym session, the first sport — with its time; a rest day shows the steps.
struct PMaMozgasTile: View {
    let brief: Brief
    let today: Bool
    let onOpen: () -> Void

    private struct Item { let title: String; let detail: String; let time: String?; let done: Bool; let gym: Bool }

    @ScaledMetric(relativeTo: .title3) private var clock: CGFloat = 20

    private var item: Item? {
        let d = brief.day
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            let detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: ", ")
            return Item(title: s.title, detail: detail, time: s.time ?? s.plannedTime, done: s.done, gym: true)
        }
        if let sp = d.sport.first {
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            return Item(title: SportKind(wire: sp.sport).name, detail: minutes.map { "\($0) perc" } ?? "", time: sp.time,
                        done: sp.done, gym: false)
        }
        return nil
    }

    var body: some View {
        let d = brief.day
        let it = item
        PMaDoorTile(icon: it?.gym == false ? "pc-obj-sport" : "pc-obj-edzes", fallback: "dumbbell.fill", hue: .load, name: "Mozgás",
                    spoken: spoken, hint: "Megnyitja az Edzés oldalt", done: it?.done == true, onOpen: onOpen) {
            pmaValue(it?.title ?? (today ? "Ma pihenőnap" : "Pihenőnap"))
            if let t = it?.time, it?.done == false {
                HStack(spacing: 8) {
                    PCSymbol("clock", size: clock * 0.8, weight: .semibold).foregroundStyle(PCHue.load.text)
                        .frame(width: clock * 1.5, height: clock * 1.2)
                    Text(t).font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                }
            } else if it == nil, let steps = d.steps {
                Text("\(maThousands(steps)) lépés").font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                PCBar(fraction: Double(steps) / Double(max(d.stepsGoal, 1)), hue: .load, height: 8)
            }
        }
    }

    private var spoken: String {
        let d = brief.day
        var parts = ["Mozgás"]
        if let it = item { parts.append("\(it.title)\(it.time.map { ", \($0)" } ?? "")\(it.detail.isEmpty ? "" : ", \(it.detail)")\(it.done ? ", kész" : "")") }
        else { parts.append(today ? "ma pihenőnap" : "pihenőnap") }
        if let steps = d.steps { parts.append("\(steps) lépés a \(d.stepsGoal)-ből") }
        return parts.joined(separator: ". ")
    }
}

// MARK: - Egészség

/// How many of the watched values sit in their usual range, as one ring; or why there is no summary yet. Today only.
struct PMaEgeszsegTile: View {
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
        PMaDoorTile(icon: "pc-ico-heart", fallback: "heart.fill", hue: .recovery, name: "Egészség",
                    spoken: "Egészségfigyelő: \(headline). \(sub)", hint: "Megnyitja a Test oldalt", onOpen: onOpen) {
            if let summary {
                let allIn = summary.normal >= summary.checked
                VStack(alignment: .leading, spacing: 8) {
                    PCDial(value: Double(summary.normal), max: Double(max(summary.checked, 1)), hue: allIn ? .recovery : .load,
                           size: 54, valueText: "", accessibilityName: "Egészségfigyelő")
                    pmaValue(allIn ? "Mind \([1, 5].contains(summary.checked) ? "az" : "a") \(summary.checked) érték rendben"
                                   : "\(summary.checked) értékből \(summary.normal) rendben")
                }
            } else if case .loading = gap {
                VStack(alignment: .leading, spacing: 8) { PCBone(height: 14); PCBone(width: 90, height: 10) }
            } else {
                pmaValue(headline)
                if case .learning(let have) = gap {
                    // what there is of the week it needs, in the place of the future ring (mezo-r36n9.526)
                    PCWaitLine(WaitProgress.collecting(have: have, need: vitalsDaysNeeded, .day), hue: .recovery, stacked: true)
                }
            }
        }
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
        case .learning(let have): "\(min(have, vitalsDaysNeeded)) megvan a \(vitalsDaysNeeded) nap közül. Hét nap után látom, mi nálad a szokásos."
        }
    }
}

// MARK: - Szokások

/// The next habit to tick, with its round check in the corner. Counts, streaks and the week are in the room.
struct PMaSzokasokTile: View {
    let store: HabitStore
    let onOpenRoom: () -> Void
    let onOpenWizard: () -> Void
    let onOpenLog: (SzLogTarget) -> Void
    var now: () -> Date = { Date() }

    var body: some View {
        let chains = store.chains.filter(\.isActive)
        let empty = chains.allSatisfy { $0.habits.isEmpty }
        let lead = empty ? nil : HabitChains.active(chains, now: now(), eveningFrom: store.eveningLead)
        let next = lead.flatMap { HabitChains.next(in: $0, after: store.lastTicked) }
        let line: String = if empty {
            "Építsd fel a reggeli láncod"
        } else if let next {
            next.title
        } else if let lead, lead.isComplete {
            lead.hue.perfect
        } else {
            "Mostanra kész"
        }
        PMaDoorTile(icon: "pc-ico-clipboard", fallback: "checklist", hue: .action, name: "Szokások",
                    spoken: spoken(chains, empty: empty, lead: lead, next: next),
                    hint: empty ? "Elindítja a lánc felépítését" : "Megnyitja a Szokások szobát",
                    done: !empty && next == nil && lead?.isComplete == true,
                    onOpen: empty ? onOpenWizard : onOpenRoom) {
            pmaValue(line)
            if store.phase == .offline { PCSymbol("wifi.slash").font(.caption.weight(.semibold)).foregroundStyle(PC.ink3) }
            if let error = store.errorLine { pmaValue(error) }
        }
        .accessibilitySortPriority(1)
        .overlay(alignment: .topTrailing) {
            corner(empty: empty, next: next).padding(12).accessibilitySortPriority(0)
        }
        .accessibilityElement(children: .contain)
        .sensoryFeedback(.success, trigger: lead?.isComplete == true)
    }

    @ViewBuilder private func corner(empty: Bool, next: SzHabitView?) -> some View {
        if empty {
            PCRoundButton("plus", label: "Építsd fel a reggeli láncod", filled: true, size: 48, action: onOpenWizard)
        } else if let n = next {
            if !n.derived {
                Button { Task { await store.tick(n.key) } } label: {
                    Circle().strokeBorder(PC.ink3, lineWidth: 2.5).frame(width: 34, height: 34)
                        .frame(width: 48, height: 48).contentShape(Circle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("\(n.title), \(n.accessibilityState)")
                .accessibilityHint("Koppints a pipáláshoz")
            } else if let target = SzLogTarget.of(metric: n.metric) {
                PCRoundButton("plus", label: "Rögzítem, \(n.title), \(n.accessibilityState), koppints a rögzítéshez", size: 48) {
                    onOpenLog(target)
                }
            }
        }
    }

    private func spoken(_ chains: [SzChainView], empty: Bool, lead: SzChainView?, next: SzHabitView?) -> String {
        if empty { return "Szokások. Építsd fel a reggeli láncod. 3 pici lépés, egymásra fűzve. Kb. 3 perc." }
        var parts = ["Szokások"]
        if let next {
            let sub = (next.anchorCopy?.isEmpty == false ? next.anchorCopy : nil) ?? next.sourceLine
            parts.append("Most jön: \(next.title)" + (sub.map { ", \($0)" } ?? ""))
        } else if let lead, lead.isComplete {
            let cheer = lead.habits.compactMap(\.celebration).first { !$0.isEmpty } ?? "„Igen!”"
            parts.append("\(lead.hue.perfect). Ünneplésül: \(cheer)")
        } else {
            parts.append("Minden megvan, amit most tehetsz. A többi este dől el, vagy holnap reggel az alvásodból")
        }
        for c in chains {
            let days = c.streak?.streakDays ?? 0
            var chain = "\(c.title), \(c.done) kész a \(c.total)-ból, " + (days == 0 ? "még nincs sorozat" : "\(days) napos sorozat")
            if c.streak?.forgivenThisWeek == true { chain += ", egy kihagyást ezen a héten elengedtünk" }
            parts.append(chain)
        }
        if store.phase == .offline { parts.append("nincs net") }
        if let error = store.errorLine { parts.append(error) }
        return parts.joined(separator: ". ")
    }
}

/// The Rutin's chains could not all be created: one quiet line, the remaining number and a retry.
struct PMaLancaidLine: View {
    let store: HabitStore
    @State private var finishing = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let plan = store.lancaidPending, !store.lancaidRunning {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                      : AnyLayout(HStackLayout(spacing: 12))
            PCWell(padding: 12) {
                layout {
                    PCGlyphSeat("link", hue: .action, size: 34)
                    Text("Fejezd be a láncaid").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                    PCRoundButton(finishing ? "ellipsis" : "checkmark", label: "Befejezem", filled: true, size: 44) {
                        guard !finishing else { return }
                        finishing = true
                        Task { _ = await store.applyLancaid(plan); finishing = false }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(store.lancaidRemaining > 0 ? "A Rutinodból \(store.lancaidRemaining) szokás még nem került be."
                                                           : "Minden szokás bent van, egy koppintás, és kész.")
        }
    }
}

// MARK: - The day's timeline, behind a door

struct PMaDayDoor: View {
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                               : AnyLayout(HStackLayout(spacing: 14))
        Button(action: onOpen) {
            PCTile {
                row {
                    PCObject("pc-ico-clock", fallback: "clock.fill", hue: .sleep, size: 52, plinth: false)
                    Text("A nap menete").font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    if !typeSize.isAccessibilitySize {
                        Spacer(minLength: 0)
                        PMaDoorDisc()
                    }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap menete")
        .accessibilityHint("Megnyitja a nap eseményeit időrendben")
        .accessibilityAddTraits(.isButton)
    }
}

struct PMaDaySheet: View {
    let brief: Brief?
    /// Why there is no day to list.
    var note: String? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    Text("A nap menete").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }
                }
                if let brief {
                    PMaTimeline(entries: dayTimeline(brief), brief: brief)
                } else {
                    Text(note ?? "Ezt a napot most nem érem el.").font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, PC.margin).padding(.top, 22).padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .background { PCGround() }
        .environment(\.pcSkin, .ma)
    }
}
