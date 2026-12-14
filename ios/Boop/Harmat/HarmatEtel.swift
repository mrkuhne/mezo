import SwiftUI
import BoopCore
import BoopDesign

// **Étel in the Harmat look** (`mezo-r36n9.433`) — the fifth main page. `KajaRoot` keeps the state, the reads, the
// routes and every sheet; this file is only the face of one `KVModel`. Role: „Hogyan eszem, és hogyan illik az
// étkezésem az életembe?" Glance = the day's word, the energy budget and the score; explore = today's meals and the
// hour to log one, quality and blood sugar, goals; deep = net energy, the curve, every factor, the menu and the list.

struct HarmatEtelPage: View {
    let model: KVModel
    let stale: Bool
    let today: String
    let onPick: (String) -> Void
    let onCalendar: () -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    let onAdd: (Int) -> Void
    var pending: [PendingDraft] = []
    var online = true
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    var menu: EvadMenuStore?
    var onWeek: (KajaRoot.Week) -> Void = { _ in }
    var refresh: @Sendable () async -> Void = {}

    @State private var grams = true
    @State private var allFactors = false
    @Environment(\.accessibilityReduceMotion) private var still

    /// More eaten = a warmer ground (energy in); nothing new is measured.
    private var warmth: Double {
        guard model.kcalGoal > 0 else { return 0.4 }
        return 0.25 + 0.5 * min(1, Double(model.eaten) / Double(model.kcalGoal))
    }
    private var shown: Date { HarmatDate.date(model.date) ?? Date() }

    private var days: [VKWeekDay] {
        let scores = Dictionary(uniqueKeysWithValues: model.week.map { ($0.date, $0) })
        return harmatWeek(selected: model.date, today: today, mark: { day in
            scores[day]?.score.map { .ring(Double($0) / 100) } ?? .none
        })
    }

    var body: some View {
        HMPage(page: "Étel", dateChip: HarmatDate.chip(shown), warmth: warmth, onCalendar: onCalendar, refresh: refresh) {
            HMHeader(page: "Étel", dateLine: HarmatDate.line(shown, today: model.isToday), days: days,
                     onPick: { day in if day <= today { onPick(day) } },
                     onWeek: { step in
                         if let to = HarmatDate.shifted(model.date, weeks: step, latest: today) { onPick(to) }
                     },
                     onCalendar: onCalendar) {
                HMRoundButton("magnifyingglass", label: "Receptek, ételek, kamra keresése") { onOpen(.search) }
            }
        } content: {
            VStack(spacing: 24) {
                hero.hmAppear(0)
                if !pending.isEmpty {
                    KajaJobCards(cards: pending, online: online, onAction: onCard)
                        .padding(.horizontal, HM.margin).hmAppear(1)
                }
                meals.hmAppear(2)
                signals.hmAppear(3)
                goals.hmAppear(4)
                energy.hmAppear(5)
                if !model.meals.isEmpty { curve.hmAppear(6) }
                factors.hmAppear(7)
                doors.hmAppear(8)
            }
            .padding(.top, 20)
        }
    }

    // MARK: Glance — the day's word, the budget, the score

