import SwiftUI
import BoopCore
import BoopDesign

// A logged meal's own page in the recipe page's look (mezo-r36n9.227, decision #156): the photo head, the numbers,
// Boop's evaluation, its eight dimensions, the blood-sugar response, what it was made of; Javítás · Törlés at the bottom. Javítás opens the composer pre-filled from this page; Törlés closes the
// page and the room takes the meal off with a few seconds of Visszavonás.

struct MealDetailPage: View {
    /// The room look the page was opened with (Étel or Kaja); its drawers keep it.
    @Environment(\.nkRoomLook) var look
    let store: EtelStore
    /// The meal as it was when the page opened; after a correction the page reads it again from the day by id.
    let initial: BoopCore.Meal
    let label: String
    /// The composer saved over the meal: the room reloads the day (the page shows the toast itself).
    let onSaved: () -> Void
    /// Törlés: the page is already closing; the room starts the deferred delete.
    let onDelete: (BoopCore.Meal, String) -> Void
    let onClose: () -> Void
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State var composer: MealStart?
    /// The page is a full-screen cover: the room's sheets and toast cannot show over it, so it keeps its own.
    @State var drawer: MealDrawer?
    @State var toast: String?

    var meal: BoopCore.Meal { store.day?.meals.first { $0.id == initial.id } ?? initial }
    var coach: MealCoach? { store.coach[meal.id] }
    private var isDrink: Bool { meal.slot == "drink" }
    var title: String { mealTitle(meal, slotLabel: label) }
    var online: Bool { ritmus?.online ?? true }
    /// The head: the large picture (own photo, else the one recipe's), the row picture while it loads; nil = the sky.
    private var photo: Image? { (store.largeKey(of: meal).flatMap(store.large) ?? store.picture(of: meal)).map { Image(uiImage: $0) } }
    private var time: String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.locale = Locale(identifier: "hu_HU"); return f.string(from: meal.loggedAt)
    }

    /// The face: Porcelán with the „Új kinézet" switch on (`Porcelan/EtelOldalak/PMealPage.swift`), else this one —
    /// one state, one store, one composer; every host that opens a meal lands on the face the switch picks.
    var body: some View {
        if PorcelanLook.on { porcelain } else { classic }
    }

    private var classic: some View {
        NKAreaSubPage(hue: .fuel, crumb: look.card?.shine == true ? "Kaja" : "Étel", eyebrow: isDrink ? "Ital" : "Étkezés", title: title, photo: photo, onBack: onClose) {
            VStack(spacing: 12) {
                facts
                    // Only a picture that exists is asked for in page size; it never reloads the day.
                    .task(id: store.largeKey(of: meal)) {
                        if let key = store.largeKey(of: meal), let food = store.currentFood, meal.hasPhoto || store.picture(of: meal) != nil {
                            await store.loadLarge(key, food: food)
                        }
                    }
                score
                if !meal.items.isEmpty { ingredients }
                // no spacer for the action bar: `NKAreaSubPage` already ends in 320 pt of padding and landscape
            }
        }
        .overlay(alignment: .bottom) { actionBar }
        // Keeps one container under the blur. Without it the scroll view moves to another one as the blur ends, and
        // mid-drag that leaves the tiles' tap areas 62 pt off (mezo-r36n9.245).
        .geometryGroup()
        .blur(radius: drawer == nil ? 0 : 14)
        .animation(reduceMotion ? nil : .snappy, value: drawer == nil)
        .sheet(item: Binding(get: { [c = composer] in c }, set: { composer = $0 })) { start in
            MealComposerSheet(start: start, look: look.card?.shine == true ? EtelLook.kaja : EtelLook.room) { saved in
                composer = nil
                // A correction is always a toast (spec §5.1): no meal sheet here.
                if let line = saved?.toast { toast = line }
                onSaved()
            }
            .presentationDetents([.large])
            .presentationBackground { EtelGround() }
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
        }
        // A real sheet, never a panel drawn over the page: its drag-down may close only itself (decision #143).
        .sheet(item: Binding(get: { [d = drawer] in d }, set: { drawer = $0 })) { drawerContent($0).environment(\.nkRoomLook, look) }
        .nkToast($toast)
        #if DEBUG
        // Simulator review: `-mealDim context` opens that dimension's drawer, `-mealDim glucose` the blood-sugar one.
        .task {
            guard let id = UserDefaults.standard.string(forKey: "mealDim") else { return }
            try? await Task.sleep(for: .milliseconds(1000))
            if Task.isCancelled { return }
            drawer = id == "glucose" ? .glucose : dimensionRow(meal).first { $0.id == id }.map(MealDrawer.dimension)
        }
        #endif
    }

    /// Which meal, when, how many foods; then its numbers.
    private var facts: some View {
        VStack(alignment: .leading, spacing: 14) {
            NKFlowRow(spacing: 6, rowSpacing: 6) {
                EtelPill(text: label, glyph: "bowl-cream", tone: .hue)
                EtelPill(text: time, glyph: "clock-ink")
                if !meal.items.isEmpty { EtelPill(text: "\(meal.items.count) tétel") }
            }
            VStack(alignment: .leading, spacing: 8) {
                NKMono(isDrink ? "EZ AZ ITAL" : "EZ AZ ÉTKEZÉS")
                EtelMacroTiles(kcal: meal.macros.kcal, p: meal.macros.p, c: meal.macros.c, f: meal.macros.f)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nkGlass()
    }

    // MARK: the score

    /// Boop's evaluation, the eight dimensions, then the blood-sugar response. Always eight tiles; no blood-sugar card
    /// when the carbs are unknown.
    @ViewBuilder private var score: some View {
        let entries = dimensionRow(meal)
        let extremes = mealExtremes(meal)
        let points = mealPagePoints(meal)
        ScoreHeroCard(entries: entries, score: points, verdict: mealVerdict(meal, coach: coach),
                      confidence: meal.breakdown?.confidence, trailing: "erre az étkezésre",
                      rosetteLabel: mealRosetteLabel(points)) {
            if let summary = mealSummary(meal, coach: coach) {
                Text(summary).nkFont(14.5).lineSpacing(3).foregroundStyle(VK.fg.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            }
        }
        ScoreTilesCard(entries: entries, weakest: extremes.weakest, strongest: extremes.strongest) { drawer = .dimension($0) }
        if let response = glucoseResponse(of: meal) { GlucoseCard(response: response) { drawer = .glucose } }
    }

    @ViewBuilder private func drawerContent(_ open: MealDrawer) -> some View {
        switch open {
        case .dimension(let entry):
            let extremes = mealExtremes(meal)
            ScoreDimensionDetail(entry: entry, subject: .meal, isWeak: entry.id == extremes.weakest, isStrong: entry.id == extremes.strongest,
                                 tips: (meal.breakdown?.improve ?? []).filter { $0.dimension == entry.id },
                                 note: mealDimensionNote(entry, coach: coach), close: { drawer = nil })
        case .glucose:
            if let response = glucoseResponse(of: meal) {
                GlucoseDetail(response: response, coachTips: coach?.glucoseTips, close: { drawer = nil })
            }
        }
    }

    // MARK: the foods

    /// What it was made of: the recipe parts under their recipe's name, then the foods logged on their own.
    private var ingredients: some View {
        let groups = recipePartGroups(meal)
        let loose = meal.items.filter { !($0.source == "pantry" && $0.recipeId != nil) }   // what the groups leave out
        return EtelSheetCard(label: "MIBŐL ÁLLT") {
            ForEach(groups, id: \.recipeId) { group in
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        NKGlyph("book-sage", VK.fg.opacity(0.7), size: 13)
                        Text("\(group.name) receptből").nkFont(13.5, .medium).foregroundStyle(VK.fg.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    rows(group.items)
                }
            }
            if !loose.isEmpty { rows(loose) }
        }
    }

    private func rows(_ items: [MealItem]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { k, item in
                if k > 0 { Rectangle().fill(VK.fg.opacity(0.07)).frame(height: 0.5) }
                EtelIngredientRow(name: item.name, amount: huQuantity(item.amount, item.unit),
                                  detail: "\(huInt(Int(item.contribution.kcal.rounded()))) kcal", stacked: typeSize.isAccessibilitySize)
            }
        }
    }

    private var actionBar: some View {
        VStack(spacing: 8) {
            if !online {
                Text(etelEditOfflineLine).nkFont(13).foregroundStyle(VK.fg.opacity(0.75))
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                Button { composer = MealStart(entrance: .edit, editing: meal) } label: {
                    Label("Javítás", systemImage: "pencil").nkFont(15, .semibold).foregroundStyle(NK.ground)
                        .frame(maxWidth: .infinity, minHeight: 50).background(Capsule().fill(VK.fg.opacity(0.95)))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Megnyitja a rögzítőt kitöltve, és erre az étkezésre ment")
                Button {
                    let m = meal, t = title
                    onClose()
                    onDelete(m, t)
                } label: {
                    Label("Törlés", systemImage: "trash").nkFont(15, .medium).foregroundStyle(Color(red: 1, green: 0.62, blue: 0.58))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Capsule().fill(NK.ground).overlay(Capsule().fill(VK.fg.opacity(0.08))).overlay(Capsule().stroke(VK.fg.opacity(0.16))))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Törli az étkezést; néhány másodpercig visszavonható")
            }
            .disabled(!online)
            .opacity(online ? 1 : 0.45)
        }
        .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 8)
        // Offline only: covers the page behind the line and the dimmed buttons (decision #175). It fades in from 24 pt
        // above the bar and is solid where the line starts; it takes no touches.
        .background {
            if !online {
                VStack(spacing: 0) {
                    LinearGradient(colors: [NK.ground.opacity(0), NK.ground], startPoint: .top, endPoint: .bottom).frame(height: 36)
                    NK.ground
                }
                .padding(.top, -24)
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }
        }
        .background(LinearGradient(colors: [.clear, NK.ground.opacity(0.9)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }
}

/// Correction and delete need the net in this slice (no outbox path for them).
let etelEditOfflineLine = "Javítani és törölni net kell — most nincs."
