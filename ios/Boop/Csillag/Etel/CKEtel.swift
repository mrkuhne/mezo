import SwiftUI
import BoopCore
import BoopDesign

// **Étel in the Csillagkép look** (`mezo-r36n9.436`) — the food system as a main page of its own. One question —
// „Hogyan táplálkozom?" — in three depths: the day's score orbit with the energy balance (glance); macros, quality,
// glucose, goals, factors, the day's meals and the kitchen doors (explore); the shipped pages behind every tap (deep).
// A face only: the inputs are `KajaPage`'s own, so every value and route is the shipped one.

extension EnvironmentValues {
    /// Opens a room on top of the visible page (the Csillagkép shell pushes it). Used by the pages that re-home doors.
    @Entry var ckOpenRoom: (RoomEntry) -> Void = { _ in }
}

struct CKEtelFace: View {
    let model: KVModel
    let stale: Bool
    let onPick: (String) -> Void
    let onCalendar: () -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    let onAdd: (Int) -> Void
    var pending: [PendingDraft] = []
    var online = true
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    /// nil = no running Rutin, so there is no weekly menu.
    var menu: EvadMenuStore?
    var onWeek: (KajaRoot.Week) -> Void = { _ in }

    @State private var grams = true
    @State private var everyFactor = false
    @State private var hourPicker = false
    @Environment(\.ckActive) private var active
    @Environment(\.ckOpenRoom) private var openRoom
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var shown: Date { CKWeek.date(model.date) ?? Date() }

    var body: some View {
        CKPage(tab: .etel, dateLine: CKWeek.shortLine(shown), active: active, onCompactTap: onCalendar) {
            CKHeader(page: "Étel", dateLine: CKWeek.dateLine(shown), days: days, hue: CK.gold,
                     onCalendar: onCalendar,
                     onPick: onPick,
                     onWeek: { step in onPick(CKWeek.ymd(CKWeek.shifted(shown, weeks: step))) },
                     onToday: model.isToday ? nil : { onPick(CKWeek.ymd(Date())) },
                     actions: [CKHeaderAction("magnifyingglass", label: "Keresés: receptek, ételek, kamra") { onOpen(.search) }])
        } content: {
            VStack(alignment: .leading, spacing: CK.section) {
                hero
                if !pending.isEmpty { KajaJobCards(cards: pending, online: online, onAction: onCard) }
                macros
                signals
                if !model.meals.isEmpty { glucose }
                goals
                factors
                timeline
                kitchen
            }
            .padding(.horizontal, CK.margin)
            .padding(.top, 14)
        }
    }

