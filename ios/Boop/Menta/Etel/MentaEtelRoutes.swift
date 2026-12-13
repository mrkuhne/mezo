import SwiftUI
import BoopCore
import BoopDesign

/// The pages the Étel tab pushes onto its own stack. The Kaja sub-pages, the meal page, the recipe page and the
/// pantry page are the existing ones (they keep their own look); the day's energy ledger is new, in Menta.
enum EtelRoute: Hashable, Sendable {
    case score, search, goals, ledger
    case factor(String)
    case meal(UUID)
    case recipe(UUID)
    case pantry(String)
}

/// Hosts one route: the page, and what every pushed Kaja page used to keep from the page under it (the toast with
/// „Visszavonás", the „+", the job watch, the Étel look).
struct MentaEtelRouteHost: View {
    let route: EtelRoute
    let m: MentaEtelModel
    let onRefine: (PantryRow, PantryAddRoute) -> Void

    @Environment(\.mtShell) private var shell
    @Environment(\.openMeal) private var composeMeal
    @Environment(\.openCapture) private var openCapture
    @Environment(\.foodClient) private var food
    @State private var factor: KVFactor?

    var body: some View {
        page
            .environment(\.nkRoomLook, EtelLook.kaja)
            .vkToast(Bindable(m).toast, action: m.undo.action(for: m.toast)) { m.undo.undo() }
            .task { await m.watchJobs() }
            .vkZoomPage(route)
            .vkPage()
    }

    @ViewBuilder private var page: some View {
        switch route {
        case .ledger:
            MentaEtelLedgerPage(m: m, onBack: { shell.pop() }, onMeal: openMealPage)
        case .score:
            sub { kv in KajaScorePage(model: kv, onClose: { shell.pop() }, onMeal: openMealPage) }
        case .goals:
            sub { kv in KajaGoalsPage(model: kv, onClose: { shell.pop() }, onSet: { await m.setGoal($0, $1) }) }
        case .search:
            sub { _ in
                KajaSearchPage(onClose: { shell.pop() },
                               onLog: { composeMeal($0) },
                               onOpenRecipe: { id in Task {
                                   if let food, m.etel.recipes.first(where: { $0.id == id }) == nil { await m.etel.loadRecipes(food: food) }
                                   shell.push(EtelRoute.recipe(id))
                               } },
                               onOpenPantry: { row in m.pantryRows[row.rowKey] = row; shell.push(EtelRoute.pantry(row.rowKey)) })
            }
        case .factor(let key):
            sub { kv in
                if let current = factor ?? KVFactor.all(kv.factors).first(where: { $0.key == key }) {
                    KajaFactorPage(factor: current, model: kv, days: m.factorDays, week: m.factorWeek, dayMeals: m.factorMeals,
                                   onSwitch: { f in withAnimation(.smooth(duration: 0.25)) { factor = f } },
                                   onMore: { Task { await m.loadFactorWeek(count: m.factorDays.count + 14) } },
                                   onClose: { shell.pop() },
                                   onMeal: openMealPage)
                        .task { await m.loadFactorWeek() }
                }
            }
        case .meal(let id):
            if let meal = m.meal(id) {
                MealDetailPage(store: m.etel, initial: meal, label: etelSlotLabel(meal.slot),
                               onSaved: { Task { await m.reload() } },
                               onDelete: { meal, title in m.undo.delete(meal, title: title, in: m.etel) },
                               onClose: { shell.pop() })
                    .background(VK.ground.ignoresSafeArea())
            }
        case .recipe(let id):
            RecipeDetailPage(recipeId: id, store: m.etel, onLogged: { Task { await m.reload() } }, onClose: { shell.pop() })
                .background(VK.ground.ignoresSafeArea())
        case .pantry(let key):
            if let row = m.pantryRows[key] {
                PantryItemDetailSheet(row: row, store: m.etel, onEat: { facts in
                    shell.pop()
                    Task { try? await Task.sleep(for: .milliseconds(450)); composeMeal(MealStart(entrance: .serving, serving: facts)) }
                }, onToast: { m.toast = $0 }, onRefine: { r in
                    shell.pop()
                    Task { try? await Task.sleep(for: .milliseconds(450)); onRefine(row, r) }
                })
                .background(VK.ground.ignoresSafeArea())
            }
        }
    }

    /// A Kaja sub-page: needs the day's view model, floats the „+".
    @ViewBuilder private func sub<Content: View>(@ViewBuilder _ content: (KVModel) -> Content) -> some View {
        if let kv = m.kv {
            content(kv)
                .background(VK.ground.ignoresSafeArea())
                .overlay(alignment: .bottom) { VKFloatingPlus(raised: true) { openCapture() } }
        } else {
            Color.clear
        }
    }

    private func openMealPage(_ id: UUID) {
        if m.meal(id) != nil { shell.push(EtelRoute.meal(id)) } else { m.toast = MentaEtelModel.notYet }
    }

}

// MARK: - the day's energy ledger (the redesigned detail)

