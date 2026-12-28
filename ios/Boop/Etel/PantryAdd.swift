import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// Putting a food on the shelf (B4 Task 13, spike `Kamra` add chips): four routes — barcode, link, label photo, by hand —
// and ONE confirm every route ends in. What a route reads (a scanned product, a page, a label) is only ever a proposal:
// the owner sees the numbers, fills what is missing, and taps once. A route that cannot read says so and never invents.

/// The add flow's state and decisions, apart from any view.
@MainActor @Observable
final class PantryAddModel {
    enum Stage: Equatable { case route, reading, confirm }
    /// `.adding` puts a new food on the shelf; `.replacing` is „Pontosítom": what a reader brings replaces the facts of
    /// that same food (an update, never a second food).
    enum Mode: Equatable { case adding, replacing(PantryRow) }

    let route: PantryAddRoute
    let mode: Mode
    /// The step the owner is on: an unknown barcode moves from the scan on to the label photo.
    private(set) var activeRoute: PantryAddRoute
    private(set) var stage: Stage
    var food: NewPantryFood
    private(set) var problem: String?
    /// The owner said "Jó így" to a reading that doubted itself.
    var looked = false
    private(set) var saving = false
    /// A barcode the owner scanned that nobody knew: it rides along with the label photo or the typed facts.
    private(set) var carriedCode: String?

    private let scraper: @Sendable (String) async throws -> NewPantryFood?
    private let labeler: @Sendable (Data) async throws -> NewPantryFood?
    private let saver: @Sendable (NewPantryFood) async throws -> PantryRow
    private let replacer: @Sendable (PantryRow, NewPantryFood) async throws -> PantryRow

    init(route: PantryAddRoute, mode: Mode = .adding, prefillName: String? = nil,
         scraper: @escaping @Sendable (String) async throws -> NewPantryFood?,
         labeler: @escaping @Sendable (Data) async throws -> NewPantryFood?,
         saver: @escaping @Sendable (NewPantryFood) async throws -> PantryRow,
         replacer: @escaping @Sendable (PantryRow, NewPantryFood) async throws -> PantryRow = { _, _ in throw FoodFetchError.unauthorized }) {
        self.route = route; self.mode = mode; self.activeRoute = route; self.scraper = scraper; self.labeler = labeler
        self.saver = saver; self.replacer = replacer
        switch mode {
        case .adding: food = NewPantryFood(name: prefillName ?? "", origin: .manual)
        case .replacing(let row): food = NewPantryFood(replacing: row)
        }
        stage = route == .manual ? .confirm : .route
    }

    convenience init(route: PantryAddRoute, food: FoodClient, mode: Mode = .adding, prefillName: String? = nil) {
        self.init(route: route, mode: mode, prefillName: prefillName,
                  scraper: { try await food.scrapeFood(url: $0) }, labeler: { try await food.readLabel($0) },
                  saver: { try await food.addFood($0) }, replacer: { try await food.replaceFood($0, with: $1) })
    }

    var isReplacing: Bool { if case .replacing = mode { true } else { false } }

    /// Whether the confirm can save, and what holds it.
    var canSave: Bool { pantryAddReady(food) && (!pantryAddNeedsLook(food) || looked) && !saving }
    var needsLook: Bool { pantryAddNeedsLook(food) }
    var missingMacros: [String] { pantryAddMissing(food) }

    // MARK: routes

    /// A scanned or typed product the lookup found: straight to the confirm.
    func scanned(_ item: LookupItem) {
        food = keepingName(NewPantryFood(scanned: item)); looked = false; problem = nil; stage = .confirm
    }

    /// „Pontosítom" keeps the food's own name when the reader brings none (a label photo often has no name on it).
    private func keepingName(_ f: NewPantryFood) -> NewPantryFood {
        guard case .replacing(let row) = mode, f.name.trimmingCharacters(in: .whitespaces).isEmpty else { return f }
        var named = f; named.name = row.name
        return named
    }

    /// An unknown code goes on to the label photo, carrying the code.
    func carry(code: String, to next: PantryAddRoute) {
        carriedCode = code; activeRoute = next; problem = nil; stage = .route
    }

