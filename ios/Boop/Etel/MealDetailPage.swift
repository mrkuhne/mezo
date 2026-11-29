import SwiftUI
import BoopCore
import BoopDesign

// A logged meal's own page (mezo-r36n9.184, spec §5.3): the photo head, the numbers, what it was made of, Boop's
// evaluation; Javítás · Törlés at the bottom. Javítás opens the composer pre-filled from this page; Törlés closes the
// page and the room takes the meal off with a few seconds of Visszavonás.

struct MealDetailPage: View {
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
    @State private var composer: MealStart?
    /// The page is a full-screen cover: the room's sheets and toast cannot show over it, so it keeps its own.
    @State private var openDim: ScoreDimension?
    @State private var glucoseOpen = false
    @State private var toast: String?
    private let hue = Hue.fuel

    private var meal: BoopCore.Meal { store.day?.meals.first { $0.id == initial.id } ?? initial }
    private var title: String { mealTitle(meal, slotLabel: label) }
    private var online: Bool { ritmus?.online ?? true }
    private var photo: Image? { store.photos[meal.id].map { Image(uiImage: $0) } }
    private var time: String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.locale = Locale(identifier: "hu_HU"); return f.string(from: meal.loggedAt)
    }

    var body: some View {
        NKAreaSubPage(hue: hue, crumb: "Étel", eyebrow: "Étkezés", title: title, photo: photo, onBack: onClose) {
            VStack(spacing: 12) {
                header
                MealScoreSpike(meal: meal, coach: store.coach[meal.id], onOpen: { openDim = $0 }, onGlucose: { glucoseOpen = true })
                if !meal.items.isEmpty { ingredients }
                Color.clear.frame(height: online ? 90 : 120)
            }
        }
        .overlay(alignment: .bottom) { actionBar }
        .blur(radius: openDim == nil && !glucoseOpen ? 0 : 14)
        .sheet(item: Binding(get: { [c = composer] in c }, set: { composer = $0 })) { start in
            MealComposerSheet(start: start) { line in
                composer = nil
                if let line { toast = line }
                onSaved()
            }
            .presentationDetents([.large])
            .presentationBackground(NK.ground)
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
        }
        .sheet(item: Binding(get: { [d = openDim] in d }, set: { openDim = $0 })) { d in
            let ex = dimensionExtremes(meal.breakdown?.dimensions ?? [])
            RecipeDimensionDetail(dimension: d, isWeak: d.id == ex.weakest, isStrong: d.id == ex.strongest,
                                  tips: MealScoreSpike.tips(meal, store.coach[meal.id]).filter { $0.dimension == d.id },
                                  close: { openDim = nil }, forMeal: true, coachNote: store.coach[meal.id]?.dimensionNotes[d.id])
        }
        #if DEBUG
        .task {   // spike review: -mealDim micro
            guard let id = UserDefaults.standard.string(forKey: "mealDim") else { return }
            try? await Task.sleep(for: .milliseconds(1500))
            openDim = meal.breakdown?.dimensions.first { $0.id == id }
        }
        #endif
        .sheet(isPresented: Binding(get: { [g = glucoseOpen] in g }, set: { glucoseOpen = $0 })) {
            GlucoseDetail(band: GlucoseBand(meal: meal), aiTips: store.coach[meal.id]?.glucoseTips, close: { glucoseOpen = false })
        }
        .nkToast($toast)
    }

    /// Which meal, when, how many parts; the numbers as on the recipe page.
    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            NKFlowRow(spacing: 6, rowSpacing: 6) {
                EtelPill(text: label, glyph: "bowl-cream", tone: .hue)
                EtelPill(text: time, glyph: "clock-ink")
                if !meal.items.isEmpty { EtelPill(text: "\(meal.items.count) tétel") }
            }
            VStack(alignment: .leading, spacing: 8) {
                NKMono("EZ AZ ÉTKEZÉS")
                EtelMacroTiles(kcal: meal.macros.kcal, p: meal.macros.p, c: meal.macros.c, f: meal.macros.f)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).nkGlass()
    }

    /// What it was made of: the recipe parts under their recipe's name, then the foods logged on their own.
    private var ingredients: some View {
        let groups = recipePartGroups(meal)
        let loose = meal.items.filter { !($0.source == "pantry" && $0.recipeId != nil) }
        return EtelSheetCard(label: "MIBŐL ÁLLT", trailing: "\(meal.items.count) tétel") {
            ForEach(groups, id: \.recipeId) { group in
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        NKGlyph("book-sage", .white.opacity(0.7), size: 13)
                        Text("\(group.name) receptből").nkFont(13.5, .medium).foregroundStyle(.white.opacity(0.85))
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
                if k > 0 { Rectangle().fill(.white.opacity(0.07)).frame(height: 0.5) }
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle().fill(Hue.fuel.glow.opacity(0.7)).frame(width: 5, height: 5).offset(y: -3)
                    Text(item.name).nkFont(15).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(huQuantity(item.amount, item.unit)).font(.custom(Lagy.outfitFamily, size: 15).weight(.medium))
                            .foregroundStyle(.white.opacity(0.85)).monospacedDigit()
                        Text("\(huInt(Int(item.contribution.kcal.rounded()))) kcal").nkFont(11.5).foregroundStyle(.white.opacity(0.5))
                    }
                }
                .padding(.vertical, 9)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var actionBar: some View {
        VStack(spacing: 8) {
            if !online {
                Text(etelEditOfflineLine).nkFont(13).foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                Button { composer = MealStart(entrance: .edit, editing: meal) } label: {
                    Label("Javítás", systemImage: "pencil").nkFont(15, .semibold).foregroundStyle(NK.ground)
                        .frame(maxWidth: .infinity, minHeight: 50).background(Capsule().fill(.white.opacity(0.95)))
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
                        .background(Capsule().fill(NK.ground).overlay(Capsule().fill(.white.opacity(0.08))).overlay(Capsule().stroke(.white.opacity(0.16))))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Törli az étkezést; néhány másodpercig visszavonható")
            }
            .disabled(!online)
            .opacity(online ? 1 : 0.45)
        }
        .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 8)
        .background(LinearGradient(colors: [.clear, NK.ground.opacity(0.9)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }
}

/// Correction and delete need the net in this slice (no outbox path for them).
let etelEditOfflineLine = "Javítani és törölni net kell — most nincs."
