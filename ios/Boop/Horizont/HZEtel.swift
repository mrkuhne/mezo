import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Horizont — Étel, „Mit ettem, és hogyan hat rám?”
//
// Glance: the Kertkupola with the day's food score and its one sentence. Explore: the energy instrument (macro donut,
// net energy), the one search door, the day's meals hour by hour with a „+” on every hour, the estimated glucose
// curve, quality, goals, factors, the weekly menu. Deep dive: score, factor, goals, search, meal and recipe pages —
// unchanged. Every value comes from `KVModel`; every action is one of `KajaPage`'s own closures.

extension KajaPage {
    private var hzDate: Date { HZDates.date(model.date) ?? Date() }
    private var hzTodayKey: String { HZDates.ymd(Date()) }

    var hzBody: some View {
        HZPageScroll(title: "Étel", dateLine: HZDates.line(hzDate), onCalendar: onCalendar) {
            HZHeader(title: "Étel", dateLine: HZDates.line(hzDate), isToday: model.isToday, week: hzWeek, hue: HZ.green,
                     onPick: hzPick, onShift: hzShift, onToday: { hzPick(hzTodayKey) },
                     onCalendar: onCalendar, onAccount: { hzOpenAccount() })
            if stale { HZOfflineChip("Nincs net — a legutóbb mentett állapot") }
            hzHero
            if !pending.isEmpty { KajaJobCards(cards: pending, online: online, onAction: onCard) }
            hzEnergy
            hzSearch
            HZSectionHead(model.isToday ? "Mai étkezések" : "Aznapi étkezések").padding(.horizontal, 4).padding(.top, HZSpace.s)
            if model.meals.isEmpty {
                Text(model.isToday ? "Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod."
                                   : "Erre a napra nincs rögzített étkezés.")
                    .font(HZFont.subhead).foregroundStyle(HZ.ink2).padding(.horizontal, 4)
            }
            KVDayGrid(model: model, onMeal: onMeal, onAdd: onAdd)
            if !model.meals.isEmpty { hzGlucose }
            hzQuality
            hzGoals
            HZSectionHead("Minőségi tényezők").padding(.horizontal, 4).padding(.top, HZSpace.s)
            KVFactorList(factors: KVFactor.all(model.factors), onTap: onFactor)
            if let menu { hzWeekMenu(menu) }
        }
        .onAppear(perform: hzAdoptSharedDay)
        .onChange(of: hzDay?.selected) { _, _ in hzAdoptSharedDay() }
    }

    // MARK: - day

    private var hzWeek: [VKWeekDay] {
        model.week.enumerated().map { i, d in
            let number = String(Int(d.date.suffix(2)) ?? 0)
            let spoken = d.score.map { "pontszám \($0)" } ?? (d.locked ? "zárva" : "nincs pontszám")
            let letter = HZDates.letters[i % 7]
            return VKWeekDay(date: d.date, letter: letter, number: number, isToday: d.date == hzTodayKey,
                             isSelected: d.date == model.date, mark: d.score.map { .ring(Double($0) / 100) } ?? .none,
                             accessibility: "\(letter) \(number), \(spoken)")
        }
    }

    private func hzPick(_ ymd: String) {
        onPick(ymd)
        hzDay?.set(ymd == hzTodayKey ? nil : ymd)
    }

    private func hzShift(_ by: Int) {
        guard let d = HZDates.calendar.date(byAdding: .day, value: 7 * by, to: hzDate) else { return }
        hzPick(HZDates.ymd(min(d, Date())))
    }

    private func hzAdoptSharedDay() {
        guard let hzDay else { return }
        let want = hzDay.selected ?? hzTodayKey
        if want != model.date { onPick(want) }
    }

    // MARK: - glance: the dome and the day's score