    private var verdict: [HMWord] {
        if model.locked {
            return model.isToday
                ? [HMWord("Még "), HMWord("\(HarmatFmt.int(model.kcalToUnlock)) kcal", .warm), HMWord(" a mai pontszámhoz.")]
                : [HMWord("Kevés rögzítés ezen a napon.")]
        }
        if let word = model.dayWord, let score = model.score {
            return [HMWord("Ez egy "), HMWord(word, score >= 65 ? .good : (score >= 45 ? .caution : .warm)), HMWord(".")]
        }
        return [HMWord(model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés.")]
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                HMVerdict(verdict)
                if !model.locked, model.score != nil {
                    Text(model.summary).font(.subheadline).foregroundStyle(HM.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if stale {
                    Label("Nincs net — a legutóbb mentett állapot", systemImage: "wifi.slash")
                        .font(.hmCaption).foregroundStyle(HM.ink3)
                }
            }
            VStack(spacing: 18) {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Kalóriacél").font(.hmHeadline).foregroundStyle(HM.ink)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(HarmatFmt.int(model.eaten)).font(.hmNumberL).monospacedDigit().foregroundStyle(HM.ink)
                                .contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6)
                            Text(model.kcalGoal > 0 ? "/ \(HarmatFmt.int(model.kcalGoal)) kcal" : "kcal")
                                .font(.hmLabel).foregroundStyle(HM.ink3).lineLimit(1)
                        }
                        HMMeter(model.kcalGoal > 0 ? Double(model.eaten) / Double(model.kcalGoal) : 0, tone: .warm, height: 8)
                        Text(left).font(.hmCaption).foregroundStyle(HM.ink3)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Mai energia: \(model.eaten) kilokalória" + (model.kcalGoal > 0 ? " a \(model.kcalGoal)-ból" : ""))
                    Button { onOpen(.score) } label: { scoreDial }
                        .buttonStyle(HMPress())
                        .accessibilityHint("Megnyitja, miből áll a pontszám")
                }
                HStack {
                    Text("Makrók").font(.hmLabel).foregroundStyle(HM.ink2)
                    Spacer()
                    unitSwitch
                }
                .padding(.bottom, -8)
                HStack(alignment: .top, spacing: 10) {
                    macro("Szénhidrát", model.carbs, model.carbsGoal, .caution, kcalPer: 4)
                    macro("Fehérje", model.protein, model.proteinGoal, .warm, kcalPer: 4)
                    macro("Zsír", model.fat, model.fatGoal, .water, kcalPer: 9)
                }
            }
            .hmPanel()
        }
        .padding(.horizontal, HM.margin)
    }

    private var left: String {
        guard model.kcalGoal > 0 else { return "Nincs beállított kalóriacél" }
        let rest = model.kcalGoal - model.eaten
        return rest >= 0 ? "Még \(HarmatFmt.int(rest)) kcal fér bele" : "\(HarmatFmt.int(-rest)) kcal a cél fölött"
    }

    private var scoreDial: some View {
        VStack(spacing: 6) {
            HMRing(Double(model.locked ? 0 : (model.score ?? 0)) / 100, tone: .good, width: 9) {
                if model.locked {
                    Image(systemName: "lock.fill").font(.title3).foregroundStyle(HM.ink3)
                } else if let s = model.score {
                    Text("\(s)").font(.hmNumberL).monospacedDigit().foregroundStyle(HM.ink).contentTransition(.numericText())
                } else {
                    Text("–").font(.hmNumberL).foregroundStyle(HM.ink3)
                }
            }
            .frame(width: 88, height: 88)
            HStack(spacing: 3) {
                Text("Pontszám").font(.hmCaption).foregroundStyle(HM.ink2)
                Image(systemName: "chevron.right").font(.caption2.weight(.semibold)).foregroundStyle(HM.ink3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.locked ? "Étel-pontszám: zárva" : (model.score.map { "Étel-pontszám: \($0)" } ?? "Étel-pontszám: nincs adat"))
        .accessibilityAddTraits(.isButton)
    }

    private func macro(_ name: String, _ v: Double, _ goal: Double, _ tone: HMTone, kcalPer: Double) -> some View {
        let total = model.fat * 9 + model.carbs * 4 + model.protein * 4
        let text = grams ? "\(Int(v)) g" : "\(Int((v * kcalPer / max(total, 1) * 100).rounded())) %"
        return VStack(spacing: 5) {
            Text(name).font(.caption2.weight(.medium)).foregroundStyle(HM.ink3).lineLimit(1).minimumScaleFactor(0.8)
            Text(text).font(.hmNumberS).monospacedDigit().foregroundStyle(HM.ink).contentTransition(.numericText())
            HMMiniRing(goal > 0 ? v / goal : 0, tone: tone, size: 40)
            Text("cél \(Int(goal)) g").font(.caption2).foregroundStyle(HM.ink3).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .hmTileBackground()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(Int(v)) gramm, cél \(Int(goal)) gramm")
    }

    private var unitSwitch: some View {
        Button {
            withAnimation(still ? nil : HMMotion.component) { grams.toggle() }
        } label: {
            HStack(spacing: 4) {
                Text("g").foregroundStyle(grams ? HM.onFill : HM.ink2)
                    .frame(width: 30, height: 26).background(Capsule().fill(grams ? HM.emeraldFill : .clear))
                Text("%").foregroundStyle(grams ? HM.ink2 : HM.onFill)
                    .frame(width: 30, height: 26).background(Capsule().fill(grams ? .clear : HM.emeraldFill))
            }
            .font(.caption.weight(.semibold))
            .padding(3).background(Capsule().fill(HM.tile).overlay(Capsule().strokeBorder(HM.panelEdge, lineWidth: 1)))
            .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(HMPress())
        .accessibilityLabel("Makrók mértékegysége")
        .accessibilityValue(grams ? "gramm" : "százalék")
    }

    // MARK: Explore — today's meals, and the hour to log one

    private var meals: some View {
        VStack(alignment: .leading, spacing: 12) {
            HMSectionHead(model.isToday ? "Mai étkezések" : "A nap étkezései",
                          note: model.meals.isEmpty ? nil : "\(model.meals.count) rögzítve")
                .padding(.horizontal, HM.margin)
            if model.meals.isEmpty {
                Text(model.isToday ? "Még nem rögzítettél ma. Válaszd ki lent az órát, és bármikorra beírhatod."
                                   : "Erre a napra nincs rögzített étkezés.")
                    .font(.subheadline).foregroundStyle(HM.ink2).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, HM.margin)
            } else {
                VStack(spacing: 8) {
                    ForEach(model.meals, id: \.id) { m in
                        Button { onMeal(m.id) } label: { mealRow(m) }.buttonStyle(HMPress(tick: false))
                    }
                }
                .padding(.horizontal, HM.margin)
            }
            HarmatHourRail(nowHour: model.nowHour, taken: Set(model.meals.map { Int($0.hour) }), onAdd: onAdd)
            if model.isToday {
                HMPillButton("Étel rögzítése", symbol: "plus", kind: .warm, wide: true) { onAdd(Int(model.nowHour ?? 12)) }
                    .padding(.horizontal, HM.margin)
                    .accessibilityHint("Új étkezés rögzítése mostanra")
            }
        }
    }

    private func mealRow(_ m: KVMeal) -> some View {
        HMCardRow(title: m.name, line: "\(KVModel.time(m.hour)) · \(m.kcal) kcal · F \(m.p) · Sz \(m.c) · Zs \(m.f)") {
            HMPhoto(HarmatArt.food(m.name), symbol: m.icon, tone: .warm, size: 50)
        } trailing: {
            HStack(spacing: 8) {
                if let band = m.glucose {
                    Circle().fill(band == .low ? HM.emerald : (band == .mid ? HM.amber : HM.coral)).frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                }
                if let s = m.score {
                    HMRing(Double(s) / 100, tone: .good, width: 4) {
                        Text("\(s)").font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(HM.ink)
                    }
                    .frame(width: 38, height: 38)
                }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(HM.ink3)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name), \(m.kcal) kilokalória" + (m.score.map { ", pontszám \($0)" } ?? ""))
        .accessibilityAddTraits(.isButton)
    }

    private func chip(_ text: String, _ color: Color) -> some View {
        Text(text).font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(color).lineLimit(1)
    }

    // MARK: Explore — quality and blood sugar

    private var signals: some View {
        HStack(alignment: .top, spacing: HM.gap) {
            signal("rosette", "Minőség", model.locked ? nil : model.qualityWord.map(kajaSentence),
                   "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező", model.qualityFraction, .good)
            signal("waveform.path.ecg", "Vércukorhatás", model.locked ? nil : model.glucoseWord.map(kajaSentence),
                   model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                   max(0.05, 1 - Double(model.spikes) / 3), model.spikes == 0 ? .good : .caution)
        }
        .padding(.horizontal, HM.margin)
    }

    private func signal(_ symbol: String, _ title: String, _ value: String?, _ sub: String, _ fraction: Double,
                        _ tone: HMTone) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.footnote.weight(.semibold)).foregroundStyle(tone.mark).accessibilityHidden(true)
                Text(title).font(.hmLabel).foregroundStyle(HM.ink2)
            }
            if let value {
                Text(value).font(.hmTitle).foregroundStyle(HM.ink).lineLimit(1).minimumScaleFactor(0.7)
                HMMeter(fraction, tone: tone, height: 8)
                Text(sub).font(.hmCaption).foregroundStyle(HM.ink3).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("–").font(.hmTitle).foregroundStyle(HM.ink3)
                Text(model.locked ? "zárva" : "nincs adat").font(.hmCaption).foregroundStyle(HM.ink3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hmPanel(padding: 16)
        .accessibilityElement(children: .combine)
    }

    // MARK: Explore — goals

    private var goals: some View {
        let (met, of) = model.goalsMet
        return VStack(alignment: .leading, spacing: 12) {
            HMSectionHead("Étkezési célok", note: "\(met) / \(of) teljesült", door: "Mind") { onOpen(.goals) }
                .padding(.horizontal, HM.margin)
            Button { onOpen(.goals) } label: {
                VStack(alignment: .leading, spacing: 16) {
                    goalGroup("Érd el", Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                    if !model.goalsLimit.isEmpty {
                        HMDivider(inset: 0)
                        goalGroup("Ne lépd túl", model.goalsLimit)
                    }
                }
                .hmPanel()
            }
            .buttonStyle(HMPress(tick: false))
            .padding(.horizontal, HM.margin)
            .accessibilityHint("Megnyitja az összes célt")
        }
    }

    private func goalGroup(_ title: String, _ goals: [KVGoal], more: Int = 0) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title).font(.hmCaption).foregroundStyle(HM.ink3)
                Spacer()
                if more > 0 { Text("+\(more) további cél").font(.hmCaption).foregroundStyle(HM.ink3) }
            }
            ForEach(goals) { g in goalRow(g) }
        }
    }

    private func goalRow(_ g: KVGoal) -> some View {
        let over = g.kind == .limit && (g.value ?? 0) > g.goal
        let tone: HMTone = g.kind == .limit ? (over ? .warm : .quiet) : .good
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(g.name).font(.subheadline.weight(.medium)).foregroundStyle(HM.ink)
                if g.own { Text("saját cél").font(.caption2.weight(.semibold)).foregroundStyle(HM.emeraldText) }
                Spacer(minLength: 6)
                if let v = g.value {
                    Text("\(HarmatFmt.short(v)) / \(HarmatFmt.short(g.goal)) \(g.unit)").font(.footnote).monospacedDigit()
                        .foregroundStyle(over ? HM.coralText : HM.ink2)
                } else {
                    Text("nincs adat").font(.footnote).foregroundStyle(HM.ink3)
                }
            }
            HMMeter(g.value == nil || g.goal <= 0 ? 0 : min((g.value ?? 0) / g.goal, 1), tone: tone, height: 6)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Deep — net energy, the curve, every factor, the doors

    private var energy: some View {
        let net = model.net ?? model.eaten - (model.burned ?? 0)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(HarmatFmt.int(net)).font(.hmNumberL).monospacedDigit().foregroundStyle(HM.ink)
                        Text("kcal").font(.hmLabel).foregroundStyle(HM.ink3)
                    }
                    Text(model.burned == nil ? "Evett energia (nincs mozgásadat)" : "Nettó energia")
                        .font(.hmLabel).foregroundStyle(HM.ink2)
                }
                Spacer(minLength: 8)
                HMStat(model.burned.map(HarmatFmt.int) ?? "–", label: "égetett", tone: .warm, font: .hmNumberS)
                HMStat(HarmatFmt.int(model.eaten), label: "evett", tone: .plain, font: .hmNumberS).padding(.leading, 12)
            }
            if model.burned != nil || model.eaten > 0 { HarmatNetScale(net: net) }
        }
        .hmPanel()
        .padding(.horizontal, HM.margin)
        .accessibilityElement(children: .combine)
    }

    private var curve: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(model.isToday ? "Vércukorhatás ma" : "Vércukorhatás").font(.hmHeadline).foregroundStyle(HM.ink)
                Text("becsült").font(.caption2.weight(.semibold)).foregroundStyle(HM.ink3)
                    .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(HM.tile))
                Spacer()
            }
            KVGlucoseCurve(meals: model.meals, from: 6, to: 23, now: model.nowHour ?? 23, onMeal: onMeal)
                .frame(height: 120)
            HStack(spacing: 14) {
                legend(VKHue.kaja.strong, "szépen simít")
                legend(VK.terheles2, "szelídebb domb")
                legend(VK.terheles, "megdobja")
            }
        }
        .hmPanel()
        .padding(.horizontal, HM.margin)
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 7, height: 7)
            Text(t).font(.caption2).foregroundStyle(HM.ink3)
        }
    }

    private var factors: some View {
        let all = KVFactor.all(model.factors)
        let lead = Array(all.prefix(5))
        let rows = allFactors ? all : lead
        return VStack(alignment: .leading, spacing: 12) {
            HMSectionHead("Minőségi tényezők", note: "\(all.filter(\.hasData).count) / \(all.count) adattal")
                .padding(.horizontal, HM.margin)
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, f in
                    if i > 0 { HMDivider(inset: 58) }
                    Button { onFactor(f) } label: { factorRow(f) }.buttonStyle(HMPress(tick: false))
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                if all.count > lead.count {
                    HMDivider(inset: 0)
                    Button {
                        withAnimation(still ? .easeInOut(duration: 0.2) : HMMotion.component) { allFactors.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Text(allFactors ? "Kevesebb" : "Mind a \(all.count) tényező").font(.hmLabel)
                            Image(systemName: "chevron.down").font(.caption.weight(.semibold))
                                .rotationEffect(.degrees(allFactors ? 180 : 0))
                        }
                        .foregroundStyle(HM.emeraldText).frame(maxWidth: .infinity, minHeight: 48).contentShape(.rect)
                    }
                    .buttonStyle(HMPress())
                    .accessibilityHint(allFactors ? "Összecsukja a listát" : "Megmutatja az összes tényezőt")
                }
            }
            .hmPanel(padding: 6)
            .padding(.horizontal, HM.margin)
        }
    }

    private func factorRow(_ f: KVFactor) -> some View {
        let v = f.points.rounded()
        let text = f.hasData ? (v > 0 ? "+\(Int(v))" : (v < 0 ? "−\(Int(abs(v)))" : "0")) : "–"
        return HStack(spacing: 12) {
            HMIcon(f.icon, tone: f.points < 0 ? .warm : (f.hasData ? .good : .quiet), size: 36)
                .opacity(f.hasData ? 1 : 0.55)
            VStack(alignment: .leading, spacing: 5) {
                Text(f.name).font(.subheadline.weight(.semibold)).foregroundStyle(HM.ink).lineLimit(1).minimumScaleFactor(0.75)
                HMMeter(f.max > 0 ? min(abs(f.points) / f.max, 1) : 0, tone: f.points < 0 ? .warm : .good, height: 5)
                    .opacity(f.hasData ? 1 : 0.35)
            }
            Text(text).font(.hmNumberS).monospacedDigit().lineLimit(1).fixedSize()
                .foregroundStyle(f.points > 0 ? HM.emeraldText : (f.points < 0 ? HM.coralText : HM.ink3))
                .frame(minWidth: 34, alignment: .trailing)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(HM.ink3)
        }
        .padding(.horizontal, 10).padding(.vertical, 10)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(f.name): " + (f.hasData ? "\(text) pont" : "nincs adat"))
        .accessibilityAddTraits(.isButton)
    }

    private var doors: some View {
        VStack(spacing: 0) {
            Button { onOpen(.search) } label: {
                HMRow("magnifyingglass", tone: .good, title: "Receptek, ételek, kamra",
                      line: "Keress, és egy érintéssel rögzítsd") { doorArrow }
            }
            .buttonStyle(HMPress(tick: false))
            .accessibilityHint("Megnyitja a kereső oldalt")
            if let menu {
                HMDivider(inset: 58)
                Button { onWeek(.menu) } label: {
                    HMRow("calendar", tone: .warm, title: "Heti menü", line: menuLine(menu)) { doorArrow }
                }
                .buttonStyle(HMPress(tick: false))
                if let l = menu.list {
                    let live = l.items.filter { !$0.removed }
                    HMDivider(inset: 58)
                    Button { onWeek(.list) } label: {
                        HMRow("basket.fill", tone: .good, title: "Bevásárlólista",
                              line: live.isEmpty ? "Még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban") { doorArrow }
                    }
                    .buttonStyle(HMPress(tick: false))
                }
            }
        }
        .hmPanel(padding: 6)
        .padding(.horizontal, HM.margin)
    }

    private var doorArrow: some View {
        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(HM.ink3).accessibilityHidden(true)
    }

    private func menuLine(_ menu: EvadMenuStore) -> String {
        guard let w = menu.week else { return menu.menuProblem == nil ? "Töltöm" : "Most nem tudom betölteni" }
        let when = menu.showsNextWeek ? "Jövő hét" : "E hét"
        return switch w.status {
        case "seeding": "Válaszd ki a recepteket hozzá"
        case "none": when + " · még nincs menü"
        case "proposed": when + " · jóváhagyásra vár"
        default: when + " · jóváhagyva"
        }
    }
}

