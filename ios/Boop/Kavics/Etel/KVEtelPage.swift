import SwiftUI
import BoopCore
import BoopDesign

/// **Étel** in the Kavics look (`mezo-r36n9.435`, spec `docs/superpowers/research/atlas-kavics/01-design-rendszer.md` §6,
/// page brief „Hogyan táplálkozom?”): a pure renderer fed by the closures and models `KajaRoot` already builds for the
/// old `KajaPage`. Glance: the day's score, the energy and the three macros. Explore: the capture doors, the day's
/// meals, quality, goals and energy, the week (Rutin), the search door. Deep: the glucose line and the quality factors.
struct KVEtelPage: View {
    /// nil while the day is loading, failed, or held for review.
    let model: KVModel?
    /// The shown day, `yyyy-MM-dd`.
    let day: String
    let today: String
    var stale = false
    var waiting = false
    var problem: FoodFetchError? = nil
    var pending: [PendingDraft] = []
    var online = true
    /// nil = no running Rutin, so there is no weekly menu.
    var menu: EvadMenuStore? = nil
    /// nil = back to today.
    let onPickDay: (String?) -> Void
    let onCalendar: () -> Void
    let onScore: (KVEtelScoreTab) -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onSearch: (KajaSearchPage.Mode) -> Void
    let onCapture: (MealStart.Entrance) -> Void
    let onAdd: (Int) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    var onWeek: (KajaRoot.Week) -> Void = { _ in }
    let onRetry: () -> Void
    let onRefresh: () async -> Void

    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var weekMemo: [String: KajaDay.WeekDay] = [:]
    @State private var discarding: PendingDraft?
    @State private var showGlucose = KVEtelPage.reviewOpen
    @State private var showFactors = KVEtelPage.reviewOpen

