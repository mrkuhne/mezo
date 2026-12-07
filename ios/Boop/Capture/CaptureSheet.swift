import SwiftUI
import BoopDesign

/// What a tap on the "+" sheet asks for: one of the daily loop's covers, the meal composer at an entrance, the cash
/// expense, one of the quick log's own sheets, or an area to open.
enum CapturePick: Equatable {
    case cover(RitmusCover)
    /// The meal composer, at an entrance (the "+" sheet's food chips and its free-text line).
    case meal(MealStart.Entrance, text: String)
    /// Pénz L5: a cash expense, through the outbox.
    case penzExpense
    /// One of the quick log's own sheets (`mezo-r36n9.154`, `QuickSheets.swift`).
    case quick(QuickLog)
    /// An area to open — the "Edzés indítása" tile lands on the Edzés room, where today's workout starts.
    case area(Hue)
    /// The Emlékeztetők page (the "Emlékeztető" door, `mezo-r36n9.172`): always reachable, even on a day with no reminder;
    /// a new one is made with the page's own "+".
    case reminder

    /// What the shell opens for a pick: the composer's start (nil for everything else).
    var mealStart: MealStart? {
        if case .meal(let entrance, let text) = self { MealStart(entrance: entrance, text: text) } else { nil }
    }
}

/// The quick log's own sheets: the web app's doors that are neither a cover, nor the composer, nor an area.
enum QuickLog: String, CaseIterable, Identifiable {
    case water, supplements, sport, weight, sleep, journal
    var id: String { rawValue }
}

/// Opens the meal composer from inside a page (Ma's Fuel quick actions); the sheet itself hangs on the shell.
private struct OpenMealKey: EnvironmentKey { static let defaultValue: @MainActor @Sendable (MealStart) -> Void = { _ in } }
extension EnvironmentValues {
    var openMeal: @MainActor @Sendable (MealStart) -> Void {
        get { self[OpenMealKey.self] }
        set { self[OpenMealKey.self] = newValue }
    }
}

/// Opens the "+" sheet from inside a page (the home screen's own quick-log button); the sheet hangs on the shell.
private struct OpenCaptureKey: EnvironmentKey { static let defaultValue: @MainActor @Sendable () -> Void = {} }
extension EnvironmentValues {
    var openCapture: @MainActor @Sendable () -> Void {
        get { self[OpenCaptureKey.self] }
        set { self[OpenCaptureKey.self] = newValue }
    }
}

/// Opens one door of the quick log straight from a page (the home screen's quick doors, `mezo-r36n9.157`): the
/// shell handles the pick exactly as it handles a tap on the "+" sheet, only with no sheet to wait for.
private struct OpenPickKey: EnvironmentKey { static let defaultValue: @MainActor @Sendable (CapturePick) -> Void = { _ in } }
extension EnvironmentValues {
    var openPick: @MainActor @Sendable (CapturePick) -> Void {
        get { self[OpenPickKey.self] }
        set { self[OpenPickKey.self] = newValue }
    }
}

/// The global "+": everything the web app's quick log could record, on one sheet (owner 2026-11-24, `mezo-r36n9.154`).
/// The meal chips open the composer (B4); the nine doors below are the web's nine plus the cash expense (Pénz L5):
/// Check-in opens its cover, "Edzés indítása" opens the Edzés room, the rest are the quick log's own sheets.
struct CaptureSheet: View {
    let onPick: (CapturePick) -> Void
    @State private var text = ""

    var body: some View {
        VKSheetFrame(tone: .ma, eyebrow: "Rögzítés", title: "Mit rögzítesz?") {
            VKCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        VKGlyphDisc(icon: "fork.knife", hue: VK.carbs, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Étkezés").font(.headline).foregroundStyle(VK.ink)
                            Text("Boop kiszámolja, és megmondja, belefér-e").font(.footnote).foregroundStyle(VK.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    HStack(spacing: 8) {
                        ForEach(Self.foodChips, id: \.title) { chip($0.title, $0.pick) }
                    }
                }
            }

            doorGrid

            HStack(spacing: 10) {
                TextField("", text: $text, prompt: Text("Mondd vagy írd: ebéd, csirke rizzsel…").foregroundStyle(VK.ink3))
                    .font(.body).foregroundStyle(VK.ink)
                    .submitLabel(.send)
                    .onSubmit {
                        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        onPick(.meal(.text, text: words))
                    }
                VKBoopDot(size: 24)
            }
            .padding(.horizontal, 18).frame(minHeight: 54)
            .glassEffect(.regular, in: .capsule)
            .padding(.top, 4)
        }
    }

