import SwiftUI
import BoopCore
import BoopDesign

// Receptműhely: Boop invents a recipe from what the owner asks for, within his own rules. One stateless chat turn at a
// time (the server stores nothing); the draft it ends with goes through the same review and the same one save as an import.

/// The workshop's conversation, apart from any view.
@MainActor @Observable
final class WorkshopModel {
    private(set) var messages: [WorkshopChatMessage] = []
    private(set) var draft: WorkshopDraft?
    var input = ""
    private(set) var busy = false
    private(set) var problem: String?

    private let turn: @Sendable (String, [WorkshopChatMessage], WorkshopDraft?) async throws -> WorkshopReply

    init(turn: @escaping @Sendable (String, [WorkshopChatMessage], WorkshopDraft?) async throws -> WorkshopReply) { self.turn = turn }

    /// The server's own limits: 2000 characters a message, 20 messages of history.
    static let maxMessage = 2000
    static let maxHistory = 20

    var canSend: Bool { !busy && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func send(_ text: String? = nil) async {
        let said = String((text ?? input).trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxMessage))
        guard !busy, !said.isEmpty else { return }
        busy = true; problem = nil
        let history = Array(messages.suffix(Self.maxHistory))
        messages.append(WorkshopChatMessage(fromUser: true, text: said))
        input = ""
        defer { busy = false }
        do {
            let reply = try await turn(said, history, draft)
            messages.append(WorkshopChatMessage(fromUser: false, text: reply.reply))
            draft = reply.draft
        } catch let e as FoodFetchError {
            // the owner's words are not lost: back into the field, ready to send again
            messages.removeLast(); input = said
            problem = workshopProblemLine(e)
        } catch {
            messages.removeLast(); input = said
            problem = workshopProblemLine(.server)
        }
    }
}

func workshopProblemLine(_ e: FoodFetchError) -> String {
    switch e {
    case .offline: "Nincs net. Amit írtál, itt maradt — küldd el újra, ha van."
    case .unauthorized: "A belépésed lejárt — lépj be újra."
    case .unavailable: "Boop most nem érhető el, ezért nem tud receptet kitalálni. Próbáld újra később."
    case .rejected: "Ezt most nem tudom elküldeni. Írd át egy kicsit."
    default: "Most nem jön válasz. Amit írtál, itt maradt — próbáld újra."
    }
}

/// The workshop sheet; when the owner opens the draft for review, the same review body an import ends in takes over.
struct RecipeWorkshopSheet: View {
    @State private var model: WorkshopModel
    @State private var reviewing: RecipeImportModel?
    private let profile: SensitivityProfile?
    private let makeReview: (WorkshopDraft) -> RecipeImportModel
    let onSaved: (Recipe) -> Void
    /// Sent as the first message when the sheet opens (the Rutin wizard's „írj recepteket ezekből").
    private let ask: String?
    @FocusState private var typing: Bool

    init(food: FoodClient?, profile: SensitivityProfile?, ask: String? = nil, onSaved: @escaping (Recipe) -> Void) {
        self.ask = ask
        _model = State(initialValue: WorkshopModel(turn: { message, history, draft in
            guard let food else { throw FoodFetchError.unauthorized }
            return try await food.workshop(message: message, history: history, draft: draft)
        }))
        makeReview = { draft in
            RecipeImportModel(mode: .text, food: food, review: RecipeReview(workshop: draft), eyebrow: "RECEPTMŰHELY")
        }
        self.onSaved = onSaved
        self.profile = profile
    }

    #if DEBUG
    private func debugAsk() async {
        guard let ask = UserDefaults.standard.string(forKey: "etelWorkshopAsk"), model.messages.isEmpty else { return }
        await model.send(ask)
    }
    #endif

    private let starters = ["Magas fehérjetartalmú vacsora, 20 perc alatt", "Edzés előtti falat, könnyű", "Gyors reggeli laktózmentesen"]

    var body: some View {
        sheet
            .task { if let ask, model.messages.isEmpty { await model.send(ask) } }
        #if DEBUG
            .task { await debugAsk() }
        #endif
    }

    /// Porcelán (row 14b, `mezo-r36n9.421.61`): the switch picks the face; the models and the first message are shared.
    private var sheet: some View {
        Group {
            PRecipeWorkshop(model: model, reviewing: $reviewing, profile: profile, starters: starters, makeReview: makeReview, onSaved: onSaved)
        }
        .reviewFoodForm(reviewing, profile: profile)
    }

}
