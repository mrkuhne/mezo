import SwiftUI
import BoopCore
import BoopDesign

// ATLAS Rosé (mezo-r36n9.429): the Étel page (in the code still "Kaja") re-composed on `RZPage`. Same model, same
// closures, same sub-pages as before; only the bodies changed. Order: hero (day score, kcal, macros) · Rögzítés ·
// job cards · Étkezések · A nap minősége · Energia és makrók · Célok · Tervezés és keresés.

/// Side by side, or stacked at the accessibility text sizes.
private struct EtelRow<Content: View>: View {
    var spacing: CGFloat = 12
    var alignment: VerticalAlignment = .top
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
                                              : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}

// MARK: - Loading / failed / offline without cache

struct KajaEmptyState: View {
    let problem: FoodFetchError?
    let loading: Bool
    let onClose: () -> Void
    let onRetry: () -> Void
    /// The day he asked for (yyyy-MM-dd), for the header's date line.
    var date: String?
    var onCalendar: () -> Void = {}
    @Environment(\.atlasTabRoot) private var tabRoot
    @Environment(\.openAccount) private var openAccount
    private var waiting: Bool { (loading && problem == nil) || ReviewSwitch.holdLoading }

    private var shown: Date { date.flatMap(AtlasWeek.date) ?? Date() }
    private var header: RZHeaderSpec {
        RZHeaderSpec(title: "Étel", dateLine: AtlasWeek.dateLine(shown), isToday: Calendar.current.isDateInToday(shown),
                     onCalendar: onCalendar, onAccount: openAccount)
    }

    var body: some View {
        RZPage(tone: .etel, header: header) {
            if waiting { skeleton } else { failed }
        }
        .vkPageBar(onBack: tabRoot ? nil : onClose)
    }

    private var failed: some View {
        VStack(spacing: 14) {
            RZMedal(problem == .offline ? "wifi.slash" : "exclamationmark.triangle", size: 52, style: .hue(RZ.watch))
            Text(problem == .offline ? "Nincs net, a nap nincs elmentve." : "Most nem tudom betölteni a napot.")
                .font(.body).foregroundStyle(RZ.ink2).multilineTextAlignment(.center)
            RZIconAction("arrow.clockwise", label: "Újra", action: onRetry)
        }
        .frame(maxWidth: .infinity)
        .rzPane(padding: 24)
    }

