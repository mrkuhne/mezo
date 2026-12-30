import SwiftUI
import UIKit
import BoopCore
import BoopDesign

/// **Heti menü** in Porcelán (Átépítés 15): what the week's menu waits for with its one action, the seven days in one
/// tray, and the chosen day's meals as cards; a card opens the swap. The states, the generating, the approving and the
/// swap are `EvadMenuStore`'s (`EtelMenuPage` is the shared door).
struct PHetiMenuPage: View {
    let close: @MainActor @Sendable () -> Void
    /// nil (inside the weekly review) leaves the recipe count without a door.
    var openRecipes: (@MainActor @Sendable () -> Void)?
    var picture: (EvadMenuMeal) -> UIImage? = { _ in nil }
    @Environment(EvadStore.self) private var store: EvadStore?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var swapMeal: EvadMenuMeal?
    @State private var picked: String?

    var body: some View {
        PEOPage(onClose: close) {
            EmptyView()
        } content: {
            PCPageLead("Heti menü", scene: "fozes")
            if let store, let o = store.overview {
                week(store.menu, o)
            } else if store?.empty == true {
                PKMNote(text: "A heti menü a Rutinodhoz tartozik. Ha felépíted a Rutinod a Ma oldalon, itt lesz a menüd.")
            } else if let problem = store?.problem {
                PKMNote(text: evadErrorText(problem), action: "Újra", symbol: "arrow.clockwise") { Task { await store?.load(force: true); await loadMenu() } }
            } else {
                PKMBones(count: 3, tiles: false)
            }
        }
        // On the page, not on its content: a changing state would start (and cut off) a second load.
        .task(id: store == nil) {
            if store?.overview == nil { await store?.load() }
            await loadMenu()
        }
        .refreshable {
            if store?.overview == nil { await store?.load(force: true) }
            await store?.menu.loadMenu(force: true)
        }
        .sheet(item: $swapMeal) { meal in
            if let menu = store?.menu { PMenuSwapSheet(meal: meal, menu: menu, picture: picture, close: { swapMeal = nil }).pcSheetStyle([.large]) }
        }
        #if DEBUG
        // `-previewMenuSwap YES` opens the first swappable meal's sheet
        .task(id: store?.menu.week?.id) {
            guard UserDefaults.standard.bool(forKey: "previewMenuSwap"), swapMeal == nil else { return }
            try? await Task.sleep(for: .seconds(1))
            swapMeal = store?.menu.week?.days.last?.meals.first { $0.recipeId != nil }
        }
        #endif
    }

    private func loadMenu() async {
        guard let store, !store.empty else { return }
        await store.menu.loadMenu()
    }

    // MARK: The week

    @ViewBuilder private func week(_ menu: EvadMenuStore, _ o: EvadOverview) -> some View {
        if let w = menu.week {
            if let age = menu.menuAgeText { PEONote(text: "Most nincs net, ez a \(age) menü.") }
            head(w, menu, o)
            if w.hasMeals { days(w, menu) }
            if w.status != "seeding" { recipes(w) }
        } else if let p = menu.menuProblem {
            PKMNote(text: evadErrorText(p), action: "Újra", symbol: "arrow.clockwise") { Task { await menu.loadMenu(force: true) } }
        } else {
            PKMBones(count: 3, tiles: false)
        }
    }