/// **Napi energia** — the day's energy as a ledger: the frame, what was eaten, what the movement burned and the
/// net, with the macros against their goals and every meal that makes it up. All numbers are the server's; a missing
/// one is a dash.
struct MentaEtelLedgerPage: View {
    let m: MentaEtelModel
    let onBack: () -> Void
    let onMeal: (UUID) -> Void

    var body: some View {
        MTDetailPage(title: "Napi energia", eyebrow: "Étel", line: m.kv.map { $0.isToday ? "Ma" : MentaDay.format("MMMM d., EEEE", m.date($0.date)) },
                     tone: .etel, onBack: onBack) {
            if let kv = m.kv {
                let hasData = !kv.meals.isEmpty || kv.eaten > 0
                VStack(alignment: .leading, spacing: MT.s5) {
                    MTPriceTag(value: hasData ? huInt(kv.eaten) : nil, unit: "kcal evett",
                               was: kv.kcalGoal > 0 ? "\(huInt(kv.kcalGoal)) cél" : nil)
                        .mtMargin().mtAppear(0)
                    VStack(alignment: .leading, spacing: MT.s4) {
                        MTLedger(rows: rows(kv), total: total(kv))
                    }
                    .padding(MT.s5).frame(maxWidth: .infinity, alignment: .leading).mtMilk().mtMargin().mtAppear(1)

                    VStack(alignment: .leading, spacing: MT.s4) {
                        MTSectionHead(title: "Makrók a célhoz képest")
                        MTBar(label: "Fehérje", value: "\(Int(kv.protein)) g", fraction: frac(kv.protein, kv.proteinGoal), ink: .berry,
                              line: kv.proteinGoal > 0 ? "cél \(Int(kv.proteinGoal)) g" : nil)
                        MTBar(label: "Szénhidrát", value: "\(Int(kv.carbs)) g", fraction: frac(kv.carbs, kv.carbsGoal), ink: .sun,
                              line: kv.carbsGoal > 0 ? "cél \(Int(kv.carbsGoal)) g" : nil)
                        MTBar(label: "Zsír", value: "\(Int(kv.fat)) g", fraction: frac(kv.fat, kv.fatGoal), ink: .sky,
                              line: kv.fatGoal > 0 ? "cél \(Int(kv.fatGoal)) g" : nil)
                    }
                    .padding(MT.s5).frame(maxWidth: .infinity, alignment: .leading).mtMilk().mtMargin().mtAppear(2)

                    VStack(alignment: .leading, spacing: MT.s2) {
                        MTSectionHead(title: "Ebből áll össze")
                        if kv.meals.isEmpty {
                            Text(kv.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzített étkezés.")
                                .font(MT.body).foregroundStyle(MT.ink2).padding(.vertical, MT.s3)
                        } else {
                            ForEach(Array(kv.meals.enumerated()), id: \.element.id) { i, meal in
                                if i > 0 { MTRule() }
                                MTRow(object: object(meal.id), title: meal.name,
                                      line: "\(KVModel.time(meal.hour)) · F \(meal.p) · SZ \(meal.c) · ZS \(meal.f) g",
                                      action: { onMeal(meal.id) }) {
                                    HStack(spacing: 4) {
                                        Text(huInt(meal.kcal)).font(MT.num).foregroundStyle(MT.ink).monospacedDigit()
                                        Text("kcal").font(MT.caption).foregroundStyle(MT.ink2)
                                        MTChevron()
                                    }
                                }
                            }
                        }
                    }
                    .padding(MT.s5).frame(maxWidth: .infinity, alignment: .leading).mtMilk().mtMargin().mtAppear(3)
                }
            } else {
                MTSkeletonSlab(lines: 3).mtMargin()
            }
        }
    }

    private func rows(_ kv: KVModel) -> [MTLedger.Row] {
        var out: [MTLedger.Row] = []
        out.append(.init(label: "Napi keret", value: kv.kcalGoal > 0 ? "\(huInt(kv.kcalGoal)) kcal" : "–"))
        out.append(.init(label: "Evett", value: (kv.meals.isEmpty && kv.eaten == 0) ? "–" : "\(huInt(kv.eaten)) kcal", ink: .leaf))
        out.append(.init(label: "Elégetett mozgással", value: kv.burned.map { "−\(huInt($0)) kcal" } ?? "nincs mozgásadat", ink: .peach))
        return out
    }

    private func total(_ kv: KVModel) -> MTLedger.Row {
        let hasData = !kv.meals.isEmpty || kv.eaten > 0
        if let net = kv.net ?? (kv.burned == nil ? nil : kv.eaten - (kv.burned ?? 0)) {
            return .init(label: "Nettó energia", value: "\(huInt(net)) kcal")
        }
        return .init(label: "Evett energia", value: hasData ? "\(huInt(kv.eaten)) kcal" : "–")
    }

    private func frac(_ v: Double, _ goal: Double) -> Double? { goal > 0 ? min(v / goal, 1) : nil }

    private func object(_ id: UUID) -> String {
        mentaMealObject(m.meals.first { $0.id == id }?.slot ?? "")
    }
}