    /// The shared strip: each day carries its food score as a ring (the server's week), a lock reads as „zárva".
    private var days: [CKWeekDay] {
        let byDate = Dictionary(model.week.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        return CKWeek.days(selected: shown,
                           ring: { byDate[$0]?.score.map { Double($0) / 100 } },
                           word: { d in byDate[d].map { $0.score.map { "pontszám \($0)" } ?? ($0.locked ? "zárva" : "nincs pontszám") } })
    }

    // MARK: glance — the score orbit and the energy balance

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            if stale {
                Label("Nincs net — a legutóbb mentett állapot", systemImage: "wifi.slash").font(.caption).foregroundStyle(CK.ink3)
            }
            HStack(alignment: .center, spacing: 22) {
                Button { onOpen(.score) } label: {
                    CKOrbit(value: model.locked ? nil : model.score.map { Double($0) / 100 }, hue: CK.gold, line: 7) {
                        VStack(spacing: 0) {
                            if model.locked {
                                Image(systemName: "lock").font(.title3.weight(.light)).foregroundStyle(CK.ink3)
                                Text("zárva").font(.caption).foregroundStyle(CK.ink3).padding(.top, 4)
                            } else if let score = model.score {
                                Text("\(score)").font(.ckDisplay(54, .light, relativeTo: .largeTitle)).foregroundStyle(CK.ink)
                                    .contentTransition(.numericText())
                                Text(model.dayWord ?? "pont").font(.caption).foregroundStyle(CK.ink2)
                            } else {
                                Text("–").font(.ckDisplay(44, .light, relativeTo: .largeTitle)).foregroundStyle(CK.ink3)
                                Text("nincs pont").font(.caption).foregroundStyle(CK.ink3)
                            }
                        }
                    }
                    .frame(width: 148, height: 148)
                }
                .buttonStyle(CKPressStyle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Étel-pontszám: " + (model.locked ? "még zárva" : model.score.map { "\($0) a 100-ból" + (model.dayWord.map { ", \($0)" } ?? "") } ?? "nincs pontszám"))
                .accessibilityHint("Megnyitja, miből áll a pontszám")

                VStack(alignment: .leading, spacing: 12) {
                    energy("Evett", maThousands(model.eaten), model.kcalGoal > 0 ? "/ \(maThousands(model.kcalGoal)) kcal" : "kcal", CK.gold,
                           share: model.kcalGoal > 0 ? Double(model.eaten) / Double(model.kcalGoal) : nil)
                    energy("Égetett", model.burned.map(maThousands) ?? "–", "kcal", CK.amber, share: nil)
                    energy(model.burned == nil ? "Evett energia" : "Nettó", maThousands(net), "kcal", CK.ink, share: nil)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // the scale shows as soon as either side has a number (shipped rule, owner 2026-12-08)
            if model.burned != nil || model.eaten > 0 { CKNetScale(net: Double(net)) }
            Text(sentence).ckBody().fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button { onAdd(Int(model.nowHour ?? 12)) } label: { Label("Étkezés rögzítése", systemImage: "plus") }
                    .buttonStyle(CKPrimaryButtonStyle())
                Button { onOpen(.search) } label: { Label("Keresés", systemImage: "magnifyingglass") }
                    .buttonStyle(CKSecondaryButtonStyle())
                    .accessibilityHint("Receptek, ételek és a kamra egy helyen")
            }
        }
    }

    private var net: Int { model.net ?? model.eaten - (model.burned ?? 0) }

    private var sentence: AttributedString {
        if model.locked {
            if model.isToday {
                var s = AttributedString("Rögzíts még ")
                var k = AttributedString("\(model.kcalToUnlock) kcal")
                k.foregroundColor = CK.ink
                k.font = .subheadline.weight(.semibold)
                s.append(k)
                s.append(AttributedString("-t a mai pontszámhoz."))
                return s
            }
            return AttributedString("Kevés rögzítés ezen a napon.")
        }
        if model.score != nil { return AttributedString(model.summary) }
        return AttributedString(model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés.")
    }

    private func energy(_ label: String, _ value: String, _ unit: String, _ hue: Color, share: Double?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).ckLabel()
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(value).font(.ckFixed(22, .regular)).foregroundStyle(hue == CK.ink ? CK.ink : hue)
                    .contentTransition(.numericText())
                Text(unit).font(.caption).foregroundStyle(CK.ink3).lineLimit(1).minimumScaleFactor(0.8)
            }
            if let share { CKMeter(value: share, hue: hue, height: 3) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value) \(unit.replacingOccurrences(of: "/ ", with: "a ").replacingOccurrences(of: "kcal", with: "kilokalória"))")
    }

    // MARK: explore — macros