    private var hzHero: some View {
        Button { onOpen(.score) } label: {
            HZWorldHero(world: .etel, height: 360, scroll: hzChrome?.scrollY ?? 0) {
                HStack(alignment: .bottom, spacing: HZSpace.l) {
                    VStack(alignment: .leading, spacing: 10) {
                        HZLabel("Étel-pontszám", color: .white.opacity(0.8))
                        HZHeadline(hzHeadline, font: HZFont.display)
                        hzSentence.font(HZFont.subhead).foregroundStyle(.white.opacity(0.86))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    HZRing(value: model.locked ? nil : model.score.map { Double($0) / 100 },
                           center: model.locked ? "–" : model.score.map(String.init) ?? "–", caption: "pont",
                           colors: [Color(hex: 0x9BE7C8), HZ.green], lineWidth: 9)
                        .frame(width: 104, height: 104)
                }
            }
        }
        .buttonStyle(HZPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Kaja-pontszám: \(model.locked ? "zárva" : model.score.map(String.init) ?? "nincs adat")")
        .accessibilityHint("Megnyitja, miből áll a pontszám")
    }

    private var hzHeadline: String {
        if model.locked { return model.isToday ? "Még gyűlik" : "Kevés adat" }
        return model.dayWord.map(kajaSentence) ?? (model.isToday ? "Még üres nap" : "Nincs rögzítés")
    }

    private var hzSentence: Text {
        if model.locked {
            return model.isToday
                ? Text("Rögzíts még ") + Text("\(model.kcalToUnlock) kcal").bold() + Text("-t a mai pontszámhoz.")
                : Text("Kevés rögzítés ezen a napon.")
        }
        if model.score != nil { return Text(model.summary) }
        return Text(model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés.")
    }

    // MARK: - explore: the energy instrument

    private var hzEnergy: some View {
        let kcal = (fat: model.fat * 9, carbs: model.carbs * 4, protein: model.protein * 4)
        let total = kcal.fat + kcal.carbs + kcal.protein
        let net = model.net ?? model.eaten - (model.burned ?? 0)
        return VStack(alignment: .leading, spacing: HZSpace.l) {
            HStack {
                HZSectionHead("Energia és makrók")
                Spacer()
                HZChips([(id: true, title: "gramm"), (id: false, title: "%")], selection: $grams, scrolls: false)
                    .accessibilityLabel("Makrók grammban vagy százalékban")
            }
            HStack(alignment: .center, spacing: HZSpace.l) {
                HZDonut(slices: total > 0 ? [
                    HZSlice(id: "fat", value: kcal.fat, color: DayMacro.fat.hue),
                    HZSlice(id: "carbs", value: kcal.carbs, color: DayMacro.carbs.hue),
                    HZSlice(id: "protein", value: kcal.protein, color: DayMacro.protein.hue),
                ] : [], lineWidth: 14) {
                    VStack(spacing: 0) {
                        Text(maThousands(model.eaten)).font(HZFont.numberL).foregroundStyle(HZ.ink)
                            .contentTransition(.numericText())
                        Text("/ \(maThousands(model.kcalGoal)) kcal").font(.caption2).foregroundStyle(HZ.ink2)
                    }
                }
                .frame(width: 128, height: 128)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(model.eaten) kilokalória a \(model.kcalGoal)-ból")
                VStack(alignment: .leading, spacing: 12) {
                    hzMacro(.fat, model.fat, model.fatGoal, kcal.fat, total)
                    hzMacro(.carbs, model.carbs, model.carbsGoal, kcal.carbs, total)
                    hzMacro(.protein, model.protein, model.proteinGoal, kcal.protein, total)
                }
            }
            Rectangle().fill(HZ.hairline).frame(height: 1)
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(net)").font(HZFont.numberL).foregroundStyle(HZ.ink).contentTransition(.numericText())
                        Text("kcal").font(.caption).foregroundStyle(HZ.ink2)
                    }
                    Text(model.burned == nil ? "Evett energia (nincs mozgásadat)" : "Nettó energia")
                        .font(.caption).foregroundStyle(HZ.ink2)
                }
                Spacer()
                hzFact(model.burned.map(String.init) ?? "–", "égetett", HZ.amberText)
                hzFact("\(model.eaten)", "evett", HZ.greenText)
            }
            if model.burned != nil || model.eaten > 0 { KVNetScale(net: Double(net)) }
        }
        .hzPanel(.night)
    }