    /// The Étel page's own shape: the hero, the doors, the two small tiles, a goals pane.
    private var skeleton: some View {
        VStack(spacing: RZ.Space.xl) {
            VKSkeleton("Töltöm a napot") {
                VStack(spacing: 14) {
                    VKBone(180, height: 180, radius: 90)
                    VKBone(160, height: 22); VKBone(220, height: 11)
                    VKBone(120, height: 40)
                }
                .vkShimmer()
                .frame(maxWidth: .infinity)
            }
            VKSkeleton("") {
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        ForEach(0..<2, id: \.self) { _ in
                            VKSkeletonCard { VStack(alignment: .leading, spacing: 12) { VKBone(80); VKBone(50); VKBone(height: 8) } }
                        }
                    }
                    VKSkeletonCard {
                        VStack(alignment: .leading, spacing: 18) {
                            VKBone(110)
                            ForEach(0..<3, id: \.self) { _ in
                                VStack(spacing: 8) { HStack { VKBone(90); Spacer(); VKBone(100) }; VKBone(height: 5) }
                            }
                        }
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }
}

// MARK: - The page

struct KajaPage: View {
    let model: KVModel
    let stale: Bool
    let onClose: () -> Void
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
    /// „Vissza a mai napra" in the shared header.
    var onToday: () -> Void = {}
    /// Pull-to-refresh.
    var onRefresh: (@MainActor () async -> Void)?
    @State private var grams = true
    @State private var factorsOpen = false
    @Environment(\.atlasTabRoot) private var tabRoot
    @Environment(\.openAccount) private var openAccount
    @Environment(\.openMeal) private var openComposer
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        RZPage(tone: .etel, header: headerSpec, week: weekStrip, refresh: onRefresh) {
            if stale { staleLine }
            hero
            doors
            if !pending.isEmpty { KajaJobCards(cards: pending, online: online, onAction: onCard) }
            timeline
            quality
            energy
            goals
            planning
        }
        .vkPageBar(onBack: tabRoot ? nil : onClose)
    }

    // MARK: header and week

    private var selectedDate: Date { AtlasWeek.date(model.date) ?? Date() }

    private var headerSpec: RZHeaderSpec {
        RZHeaderSpec(title: "Étel", dateLine: AtlasWeek.dateLine(selectedDate), isToday: model.isToday,
                     onCalendar: onCalendar, onToday: onToday, onAccount: openAccount)
    }

    /// The server's own week (Monday first): a ring for a scored day, nothing for an unscored one; a locked day says
    /// so in its spoken text; days after today cannot be opened.
    private var weekStrip: RZWeekStrip? {
        guard !model.week.isEmpty else { return nil }
        let todayKey = AtlasWeek.ymd(Date())
        let days = model.week.enumerated().map { i, d -> RZWeekDay in
            let day = AtlasWeek.date(d.date)
            let note = d.score.map { "pontszám \($0)" } ?? (d.locked ? "zárva" : "nincs pontszám")
            let spoken = (d.date == todayKey ? "Ma, " : "") + (day.map(AtlasWeek.long) ?? d.date) + ", " + note
            let mark: RZWeekDay.Mark = d.score.map { .ring(Double($0) / 100) } ?? .none
            return RZWeekDay(id: d.date, letter: AtlasWeek.letters[i % 7], number: String(Int(d.date.suffix(2)) ?? 0),
                             isToday: d.date == todayKey, isSelected: d.date == model.date,
                             isDisabled: day.map { $0 > Date() } ?? false, mark: mark, accessibility: spoken)
        }
        return RZWeekStrip(days: days, accent: RZTone.etel.accent, onPick: onPick)
    }

    private var staleLine: some View {
        Label("Nincs net · mentett állapot", systemImage: "wifi.slash")
            .font(.caption).foregroundStyle(RZ.ink2)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(RZ.well, in: Capsule())
    }

    // MARK: hero — the day score, the kcal, the three macros

    private var scoreValue: Double? { model.locked ? nil : model.score.map { Double($0) / 100 } }
    private var wordText: String { model.dayWord.map(kajaSentence) ?? (model.locked ? "Még zárva" : "Nincs pontszám") }

    /// The one line under the word, as plain text (spoken form).
    private var captionPlain: String {
        if model.locked {
            return model.isToday ? "Rögzíts még \(model.kcalToUnlock) kcal-t a mai pontszámhoz." : "Kevés rögzítés ezen a napon."
        }
        if model.score != nil { return model.summary }
        return model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés."
    }

    /// The tab and the day strip already say „Étel · ma"; another day keeps only its short date.
    private var eyebrow: String? { model.isToday ? nil : AtlasWeek.long(selectedDate) }

    /// What lifted the day most and what pulled it down — the two chips under the verdict.
    private var topPlus: KVFactor? { model.factors.filter { $0.points > 0 }.max { $0.points < $1.points } }
    private var topMinus: KVFactor? { model.factors.filter { $0.points < 0 }.min { $0.points < $1.points } }
    private var showsChips: Bool { !model.locked && model.score != nil && (topPlus != nil || topMinus != nil) }

    private func factorChip(_ arrow: String, _ name: String, _ color: Color, spoken: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: arrow).font(.caption2.weight(.bold)).accessibilityHidden(true)
            Text(kajaSentence(name)).font(.caption.weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(color.opacity(0.14), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(spoken): \(name)")
    }

    private var factorChips: some View {
        EtelRow(spacing: 8, alignment: .center) {
            if let p = topPlus { factorChip("arrow.up", p.name, RZ.good, spoken: "Legtöbbet ad") }
            if let m = topMinus { factorChip("arrow.down", m.name, RZ.alert, spoken: "Legtöbbet von le") }
        }
        .frame(maxWidth: .infinity)
    }

    private var scoreSpoken: String {
        let head = model.locked ? "zárva" : (model.score.map { "\($0) pont, \(wordText)" } ?? "nincs pontszám")
        return "\(head). \(captionPlain) Evett: \(model.eaten) kilokalória" + (model.kcalGoal > 0 ? ", cél \(model.kcalGoal)." : ".")
    }

    /// The crest: the rose-gold score jewel, the verdict in serif, the one line under it, then the kcal and the three
    /// macros as coins — no pane, it floats on the glass slab.
    private var hero: some View {
        VStack(spacing: 22) {
            Button { onOpen(.score) } label: {
                RZCrest(eyebrow: eyebrow, title: wordText, tagline: showsChips ? nil : captionPlain) {
                    RZGaugeMedal(value: scoreValue, text: model.locked ? "–" : (model.score.map(String.init) ?? "–"),
                                 unit: model.locked ? "zárva" : "pont", hue: VKHue.kaja.strong, hue2: VKHue.kaja.light, size: 180)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(RZPress(scale: 0.985))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Étel-pontszám")
            .accessibilityValue(scoreSpoken)
            .accessibilityHint("Megnyitja, miből áll a pontszám")
            if showsChips { factorChips }
            RZOrnament()
            kcalBlock
            EtelRow(spacing: 10, alignment: .top) {
                macroCoin("Fehérje", model.protein, model.proteinGoal, VK.protein)
                macroCoin("Szénhidrát", model.carbs, model.carbsGoal, VK.carbs)
                macroCoin("Zsír", model.fat, model.fatGoal, VK.fat)
            }
        }
        .padding(.top, 4)
    }

    /// The eaten kcal as the number, a thin meter under it, the goal as a tiny figure at the meter's end.
    private var kcalBlock: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(DayMacro.kcal.art).resizable().scaledToFit().frame(width: 28, height: 28).accessibilityHidden(true)
                Text("\(model.eaten)").font(RZType.number(54)).foregroundStyle(RZ.ink).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            if model.kcalGoal > 0 {
                HStack(spacing: 8) {
                    RZMeter(value: Double(model.eaten) / Double(model.kcalGoal), hue: VKHue.kaja.strong, height: 6)
                    Text("\(model.kcalGoal)").font(.caption2).monospacedDigit().foregroundStyle(RZ.ink3)
                }
                .padding(.horizontal, 24)
            } else {
                Text("kcal").rzLabel(RZ.copperText, tracking: 1.6)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Evett energia")
        .accessibilityValue("\(model.eaten) kilokalória" + (model.kcalGoal > 0 ? ", cél \(model.kcalGoal)" : ""))
    }

    private func macroCoin(_ name: String, _ value: Double, _ goal: Double, _ hue: Color) -> some View {
        VStack(spacing: 6) {
            RZGaugeMedal(value: goal > 0 ? min(1, value / goal) : 0, text: "\(Int(value))", unit: "g", hue: hue, size: 88)
            Text(name).rzLabel(RZ.copperText, tracking: 1.2).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue("\(Int(value)) gramm, cél \(Int(goal)) gramm")
    }

    // MARK: Rögzítés — the global „+" panel's meal doors, here too

    private func stone(_ title: String) -> RZJewelTile.Stone {
        switch title {
        case "Fotó": .cocoa
        case "Recept": .peach
        case "Kamra": .teal
        case "Ital": .copper
        default: .glass
        }
    }

    private var doors: some View {
        VStack(alignment: .leading, spacing: 14) {
            RZSectionHead("Rögzítés")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 3), spacing: 12) {
                ForEach(CaptureSheet.foodChips, id: \.title) { chip in
                    RZJewelTile(CaptureSheet.icon(chip.pick), title: chip.title, stone: stone(chip.title)) {
                        if let start = chip.pick.mealStart { openComposer(start) }
                    }
                    .accessibilityHint("Étkezés rögzítése")
                }
            }
        }
    }

    // MARK: Étkezések — the day's timeline

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 12) {
            RZSectionHead("Étkezések")
            if model.meals.isEmpty && !model.isToday {
                Text("Nincs rögzített étkezés.")
                    .font(.subheadline).foregroundStyle(RZ.ink2).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
            }
            KVDayGrid(model: model, onMeal: onMeal, onAdd: onAdd)
        }
    }

    // MARK: A nap minősége

    private var allFactors: [KVFactor] { KVFactor.all(model.factors) }

    private var factorSummary: String {
        let all = allFactors
        return "↑ \(all.filter { $0.points > 0 }.count) · ↓ \(all.filter { $0.points < 0 }.count)"
    }

    private var quality: some View {
        VStack(alignment: .leading, spacing: 12) {
            RZSectionHead("A nap minősége")
            EtelRow {
                tile(icon: "rosette", title: "Minőség", value: model.locked ? nil : model.qualityWord.map(kajaSentence),
                     spoken: "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező", fraction: model.qualityFraction)
                tile(icon: "waveform.path.ecg", title: "Vércukorhatás", value: model.locked ? nil : model.glucoseWord.map(kajaSentence),
                     spoken: model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                     fraction: max(0.05, 1 - Double(model.spikes) / 3))
            }
            if !model.meals.isEmpty { glucoseCard }
            RZDisclosure("Minőségi tényezők", summary: factorSummary, symbol: "checklist", open: $factorsOpen) {
                VStack(spacing: 8) {
                    ForEach(allFactors) { f in
                        Button { onFactor(f) } label: { KVFactorRow(factor: f) }.buttonStyle(RZPress(scale: 0.985))
                    }
                }
            }
        }
    }

    private func tile(icon: String, title: String, value: String?, spoken: String, fraction: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                RZMedal(icon, size: 30, style: .pearl)
                Text(title).font(RZType.rowTitle).foregroundStyle(RZ.ink).lineLimit(2)
            }
            if let value {
                Text(value).font(RZType.number(24)).foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.7)
                RZMeter(value: fraction, hue: VKHue.kaja.strong)
            } else {
                Text("–").font(RZType.number(24)).foregroundStyle(RZ.ink3)
                Text(model.locked ? "zárva" : "nincs adat").font(.footnote).foregroundStyle(RZ.ink3)
            }
        }
        .rzPane(padding: 14)
        .accessibilityElement(children: .combine)
        .accessibilityValue(value == nil ? "" : spoken)
    }

    private var glucoseCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                RZMedal("waveform.path.ecg", size: 30, style: .pearl)
                Text("Vércukorhatás").font(RZType.rowTitle).foregroundStyle(RZ.ink).lineLimit(2)
                Spacer(minLength: 6)
                RZTag("becsült", color: RZ.ink3)
            }
            KVGlucoseCurve(meals: model.meals, from: 6, to: 23, now: model.nowHour ?? 23, onMeal: onMeal)
                .frame(height: 120)
            EtelRow(spacing: 14, alignment: .center) {
                legend(VKHue.kaja.strong, "szépen simít")
                legend(VK.terheles2, "szelídebb domb")
                legend(VK.terheles, "megdobja")
            }
        }
        .rzPane()
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption2).foregroundStyle(RZ.ink3) }
    }

    // MARK: Energia és makrók

    private var energy: some View {
        VStack(alignment: .leading, spacing: 12) {
            RZSectionHead("Energia és makrók")
            macroCard
            netCard
        }
    }

    private var macroCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Spacer()
                HStack(spacing: 6) {
                    RZChip("g", on: grams) { grams = true }.accessibilityLabel("Gramm")
                    RZChip("%", on: !grams) { grams = false }.accessibilityLabel("Százalék")
                }
            }
            EtelRow(spacing: 14) {
                macroCol(model.fat, model.fatGoal, .fat, kcalPer: 9)
                macroCol(model.carbs, model.carbsGoal, .carbs, kcalPer: 4)
                macroCol(model.protein, model.proteinGoal, .protein, kcalPer: 4)
            }
        }
        .rzPane()
    }

    private func macroCol(_ v: Double, _ goal: Double, _ macro: DayMacro, kcalPer: Double) -> some View {
        let hue = macro.hue
        let total = model.fat * 9 + model.carbs * 4 + model.protein * 4
        let name = macro.word.prefix(1).uppercased() + macro.word.dropFirst()
        let shown = grams ? "\(Int(v)) g" : "\(Int((v * kcalPer / max(total, 1) * 100).rounded())) %"
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                VKMacroIcon(macro: macro, size: 18)
                Text(name).font(.subheadline.weight(.medium)).foregroundStyle(hue)
            }
            Text(shown).font(RZType.number(22)).monospacedDigit().foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.8)
            RZMeter(value: goal > 0 ? v / goal : 0, hue: hue)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue("\(shown), cél \(Int(goal)) gramm")
    }

    private var netCard: some View {
        let net = model.net ?? model.eaten - (model.burned ?? 0)
        return VStack(alignment: .leading, spacing: 16) {
            EtelRow(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(net)").font(RZType.number(34)).monospacedDigit().foregroundStyle(RZ.ink)
                        Text("kcal").font(.footnote.weight(.medium)).foregroundStyle(RZ.ink3)
                    }
                    if model.burned != nil { Text("Nettó").rzLabel(RZ.copperText, tracking: 1.4) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(model.burned == nil ? "Evett energia, nincs mozgásadat" : "Nettó energia")
                .accessibilityValue("\(net) kilokalória")
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 14) {
                    netLabel(burnedEnergyArt, model.burned.map(String.init) ?? "–", "Égetett")
                    netLabel(DayMacro.kcal.art, "\(model.eaten)", "Evett")
                }
            }
            // The scale shows as soon as either side has a number: a morning with no movement yet still places what
            // was eaten on it, and a day with only movement places the burn (owner 2026-12-08).
            if model.burned != nil || model.eaten > 0 { KVNetScale(net: Double(net)) }
        }
        .rzPane()
    }

    /// Burned is the bolt, eaten the kcal flame: the same drawn icons as everywhere else (owner 2026-12-08).
    private func netLabel(_ art: String, _ v: String, _ t: String) -> some View {
        HStack(spacing: 4) {
            Image(art).resizable().scaledToFit().frame(width: 20, height: 20).accessibilityHidden(true)
            Text(v).font(.headline).monospacedDigit().foregroundStyle(RZ.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t)
        .accessibilityValue(v == "–" ? "nincs adat" : "\(v) kilokalória")
    }

    // MARK: Célok

    private var goals: some View {
        let (met, of) = model.goalsMet
        return VStack(alignment: .leading, spacing: 12) {
            RZSectionHead("Célok")
            Button { onOpen(.goals) } label: {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        RZMedal("target", size: 30, style: .pearl)
                        Spacer(minLength: 6)
                        RZTag("\(met) / \(of)", color: RZ.copperText).accessibilityLabel("\(met) / \(of) cél teljesült")
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                            .frame(width: 30, height: 30).background(RZ.well, in: Circle()).accessibilityHidden(true)
                    }
                    goalGroup("Energia és makrók", model.goalsEnergy)
                    goalGroup("Érd el", Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                    goalGroup("Ne lépd túl", model.goalsLimit)
                }
                .rzPane()
            }
            .buttonStyle(RZPress(scale: 0.99))
            .accessibilityHint("Megnyitja a célokat")
        }
    }

    private func goalGroup(_ title: String, _ goals: [KVGoal], more: Int = 0) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title.uppercased()).rzLabel()
                Spacer()
                if more > 0 { Text("+\(more)").font(.caption2).foregroundStyle(RZ.ink3) }
            }
            ForEach(goals) { g in KVGoalBar(goal: g, compact: true) }
        }
    }

    // MARK: Tervezés és keresés

    private var planning: some View {
        VStack(alignment: .leading, spacing: 14) {
            RZSectionHead("Tervezés és keresés")
            RZPhotoCard(photo: .etel, title: "Receptek, ételek, kamra",
                        button: "Keresés", buttonSymbol: "magnifyingglass", height: 200) { onOpen(.search) }
            if let menu { EtelWeekRows(menu: menu, onOpen: onWeek) }
        }
    }
}