    private var macros: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                CKSectionHead("Makrók")
                Spacer()
                HStack(spacing: 0) {
                    unit("g", grams) { grams = true }
                    unit("%", !grams) { grams = false }
                }
                .padding(3)
                .background(CK.track, in: .capsule)
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Mértékegység")
            }
            HStack(alignment: .top, spacing: 12) {
                macro("Fehérje", model.protein, model.proteinGoal, CK.cyan, kcalPer: 4)
                macro("Szénhidrát", model.carbs, model.carbsGoal, CK.gold, kcalPer: 4)
                macro("Zsír", model.fat, model.fatGoal, CK.rose, kcalPer: 9)
            }
        }
    }

    private func unit(_ t: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(on ? CK.ink : CK.ink3)
                .frame(width: 44, height: 34)
                .background(on ? CK.panelHi : .clear, in: .capsule)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t == "g" ? "gramm" : "százalék")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func macro(_ name: String, _ value: Double, _ goal: Double, _ hue: Color, kcalPer: Double) -> some View {
        let total = model.fat * 9 + model.carbs * 4 + model.protein * 4
        let percent = Int((value * kcalPer / max(total, 1) * 100).rounded())
        return VStack(spacing: 10) {
            CKOrbit(value: goal > 0 ? value / goal : nil, hue: hue, line: 5) {
                VStack(spacing: -1) {
                    Text(grams ? "\(Int(value))" : "\(percent)").font(.ckFixed(22, .regular)).foregroundStyle(CK.ink)
                        .contentTransition(.numericText())
                    Text(grams ? "g" : "%").font(.caption2).foregroundStyle(CK.ink3)
                }
            }
            .frame(width: 92, height: 92)
            VStack(spacing: 2) {
                Text(name).font(.subheadline.weight(.medium)).foregroundStyle(hue).lineLimit(1).minimumScaleFactor(0.8)
                Text("cél \(Int(goal)) g").font(.caption).foregroundStyle(CK.ink3)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(Int(value)) gramm, a cél \(Int(goal)) gramm, az energia \(percent) százaléka")
    }

    // MARK: explore — quality and glucose words

    private var signals: some View {
        HStack(alignment: .top, spacing: CK.gap) {
            signal("Minőség", model.locked ? nil : model.qualityWord.map(kajaSentence),
                   "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező", model.qualityFraction, CK.mint)
            signal("Vércukorhatás", model.locked ? nil : model.glucoseWord.map(kajaSentence),
                   model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                   max(0.05, 1 - Double(model.spikes) / 3), model.spikes == 0 ? CK.mint : CK.amber)
        }
    }

    private func signal(_ title: String, _ value: String?, _ sub: String, _ fraction: Double, _ hue: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).ckLabel()
            if let value {
                Text(value).font(.ckDisplay(22, .regular, relativeTo: .title3)).foregroundStyle(CK.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                CKTicks(count: 18, filled: Int((fraction * 18).rounded()), hue: hue).frame(height: 14)
                Text(sub).font(.footnote).foregroundStyle(CK.ink3).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("–").font(.ckDisplay(22, .regular, relativeTo: .title3)).foregroundStyle(CK.ink3)
                Text(model.locked ? "zárva" : "nincs adat").font(.footnote).foregroundStyle(CK.ink3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .ckPanel()
        .accessibilityElement(children: .combine)
    }

    // MARK: explore — the day's estimated glucose curve (the shipped curve)

    private var glucose: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                CKSectionHead("Vércukorhatás a nap során")
                CKChip("becsült")
            }
            VStack(alignment: .leading, spacing: 12) {
                KVGlucoseCurve(meals: model.meals, from: 6, to: 23, now: model.nowHour ?? 23, onMeal: onMeal)
                    .frame(height: 120)
                HStack(spacing: 14) {
                    legend(VKHue.kaja.strong, "szépen simít")
                    legend(VK.terheles2, "szelídebb domb")
                    legend(VK.terheles, "megdobja")
                }
            }
            .padding(16)
            .ckPanel()
        }
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption2).foregroundStyle(CK.ink3) }
    }

    // MARK: explore — goals

    private var goals: some View {
        let (met, of) = model.goalsMet
        return VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("Célok", detail: "\(met) / \(of) teljesült") { onOpen(.goals) }
            Button { onOpen(.goals) } label: {
                VStack(alignment: .leading, spacing: 18) {
                    goalGroup("Energia és makrók", model.goalsEnergy)
                    goalGroup("Érd el", Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                    goalGroup("Ne lépd túl", model.goalsLimit)
                }
                .padding(16)
                .ckPanel()
            }
            .buttonStyle(CKPressStyle())
            .accessibilityHint("Megnyitja a célok oldalát")
        }
    }

    @ViewBuilder private func goalGroup(_ title: String, _ list: [KVGoal], more: Int = 0) -> some View {
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title).ckLabel()
                    Spacer()
                    if more > 0 { Text("+\(more) további cél").font(.caption2).foregroundStyle(CK.ink3) }
                }
                ForEach(list) { CKGoalRow(goal: $0) }
            }
        }
    }

    // MARK: explore — what gave and took points

    private var factors: some View {
        let all = KVFactor.all(model.factors)
        let known = all.filter(\.hasData)
        let rows = everyFactor ? all : Array((known.isEmpty ? all : known).prefix(6))
        return VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("Minőségi tényezők", detail: known.isEmpty ? nil : "\(known.count) számít ma")
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, f in
                    if i > 0 { Rectangle().fill(CK.hairline).frame(height: 1).padding(.leading, 16) }
                    Button { onFactor(f) } label: { CKFactorRow(factor: f) }.buttonStyle(CKPressStyle())
                }
                if all.count > rows.count || everyFactor {
                    Rectangle().fill(CK.hairline).frame(height: 1)
                    Button {
                        withAnimation(CK.motion(CK.component, reduce: reduce)) { everyFactor.toggle() }
                    } label: {
                        Text(everyFactor ? "Kevesebb" : "Mind a \(all.count) tényező")
                            .font(.subheadline.weight(.medium)).foregroundStyle(CK.cyan)
                            .frame(maxWidth: .infinity, minHeight: CK.hit)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .ckPanel()
        }
    }

    // MARK: explore — the day's meals as a path

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("A nap étkezései", detail: model.meals.isEmpty ? nil : "\(model.meals.count) rögzítve")
            VStack(alignment: .leading, spacing: 0) {
                if model.meals.isEmpty {
                    Text(model.isToday ? "Még nem rögzítettél ma. Bármelyik órára beírhatod." : "Erre a napra nincs rögzített étkezés.")
                        .ckBody().padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 6)
                }
                ForEach(Array(model.meals.enumerated()), id: \.element.id) { i, m in
                    Button { onMeal(m.id) } label: {
                        CKMealRow(meal: m, first: i == 0, last: false)
                    }
                    .buttonStyle(CKPressStyle())
                }
                Button {
                    withAnimation(CK.motion(CK.component, reduce: reduce)) { hourPicker.toggle() }
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            if !model.meals.isEmpty {
                                Rectangle().fill(CK.hairline).frame(width: 1.5).frame(maxHeight: .infinity, alignment: .top)
                                    .padding(.bottom, 22)
                            }
                            Image(systemName: "plus").font(.caption.weight(.semibold)).foregroundStyle(CK.cyan)
                                .frame(width: 22, height: 22).background(CK.track, in: .circle)
                        }
                        .frame(width: 50)
                        Text("Rögzítés egy adott órára").font(.subheadline.weight(.medium)).foregroundStyle(CK.cyan)
                        Spacer()
                        Image(systemName: hourPicker ? "chevron.up" : "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(CK.ink3)
                    }
                    .padding(.trailing, 16)
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(hourPicker ? "Elrejti az órákat" : "Megmutatja az órákat")
                if hourPicker {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(6..<23, id: \.self) { h in
                                Button { onAdd(h) } label: {
                                    Text(String(format: "%02d:00", h)).font(.ckFixed(15)).foregroundStyle(CK.ink)
                                        .padding(.horizontal, 14).frame(minHeight: CK.hit)
                                        .background(CK.track, in: .capsule)
                                }
                                .buttonStyle(CKPressStyle())
                                .accessibilityLabel("Étkezés rögzítése \(h) órára")
                            }
                        }
                        .padding(.horizontal, 16).padding(.bottom, 14)
                    }
                    .scrollIndicators(.hidden)
                    .transition(.opacity)
                }
            }
            .ckPanel()
        }
    }

    // MARK: explore — the kitchen: what the food system holds beyond the day

    private var kitchen: some View {
        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("Konyha")
            VStack(spacing: 0) {
                if let menu {
                    door("calendar", "Heti menü", menuLine(menu)) { onWeek(.menu) }
                    if let l = menu.list {
                        let live = l.items.filter { !$0.removed }
                        rule
                        door("cart", "Bevásárlólista", live.isEmpty ? "Még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban") { onWeek(.list) }
                    }
                    rule
                }
                door("book", "Receptek", "Saját receptek, behozás, főzés") { openRoom(RoomEntry(.fuel, tab: "Receptek")) }
                rule
                door("cabinet", "Kamra", "Amit otthon tartasz, pontos adatokkal") { openRoom(RoomEntry(.fuel, tab: "Kamra")) }
                if !HiddenAreas.isHidden(.menu) {
                    rule
                    door("chart.bar", "A hét", "Napok, átlagok, hogyan tartod a tervet") { openRoom(RoomEntry(.fuel, tab: "Hét")) }
                }
                rule
                door("slider.horizontal.3", "Étrend és érzékenységek", "Étrend, étkezési ritmus, allergének, kiegészítők, kímélő nap") {
                    openRoom(RoomEntry(.fuel, tab: "Ma"))
                }
            }
            .ckPanel()
        }
    }

    private var rule: some View { Rectangle().fill(CK.hairline).frame(height: 1).padding(.leading, 58) }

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

    private func door(_ symbol: String, _ title: String, _ line: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.body.weight(.light)).foregroundStyle(CK.gold).frame(width: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.weight(.medium)).foregroundStyle(CK.ink)
                    Text(line).font(.footnote).foregroundStyle(CK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(CK.ink3).accessibilityHidden(true)
            }
            .padding(.horizontal, 16).padding(.vertical, 13)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(CKPressStyle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - parts

/// Net energy on its −1500…+1500 kcal scale: a hairline, a centre mark and one star where the day stands.
private struct CKNetScale: View {
    let net: Double
    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let w = geo.size.width
                let x = (min(max(net, -1500), 1500) + 1500) / 3000 * w
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: [CK.rose.opacity(0.7), CK.amber.opacity(0.7), CK.track, CK.cyan.opacity(0.7), CK.violet.opacity(0.7)],
                                                  startPoint: .leading, endPoint: .trailing))
                        .frame(height: 3)
                    Rectangle().fill(CK.ink3).frame(width: 1, height: 11).offset(x: w / 2)
                    CKStar().fill(CK.ink).frame(width: 16, height: 16)
                        .shadow(color: CK.cyan.opacity(0.7), radius: 6)
                        .offset(x: x - 8)
                }
                .frame(height: 16)
            }
            .frame(height: 16)
            HStack {
                ForEach(["−1500", "−750", "0", "+750", "+1500"], id: \.self) { t in
                    Text(t).font(.ckFixed(10)).foregroundStyle(CK.ink3)
                    if t != "+1500" { Spacer() }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct CKGoalRow: View {
    let goal: KVGoal
    var body: some View {
        let over = goal.kind == .limit && (goal.value ?? 0) > goal.goal
        let fraction = goal.goal > 0 ? min((goal.value ?? 0) / goal.goal, 1) : 0
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(goal.name).font(.subheadline).foregroundStyle(CK.ink)
                if goal.own { Text("saját cél").font(.caption2.weight(.semibold)).foregroundStyle(CK.gold) }
                Spacer()
                if let v = goal.value {
                    Text("\(fmt(v)) / \(fmt(goal.goal)) \(goal.unit)").font(.ckFixed(13)).foregroundStyle(over ? CK.rose : CK.ink2)
                } else {
                    Text("nincs adat").font(.footnote).foregroundStyle(CK.ink3)
                }
            }
            CKMeter(value: goal.value == nil ? 0 : fraction, hue: goal.kind == .limit ? (over ? CK.rose : CK.ink2) : CK.gold, height: 3)
        }
        .accessibilityElement(children: .combine)
    }
    private func fmt(_ v: Double) -> String {
        v < 10 && v != floor(v) ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : String(Int(v.rounded()))
    }
}