/// **The hour rail** — „+" on every hour of the day (06–22), one row instead of a seventeen-row grid: the hour that
/// is now sits in the middle, hours with a meal carry a dot.
struct HarmatHourRail: View {
    let nowHour: Double?
    let taken: Set<Int>
    let onAdd: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(6...22, id: \.self) { h in
                        let now = nowHour.map { Int($0) == h } ?? false
                        Button { onAdd(h) } label: {
                            VStack(spacing: 4) {
                                Image(systemName: "plus").font(.footnote.weight(.bold))
                                    .foregroundStyle(now ? HM.onFill : HM.emeraldText)
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(now ? HM.emeraldFill : HM.mintSoft))
                                Text(String(format: "%02d", h)).font(.caption2.weight(.semibold)).monospacedDigit()
                                    .foregroundStyle(now ? HM.ink : HM.ink3)
                                Circle().fill(taken.contains(h) ? HM.coral : .clear).frame(width: 4, height: 4)
                            }
                            .frame(width: 46, height: 64)
                            .contentShape(.rect)
                        }
                        .buttonStyle(HMPress())
                        .id(h)
                        .accessibilityLabel("Étkezés rögzítése \(h) órára")
                    }
                }
                .padding(.horizontal, HM.margin)
            }
            .scrollIndicators(.hidden)
            .onAppear { if let nowHour { proxy.scrollTo(min(22, max(6, Int(nowHour))), anchor: .center) } }
        }
    }
}