    private func hzMacro(_ m: DayMacro, _ grams: Double, _ goal: Double, _ kcal: Double, _ total: Double) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Circle().fill(m.hue).frame(width: 7, height: 7)
                Text(m.word.prefix(1).uppercased() + m.word.dropFirst()).font(.caption.weight(.semibold)).foregroundStyle(HZ.ink)
                Spacer(minLength: 4)
                Text(self.grams ? "\(Int(grams)) / \(Int(goal)) g" : "\(Int((kcal / max(total, 1) * 100).rounded())) %")
                    .font(.caption.monospacedDigit()).foregroundStyle(HZ.ink2)
            }
            HZBar(goal > 0 ? grams / goal : nil, colors: [m.hue.opacity(0.55), m.hue], height: 5)
        }
        .accessibilityElement(children: .combine)
    }

    private func hzFact(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(value).font(HZFont.numberS).foregroundStyle(color)
            Text(label).font(.caption2).foregroundStyle(HZ.ink3)
        }
        .padding(.leading, HZSpace.l)
        .accessibilityElement(children: .combine)
    }

    // MARK: - explore: one search door

    private var hzSearch: some View {
        Button { onOpen(.search) } label: {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").font(.headline).foregroundStyle(HZ.greenText)
                    .frame(width: 40, height: 40).background(Circle().fill(HZ.green.opacity(0.14)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Receptek, ételek, kamra").font(HZFont.title3).foregroundStyle(HZ.ink)
                    Text("Keress, és egy érintéssel rögzítsd").font(.caption).foregroundStyle(HZ.ink2)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(HZ.ink3)
            }
            .hzPanel(.day, padding: 14)
        }
        .buttonStyle(HZPressStyle())
        .accessibilityHint("Megnyitja a kereső oldalt")
    }

    // MARK: - explore: the glucose curve, quality, goals, the week

    private var hzGlucose: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HZSectionHead(model.isToday ? "Vércukorhatás ma" : "Vércukorhatás")
                Spacer()
                HZLabel("becsült", color: HZ.ink3)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .overlay(Capsule().strokeBorder(HZ.ink3.opacity(0.6), lineWidth: 1))
            }
            KVGlucoseCurve(meals: model.meals, from: 6, to: 23, now: model.nowHour ?? 23, onMeal: onMeal)
                .frame(height: 120)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { hzLegend }
                VStack(alignment: .leading, spacing: 6) { hzLegend }
            }
        }
        .hzPanel(.night)
    }

    @ViewBuilder private var hzLegend: some View {
        ForEach([(VKHue.kaja.strong, "szépen simít"), (VK.terheles2, "szelídebb domb"), (VK.terheles, "megdobja")], id: \.1) { c, t in
            HStack(spacing: 5) {
                Circle().fill(c).frame(width: 7, height: 7)
                Text(t).font(.caption2).foregroundStyle(HZ.ink2).fixedSize()
            }
        }
    }

    private var hzQuality: some View {
        HStack(alignment: .top, spacing: HZSpace.gap) {
            hzTile("Minőség", model.locked ? nil : model.qualityWord.map(kajaSentence),
                   "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező", model.qualityFraction)
            hzTile("Vércukorhatás", model.locked ? nil : model.glucoseWord.map(kajaSentence),
                   model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                   max(0.05, 1 - Double(model.spikes) / 3))
        }
    }

    private func hzTile(_ title: String, _ value: String?, _ sub: String, _ fraction: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HZLabel(title)
            Text(value ?? "–").font(HZFont.title).foregroundStyle(value == nil ? HZ.ink3 : HZ.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            if value != nil {
                HZBar(fraction, colors: [Color(hex: 0x9BE7C8), HZ.green], height: 5)
                Text(sub).font(.caption).foregroundStyle(HZ.ink2)
            } else {
                Text(model.locked ? "zárva" : "nincs adat").font(.caption).foregroundStyle(HZ.ink3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hzPanel(.day, padding: 14)
        .accessibilityElement(children: .combine)
    }

    private var hzGoals: some View {
        let (met, of) = model.goalsMet
        return Button { onOpen(.goals) } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    HZSectionHead("Kaja-célok")
                    Spacer()
                    Text("\(met) / \(of) teljesült").font(.caption.weight(.semibold)).foregroundStyle(HZ.greenText)
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(HZ.ink3)
                }
                hzGoalGroup("Energia és makrók", model.goalsEnergy)
                hzGoalGroup("Érd el", Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                hzGoalGroup("Ne lépd túl", model.goalsLimit)
            }
            .hzPanel(.day)
        }
        .buttonStyle(HZPressStyle())
        .accessibilityHint("Megnyitja a kaja-célokat")
    }

    private func hzGoalGroup(_ title: String, _ goals: [KVGoal], more: Int = 0) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HZLabel(title)
                Spacer()
                if more > 0 { Text("+\(more) további cél").font(.caption2).foregroundStyle(HZ.ink3) }
            }
            ForEach(goals) { g in KVGoalBar(goal: g, compact: true) }
        }
    }

    private func hzWeekMenu(_ menu: EvadMenuStore) -> some View {
        let line = KVWeekCard(menu: menu, onOpen: onWeek).menuLine
        return VStack(spacing: 0) {
            HZLinkRow("Heti menü", line: line, action: { onWeek(.menu) }) {
                HZGlyph.calendar.view(size: 18).foregroundStyle(HZ.greenText)
            }
            if let l = menu.list {
                let live = l.items.filter { !$0.removed }
                Rectangle().fill(HZ.hairline).frame(height: 1)
                HZLinkRow("Bevásárlólista", line: live.isEmpty ? "Még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban",
                          action: { onWeek(.list) }) {
                    HZGlyph.etel.view(size: 18).foregroundStyle(HZ.greenText)
                }
            }
        }
        .hzPanel(.day, padding: 6)
    }
}

/// Étel before its day arrives: the header, a skeleton of the page's own shape, or the error with „Újra”.
struct HZKajaWaiting: View {
    let problem: FoodFetchError?
    let waiting: Bool
    let onRetry: () -> Void
    @Environment(\.openAccount) private var openAccount

    var body: some View {
        HZPageScroll(title: "Étel", dateLine: HZDates.line(Date())) {
            HZHeader(title: "Étel", dateLine: HZDates.line(Date()), week: HZDates.week(selected: Date()), hue: HZ.green,
                     onCalendar: {}, onAccount: { openAccount() })
            if waiting {
                HZSkeletonPanel(height: 300, surface: .night)
                HZSkeletonPanel(height: 220, surface: .night)
                HZSkeletonPanel(height: 76)
                HZSkeletonPanel(height: 180)
            } else {
                HZErrorPanel(problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.",
                             retry: onRetry)
            }
        }
        .accessibilityLabel(waiting ? "Étel, töltöm a napot" : "")
    }
}
