import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// **One logged meal in Atlas · Porcelán** (row 14, `mezo-r36n9.421.45`). The old page (`MealDetailPage`) picks this face
// itself with the „Új kinézet" switch on, so every host that opens a meal — the Étel page's shelf, its score, factor and
// glucose pages, the meal sheet's „Részletek" — lands here, and the state, the store, the composer, the delete and the
// toast stay the old page's own: nothing is forked.
//
// Sorted (`elso-valtozat.md` §2): in front only the meal itself — his photo, Atlas's score with its word and sentence,
// the four values in one line — then one door each for what it was made of, why the score is what it is, and the
// blood-sugar response. The eight dimensions, the confidence and every ingredient row live on their own pages.

extension MealDetailPage {
    /// His photo in page size when it is there, else the row picture while it loads; nil = none.
    var photoImage: UIImage? { store.largeKey(of: meal).flatMap(store.large) ?? store.picture(of: meal) }

    var porcelain: some View {
        PMealPage(meal: meal, title: title, photo: photoImage, coach: coach, online: online,
                  onEdit: { composer = MealStart(entrance: .edit, editing: meal) },
                  onDelete: {
                      let m = meal, t = title
                      onClose()
                      onDelete(m, t)
                  },
                  onDimension: { drawer = .dimension($0) },
                  onGlucose: { drawer = .glucose },
                  onClose: onClose)
            // only a picture that exists is asked for in page size; it never reloads the day (as the old page)
            .task(id: store.largeKey(of: meal)) {
                if let key = store.largeKey(of: meal), let food = store.currentFood, meal.hasPhoto || store.picture(of: meal) != nil {
                    await store.loadLarge(key, food: food)
                }
            }
            .sheet(item: Binding(get: { [c = composer] in c }, set: { composer = $0 })) { start in
                // the capture flow keeps its own face until its row lands (row 13): the door is the same
                MealComposerSheet(start: start, look: look.card?.shine == true ? EtelLook.kaja : EtelLook.room) { saved in
                    composer = nil
                    if let line = saved?.toast { toast = line }
                    onSaved()
                }
                .presentationDetents([.large])
                .presentationBackground { EtelGround() }
                .presentationCornerRadius(34)
                .presentationDragIndicator(.visible)
            }
            .sheet(item: Binding(get: { [d = drawer] in d }, set: { drawer = $0 })) { open in
                porcelainDrawer(open).pcSheetStyle([.large])
            }
            .nkToast($toast)
            #if DEBUG
            // stills: `-mealDim <id>|glucose` opens that sheet, as on the old page
            .task {
                guard let id = UserDefaults.standard.string(forKey: "mealDim") else { return }
                try? await Task.sleep(for: .milliseconds(1000))
                if Task.isCancelled { return }
                drawer = id == "glucose" ? .glucose : dimensionRow(meal).first { $0.id == id }.map(MealDrawer.dimension)
            }
            #endif
    }

    @ViewBuilder private func porcelainDrawer(_ open: MealDrawer) -> some View {
        switch open {
        case .dimension(let entry):
            let ex = mealExtremes(meal)
            PEODimensionSheet(entry: entry, subject: .meal, isWeak: entry.id == ex.weakest, isStrong: entry.id == ex.strongest,
                              tips: (meal.breakdown?.improve ?? []).filter { $0.dimension == entry.id },
                              note: mealDimensionNote(entry, coach: coach), close: { drawer = nil })
        case .glucose:
            if let response = glucoseResponse(of: meal) {
                PEOGlucoseSheet(response: response, coachTips: coach?.glucoseTips, close: { drawer = nil })
            }
        }
    }
}

/// The meal's page: the lead, then three doors. Javítás and Törlés are the round pencil and trash in the head (a delete
/// closes the page and the host offers Visszavonás for a few seconds, as today); without the net both rest and one
/// line says why.
struct PMealPage: View {
    let meal: BoopCore.Meal
    let title: String
    let photo: UIImage?
    let coach: MealCoach?
    let online: Bool
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onDimension: (DimensionEntry) -> Void
    let onGlucose: () -> Void
    let onClose: () -> Void

    @State private var ingredientsOpen = false
    @State private var scoreOpen = false

    private var points: Int? { mealPagePoints(meal) }
    private var entries: [DimensionEntry] { dimensionRow(meal) }
    private var names: [String] {
        recipePartGroups(meal).map(\.name) + meal.items.filter { !($0.source == "pantry" && $0.recipeId != nil) }.map(\.name)
    }

