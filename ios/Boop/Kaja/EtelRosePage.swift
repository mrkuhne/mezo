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
            Text(problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.")
                .font(.body).foregroundStyle(RZ.ink2).multilineTextAlignment(.center)
            RZPillButton("Újra", style: .secondary, fill: false, action: onRetry)
        }
        .frame(maxWidth: .infinity)
        .rzPane(padding: 24)
    }

    /// The Étel page's own shape: the hero, the doors, the two small tiles, a goals pane.
    private var skeleton: some View {
        VStack(spacing: RZ.Space.xl) {
            VKSkeleton("Töltöm a napot") {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 16) {
                        VKBone(124, height: 124, radius: 62)
                        VStack(alignment: .leading, spacing: 10) { VKBone(120, height: 22); VKBone(160, height: 11); VKBone(90, height: 26) }
                    }
                    VKBone(height: 8)
                }
                .vkShimmer()
                .frame(maxWidth: .infinity, alignment: .leading)
                .rzHeroPane()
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
        Label("Nincs net — a legutóbb mentett állapot", systemImage: "wifi.slash")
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

    @ViewBuilder private var caption: some View {
        Group {
            if model.locked, model.isToday {
                (Text("Rögzíts még ") + Text("\(model.kcalToUnlock) kcal").bold().foregroundStyle(RZ.ink)
                 + Text("-t a mai pontszámhoz."))
            } else {
                Text(captionPlain)
            }
        }
        .font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
    }

    private var kcalLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("\(model.eaten)").font(RZType.number(30)).foregroundStyle(RZ.ink).monospacedDigit()
            Text(model.kcalGoal > 0 ? "/ \(model.kcalGoal) kcal" : "kcal").font(.footnote).foregroundStyle(RZ.ink3)
        }
        .lineLimit(1).minimumScaleFactor(0.7)
    }

    private var scoreSpoken: String {
        let head = model.locked ? "zárva" : (model.score.map { "\($0) pont, \(wordText)" } ?? "nincs pontszám")
        return "\(head). \(captionPlain) Evett: \(model.eaten) kilokalória" + (model.kcalGoal > 0 ? ", cél \(model.kcalGoal)." : ".")
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            Button { onOpen(.score) } label: {
                EtelRow(spacing: 16, alignment: .center) {
                    RZGaugeMedal(value: scoreValue, text: model.locked ? "–" : (model.score.map(String.init) ?? "–"),
                                 unit: model.locked ? "zárva" : "pont", hue: VKHue.kaja.strong, hue2: VKHue.kaja.light, size: 124)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(wordText).font(RZType.hero).foregroundStyle(RZ.ink).lineLimit(2).minimumScaleFactor(0.8)
                        caption
                        kcalLine.padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(RZPress(scale: 0.985))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Étel-pontszám")
            .accessibilityValue(scoreSpoken)
            .accessibilityHint("Megnyitja, miből áll a pontszám")
            EtelRow(spacing: 14) {
                macroMeter("Fehérje", model.protein, model.proteinGoal, VK.protein)
                macroMeter("Szénhidrát", model.carbs, model.carbsGoal, VK.carbs)
                macroMeter("Zsír", model.fat, model.fatGoal, VK.fat)
            }
        }
        .rzHeroPane()
    }

    private func macroMeter(_ name: String, _ value: Double, _ goal: Double, _ hue: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(name).font(.caption.weight(.semibold)).foregroundStyle(RZ.ink2).lineLimit(1)
            Text("\(Int(value)) / \(Int(goal)) g").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(RZ.ink)
                .lineLimit(1).minimumScaleFactor(0.8)
            RZMeter(value: goal > 0 ? value / goal : 0, hue: hue)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue("\(Int(value)) gramm, cél \(Int(goal)) gramm")
    }

    // MARK: Rögzítés — the global „+" panel's meal doors, here too

    private var doors: some View {
        VStack(alignment: .leading, spacing: 12) {
            RZSectionHead("Rögzítés")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 1 : 3), spacing: 10) {
                ForEach(CaptureSheet.foodChips, id: \.title) { chip in
                    Button { if let start = chip.pick.mealStart { openComposer(start) } } label: {
                        VStack(spacing: 8) {
                            RZMedal(CaptureSheet.icon(chip.pick), size: 44, style: .pearl)
                            Text(chip.title).font(RZType.rowTitle).foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, minHeight: 72)
                        .rzPane(padding: 10)
                    }
                    .buttonStyle(RZPress(scale: 0.96))
                    .accessibilityLabel(chip.title)
                    .accessibilityHint("Étkezés rögzítése")
                }
            }
        }
    }

    // MARK: Étkezések — the day's timeline

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 12) {
            RZSectionHead("Étkezések")
            if model.meals.isEmpty {
                Text(model.isToday ? "Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod." : "Erre a napra nincs rögzített étkezés.")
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
        return "\(all.filter { $0.points > 0 }.count) pozitív, \(all.filter { $0.points < 0 }.count) negatív"
    }

    private var quality: some View {
        VStack(alignment: .leading, spacing: 12) {
            RZSectionHead("A nap minősége")
            EtelRow {
                tile(icon: "rosette", title: "Minőség", value: model.locked ? nil : model.qualityWord.map(kajaSentence),
                     sub: "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező", fraction: model.qualityFraction)
                tile(icon: "waveform.path.ecg", title: "Vércukorhatás", value: model.locked ? nil : model.glucoseWord.map(kajaSentence),
                     sub: model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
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

    private func tile(icon: String, title: String, value: String?, sub: String, fraction: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                RZMedal(icon, size: 30, style: .pearl)
                Text(title).font(RZType.rowTitle).foregroundStyle(RZ.ink).lineLimit(2)
            }
            if let value {
                Text(value).font(RZType.number(24)).foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.7)
                RZMeter(value: fraction, hue: VKHue.kaja.strong)
                Text(sub).font(.footnote).foregroundStyle(RZ.ink3)
            } else {
                Text("–").font(RZType.number(24)).foregroundStyle(RZ.ink3)
                Text(model.locked ? "zárva" : "nincs adat").font(.footnote).foregroundStyle(RZ.ink3)
            }
        }
        .rzPane(padding: 14)
        .accessibilityElement(children: .combine)
    }

    private var glucoseCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                RZMedal("waveform.path.ecg", size: 30, style: .pearl)
                Text("Vércukorhatás ma").font(RZType.rowTitle).foregroundStyle(RZ.ink).lineLimit(2)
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
                Text("Makrók").font(RZType.title).foregroundStyle(RZ.ink).accessibilityAddTraits(.isHeader)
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
            Text("cél \(Int(goal)) g").font(.caption).foregroundStyle(RZ.ink3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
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
                    Text(model.burned == nil ? "Evett energia (nincs mozgásadat)" : "Nettó energia")
                        .font(.subheadline).foregroundStyle(RZ.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 14) {
                    netLabel(burnedEnergyArt, model.burned.map(String.init) ?? "–", "égetett")
                    netLabel(DayMacro.kcal.art, "\(model.eaten)", "evett")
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
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 4) {
                Image(art).resizable().scaledToFit().frame(width: 18, height: 18).accessibilityHidden(true)
                Text(v).font(.headline).monospacedDigit().foregroundStyle(RZ.ink)
            }
            Text(t).font(.caption).foregroundStyle(RZ.ink3)
        }
        .accessibilityElement(children: .combine)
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
                        Text("Étel-célok").font(RZType.rowTitle).foregroundStyle(RZ.ink)
                        Spacer(minLength: 6)
                        RZTag("\(met) / \(of) teljesült", color: RZ.copperText)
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
                if more > 0 { Text("+\(more) további cél").font(.caption2).foregroundStyle(RZ.ink3) }
            }
            ForEach(goals) { g in KVGoalBar(goal: g, compact: true) }
        }
    }

    // MARK: Tervezés és keresés

    private var planning: some View {
        VStack(alignment: .leading, spacing: 12) {
            RZSectionHead("Tervezés és keresés")
            RZPillRow(symbol: "magnifyingglass", title: "Receptek, ételek, kamra", detail: "Keress, és egy érintéssel rögzítsd",
                      action: { onOpen(.search) })
                .accessibilityHint("Megnyitja a kereső oldalt")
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
                ForEach(["−1500", "−750", "0", "+750", "+1500"], id: \.self) { t in
                    Text(t).font(.caption2).monospacedDigit().foregroundStyle(RZ.ink3)
                    if t != "+1500" { Spacer() }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Étkezések — the full day on the page: hour grid, „+" on every hour, meals as pearl cards

struct KVDayGrid: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    let onAdd: (Int) -> Void
    private let hourHeight: CGFloat = 58
    private let from = 6, to = 23

    var body: some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                ForEach(from..<to, id: \.self) { h in
                    HStack(spacing: 4) {
                        Text(String(format: "%02d:00", h)).font(.caption).monospacedDigit()
                            .foregroundStyle(RZ.ink3).frame(width: 38, alignment: .leading)
                        Button { onAdd(h) } label: {
                            Image(systemName: "plus").font(.caption2.weight(.bold)).foregroundStyle(RZ.copperText)
                                .frame(width: 26, height: 26).background(RZ.well, in: Circle())
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(RZPress())
                        .accessibilityLabel("Étkezés rögzítése \(h) órára")
                        Rectangle().fill(RZ.hairline).frame(height: 1)
                    }
                    .frame(height: hourHeight, alignment: .top)
                }
            }
            if let now = model.nowHour, now >= Double(from), now < Double(to) {
                Rectangle().fill(RZ.teal).frame(height: 1.5)
                    .offset(y: y(now) + 22).padding(.leading, 38)
                    .accessibilityHidden(true)
            }
            ForEach(model.meals) { m in
                Button { onMeal(m.id) } label: { mealCard(m) }.buttonStyle(RZPress(scale: 0.985))
                    .padding(.leading, 88).offset(y: y(m.hour) + 2)
            }
        }
        .rzPane(padding: 12)
    }

    private func y(_ hour: Double) -> CGFloat { CGFloat(min(max(hour, Double(from)), Double(to) - 0.5) - Double(from)) * hourHeight }

    private func mealCard(_ m: KVMeal) -> some View {
        HStack(spacing: 8) {
            RZMedal(m.icon, size: 30, style: .pearl)
            VStack(alignment: .leading, spacing: 2) {
                Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.8)
                HStack(spacing: 5) {
                    VKMacroChip(macro: .kcal, amount: Double(m.kcal), iconSize: 12, font: .caption2.weight(.semibold), capsule: false)
                    VKMacroChip(macro: .protein, amount: Double(m.p), iconSize: 12, font: .caption2.weight(.semibold), capsule: false)
                    VKMacroChip(macro: .carbs, amount: Double(m.c), iconSize: 12, font: .caption2.weight(.semibold), capsule: false)
                    VKMacroChip(macro: .fat, amount: Double(m.f), iconSize: 12, font: .caption2.weight(.semibold), capsule: false)
                }
            }
            Spacer(minLength: 2)
            VKMiniScore(score: m.score, size: 30)
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background {
            // solid under the well, so the hour lines do not run through the card
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(RZ.groundMid)
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(RZ.well)
                RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(RZ.glassEdge, lineWidth: 0.7)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name), \(m.kcal) kilokalória" + (m.score.map { ", pontszám \($0)" } ?? ""))
    }
}
