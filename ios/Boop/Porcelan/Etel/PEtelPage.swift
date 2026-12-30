import SwiftUI
import BoopCore
import BoopDesign

/// **Étel in Porcelán** (experiment mezo-r36n9.438): „how do I eat". The same dumb-view contract as `KajaPage`
/// (`KajaRoot` keeps every store, sheet, destination and the day) — only the face is new:
/// Glance = the shared header, energy with the scene, the three macros and the three readings (score, quality,
/// glucose), each a door to its page;
/// Explore = background captures, the search door, the goals that ask for attention, the factors that gave and took
/// the most, the day's meals on one shelf and the weekly menu (owner, 2026-12-19: a little over two screens; the
/// whole lists, the glucose day and the hours live on their own pages).
struct PEtelPage: View {
    let model: KVModel
    let stale: Bool
    let onClose: () -> Void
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
    var onToday: () -> Void = {}
    /// The doors of what he keeps, under the search (owner, 2026-12-23): his recipes and his pantry; nil = no tile.
    var onRecipes: (() -> Void)? = nil
    var onPantry: (() -> Void)? = nil

    @Environment(\.openAccount) private var openAccount
    @Environment(\.pcTabRoot) private var tabRoot
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCPage(tab: .etel, lean: nil) {
            PCHeader(isToday: model.isToday, day: pcDate(model.date), onCalendar: onCalendar, onSettings: openAccount, onToday: onToday) {
                // pushed as a room (not the tab root) the page keeps a way back
                if !tabRoot { PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: onClose) }
            }
        } content: {
            if stale {
                Label { Text("Nincs net — a legutóbb mentett állapot") } icon: { PCSymbol("wifi.slash") }
                    .font(PCFont.footnote).foregroundStyle(PC.ink3).padding(.top, -12)
            }
            // what he ate first, then what the app thinks of it (owner, 2026-12-17)
            VStack(spacing: PC.gap) {
                energy
                macros
            }
            if !pending.isEmpty { PEtelJobCards(cards: pending, online: online, onAction: onCard) }
            readings
            // owner, 2026-12-19: the goals and the factors come before what he already logged; the meals are one
            // shelf, not an hour grid; the glucose day lives on its own page (the third reading opens it)
            VStack(spacing: PC.gap) {
                searchDoor
                shelfDoor
            }
            Group {
                goals
                factors
                PEtelMealShelf(model: model, onMeal: onMeal, onAdd: onAdd)
                if let menu { PEtelWeekDoors(menu: menu, onOpen: onWeek) }
            }
        }
    }

    // MARK: - The app's three readings

    /// The day's score, its quality and its glucose effect in one row; each opens its own page with the why.
    private var readings: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                reading("Napi pontszám", value: model.locked ? nil : model.score.map(Double.init), hue: .food,
                        spoken: model.score.map { "\($0) pont, \(model.dayWord ?? ""). \(model.summary)" }, .score)
                reading("Minőség", value: model.locked || model.qualityWord == nil ? nil : (model.qualityFraction * 100).rounded(),
                        unit: "%", hue: .recovery, spoken: model.qualityWord.map { "\(Int((model.qualityFraction * 100).rounded())) százalék, \($0)" }, .quality)
                reading("Vércukorhatás", value: model.locked || model.glucoseWord == nil ? nil : PEtelGlucosePage.ring(model.spikes),
                        valueText: "\(model.spikes)", unit: "kiugrás", hue: .sky, spoken: model.glucoseWord, .glucose)
            }
            .fixedSize(horizontal: false, vertical: true)
            if let note = readingsNote {
                Text(note).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }

    private func reading(_ title: String, value: Double?, valueText: String? = nil, unit: String? = nil, hue: PCHue,
                         spoken: String?, _ page: KajaRoot.Sub) -> some View {
        Button { onOpen(page) } label: {
            VStack(spacing: 10) {
                PCDial(value: value, hue: hue, size: 94, valueText: valueText, unit: unit, accessibilityName: title)
                Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).multilineTextAlignment(.center)
                    .lineLimit(title.contains(" ") ? 2 : 1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.vertical, 14).padding(.horizontal, 6)
            .environment(\.pcGroove, PC.shade(0.11))
            .background { PCRaised() }
            .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        .buttonStyle(PCPress())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): " + (value == nil ? (model.locked ? "még zárva" : "nincs adat") : (spoken ?? "")))
        .accessibilityHint("Megnyitja, miért ennyi")
        .accessibilityAddTraits(.isButton)
    }

    /// Only while there is no score: what is still missing for it.
    private var readingsNote: String? {
        if model.locked {
            return model.isToday ? "Rögzíts még \(model.kcalToUnlock) kcal-t, és megnyílik a mai értékelés."
                                 : "Kevés volt a rögzítés ezen a napon az értékeléshez."
        }
        if model.score != nil { return nil }
        return model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés."
    }

    // MARK: - Search door

    private var shelfDoors: [PMealDoor] {
        [onRecipes.map { PMealDoor(symbol: PMealDoorRow.recipe, title: "Receptek", action: $0) },
         onPantry.map { PMealDoor(symbol: PMealDoorRow.pantry, title: "Kamra", action: $0) }].compactMap { $0 }
    }

    /// Two doors stand side by side; one alone is a full row like the search above it.
    @ViewBuilder private var shelfDoor: some View {
        if shelfDoors.count > 1 { PMealDoorRow(doors: shelfDoors) } else if let one = shelfDoors.first { PRecipeDoor(door: one) }
    }

    private var searchDoor: some View {
        Button { onOpen(.search) } label: {
            PCTile(padding: 14) {
                HStack(spacing: 12) {
                    PCGlyphSeat("magnifyingglass", hue: .action, size: 40)
                    Text("Keresés").font(PCFont.tile).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore).accessibilityLabel("Keresés: receptek, ételek, kamra").accessibilityAddTraits(.isButton)
        .accessibilityHint("Keress, és egy érintéssel rögzítsd. Megnyitja a kereső oldalt")
    }

    // MARK: - Energy

    /// The lead card: eaten against the goal, then what is left, burned and net.
    private var energy: some View {
        let net = model.net ?? model.eaten - (model.burned ?? 0)
        let goal = model.kcalGoal
        let left = goal - model.eaten
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                               : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        // the page's scene: the number has the left side, the person with the bowl the right one, the figures stand in front
        return PCSceneCard(hue: .food, scene: "etel", object: "pc-obj-etel", fallback: "fork.knife") {
            VStack(alignment: .leading, spacing: 0) {
                Text(huInt(model.eaten)).font(PCFont.number(54, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                    .contentTransition(.numericText())
                Text(goal > 0 ? "/ \(huInt(goal)) kcal" : "kcal").font(PCFont.number(18, .medium, relativeTo: .title3)).foregroundStyle(PC.ink2)
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Energia: \(huInt(model.eaten)) kilokalória" + (goal > 0 ? ", cél \(huInt(goal))" : ""))
        } foot: {
            VStack(alignment: .leading, spacing: 14) {
                if goal > 0 { PCBar(fraction: Double(model.eaten) / Double(goal), hue: .food, height: 12) }
                row {
                    if goal > 0, model.isToday || left < 0 {
                        PCStat(left >= 0 ? "Maradt" : "Túl", value: huInt(abs(left)), unit: "kcal", hue: left >= 0 ? .food : .petelAlert, size: 22)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    PCStat("Égetett", value: model.burned.map { huInt($0) } ?? "–", unit: model.burned == nil ? nil : "kcal", size: 22)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if model.burned != nil {
                        PCStat("Nettó", value: huInt(net), unit: "kcal", size: 22).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                // The scale shows as soon as either side has a number (owner 2026-12-08).
                if model.burned != nil || model.eaten > 0 { PEtelNetScale(net: Double(net)) }
            }
        }
    }

    // MARK: - Macros

    private var macros: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: PC.gap)) : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        return layout {
            macroTile("Fehérje", .protein, model.protein, model.proteinGoal, .protein)
            macroTile("Szénhidrát", .carbs, model.carbs, model.carbsGoal, .carbs)
            macroTile("Zsír", .fat, model.fat, model.fatGoal, .fat)
        }
    }

    /// One macro as a small pressed-in pastel: icon + name, grams of its goal, a bar (owner, 2026-12-17: no g / % switch).
    private func macroTile(_ name: String, _ macro: DayMacro, _ v: Double, _ goal: Double, _ hue: PCHue) -> some View {
        PCWell(padding: 12, radius: PC.tileRadius, tint: hue) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    PEtelMacroIcon(macro: macro, size: 18)
                    Text(name).font(PCFont.label).foregroundStyle(hue.text).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(minHeight: 18)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(Int(v))").font(PCFont.number(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .contentTransition(.numericText())
                    Text(goal > 0 ? "/ \(Int(goal)) g" : "g").font(.system(.footnote, design: .rounded).weight(.medium)).foregroundStyle(PC.ink2)
                }
                .lineLimit(1).minimumScaleFactor(0.6)
                // a goal of 0 never divides: the bar stays empty and the number still reads
                PCBar(fraction: goal > 0 ? v / goal : 0, hue: hue, height: 7)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(Int(v)) gramm, cél \(Int(goal)) gramm")
    }

    // MARK: - Goals

    /// Only what asks for attention (owner, 2026-12-19: „Csak ami számít"): a limit he ran past, a target far behind,
    /// three at most; the closing line counts the rest. The whole list is one tap away, on its page.
    private var goals: some View {
        let focus = KajaFocus.goals(model.goalsTarget + model.goalsLimit, isToday: model.isToday, nowHour: model.nowHour)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 8) {
                PCGroupHead("Étel-célok")
                Spacer(minLength: 0)
                PCRoundButton("arrow.right", label: "Részletek", size: 40) { onOpen(.goals) }
            }
            Button { onOpen(.goals) } label: {
                PCTile {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(focus.shown) { PEtelGoalRow(goal: $0) }
                        if let foot = focus.foot {
                            HStack(spacing: 8) {
                                if focus.fine > 0 {
                                    PCSymbol("checkmark.circle.fill").font(.system(.subheadline, design: .rounded).weight(.semibold))
                                        .foregroundStyle(PC.better).accessibilityHidden(true)
                                }
                                Text(foot).font(focus.shown.isEmpty ? PCFont.bodyStrong : PCFont.footnote)
                                    .foregroundStyle(focus.shown.isEmpty ? PC.ink : PC.ink2)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }
            .buttonStyle(PCPress())
            .accessibilityHint("Megnyitja az Étel-célokat")
        }
    }

    // MARK: - Quality factors

    /// The two that gave the most and the two that took the most (owner, 2026-12-19: „Csak ami számít"); the whole
    /// list has its own page.
    private var factors: some View {
        let all = KVFactor.all(model.factors)
        let focus = KajaFocus.factors(all)
        return VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Minőségi tényezők")
            PCTray {
                factorGroup("Legtöbbet adta", focus.gave)
                if !focus.gave.isEmpty { PCRule() }
                if focus.took.isEmpty {
                    if !focus.gave.isEmpty {
                        Text(model.isToday ? "Ma semmi nem vitt el pontot." : "Aznap semmi nem vitt el pontot.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16).padding(.vertical, 14)
                        PCRule()
                    }
                } else {
                    factorGroup("Legtöbbet elvitt", focus.took)
                    PCRule()
                }
                Button { onOpen(.factors) } label: {
                    HStack(spacing: 8) {
                        Text("Mind a \(all.count)").font(PCFont.bodyStrong)
                        Image(systemName: "arrow.right").font(.footnote.weight(.bold)).accessibilityHidden(true)
                    }
                    .foregroundStyle(PC.actionText)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress(tick: false))
                .accessibilityLabel("Mind a \(all.count) tényező")
            }
        }
    }

    @ViewBuilder private func factorGroup(_ title: String, _ list: [KVFactor]) -> some View {
        if !list.isEmpty {
            Text(title).pcLabel().frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 2)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(list.enumerated()), id: \.element.id) { i, f in
                if i > 0 { PCRule(inset: 66) }
                Button { onFactor(f) } label: { PEtelFactorRow(factor: f) }
                    .buttonStyle(PCPress(tick: false))
            }
        }
    }
}

// MARK: - Loading and error (KajaRoot's own states)

/// The first read of a day is on its way, or failed: the one-row header stays (the day can still be
/// changed in the calendar), the body is quiet bones or a calm error tile with „Újra". Never a made-up number.
struct PEtelStateFace: View {
    let problem: FoodFetchError?
    let loading: Bool
    /// The day being asked for.
    let shown: Date
    let isToday: Bool
    let onClose: () -> Void
    let onCalendar: () -> Void
    let onToday: () -> Void
    let onRetry: () -> Void

    @Environment(\.openAccount) private var openAccount
    @Environment(\.pcTabRoot) private var tabRoot
    private var waiting: Bool { (loading && problem == nil) || ReviewSwitch.holdLoading }

    var body: some View {
        PCPage(tab: .etel, lean: nil) {
            PCHeader(isToday: isToday, day: shown, onCalendar: onCalendar, onSettings: openAccount, onToday: onToday) {
                if !tabRoot { PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: onClose) }
            }
        } content: {
            if waiting { PEtelSkeleton() } else { errorTile }
        }
    }

    private var errorTile: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                PCGlyphSeat(problem == .offline ? "wifi.slash" : "exclamationmark.triangle", hue: .load, size: 40)
                Text(problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.")
                    .font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            }
            PCRoundButton("arrow.clockwise", label: "Újra", size: 44, action: onRetry)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PC.tilePadding)
        .environment(\.pcSeatLift, false)
        .pcCard { PCPressed(radius: PC.tileRadius) }
        .accessibilityElement(children: .contain)
    }
}

/// Bones in the shape of what comes: the score plate, two readings, a door, a macro row.
struct PEtelSkeleton: View {
    var body: some View {
        VStack(spacing: PC.gap) {
            VStack(spacing: 14) {
                PCBone(width: 168, height: 168, radius: 84)
                PCBone(width: 130, height: 18)
                PCBone(width: 220, height: 12)
            }
            .frame(maxWidth: .infinity)
            .padding(PC.tilePadding)
            .pcCard { PCRaised(tint: .food) }
            HStack(spacing: PC.gap) {
                PCBone(height: 96, radius: PC.tileRadius)
                PCBone(height: 96, radius: PC.tileRadius)
            }
            PCBone(height: 68, radius: PC.tileRadius)
            PCBone(height: 150, radius: PC.tileRadius)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap betöltése folyamatban")
    }
}
