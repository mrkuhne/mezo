import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Étel: a first look at the week's menu

/// 19 · „Így nézne ki egy heted" The week as seven keys, the picked day's energy against its target, its meals to swap.
/// A preview: the real week is put together after the approve.
struct PRVMenu: View {
    @Environment(RTModel.self) private var d
    @Environment(PRVMemo.self) private var memo
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var day = 0

    private var meals: Int { max(d.meals, 1) }
    private func recipe(_ day: Int, _ meal: Int) -> Recipe? { d.menuDraft(day: day, meal: meal, shift: memo.swaps[day * 10 + meal] ?? 0) }

    var body: some View {
        PRVStep(step: .menu, title: "Így nézne ki egy heted", why: d.pickedRecipes.isEmpty ? nil : "Ez még előnézet: a hetet és a bevásárlólistát jóváhagyás után állítom össze.") {
            if d.recipesUnreached {
                PRVUnreached(title: "A receptjeidet most nem érem el",
                             line: PRVLines.unreachedRecipes) { Task { await d.loadFood() } }
            } else if d.recipesLoading {
                VStack(spacing: 10) { ForEach(0..<3, id: \.self) { _ in PCBone(height: 112, radius: PC.tileRadius) } }
                    .accessibilityElement(children: .ignore).accessibilityLabel("Töltöm a receptjeidet")
            } else if d.pickedRecipes.isEmpty {
                Text(d.recipes.isEmpty ? "Még nincs recepted, ezért nincs mit megmutatnom. A receptek lépésénél írok neked párat, ha kéred."
                     : "Nem választottál receptet, így heti menü sem készül. Lépj vissza párért, vagy pótold később a Rutin módosításánál.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            } else {
                days
                total
                VStack(spacing: 10) { ForEach(0..<meals, id: \.self) { slot($0) } }
            }
        }
    }

    private var days: some View {
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { i in
                let on = i == day, placed = (0..<meals).filter { recipe(i, $0) != nil }.count
                Button { day = i } label: {
                    VStack(spacing: 6) {
                        Text(rtDays[i]).font(PCFont.bodyStrong).foregroundStyle(on ? PC.ink : PC.ink2)
                        VStack(spacing: 3) {
                            ForEach(0..<meals, id: \.self) { m in
                                Capsule().fill(recipe(i, m) == nil ? PC.ink3.opacity(0.22) : PCHue.food.strong).frame(width: 18, height: 5)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .background { if on { PCPressed(radius: 16) } else { PCRaised(radius: 16) } }
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(PCPress(tick: false))
                .accessibilityLabel("\(rtDayNames[i]), \(d.dayKind(i).lowercased()), \(meals) étkezésből \(placed) beosztva")
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .sensoryFeedback(.selection, trigger: day)
    }

    private var total: some View {
        let eaten = (0..<meals).compactMap { recipe(day, $0)?.perServing }
        let kcal = eaten.reduce(0) { $0 + $1.kcal }, target = d.dayKcal(day), m = d.dayMacros(day)
        let word = PRVLines.menuWord(kcal: kcal, target: target, open: meals - eaten.count)
        return VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { energy(kcal, target); Spacer(minLength: 6); PCStatusPill(word.text, hue: word.good ? .recovery : .food) }
                VStack(alignment: .leading, spacing: 6) { energy(kcal, target); PCStatusPill(word.text, hue: word.good ? .recovery : .food) }
            }
            bar("Szénhidrát", eaten.reduce(0) { $0 + $1.c }, m.1, .carbs)
            bar("Fehérje", eaten.reduce(0) { $0 + $1.p }, m.0, .protein)
            bar("Zsír", eaten.reduce(0) { $0 + $1.f }, m.2, .fat)
        }
        .padding(16)
        .background { PCPressed(radius: PC.wellRadius) }
        .accessibilityElement(children: .combine)
    }
    private func energy(_ kcal: Double, _ target: Double) -> some View {
        (Text(prvK(kcal)).font(PCFont.number(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
         + Text(" / \(prvK(target)) kcal").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)).lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .fixedSize(horizontal: false, vertical: true)
    }
    private func bar(_ name: String, _ v: Double, _ target: Double, _ hue: PCHue) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(name).font(PCFont.footnote).foregroundStyle(PC.ink2)
                Spacer(minLength: 6)
                Text("\(rtNum(v)) / \(rtNum(target)) g").font(.system(.footnote, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(PC.ink)
            }
            PCBar(fraction: v / max(target, 1), hue: hue)
        }
    }

    @ViewBuilder private func slot(_ meal: Int) -> some View {
        let names = d.mealPlan.map { PRVLines.shown($0.name) }, name = meal < names.count ? names[meal] : "Étkezés"
        if let r = recipe(day, meal) {
            let s = r.perServing
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    PCGlyphSeat(PRVRecipeCard.meal(r).symbol, hue: .food, size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name).font(PCFont.label).foregroundStyle(PCHue.food.text)
                        Text(r.name).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    PCRoundButton("arrow.triangle.2.circlepath", label: "Csere: \(name), \(r.name)", size: 40) { memo.swaps[day * 10 + meal, default: 0] += 1 }
                }
                PRVRecipeValues(s: s)
            }
            .padding(14)
            .background { PCRaised(radius: PC.tileRadius) }
        } else {
            HStack(spacing: 12) {
                PCGlyphSeat("fork.knife", size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(PCFont.label).foregroundStyle(PC.ink2)
                    Text("Ide én választok").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background { PCPressed(radius: PC.tileRadius) }
            .accessibilityElement(children: .combine)
        }
    }
}
