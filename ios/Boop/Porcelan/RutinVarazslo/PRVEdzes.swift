import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Edzés: how often and how long, the sport beside it, and the days of the week

/// A few words to pick one of, as chips in a row; one under the other when the row does not fit (large text).
struct PRVChips: View {
    let options: [String]
    let selected: Int
    let onPick: (Int) -> Void
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { chips }
            VStack(alignment: .leading, spacing: 8) { chips }
        }
    }
    @ViewBuilder private var chips: some View {
        ForEach(Array(options.enumerated()), id: \.offset) { i, t in
            PCChip(t, selected: i == selected) { onPick(i) }
        }
    }
}

/// A group's name with its value on the right, one line (no subtitle).
struct PRVGroupHead: View {
    let title: String
    var value: String?
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
            Spacer(minLength: 8)
            if let value { Text(value).font(PCFont.bodyStrong).foregroundStyle(PRVChapter.edzes.hue.text).contentTransition(.numericText()) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// 4 · „Mennyit edzel?" Sessions a week as five drawn columns to pick from, and the length of one.
struct PRVEdzes: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        PRVStep(step: .edzes, title: "Mennyit edzel?", why: "Atlas izomépítő edzést ad.") {
            VStack(alignment: .leading, spacing: 10) {
                PRVGroupHead(title: "Hetente")
                PCChoiceTiles(Array(2...6), selected: d.gym, name: { "\($0)×" }, hint: { "Heti \($0) edzés" }, onPick: { d.gym = $0 }) { n in
                    PRVColumnsArt(level: n - 1, of: 5, hue: PRVChapter.edzes.hue, picked: d.gym == n)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                PRVGroupHead(title: "Egy edzés hossza", value: "heti \(d.gym * RTModel.minuteSet[d.minutes]) perc")
                PRVChips(options: RTModel.minuteSet.map { "\($0) perc" }, selected: d.minutes) { d.minutes = $0 }
            }
        }
    }
}

/// A count drawn as rising columns: as many filled as the count, the rest an empty groove.
struct PRVColumnsArt: View {
    let level: Int
    let of: Int
    let hue: PCHue
    let picked: Bool
    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(1...of, id: \.self) { i in
                Capsule().fill(i <= level ? (picked ? hue.strong : PC.ink3.opacity(0.55)) : PC.ink3.opacity(0.18))
                    .frame(width: 5, height: CGFloat(10 + i * 7))
            }
        }
        .accessibilityHidden(true)
    }
}