    private static var reviewOpen: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "kvOpen")
        #else
        false
        #endif
    }

    private var isToday: Bool { day == today }
    private var big: Bool { type.isAccessibilitySize }

    // MARK: Frame

    var body: some View {
        let date = KVDates.date(day) ?? .now
        KVPage(head: KVHead(tab: .etel, dateTitle: KVDates.title(date), dateShort: KVDates.short(date),
                            isToday: isToday, week: strip),
               onPickDay: { ymd in onPickDay(ymd == today ? nil : ymd) },
               onWeek: { delta in
                   let to = KVDates.shift(day, weeks: delta, today: today)
                   onPickDay(to == today ? nil : to)
               },
               onCalendar: onCalendar, onToday: { onPickDay(nil) }) {
            VStack(alignment: .leading, spacing: 0) {
                if let model {
                    loaded(model)
                } else if waiting {
                    skeleton
                } else {
                    failed
                }
            }
            .padding(.top, KV.s8)
        }
        .refreshable { await onRefresh() }
        .confirmationDialog("Biztosan elveted? A kártya és a fotó véglegesen törlődik.",
                            isPresented: Binding(get: { discarding != nil }, set: { if !$0 { discarding = nil } }),
                            titleVisibility: .visible) {
            Button("Elvetem", role: .destructive) { if let c = discarding { onCard(.discard, c) }; discarding = nil }
            Button("Mégsem", role: .cancel) { discarding = nil }
        }
        .onChange(of: model?.week, initial: true) { _, week in
            for d in week ?? [] { weekMemo[d.date] = d }
        }
    }

    /// The week strip: the day's food score as a ring where the server sent one.
    private var strip: [KVWeekDay] {
        KVDates.week(selected: day, today: today,
                     mark: { ymd in
                         if let s = weekMemo[ymd]?.score { return .ring(min(1, max(0, Double(s) / 100))) }
                         return .none
                     },
                     word: { ymd, m in
                         if case .ring = m, let s = weekMemo[ymd]?.score { return "pontszám \(s)" }
                         if weekMemo[ymd]?.locked == true { return "zárva" }
                         return weekMemo[ymd] == nil ? "" : "nincs pontszám"
                     })
    }

    // MARK: States

    private var skeleton: some View {
        func card(_ h: CGFloat, _ lines: Int) -> some View {
            VStack(alignment: .leading, spacing: 12) {
                KVBone(height: 11).frame(maxWidth: 120, alignment: .leading)
                ForEach(0..<lines, id: \.self) { _ in KVBone() }
                Spacer(minLength: 0)
            }
            .padding(KV.s20)
            .frame(maxWidth: .infinity, minHeight: h, alignment: .topLeading)
            .kvFlat(radius: KV.rCard, tint: KV.well.opacity(0.5))
        }
        return VStack(alignment: .leading, spacing: KV.s16) {
            card(210, 3)
            HStack(spacing: KV.s12) { ForEach(0..<3, id: \.self) { _ in card(96, 1) } }
            card(150, 2)
            card(170, 3)
        }
        .padding(.horizontal, KV.margin)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a napot.")
    }

    private var failed: some View {
        KVEmpty(title: problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.",
                text: "Próbáld újra, vagy húzd le a lapot.",
                symbol: problem == .offline ? "wifi.slash" : "exclamationmark.triangle", hue: .honey,
                actionTitle: "Újra", action: onRetry)
            .padding(.horizontal, KV.margin)
    }

    // MARK: The loaded day

    private enum Block: Hashable { case doors, meals, quality, goals, week, search, deep }

    private func blocks(_ m: KVModel) -> [Block] {
        [.doors, .meals, .quality, .goals] + (menu != nil ? [.week] : []) + [.search, .deep]
    }

    @ViewBuilder private func loaded(_ m: KVModel) -> some View {
        if stale {
            KVNotice(text: "Nincs net — a legutóbb mentett állapot")
                .padding(.horizontal, KV.margin).padding(.bottom, KV.s12)
        }
        hero(m).padding(.horizontal, KV.margin).kvArrive(0)
        macros(m).padding(.horizontal, KV.margin).padding(.top, KV.s12).kvArrive(1)
        ForEach(Array(blocks(m).enumerated()), id: \.offset) { i, b in
            let n = i + 1
            VStack(alignment: .leading, spacing: 0) {
                switch b {
                case .doors: doors(m, n)
                case .meals: meals(m, n)
                case .quality: quality(m, n)
                case .goals: goals(m, n)
                case .week: weekBlock(n)
                case .search: search(n)
                case .deep: deep(m, n)
                }
            }
            .kvArrive(i + 2)
        }
    }

    // MARK: Hero

    private func hero(_ m: KVModel) -> some View {
        let over = m.kcalGoal > 0 && m.eaten > m.kcalGoal
        return KVCardButton(tint: KVHue.honey.tint, action: { onScore(.points) }) {
            VStack(alignment: .leading, spacing: KV.s16) {
                HStack(alignment: .top, spacing: KV.s12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(m.isToday ? "Mai pontszám" : "A nap pontszáma").kvLabel(KVHue.honey.ink)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(m.locked ? "–" : (m.score.map(String.init) ?? "–")).font(KVType.numXL).foregroundStyle(KV.ink)
                                .contentTransition(.numericText())
                                .animation(KVMotion.pick(KVMotion.settle, reduce: reduceMotion), value: m.score)
                            if !m.locked, m.score != nil { Text("pont").font(KVType.callout).foregroundStyle(KV.ink2) }
                        }
                        Text(verdict(m)).font(KVType.bodyStrong).foregroundStyle(KV.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if !big { KVHeroArt(name: "kv-hero-etel", hue: .honey, height: 96).frame(maxWidth: 124) }
                }
                Text(sentence(m)).font(KVType.callout).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                energy(m, over: over)
            }
            .padding(KV.s20)
        }
        .vkZoomSource("etel.score.points", radius: KV.rCard)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(heroSpoken(m, over: over))
        .accessibilityHint("Megnyitja, miből áll a pontszám")
    }

    private func verdict(_ m: KVModel) -> String {
        m.dayWord.map(kajaSentence) ?? (m.locked ? "Még zárva" : "Nincs pontszám")
    }

    /// The one sentence under the score, per state (the old dial's lines).
    private func sentence(_ m: KVModel) -> String {
        if m.locked {
            return m.isToday ? "Rögzíts még \(KVEtelFmt.kcal(m.kcalToUnlock)) kcal-t a mai pontszámhoz."
                             : "Kevés rögzítés ezen a napon."
        }
        if m.score != nil { return m.summary }
        return m.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés."
    }

    @ViewBuilder private func energy(_ m: KVModel, over: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) { energyLine(m); Spacer(minLength: 4); overChip(m, over) }
                VStack(alignment: .leading, spacing: 6) { energyLine(m); overChip(m, over) }
            }
            if m.kcalGoal > 0 {
                KVTrack(value: Double(m.eaten) / Double(m.kcalGoal), hue: over ? .brick : .honey, height: 10)
            }
        }
    }

    private func energyLine(_ m: KVModel) -> some View {
        (Text(KVEtelFmt.kcal(m.eaten)).font(KVType.numM).foregroundStyle(KV.ink)
         + Text(m.kcalGoal > 0 ? " / \(KVEtelFmt.kcal(m.kcalGoal)) kcal" : " kcal").font(KVType.callout).foregroundStyle(KV.ink2))
            .contentTransition(.numericText())
            .animation(KVMotion.pick(KVMotion.component, reduce: reduceMotion), value: m.eaten)
    }

    @ViewBuilder private func overChip(_ m: KVModel, _ over: Bool) -> some View {
        if over { KVChip(text: "\(KVEtelFmt.kcal(m.eaten - m.kcalGoal)) kcal-lal a kereten túl", hue: .brick) }
    }

    private func heroSpoken(_ m: KVModel, over: Bool) -> String {
        var parts = [m.isToday ? "Mai pontszám" : "A nap pontszáma"]
        if !m.locked, let s = m.score { parts.append("\(s) pont") }
        parts.append(verdict(m))
        parts.append(sentence(m))
        parts.append("Energia: \(m.eaten)" + (m.kcalGoal > 0 ? " a \(m.kcalGoal) kilokalóriából" : " kilokalória"))
        if over { parts.append("a kereten túl") }
        return parts.joined(separator: ". ")
    }

    // MARK: Macros

    private func macros(_ m: KVModel) -> some View {
        let total = m.fat * 9 + m.carbs * 4 + m.protein * 4
        func tile(_ name: String, _ v: Double, _ goal: Double, _ hue: KVHue, _ per: Double) -> some View {
            let pct = Int((v * per / max(total, 1) * 100).rounded())
            return VStack(alignment: .leading, spacing: 6) {
                Text(name).kvLabel(hue.ink).lineLimit(1).minimumScaleFactor(0.7)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(KVEtelFmt.amount(v)).font(KVType.numM).foregroundStyle(KV.ink)
                        .contentTransition(.numericText())
                    Text("g").font(KVType.caption).foregroundStyle(KV.ink2)
                }
                KVTrack(value: goal > 0 ? v / goal : nil, hue: hue, height: 6)
                Text(goal > 0 ? "cél \(KVEtelFmt.amount(goal)) g · \(pct) %" : "\(pct) %")
                    .font(KVType.caption).foregroundStyle(KV.ink2).lineLimit(1).minimumScaleFactor(0.75)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .kvFlat(tint: hue.tint)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(name): \(KVEtelFmt.amount(v)) gramm" + (goal > 0 ? ", a célod \(KVEtelFmt.amount(goal)) gramm" : "")
                                + ", az energia \(pct) százaléka")
        }
        return Group {
            if big {
                VStack(spacing: KV.s8) {
                    tile("Fehérje", m.protein, m.proteinGoal, .clay, 4)
                    tile("Szénhidrát", m.carbs, m.carbsGoal, .honey, 4)
                    tile("Zsír", m.fat, m.fatGoal, .mist, 9)
                }
            } else {
                HStack(spacing: KV.s8) {
                    tile("Fehérje", m.protein, m.proteinGoal, .clay, 4)
                    tile("Szénhidrát", m.carbs, m.carbsGoal, .honey, 4)
                    tile("Zsír", m.fat, m.fatGoal, .mist, 9)
                }
            }
        }
    }

    // MARK: 01 · Rögzítés

    private let doorList: [(String, String, String, MealStart.Entrance)] = [
        ("Fotó", "camera", "Étkezés rögzítése fotóval", .photo),
        ("Szöveg", "pencil.line", "Étkezés rögzítése szöveggel", .text),
        ("Vonalkód", "barcode.viewfinder", "Étkezés rögzítése vonalkóddal", .barcode),
        ("Recept", "book.closed", "Étkezés rögzítése recepttel", .recipe),
        ("Kamra", "cabinet", "Étkezés rögzítése a kamrából", .pantry),
        ("Ital", "cup.and.saucer", "Ital rögzítése", .drink),
    ]

    @ViewBuilder private func doors(_ m: KVModel, _ n: Int) -> some View {
        KVSectionLabel(index: n, title: "Rögzítés", hue: .honey)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: KV.s12), count: big ? 2 : 3), spacing: KV.s12) {
            ForEach(doorList, id: \.0) { d in
                KVEtelDoor(title: d.0, symbol: d.1, hint: d.2) { onCapture(d.3) }
            }
        }
        .padding(.horizontal, KV.margin)
        if !pending.isEmpty {
            VStack(spacing: KV.s12) {
                ForEach(pending) { card in
                    KVEtelJobRow(card: card, online: online, onAction: { action in
                        if action == .discard { discarding = card } else { onCard(action, card) }
                    })
                }
            }
            .padding(.horizontal, KV.margin).padding(.top, KV.s16)
        }
    }

    // MARK: 02 · A mai étkezések

    @ViewBuilder private func meals(_ m: KVModel, _ n: Int) -> some View {
        KVSectionLabel(index: n, title: m.isToday ? "A mai étkezések" : "A nap étkezései", hue: .honey) {
            let top = m.nowHour.map { max(6, min(22, Int($0))) } ?? 22
            Menu {
                ForEach(6...top, id: \.self) { h in
                    Button(String(format: "%02d:00", h)) { onAdd(h) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text("Másik időre").font(KVType.callout)
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(KVHue.honey.ink).frame(minHeight: 44).contentShape(.rect)
            }
            .accessibilityLabel("Étkezés rögzítése másik időpontra")
            .accessibilityHint("Órát választasz, és megnyílik a rögzítés.")
        }
        if m.meals.isEmpty {
            VStack(spacing: KV.s12) {
                KVHeroArt(name: "kv-ures", hue: .honey, height: 84).frame(maxWidth: .infinity)
                KVEmpty(title: m.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzített étkezés.",
                        text: m.isToday ? "A fenti csempék bármelyikével elkezdheted, vagy válassz másik időpontot."
                                        : "Ha mégis volt, a „Másik időre” menüvel pótolhatod.",
                        hue: .honey, actionTitle: "Rögzítek valamit") { m.isToday ? onCapture(.pick) : onAdd(12) }
            }
            .padding(.horizontal, KV.margin)
        } else {
            let food = m.meals.filter { $0.icon != "mug.fill" }
            let drinks = m.meals.filter { $0.icon == "mug.fill" }
            VStack(spacing: KV.s12) {
                ForEach(food) { meal in mealRow(meal) }
                if !drinks.isEmpty {
                    Text("Italok").kvLabel().frame(maxWidth: .infinity, alignment: .leading).padding(.top, KV.s8)
                    ForEach(drinks) { meal in mealRow(meal) }
                }
            }
            .padding(.horizontal, KV.margin)
        }
    }

    private func mealRow(_ meal: KVMeal) -> some View {
        Button { onMeal(meal.id) } label: {
            HStack(spacing: 12) {
                Text(KVModel.time(meal.hour)).font(KVType.numS).foregroundStyle(KV.ink2).frame(width: 50, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    Text(meal.name).font(KVType.bodyStrong).foregroundStyle(KV.ink).lineLimit(2).multilineTextAlignment(.leading)
                    Text("\(KVEtelFmt.kcal(meal.kcal)) kcal · \(meal.p) g fehérje").font(KVType.caption).foregroundStyle(KV.ink2)
                    Text("\(meal.c) g szénhidrát · \(meal.f) g zsír").font(KVType.caption).foregroundStyle(KV.ink3)
                }
                Spacer(minLength: 4)
                if let s = meal.score { KVEtelScoreMark(score: s) }
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(KV.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, KV.s16).padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .kvRaised(radius: KV.rTile, lift: 0.7)
            .contentShape(RoundedRectangle(cornerRadius: KV.rTile, style: .continuous))
        }
        .buttonStyle(.kvPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(KVModel.time(meal.hour)), \(meal.name), \(meal.kcal) kilokalória" + (meal.score.map { ", pontszám \($0)" } ?? ""))
        .accessibilityHint("Megnyitja az étkezést")
    }

    // MARK: 03 · Minőség

    @ViewBuilder private func quality(_ m: KVModel, _ n: Int) -> some View {
        KVSectionLabel(index: n, title: "Minőség", hue: .honey)
        let q = m.locked ? nil : m.qualityWord.map(kajaSentence)
        let g = m.locked ? nil : m.glucoseWord.map(kajaSentence)
        let pos = m.factors.filter { $0.points > 0 }.count
        let cards = Group {
            qualityTile(title: "Minőség", symbol: "rosette", value: q,
                        sub: "\(pos) pozitív tényező", fraction: m.qualityFraction, locked: m.locked, tab: .points)
            qualityTile(title: "Vércukorhatás", symbol: "waveform.path.ecg", value: g,
                        sub: m.spikes == 0 ? "nem volt nagy kiugrás" : "\(m.spikes) várható kiugrás",
                        fraction: max(0.05, 1 - Double(m.spikes) / 3), locked: m.locked, tab: .glucose)
        }
        Group {
            if big { VStack(spacing: KV.s12) { cards } } else { HStack(alignment: .top, spacing: KV.s12) { cards } }
        }
        .padding(.horizontal, KV.margin)
    }

    private func qualityTile(title: String, symbol: String, value: String?, sub: String, fraction: Double,
                             locked: Bool, tab: KVEtelScoreTab) -> some View {
        Button { onScore(tab) } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: symbol).font(.system(size: 15, weight: .light)).foregroundStyle(KVHue.honey.ink)
                    Text(title).font(KVType.callout).foregroundStyle(KV.ink2)
                }
                Text(value ?? "–").font(KVType.headline).foregroundStyle(value == nil ? KV.ink3 : KV.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                if value != nil { KVTrack(value: fraction, hue: .honey, height: 7) }
                Text(value == nil ? (locked ? "zárva" : "nincs adat") : sub)
                    .font(KVType.caption).foregroundStyle(KV.ink2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(KV.s16)
            .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
            .kvRaised(radius: KV.rTile, lift: 0.7)
            .contentShape(RoundedRectangle(cornerRadius: KV.rTile, style: .continuous))
        }
        .buttonStyle(.kvPress)
        .vkZoomSource("etel.score.\(tab.rawValue)", radius: KV.rTile)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(value ?? (locked ? "zárva" : "nincs adat")). \(value == nil ? "" : sub)")
        .accessibilityHint("Megnyitja a pontszám részleteit")
    }

    // MARK: 04 · Célok és energia

    @ViewBuilder private func goals(_ m: KVModel, _ n: Int) -> some View {
        KVSectionLabel(index: n, title: "Célok és energia", hue: .honey)
        VStack(spacing: KV.s12) {
            goalsCard(m)
            netCard(m)
        }
        .padding(.horizontal, KV.margin)
    }

    private func goalsCard(_ m: KVModel) -> some View {
        let (met, of) = m.goalsMet
        let target = Array(m.goalsTarget.prefix(3))
        let more = m.goalsTarget.count - target.count
        return KVCardButton(action: { onOpen(.goals) }) {
            VStack(alignment: .leading, spacing: KV.s16) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Célok").font(KVType.headline).foregroundStyle(KV.ink)
                    Spacer(minLength: 8)
                    if of > 0 {
                        Text("\(met) / \(of) teljesült").font(KVType.callout).foregroundStyle(KVHue.honey.ink)
                    }
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(KV.ink3)
                        .accessibilityHidden(true)
                }
                if !target.isEmpty {
                    VStack(alignment: .leading, spacing: KV.s12) {
                        Text("Érd el").kvLabel()
                        ForEach(target) { goalLine($0) }
                        if more > 0 { Text("+\(more) további cél").font(KVType.caption).foregroundStyle(KV.ink3) }
                    }
                }
                if !m.goalsLimit.isEmpty {
                    VStack(alignment: .leading, spacing: KV.s12) {
                        Text("Ne lépd túl").kvLabel()
                        ForEach(m.goalsLimit) { goalLine($0) }
                    }
                }
            }
            .padding(KV.s20)
        }
        .accessibilityHint("Megnyitja a célokat")
    }

    private func goalLine(_ g: KVGoal) -> some View {
        let over = g.kind == .limit && (g.value ?? 0) > g.goal
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(g.name).font(KVType.callout).foregroundStyle(KV.ink).lineLimit(1)
                if g.own { KVChip(text: "saját cél", hue: .honey) }
                Spacer(minLength: 6)
                Text(g.value.map { "\(KVEtelFmt.amount($0)) / \(KVEtelFmt.amount(g.goal)) \(g.unit)" } ?? "nincs adat")
                    .font(KVType.caption).monospacedDigit().foregroundStyle(over ? KVHue.brick.ink : KV.ink2)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            KVTrack(value: g.value.map { g.goal > 0 ? $0 / g.goal : 0 }, hue: over ? .brick : .honey, height: 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(g.name + (g.own ? ", saját cél" : "") + ": "
                            + (g.value.map { "\(KVEtelFmt.amount($0)) a \(KVEtelFmt.amount(g.goal)) \(g.unit) célból" } ?? "nincs adat")
                            + (over ? ", túllépted" : ""))
    }

    private func netCard(_ m: KVModel) -> some View {
        let net = m.net ?? m.eaten - (m.burned ?? 0)
        let top = Double(max(m.eaten, m.burned ?? 0, 1))
        return VStack(alignment: .leading, spacing: KV.s12) {
            Text(m.burned == nil ? "Evett energia (nincs mozgásadat)" : "Nettó energia").kvLabel()
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(KVEtelFmt.signed(Double(net)).replacingOccurrences(of: "+", with: "")).font(KVType.numL).foregroundStyle(KV.ink)
                    .contentTransition(.numericText())
                Text("kcal").font(KVType.callout).foregroundStyle(KV.ink2)
            }
            if m.burned != nil || m.eaten > 0 {
                VStack(spacing: 10) {
                    netLane("Evett", m.eaten, Double(m.eaten) / top, .honey)
                    netLane("Égetett", m.burned, m.burned.map { Double($0) / top }, .clay)
                }
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KV.sand.opacity(0.35))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((m.burned == nil ? "Evett energia" : "Nettó energia") + ": \(net) kilokalória. Evett \(m.eaten)"
                            + (m.burned.map { ", égetett \($0)" } ?? ""))
    }

    private func netLane(_ name: String, _ v: Int?, _ f: Double?, _ hue: KVHue) -> some View {
        HStack(spacing: 12) {
            Text(name).font(KVType.callout).foregroundStyle(KV.ink2).frame(width: 64, alignment: .leading)
            KVTrack(value: f, hue: hue, height: 8)
            Text(v.map(KVEtelFmt.kcal) ?? "–").font(KVType.numS).foregroundStyle(KV.ink)
                .frame(minWidth: 52, alignment: .trailing)
        }
    }

    // MARK: 05 · A hetem (Rutin only)

    @ViewBuilder private func weekBlock(_ n: Int) -> some View {
        if let menu {
            KVSectionLabel(index: n, title: "A hetem", hue: .honey)
            VStack(spacing: KV.s12) {
                weekDoor("calendar", "Heti menü", menuLine(menu)) { onWeek(.menu) }
                if let l = menu.list {
                    let live = l.items.filter { !$0.removed }
                    weekDoor("cart", "Bevásárlólista",
                             live.isEmpty ? "Még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban") { onWeek(.list) }
                }
            }
            .padding(.horizontal, KV.margin)
        }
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

    private func weekDoor(_ symbol: String, _ title: String, _ line: String, _ action: @escaping () -> Void) -> some View {
        KVCardButton(radius: KV.rTile, action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 20, weight: .light)).foregroundStyle(KVHue.honey.ink)
                    .frame(width: 40, height: 40).kvFlat(radius: 14, tint: KVHue.honey.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(KVType.bodyStrong).foregroundStyle(KV.ink)
                    Text(line).font(KVType.caption).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(KV.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, KV.s16).padding(.vertical, 14)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: 06 · Keresés

    @ViewBuilder private func search(_ n: Int) -> some View {
        KVSectionLabel(index: n, title: "Keresés", hue: .honey)
        VStack(alignment: .leading, spacing: KV.s12) {
            Button { onSearch(.all) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .regular)).foregroundStyle(KVHue.honey.ink)
                    Text("Keresés receptek, szokásos, kamra között").font(KVType.body).foregroundStyle(KV.ink3)
                        .lineLimit(2).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, KV.s16).padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .kvWell(radius: KV.rControl)
                .contentShape(.rect)
            }
            .buttonStyle(.kvPress)
            .accessibilityLabel("Receptek, ételek, kamra")
            .accessibilityHint("Megnyitja a kereső oldalt")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: KV.s8) { chips }
                VStack(alignment: .leading, spacing: KV.s4) { chips }
            }
        }
        .padding(.horizontal, KV.margin)
    }

    @ViewBuilder private var chips: some View {
        KVChip(text: "Receptek", symbol: "book.closed") { onSearch(.recipes) }
        KVChip(text: "Szokásos", symbol: "arrow.counterclockwise") { onSearch(.usuals) }
        KVChip(text: "Kamra", symbol: "cabinet") { onSearch(.pantry) }
    }

    // MARK: Deep

    @ViewBuilder private func deep(_ m: KVModel, _ n: Int) -> some View {
        KVSectionLabel(index: n, title: "Részletek", hue: .honey)
        VStack(spacing: KV.s8) {
            if !m.meals.isEmpty {
                KVExpander(closedTitle: "A vércukorgörbe", openTitle: "A vércukorgörbe elrejtése", hue: .honey,
                           open: $showGlucose) {
                    VStack(alignment: .leading, spacing: KV.s12) {
                        HStack {
                            Text(m.isToday ? "Vércukorhatás ma" : "Vércukorhatás").font(KVType.bodyStrong).foregroundStyle(KV.ink)
                            Spacer(minLength: 6)
                            KVChip(text: "becsült")
                        }
                        KVEtelGlucoseCurve(meals: m.meals, now: m.nowHour ?? 23, onMeal: onMeal).frame(height: 150)
                        KVEtelGlucoseLegend()
                    }
                    .padding(KV.s16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .kvFlat(radius: KV.rCard, tint: KV.sand.opacity(0.35))
                    .padding(.bottom, KV.s8)
                }
            }
            KVExpander(closedTitle: "Mi alakítja a pontszámot", openTitle: "A tényezők elrejtése", hue: .honey,
                       open: $showFactors) {
                factorList(KVFactor.all(m.factors)).padding(.horizontal, 8).padding(.vertical, 12)
            }
        }
        .padding(.horizontal, KV.margin - 8)
    }

    private func factorList(_ factors: [KVFactor]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(factors.enumerated()), id: \.element.id) { i, f in
                if i > 0 { KVHair().padding(.horizontal, KV.s16) }
                Button { onFactor(f) } label: { factorRow(f) }
                    .buttonStyle(.kvPress)
            }
        }
        .kvRaised(radius: KV.rCard, lift: 0.8)
    }

    private func factorRow(_ f: KVFactor) -> some View {
        let r = f.points.rounded()
        let pts = r > 0 ? "+\(Int(r))" : (r < 0 ? "\u{2212}\(Int(abs(r)))" : "0")
        let tone: KVHue = f.points < 0 ? .brick : .sage
        return HStack(spacing: 12) {
            Image(systemName: UIImage(systemName: f.icon) != nil ? f.icon : "circle.dotted")
                .font(.system(size: 15, weight: .light)).foregroundStyle(KVHue.honey.ink)
                .frame(width: 28).accessibilityHidden(true)
            Text(f.name).font(KVType.body).foregroundStyle(KV.ink).lineLimit(2).multilineTextAlignment(.leading)
            Spacer(minLength: 6)
            if !big {
                KVTrack(value: f.hasData ? (f.max > 0 ? min(abs(f.points) / f.max, 1) : 0) : nil, hue: tone, height: 7)
                    .frame(width: 64)
            }
            Text(f.hasData ? pts : "–").font(KVType.numS).monospacedDigit()
                .foregroundStyle(f.points > 0 ? KVHue.sage.ink : (f.points < 0 ? KVHue.brick.ink : KV.ink3))
                .frame(minWidth: 34, alignment: .trailing)
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(KV.ink3)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, KV.s16).padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .opacity(f.hasData ? 1 : 0.6)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(f.name + ": " + (f.hasData ? pts + " pont" : "nincs adat"))
        .accessibilityHint("Megnyitja a tényezőt")
    }
}