    /// An unknown code goes on with the owner's own words: the confirm opens empty, the code stays.
    func typeFacts(code: String?) {
        carriedCode = code
        var f = NewPantryFood(origin: .manual); f.barcode = code
        food = keepingName(f); looked = false; problem = nil; stage = .confirm
    }

    func readLink(_ raw: String) async {
        let url = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard url.lowercased().hasPrefix("http://") || url.lowercased().hasPrefix("https://"), url.count >= 12 else {
            problem = "Ez nem weboldal-cím — http:// vagy https:// kell az elejére."
            return
        }
        stage = .reading; problem = nil
        await read(nothing: "Az oldalon nem találtam tápérték-adatot. Próbálj másik oldalt, vagy fotózd le a címkét.") { try await self.scraper(url) }
    }

    /// The label photo, shrunk to what the server takes.
    func readLabel(_ data: Data?) async {
        guard let data, let jpeg = await Task.detached(operation: { MealPhoto.jpeg(from: data) }).value else {
            problem = "Ezt a képet nem tudtam megnyitni."
            return
        }
        stage = .reading; problem = nil
        await read(nothing: "A képen nem látok olvasható tápérték-táblát. Fotózd le élesebben, vagy vidd be kézzel.") { try await self.labeler(jpeg) }
    }

    private func read(nothing: String, _ work: () async throws -> NewPantryFood?) async {
        do {
            if var f = try await work() {
                if let code = carriedCode, f.barcode == nil { f.barcode = code }
                food = keepingName(f); looked = false; stage = .confirm
            } else {
                stage = .route; problem = nothing
            }
        } catch FoodFetchError.offline {
            stage = .route; problem = "Nincs net — ehhez kell. Próbáld újra, ha van jel."
        } catch FoodFetchError.unavailable {
            stage = .route; problem = "Most nem tudom elolvasni — a szolgáltatás nem válaszolt. Próbáld újra, vagy vidd be kézzel."
        } catch FoodFetchError.rejected {
            stage = .route; problem = "Ezt nem tudom elolvasni. Próbálj másikat, vagy vidd be kézzel."
        } catch {
            stage = .route; problem = "Most nem sikerült. Próbáld újra."
        }
    }

    func back() { stage = .route; problem = nil }

    // MARK: the save

    /// The owner's tap. Returns the shelf row on success, nil with `problem` set when it did not go through.
    func save() async -> PantryRow? {
        guard canSave else { return nil }
        saving = true; problem = nil; defer { saving = false }
        do {
            switch mode {
            case .adding: return try await saver(food)
            case .replacing(let row): return try await replacer(row, food)
            }
        }
        catch FoodFetchError.offline { problem = "Nincs net — a számok itt maradnak, próbáld újra, amint van." }
        catch FoodFetchError.conflict { problem = isReplacing ? "Ez a vonalkód már egy másik ételé." : "Ilyen nevű étel már van — adj neki más nevet." }
        catch FoodFetchError.rejected { problem = "A szerver nem fogadta el ezeket az adatokat. Nézd át a számokat." }
        catch FoodFetchError.unauthorized { problem = "Újra be kell jelentkezned, aztán mentsd újra." }
        catch { problem = "Nem sikerült felvenni — próbáld újra." }
        return nil
    }
}

// MARK: - The sheet

struct PantryAddSheet: View {
    let route: PantryAddRoute
    let profile: SensitivityProfile?
    /// The name the form opens with (a review row whose quick add could not bind its name).
    var prefillName: String? = nil
    /// „Pontosítom": the food whose facts this form replaces.
    var replacing: PantryRow? = nil
    let onSaved: (PantryRow) -> Void
    @Environment(\.foodClient) private var foodClient

    var body: some View {
   // mezo-r36n9.421.64
        PKMAddDoor(route: route, profile: profile, prefillName: prefillName, replacing: replacing, onSaved: onSaved)
            .environment(\.pcSkin, .etel).presentationBackground { PCGround(lean: .pale).environment(\.pcSkin, .etel) }
    }

}