/// The weekly menu and the shopping list as pearl rows (only with a running Rutin and the area visible).
private struct EtelWeekRows: View {
    let menu: EvadMenuStore
    let onOpen: (KajaRoot.Week) -> Void

    var body: some View {
        VStack(spacing: 12) {
            RZPillRow(symbol: "calendar", title: "Heti menü", detail: menuLine, action: { onOpen(.menu) })
            if let l = menu.list {
                let live = l.items.filter { !$0.removed }
                RZPillRow(symbol: "cart", title: "Bevásárlólista",
                          detail: live.isEmpty ? "Még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban",
                          action: { onOpen(.list) })
            }
        }
    }

    private var menuLine: String {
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

// MARK: - The net energy scale

private struct KVNetScale: View {
    let net: Double
    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width
                let x = (min(max(net, -1500), 1500) + 1500) / 3000 * w
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: [VK.worse, VK.terheles, VK.terheles2, RZ.copperLight, VK.fat, VK.alvas],
                                                  startPoint: .leading, endPoint: .trailing))
                        .frame(height: 10)
                    Circle().fill(RZ.groundTop).frame(width: 20, height: 20)
                        .overlay(Circle().strokeBorder(RZ.ink, lineWidth: 3))
                        .offset(x: x - 10)
                }
                .frame(height: 20)
            }
            .frame(height: 20)
            HStack {
                ForEach(["−1500", "0", "+1500"], id: \.self) { t in
                    Text(t).font(.caption2).monospacedDigit().foregroundStyle(RZ.ink3)
                    if t != "+1500" { Spacer() }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Étkezések — the day's meals as capsules, „+" for any hour in one menu

struct KVDayGrid: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    let onAdd: (Int) -> Void
    private let from = 6, to = 23

    var body: some View {
        VStack(spacing: 12) {
            ForEach(model.meals.sorted { $0.hour < $1.hour }) { m in
                RZPillRow(symbol: m.icon, title: m.name, detail: detail(m), action: { onMeal(m.id) }) {
                    VStack(alignment: .trailing, spacing: 3) {
                        RZValue("\(m.kcal)", unit: "kcal")
                        if let s = m.score {
                            HStack(spacing: 3) {
                                Image(systemName: "rosette").font(.caption2).accessibilityHidden(true)
                                Text("\(s)").font(.caption.weight(.semibold)).monospacedDigit()
                            }
                            .foregroundStyle(RZ.copperText)
                        }
                    }
                }
                .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name), \(m.kcal) kilokalória" + (m.score.map { ", pontszám \($0)" } ?? ""))
            }
            hourMenu
        }
    }

    private func detail(_ m: KVMeal) -> String {
        [KVModel.time(m.hour), "F \(m.p) · Sz \(m.c) · Zs \(m.f)"].joined(separator: " · ")
    }

    /// The old hour grid's „+" on every hour: one menu of the hours.
    private var hourMenu: some View {
        Menu {
            ForEach(from..<to, id: \.self) { h in
                Button(String(format: "%02d:00", h)) { onAdd(h) }
                    .accessibilityLabel("Étkezés rögzítése \(h) órára")
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus").font(.subheadline.weight(.bold))
                Text("Adott órára").font(RZType.display(16, .semibold, relativeTo: .subheadline))
            }
            .foregroundStyle(RZ.copperText)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Capsule().fill(RZ.well))
            .overlay(Capsule().strokeBorder(RZ.copper.opacity(0.35), lineWidth: 1))
            .contentShape(Capsule())
        }
        .accessibilityLabel("Étkezés rögzítése egy megadott órára")
    }
}