private struct CKFactorRow: View {
    let factor: KVFactor
    var body: some View {
        let hue: Color = !factor.hasData ? CK.ink3 : factor.points > 0 ? CK.mint : factor.points < 0 ? CK.rose : CK.ink2
        HStack(spacing: 12) {
            Image(systemName: factor.icon).font(.callout.weight(.light)).foregroundStyle(hue).frame(width: 26)
                .accessibilityHidden(true)
            Text(factor.name).font(.body).foregroundStyle(factor.hasData ? CK.ink : CK.ink2).lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength: 6)
            if factor.hasData {
                CKMeter(value: factor.max > 0 ? min(abs(factor.points) / factor.max, 1) : 0, hue: hue, height: 3).frame(width: 56)
            }
            Text(factor.hasData ? points : "–").font(.ckFixed(15, .medium)).foregroundStyle(hue)
                .frame(minWidth: 34, alignment: .trailing)
                .accessibilityLabel(factor.hasData ? "\(points) pont" : "nincs adat")
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(CK.ink3).accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
    /// Whole points, as in the shipped list.
    private var points: String {
        let v = factor.points.rounded()
        return v > 0 ? "+\(Int(v))" : (v < 0 ? "−\(Int(abs(v)))" : "0")
    }
}

/// One meal on the day's path: its time, a node on the line, the name, the macros as marks and its own score.
private struct CKMealRow: View {
    let meal: KVMeal
    let first: Bool
    let last: Bool
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Rectangle().fill(CK.hairline).frame(width: 1.5).frame(maxHeight: .infinity)
                    .padding(.top, first ? 26 : 0)
                CKNode(.done, hue: CK.gold, size: 11)
            }
            .frame(width: 50)
            .overlay(alignment: .leading) {
                Text(KVModel.time(meal.hour)).font(.ckFixed(11)).foregroundStyle(CK.ink3).padding(.leading, 12).offset(y: -17)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(meal.name).font(.body.weight(.medium)).foregroundStyle(CK.ink).lineLimit(1).minimumScaleFactor(0.8)
                HStack(spacing: 10) {
                    Text("\(meal.kcal) kcal").font(.ckFixed(12)).foregroundStyle(CK.ink2)
                    mark(meal.p, CK.cyan)
                    mark(meal.c, CK.gold)
                    mark(meal.f, CK.rose)
                }
            }
            Spacer(minLength: 6)
            if let s = meal.score {
                Text("\(s)").font(.ckFixed(15, .medium)).foregroundStyle(CK.ink)
                    .frame(width: 36, height: 36)
                    .background { Circle().strokeBorder(CK.gold.opacity(0.55), lineWidth: 1.5) }
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(CK.ink3)
        }
        .padding(.trailing, 16)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(KVModel.time(meal.hour)), \(meal.name), \(meal.kcal) kilokalória, fehérje \(meal.p), szénhidrát \(meal.c), zsír \(meal.f) gramm" + (meal.score.map { ", pontszám \($0)" } ?? ""))
        .accessibilityHint("Megnyitja az étkezést")
    }

    private func mark(_ grams: Int, _ hue: Color) -> some View {
        HStack(spacing: 3) {
            Circle().fill(hue).frame(width: 5, height: 5)
            Text("\(grams)").font(.ckFixed(12)).foregroundStyle(CK.ink2)
        }
    }
}