    var body: some View {
        PEOPage(onClose: onClose) {
            HStack(spacing: 8) {
                PCRoundButton("pencil", label: "Javítás", size: 40, action: onEdit)
                    .accessibilityHint("Megnyitja a rögzítőt kitöltve, és erre az étkezésre ment")
                PCRoundButton("trash", label: "Törlés", size: 40, action: onDelete)
                    .accessibilityHint("Törli az étkezést; néhány másodpercig visszavonható")
            }
            .disabled(!online)
            .opacity(online ? 1 : 0.4)
        } content: {
            PEOLead(photo: photo, title: title, score: points, word: mealVerdict(meal, coach: coach), macros: meal.macros,
                    scoreLabel: mealRosetteLabel(points)) {
                if let summary = mealSummary(meal, coach: coach) {
                    Text(summary).font(PCFont.body).foregroundStyle(PC.ink2).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                }
            }
            if !online { PEONote(text: etelEditOfflineLine) }
            VStack(spacing: PC.gap) {
                if !meal.items.isEmpty {
                    PEODoor(symbol: "basket.fill", title: "Miből állt", line: PEO.ingredientLine(names),
                            hint: "Megnyitja a hozzávalókat") { ingredientsOpen = true }
                }
                let ex = mealExtremes(meal)
                PEODoor(symbol: "chart.bar.fill", title: "Miért ennyi?",
                        line: PEO.dimensionLine(entries, weakest: ex.weakest, strongest: ex.strongest) ?? "Még nincs pontszáma.",
                        hint: "Megnyitja a nyolc szempontot") { scoreOpen = true }
                if let response = glucoseResponse(of: meal) {
                    PEODoor(symbol: "waveform.path.ecg", title: "Vércukorhatás",
                            line: "\(response.level.word.prefix(1).uppercased() + response.level.word.dropFirst()). \(response.level.headline)",
                            hint: "Megnyitja a részletes magyarázatot", action: onGlucose)
                }
            }
        }
        .navigationDestination(isPresented: $ingredientsOpen) {
            PMealIngredientsPage(meal: meal) { ingredientsOpen = false }.toolbar(.hidden, for: .navigationBar)
        }
        .navigationDestination(isPresented: $scoreOpen) {
            PEOScorePage(entries: entries, extremes: mealExtremes(meal), confidence: meal.breakdown?.confidence,
                         subject: .meal, onDimension: onDimension, onClose: { scoreOpen = false }) { EmptyView() }
                .toolbar(.hidden, for: .navigationBar)
        }
        #if DEBUG
        // stills: `-peoDoor ingredients|score` opens that page once the meal page is up
        .task {
            guard let d = UserDefaults.standard.string(forKey: "peoDoor"), !PEOStill.opened else { return }
            PEOStill.opened = true
            try? await Task.sleep(for: .milliseconds(700))
            if d == "ingredients" { ingredientsOpen = true } else if d == "score" { scoreOpen = true }
        }
        #endif
    }
}

#if DEBUG
/// `-peoDoor` opens its page once per launch.
@MainActor enum PEOStill { static var opened = false, logged = false }
#endif

/// What the meal was made of: the recipe parts under their recipe's name, then the foods logged on their own — each
/// with its amount and what it brought in energy.
struct PMealIngredientsPage: View {
    let meal: BoopCore.Meal
    let onClose: () -> Void

    var body: some View {
        let groups = recipePartGroups(meal)
        let loose = meal.items.filter { !($0.source == "pantry" && $0.recipeId != nil) }
        PEtelBackPage(title: "Miből állt", onClose: onClose) {
            ForEach(groups, id: \.recipeId) { group in
                VStack(alignment: .leading, spacing: 12) {
                    PCGroupHead("\(group.name) receptből")
                    rows(group.items)
                }
            }
            if !loose.isEmpty { rows(loose) }
        }
    }

    private func rows(_ items: [MealItem]) -> some View {
        PCTray {
            ForEach(Array(items.enumerated()), id: \.offset) { k, item in
                if k > 0 { PCRule(inset: 16) }
                PEOIngredientRow(name: item.name, amount: huQuantity(item.amount, item.unit),
                                 kcal: Int(item.contribution.kcal.rounded()))
            }
        }
    }
}

/// **Why the score is what it is**: every dimension as a row with its bar and points (the weakest and the strongest
/// say so), a tap opens it in full; how sure the score is, as one quiet sentence; the recipe adds its own blocks.
struct PEOScorePage<Extra: View>: View {
    let entries: [DimensionEntry]
    let extremes: (weakest: String?, strongest: String?)
    let confidence: Double?
    let subject: ScoreSubject
    let onDimension: (DimensionEntry) -> Void
    let onClose: () -> Void
    @ViewBuilder var extra: Extra
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PEtelBackPage(title: "Miért ennyi?", onClose: onClose) {
            PCTray {
                ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                    if i > 0 { PCRule(inset: 16) }
                    Button { onDimension(e) } label: { row(e) }.buttonStyle(PCPress(tick: false))
                }
            }
            if let confidence, confidence > 0 {
                Text("Ezt az értékelést \(Int((confidence * 100).rounded())) %-os biztonsággal adom.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).padding(.horizontal, 4).padding(.top, -14)
            }
            extra
        }
    }

    private func row(_ e: DimensionEntry) -> some View {
        let weak = e.id == extremes.weakest, strong = e.id == extremes.strongest
        let mark = weak ? "leggyengébb pontja" : strong ? "legerősebb pontja" : nil
        let name = VStack(alignment: .leading, spacing: 2) {
            Text(e.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            if let mark { Text(mark).font(PCFont.footnote).foregroundStyle(weak ? PCHue.load.text : PCHue.recovery.text) }
        }
        let value = Text(e.points.map(String.init) ?? "–").font(PCFont.number(17, .semibold, relativeTo: .subheadline))
            .foregroundStyle(PC.ink).monospacedDigit().frame(minWidth: 30, alignment: .trailing)
        let bar = PCBar(fraction: Double(e.points ?? 0) / 100, hue: weak ? .load : .food, height: 6)
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    name
                    HStack(spacing: 12) { bar; value }
                }
            } else {
                HStack(spacing: 12) {
                    name
                    Spacer(minLength: 8)
                    bar.frame(width: 64)
                    value
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(e.name), \(subject.spokenPoints(e.points)) pont" + (mark.map { ", \(subject == .meal ? "az étkezés" : "a recept") \($0)" } ?? ""))
        .accessibilityHint("Megnyitja a szempont részleteit")
        .accessibilityAddTraits(.isButton)
    }
}