/// Net energy on a scale of −1500…+1500 kcal: the knob left of the middle is a deficit, right of it a surplus.
struct HarmatNetScale: View {
    let net: Int
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let x = (Double(min(max(net, -1500), 1500)) + 1500) / 3000
            ZStack(alignment: .leading) {
                Capsule().fill(LinearGradient(colors: [HM.emerald.opacity(0.55), HM.track, HM.coral.opacity(0.55)],
                                              startPoint: .leading, endPoint: .trailing))
                    .frame(height: 8)
                Rectangle().fill(HM.ink3).frame(width: 1.5, height: 14).offset(x: w / 2 - 0.75)
                Circle().fill(HM.ink).frame(width: 14, height: 14)
                    .overlay(Circle().strokeBorder(HM.panelEdge, lineWidth: 2))
                    .offset(x: max(0, min(w - 14, w * x - 7)))
                    .animation(HMMotion.fill, value: net)
            }
            .frame(height: 14)
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }
}

/// The Étel page before a day arrives, and when it cannot.
struct HarmatEtelEmpty: View {
    let problem: FoodFetchError?
    let loading: Bool
    let onCalendar: () -> Void
    let onRetry: () -> Void
    private var waiting: Bool { (loading && problem == nil) || ReviewSwitch.holdLoading }

    var body: some View {
        HMPage(page: "Étel", dateChip: HarmatDate.chip(Date()), warmth: 0.4, onCalendar: onCalendar) {
            HMHeader(page: "Étel", dateLine: waiting ? "töltöm a napot" : "", days: [], onPick: { _ in }, onCalendar: onCalendar)
        } content: {
            if waiting {
                HMSkeleton("Töltöm a napot", heights: [210, 150, 110, 180]).padding(.top, 20)
            } else {
                HMNotice(symbol: problem == .offline ? "wifi.slash" : "exclamationmark.triangle",
                         title: problem == .offline ? "Nincs net" : "Most nem megy",
                         line: problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.",
                         tone: .caution, actionTitle: "Újra", action: onRetry)
                    .padding(.horizontal, HM.margin).padding(.top, 40)
            }
        }
    }
}