/// The page before its day is here: the same header and a skeleton of the hero, or the reason with a retry.
struct CKEtelWaiting: View {
    let problem: FoodFetchError?
    let loading: Bool
    let onRetry: () -> Void
    @Environment(\.ckActive) private var active

    private var waiting: Bool { (loading && problem == nil) || ReviewSwitch.holdLoading }

    var body: some View {
        CKPage(tab: .etel, dateLine: CKWeek.shortLine(Date()), active: active, onCompactTap: {}) {
            CKHeader(page: "Étel", dateLine: waiting ? "Töltöm a napot" : CKWeek.dateLine(Date()),
                     days: CKWeek.days(selected: Date()), hue: CK.gold, onCalendar: {}, onPick: { _ in }, onWeek: { _ in },
                     onToday: nil, actions: [])
        } content: {
            VStack(alignment: .leading, spacing: CK.section) {
                if waiting {
                    HStack(spacing: 22) {
                        Circle().strokeBorder(CK.track, lineWidth: 7).frame(width: 148, height: 148)
                        VStack(alignment: .leading, spacing: 16) {
                            ForEach(0..<3, id: \.self) { _ in
                                VStack(alignment: .leading, spacing: 6) { CKBone(width: 54, height: 9); CKBone(width: 120, height: 18) }
                            }
                        }
                    }
                    CKBone(height: 12)
                    HStack(spacing: 12) { ForEach(0..<3, id: \.self) { _ in Circle().strokeBorder(CK.track, lineWidth: 5).frame(maxWidth: .infinity).frame(height: 92) } }
                    VStack(alignment: .leading, spacing: 12) { CKBone(width: 110); CKBone(height: 10); CKBone(height: 10); CKBone(width: 180, height: 10) }
                        .padding(16).frame(maxWidth: .infinity, alignment: .leading).ckPanel()
                } else {
                    CKNotice(.problem,
                             title: problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.",
                             text: problem == .offline ? "Amint lesz kapcsolat, itt látod." : "Próbáld újra egy pillanat múlva.",
                             action: "Újra", onAction: onRetry)
                }
            }
            .padding(.horizontal, CK.margin)
            .padding(.top, 14)
            .accessibilityElement(children: waiting ? .ignore : .contain)
            .accessibilityLabel(waiting ? "Töltöm a napot" : "")
        }
    }
}