/// 5 · „Sportolsz mellette?" Yes or no as two tiles; with yes, the same card per sport and the same sheet as on the Heti
/// rend, and how hard it usually is. Every day keeps its own hour, length, kind and place.
struct PRVSport: View {
    @Environment(RTModel.self) private var d
    private enum Sheet: Identifiable {
        case edit(SportPlan), new
        var id: String { if case .edit(let p) = self { p.sport } else { "new" } }
    }
    @State private var sheet: Sheet?
    /// His training days at their part of the day: the sheet says what collides and how much rest is left.
    private var gym: [SportPlanGym] {
        d.gymDays.map { SportPlanGym(dayOfWeek: $0.key, time: RutinDraft.clock(RutinDraft.slotMinute($0.value)), durationMin: d.draft.sessionMinutes) }
            .sorted { $0.dayOfWeek < $1.dayOfWeek }
    }
    private var free: SportKind? {
        let used = Set(d.draft.sportPlans.map(\.kind))
        return SportKind.chips.first { !used.contains($0) }
    }
    private let levels: [(String, String)] = [("Könnyű", "Laza játék, alig izzadsz meg."), ("Közepes", "Rendes edzés, de bírod szusszal."),
                                              ("Kemény", "Meccs vagy kemény edzés: utána elfáradsz."),
                                              ("Változó", "Hol edzés, hol meccs: az átlagával számolok.")]
    var body: some View {
        PRVStep(step: .sport, title: "Sportolsz mellette?", why: "Mit, mikor és milyen keményen.") {
            PCChoiceTiles([true, false], selected: d.sportOn, name: { $0 ? "Igen" : "Nem" },
                          hint: { $0 ? "Van mozgás a kondi mellett" : "Csak az edzéseid számítanak" }, onPick: { d.sportOn = $0 }) { on in
                PCGlyphSeat(on ? "figure.volleyball" : "moon.zzz.fill", hue: on ? .sky : .neutral, size: 56, centered: true)
            }
            if d.sportOn {
                VStack(spacing: PC.gap) {
                    ForEach(d.draft.sportPlans) { p in PHetiRendCard(sport: p) { sheet = .edit(p) } }
                    if free != nil { PCQuietButton(title: "Új sport", symbol: "plus") { sheet = .new } }
                }
            }
            if d.sportOn, d.volley > 0 {
                HStack(spacing: 12) {
                    PCSymbol("flame.fill", size: 24).foregroundStyle(PCHue.food.strong)
                    Text("+\(prvK(d.sportKcal)) kcal").font(PCFont.number(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .contentTransition(.numericText(value: d.sportKcal))
                    Text("egy \(d.sportName.lowercased()) alkalom").font(PCFont.bodyStrong).foregroundStyle(PCHue.sky.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18).padding(.vertical, 14)
                .background { PCPressed(radius: PC.wellRadius) }
                .accessibilityElement(children: .combine)
                VStack(alignment: .leading, spacing: 10) {
                    PRVGroupHead(title: "Milyen kemény szokott lenni?")
                    PRVChips(options: levels.map(\.0), selected: d.sportLevel) { d.sportLevel = $0 }
                    Text(levels[d.sportLevel].1).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .sheet(item: $sheet) { s in
            let plan = if case .edit(let p) = s { p } else { SportPlan(sport: (free ?? .other).rawValue) }
            PSportlapSheet(plan: plan, isNew: s.id == "new", slots: d.draft.sportSchedule, gym: gym,
                           save: { d.draft.replaceSport($0); sheet = nil },
                           delete: { d.draft.replaceSport(SportPlan(sport: $0.sport)); sheet = nil })
                .pcSheetStyle([.large])
        }
    }
}

/// 6 · „Mikor edzel?" The training days and their part of the day (the sports have theirs on the step before); Atlas can
/// suggest a week; what it notices (too dense, no rest) is a list, and a serious one holds „Tovább" back.
struct PRVHet: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(RTModel.self) private var d
    var body: some View {
        PRVStep(step: .het, title: "Mikor edzel?", why: "Te mondod meg a napokat, én szólok, ha valami túl sűrű.") {
            VStack(alignment: .leading, spacing: 12) {
                PRVGroupHead(title: "Edzőterem", value: "\(d.gymDays.count) / \(d.gym) nap")
                PRVDayRow(hue: .load, isOn: { d.gymDays[$0] != nil }) { day in
                    if d.gymDays[day] != nil { d.gymDays[day] = nil } else { d.gymDays[day] = 1 }
                }
                if !d.gymDays.isEmpty {
                    VStack(spacing: 0) {
                        let days = d.gymDays.keys.sorted()
                        ForEach(Array(days.enumerated()), id: \.element) { i, day in
                            if i > 0 { PCRule(inset: 16) }
                            ViewThatFits(in: .horizontal) {
                                HStack { dayName(day); Spacer(minLength: 8); slot(day) }
                                VStack(alignment: .leading, spacing: 8) { dayName(day); slot(day) }
                            }
                            .padding(.horizontal, 16).padding(.vertical, 10)
                        }
                    }
                    .padding(.vertical, 4)
                    .background { PCRaised(radius: PC.tileRadius) }
                }
            }
            Button { d.suggestWeek() } label: {
                HStack(spacing: 12) {
                    PCGlyphSeat("sparkles", hue: .action, size: 38)
                    Text("Nem tudom még, javasolj").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .frame(minHeight: 56)
                .background { PCRaised(radius: PC.tileRadius) }
                .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
            }
            .buttonStyle(PCPress())
            .accessibilityHint("Atlas kijelöli a napokat")
            // the serious one that holds „Tovább" back: its title is said once, in the foot; its line (how to fix it) stays here
            let holding = d.blocked(on: .het)
            let shown = d.warnings
            if d.warnings.isEmpty {
                Label { Text("Rendben a hét: minden edzés között van elég pihenő.").font(PCFont.body).foregroundStyle(PC.ink2) } icon: {
                    PCSymbol("checkmark").font(.caption.weight(.bold)).foregroundStyle(PC.better)
                }
            } else if !shown.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { i, w in
                        if i > 0 { PCRule(inset: 40) }
                        HStack(alignment: .top, spacing: 12) {
                            Circle().fill(w.mild ? PCHue.food.strong : PC.worse).frame(width: 10, height: 10).padding(.top, 5).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                if w.title != holding {
                                    Text(w.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                }
                                Text(w.line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 12)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(w.mild ? "Figyelj" : "Gond"): \(w.title). \(w.line)")
                    }
                }
                .padding(.vertical, 4)
                .background { PCPressed(radius: PC.wellRadius) }
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: d.gymDays)
    }

    private func dayName(_ day: Int) -> some View {
        Text(rtDayNames[day]).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
    }
    private func slot(_ day: Int) -> some View {
        PRVChips(options: ["Reggel", "Délután", "Este"], selected: d.gymDays[day] ?? 1) { d.gymDays[day] = $0 }
    }
}

/// The seven days as round keys: a picked day filled in the part's hue, the rest raised.
struct PRVDayRow: View {
    let hue: PCHue
    let isOn: (Int) -> Bool
    let tap: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: typeSize.isAccessibilitySize ? 4 : 7)
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(0..<7, id: \.self) { day in
                let on = isOn(day)
                Button { tap(day) } label: {
                    Text(rtDays[day]).font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(on ? Color.white : PC.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background {
                            if on { Circle().fill(hue.strong).shadow(color: hue.strong.opacity(0.35), radius: 6, y: 3) }
                            else { PCRaised(radius: 23) }
                        }
                        .contentShape(Circle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel(rtDayNames[day])
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
    }
}