    private func head(_ w: EvadMenuWeek, _ menu: EvadMenuStore, _ o: EvadOverview) -> some View {
        let h = PKMMenuHead(w, nextWeek: menu.showsNextWeek, when: o.menu.flatMap { m in m.menuDay.map { ($0, m.menuTime) } })
        return PCTile(tint: .food, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(h.title).font(PCFont.group).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(h.text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    if w.hasMeals, w.repeated {
                        Text("Kevés receptet választottál ki, ezért néhány étel ismétlődik.")
                            .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if h.main == .choose, openRecipes == nil {
                    PCSheetNote("Az Étel oldalon, a receptjeidnél jelölheted be, melyik jöhet a menübe.")
                }
                if let problem = menu.actionProblem { PMealProblem(text: problem) }
                if let act = h.main, act != .choose || openRecipes != nil { PCPrimaryButton(Self.title(act), symbol: Self.symbol(act)) { run(act, menu) }.disabled(menu.busy) }
                if let act = h.second { PCSecondaryButton(Self.title(act), symbol: Self.symbol(act)) { run(act, menu) }.disabled(menu.busy) }
            }
            .opacity(menu.busy ? 0.6 : 1)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private static func title(_ a: PKMMenuHead.Act) -> String {
        switch a {
        case .choose: "Kiválasztom"
        case .build: "Összeállítom most"
        case .approve: "Jóváhagyom"
        case .again: "Kérek másikat"
        case .next: "Összeállítom a jövő hetit"
        }
    }

    private static func symbol(_ a: PKMMenuHead.Act) -> String {
        switch a {
        case .choose: "arrow.right"
        case .build, .next: "calendar"
        case .approve: "checkmark"
        case .again: "arrow.clockwise"
        }
    }

    private func run(_ a: PKMMenuHead.Act, _ menu: EvadMenuStore) {
        switch a {
        case .choose: openRecipes?()
        case .approve: Task { await menu.approve() }
        case .build, .again, .next: Task { await menu.generate() }
        }
    }

    // MARK: The days

    @ViewBuilder private func days(_ w: EvadMenuWeek, _ menu: EvadMenuStore) -> some View {
        let day = w.days.first { $0.date == picked } ?? pkmFirstDay(w.days)
        VStack(alignment: .leading, spacing: 16) {
            PKMDayStrip(days: w.days, selected: day?.date) { picked = $0 }
            if let day {
                let head = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
                head {
                    Text("\(evadDayName(day.date)), \(evadDayKindText(day))").font(PCFont.group).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    PEtelMacroValue(macro: .kcal, amount: day.kcal)
                }
                .padding(.horizontal, 4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(evadDayName(day.date)), \(evadDayKindText(day)), \(day.kcal) kilokalória")
                .accessibilityAddTraits(.isHeader)
                VStack(spacing: 12) {
                    ForEach(day.meals) { meal in
                        let past = evadIsPast(day.date)
                        PKMMealCard(meal: meal, picture: picture(meal), past: past,
                                    action: pkmCanSwap(meal, allowed: w.allowedCount, past: past) ? { swapMeal = meal } : nil)
                    }
                }
            }
        }
    }

    @ViewBuilder private func recipes(_ w: EvadMenuWeek) -> some View {
        let line = etelMenuCountLine(w.allowedCount)
        if let openRecipes {
            PEODoor(symbol: "text.book.closed.fill", title: line, spoken: nil, hint: "Megnyitja a receptjeidet") { openRecipes() }
        } else {
            PCWell {
                HStack(spacing: 12) {
                    PCSymbol("text.book.closed.fill", size: 26).foregroundStyle(PCHue.food.text).accessibilityHidden(true)
                    Text(line).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

/// **The week in one tray**: seven days, each with its letter, its number and what kind of day it is; the chosen one is
/// pressed in (row 12's day picking, `kanon.md` §10). At the accessibility sizes it scrolls sideways, whole words.
struct PKMDayStrip: View {
    let days: [EvadMenuDay]
    let selected: String?
    let onPick: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    static func symbol(_ kind: String) -> String {
        switch kind {
        case "pihenonap": "moon.fill"
        case "sport": "figure.volleyball"
        default: "dumbbell.fill"
        }
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 6) { ForEach(days) { cell($0).frame(width: 130) } } }
            } else {
                HStack(spacing: 2) { ForEach(days) { cell($0) } }
            }
        }
        .padding(6)
        .background { PCRaised(radius: PC.tileRadius) }
        .sensoryFeedback(.selection, trigger: selected)
    }

    private func cell(_ d: EvadMenuDay) -> some View {
        let on = d.date == selected, past = evadIsPast(d.date)
        return Button { onPick(d.date) } label: {
            VStack(spacing: 5) {
                Text(evadDayName(d.date).prefix(typeSize.isAccessibilitySize ? 12 : 3)).font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(on ? PCHue.food.text : PC.ink2).lineLimit(1).minimumScaleFactor(0.7)
                PCSymbol(Self.symbol(d.kind), size: 24).foregroundStyle(PC.ink2)
                Text(d.date.split(separator: "-").last.flatMap { Int($0) }.map(String.init) ?? "").font(PCFont.number(17, .semibold, relativeTo: .body))
                    .foregroundStyle(on ? PC.ink : PC.ink2)
            }
            .padding(.vertical, 9).frame(maxWidth: .infinity)
            .opacity(past && !on ? 0.5 : 1)
            .background { if on { PCPressed(radius: 18, tint: .food) } }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(evadDayName(d.date)), \(evadDayKindText(d))" + (past ? ", már elmúlt" : ""))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

/// A dish's picture: its recipe's photo, else its drawing.
struct PKMDish: View {
    let image: UIImage?
    let name: String
    let slot: String
    var size: CGFloat = 60
    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            else { Image("food-\(etelFoodArt(name, slot: slot))").resizable().scaledToFit().padding(size * 0.14) }
        }
        .frame(width: size, height: size).background(PCHue.food.soft).clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// **One planned meal**: its picture, which meal it is, what it is and its energy. Raised with the swap mark while it can
/// be swapped; pressed in once its day is over.
struct PKMMealCard: View {
    let meal: EvadMenuMeal
    let picture: UIImage?
    let past: Bool
    let action: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button { action?() } label: {
            let big = typeSize.isAccessibilitySize
            let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 14))
            layout {
                PKMDish(image: picture, name: meal.name, slot: meal.slot)
                VStack(alignment: .leading, spacing: 6) {
                    NKFlowRow(spacing: 6, rowSpacing: 4) {
                        PCStatusPill(meal.label, hue: .food)
                        if meal.changed { PCStatusPill("változott", hue: .load) }
                    }
                    Text(meal.name).font(PCFont.tile).foregroundStyle(meal.recipeId == nil ? PC.ink2 : PC.ink)
                        .lineLimit(big ? nil : 3).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    PEtelMacroValue(macro: .kcal, amount: meal.kcal)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if action != nil {
                    Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(PC.actionText)
                        .frame(width: 40, height: 40).background(Circle().fill(PC.actionSoft)).accessibilityHidden(true)
                }
            }
            .padding(14)
            .opacity(past ? 0.65 : 1)
            .pcCard(padding: 14) {
                Group { if action != nil { PCRaised(radius: PC.tileRadius) } else { PCPressed(radius: PC.tileRadius) } }
                    .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
            }
        }
        .buttonStyle(PCPress(tick: false))
        .allowsHitTesting(action != nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([meal.label, meal.name, meal.changed ? "változott" : nil, "\(meal.kcal) kilokalória"].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint(action == nil ? "" : "Lecserélem")
        .accessibilityAddTraits(action == nil ? [] : .isButton)
        .accessibilityRemoveTraits(action == nil ? .isButton : [])
    }
}

/// **The swap**: his other chosen recipes that fit this meal, each its own card; a tap swaps and closes.
struct PMenuSwapSheet: View {
    let meal: EvadMenuMeal
    let menu: EvadMenuStore
    let picture: (EvadMenuMeal) -> UIImage?
    let close: @MainActor @Sendable () -> Void
    @State private var options: [EvadMenuAlternative]?
    @State private var problem: String?
    @State private var swapping = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var row: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 14))
    }

    var body: some View {
        PCSheetPage("Mi legyen helyette?", onClose: { if !swapping { close() } }) {
            PCWell {
                row {
                    PKMDish(image: picture(meal), name: meal.name, slot: meal.slot, size: 52)
                    VStack(alignment: .leading, spacing: 6) {
                        PCStatusPill("most, \(meal.label.lowercased())", hue: .food)
                        Text(meal.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        PEtelMacroValue(macro: .kcal, amount: meal.kcal)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .accessibilityElement(children: .combine)
            if let problem { PMealProblem(text: problem) }
            if options == nil, problem != nil { PCSecondaryButton("Újra", symbol: "arrow.clockwise") { Task { await load() } } }
            if let options {
                if options.isEmpty {
                    PKMNote(text: "Nincs másik kiválasztott recepted, ami ide illene. Ha több receptet engedsz a menübe, lesz miből választani.")
                } else {
                    VStack(spacing: 12) { ForEach(options) { option($0) } }
                }
            } else if problem == nil {
                PKMBones(count: 3, tiles: false)
            }
        }
        .interactiveDismissDisabled(swapping)
        .task { await load() }
    }

    private func load() async {
        problem = nil
        do throws(PlanFetchError) { options = try await menu.alternatives(for: meal) } catch { problem = evadErrorText(error) }
    }

    private func option(_ a: EvadMenuAlternative) -> some View {
        Button { choose(a) } label: {
            row {
                PKMDish(image: nil, name: a.name, slot: meal.slot, size: 52)
                VStack(alignment: .leading, spacing: 6) {
                    Text(a.name).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    NKFlowRow(spacing: 8, rowSpacing: 6) {
                        PEtelMacroValue(macro: .kcal, amount: a.kcal)
                        if let s = evadServingsText(a.servings) { PCStatusPill(s, hue: .neutral) }
                        if !a.fits { PCStatusPill("kicsit eltér a kerettől", hue: .load) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background { PCRaised(radius: PC.tileRadius) }
            .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        .buttonStyle(PCPress())
        .disabled(menu.busy || swapping)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([a.name, evadServingsText(a.servings), "\(a.kcal) kilokalória", a.fits ? nil : "kicsit eltér a kerettől"].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint("Erre cserélem")
        .accessibilityAddTraits(.isButton)
    }

    private func choose(_ a: EvadMenuAlternative) {
        guard !swapping, !menu.busy else { return }   // a second fast tap would close the sheet before the first is saved
        swapping = true; problem = nil
        Task {
            defer { swapping = false }
            await menu.swap(meal, to: a.recipeId)
            if let p = menu.actionProblem { problem = p } else { close() }
        }
    }
}