    /// The doors in rows of three; the last row, when it is short, sits in the middle.
    private var doorGrid: some View {
        let rows = stride(from: 0, to: Self.doors.count, by: 3).map { Array(Self.doors[$0..<min($0 + 3, Self.doors.count)]) }
        return VStack(spacing: 10) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 10) {
                    // a lone last tile sits in the middle: an empty cell of its own width on each side
                    if row.count == 1 { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                    ForEach(row, id: \.title) { door($0) }
                    if row.count == 1 { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    /// The meal chips on the sheet: the core only (spec §5.8, `mezo-r36n9.288.3`) — Recept and Kamra belong to a
    /// hidden area and wait in `allFoodChips`.
    nonisolated static var foodChips: [(glyph: String, title: String, pick: CapturePick)] { allFoodChips.filter { !HiddenAreas.isHidden($0.pick) } }

    /// Every meal chip, all real: each opens the composer at its entrance (the barcode one lands on the scanner).
    static let allFoodChips: [(glyph: String, title: String, pick: CapturePick)] = [
        ("camera-ink", "Fotó", .meal(.photo, text: "")), ("pen-sun", "Szöveg", .meal(.text, text: "")),
        ("search-ink", "Vonalkód", .meal(.barcode, text: "")), ("book-sage", "Recept", .meal(.recipe, text: "")),
        ("bowl-sage", "Kamra", .meal(.pantry, text: "")), ("cup-cream", "Ital", .meal(.drink, text: "")),
    ]

    /// The doors on the sheet: the core only (spec §5.8, `mezo-r36n9.288.3`) — Kiadás and Emlékeztető belong to hidden
    /// areas and wait in `allDoors`.
    nonisolated static var doors: [(glyph: String, title: String, sub: String, pick: CapturePick)] { allDoors.filter { !HiddenAreas.isHidden($0.pick) } }

    /// The web app's nine quick-log doors (`docs/features/today.md` §Quick capture, less Étkezés which is the card
    /// above) plus the cash expense — every one real.
    static let allDoors: [(glyph: String, title: String, sub: String, pick: CapturePick)] = [
        ("drop-sky", "Víz", "egy koppintás", .quick(.water)),
        ("leaf-sage", "Kiegészítők", "bevettem", .quick(.supplements)),
        ("dumbbell-ink", "Edzés indítása", "a mai terv szerint", .area(.mozgas)),
        ("ball-sun", "Sport", "röpi, futás, bármi", .quick(.sport)),
        ("scale-ink", "Súly", "mérés felvétele", .quick(.weight)),
        ("spark-cream", "Check-in", "fél perc", .cover(.checkin)),
        ("book-sage", "Napló", "egy sor, bármikor", .quick(.journal)),
        ("moon-cream", "Alvás", "éjszaka kézzel", .quick(.sleep)),
        ("e-penz", "Kiadás", "készpénz", .penzExpense),
        ("bell-cream", "Emlékeztető", "bármire", .reminder),
    ]

    private func chip(_ title: String, _ pick: CapturePick) -> some View {
        Button { onPick(pick) } label: {
            VStack(spacing: 6) {
                Image(systemName: Self.icon(pick)).font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink)
                    .accessibilityHidden(true)
                Text(title).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity).frame(minHeight: 64)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.08)))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func door(_ d: (glyph: String, title: String, sub: String, pick: CapturePick)) -> some View {
        VKTile(icon: Self.icon(d.pick), hue: Self.hue(d.pick), title: d.title, sub: d.sub) { onPick(d.pick) }
    }

    /// The new look's glyph for a pick (SF Symbols, filled — spec §11).
    static func icon(_ pick: CapturePick) -> String {
        switch pick {
        case .meal(let e, _):
            switch e {
            case .photo: "camera.fill"
            case .text: "pencil"
            case .barcode: "barcode.viewfinder"
            case .recipe: "book.fill"
            case .pantry: "cabinet.fill"
            case .drink: "cup.and.saucer.fill"
            default: "fork.knife"
            }
        case .quick(let q):
            switch q {
            case .water: "drop.fill"
            case .supplements: "pills.fill"
            case .sport: "sportscourt.fill"
            case .weight: "scalemass.fill"
            case .sleep: "moon.fill"
            case .journal: "square.and.pencil"
            }
        case .area: "dumbbell.fill"
        case .cover: "checkmark.bubble.fill"
        case .penzExpense: "banknote.fill"
        case .reminder: "bell.fill"
        }
    }

    /// The disc colour of a door: the score hue it feeds (load orange, sleep violet, recovery green), food macros' warm.
    static func hue(_ pick: CapturePick) -> Color {
        switch pick {
        case .quick(.water): VK.fat
        case .quick(.supplements): VK.regen
        case .quick(.sport), .area: VK.terheles
        case .quick(.weight): VK.regen2
        case .quick(.sleep): VK.alvas2
        case .quick(.journal), .cover: VK.terheles2
        default: VK.ink2
        }
    }
}
