#if DEBUG
import Foundation
import BoopCore

/// The action cards' simulator states (DEBUG, invented content): `-previewLayer chat -previewOpen chatCards
/// -chatCard move|meal|multi|more|skips|states`, `-chatCardEdit YES` opens the editing, `-previewOffline YES` = no net.
enum ChatCardPreview {
    static var scene: String { UserDefaults.standard.string(forKey: "chatCard") ?? "move" }

    private static func day(_ offset: Int) -> String {
        let c = Calendar.current
        let d = c.dateComponents([.year, .month, .day], from: c.date(byAdding: .day, value: offset, to: Date()) ?? Date())
        return String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0)
    }
    private static func card(_ type: String, _ payload: ChatActionPayload, status: String = "pending", reason: String? = nil) -> ChatAction {
        ChatAction(id: "pc-\(type)-\(status)", type: type, status: status, payload: payload, reason: reason,
                   expiresAt: Date().addingTimeInterval(6 * 3600), undoUntil: status == "done" ? Date().addingTimeInterval(3600) : nil)
    }
    private static func food(_ name: String, _ amount: Double, _ unit: String, per: Double, _ m: [Double], _ basis: String) -> ChatActionValue {
        .object(["source": .string("estimate"), "name": .string(name), "amount": .number(amount), "unit": .string(unit), "per": .number(per),
                 "kcal": .number(m[0]), "proteinG": .number(m[1]), "carbsG": .number(m[2]), "fatG": .number(m[3]), "amountBasis": .string(basis)])
    }

    static var water: ChatActionPayload { ["amountMl": .number(500), "date": .string(day(0)), "dayTotalMl": .number(1200)] }
    static var weight: ChatActionPayload {
        ["weightKg": .number(82.4), "date": .string(day(0)), "lastKg": .number(82.7), "lastDate": .string(day(-1))]
    }
    static var eggs: ChatActionPayload {
        ["slot": .string("breakfast"), "date": .string(day(0)), "items": .list([food("Tojás", 2, "db", per: 1, [78, 6.5, 0.6, 5.3], "stated")])]
    }
    static var lunch: ChatActionPayload {
        ["slot": .string("lunch"), "date": .string(day(0)), "time": .string("12:40"), "items": .list([
            food("Csirkemell, sült", 160, "g", per: 100, [165, 31, 0, 3.6], "stated"),
            food("Főtt rizs", 220, "g", per: 100, [130, 2.7, 28, 0.3], "estimated"),
            food("Vegyes saláta", 80, "g", per: 100, [60, 1.2, 4, 4.5], "usual")])]
    }
    /// This week, with the session today and the two days after it free.
    static var move: ChatActionPayload {
        let weekday = (Calendar.current.component(.weekday, from: Date()) + 5) % 7
        let from = min(weekday, 4)
        let days = (0..<7).map { i -> ChatActionValue in
            let gym = i == from || (i < from && i % 2 == 0)
            var o: ChatActionPayload = ["date": .string(day(i - weekday)), "gym": .bool(gym)]
            if !gym, i < from { o["label"] = .string("volleyball") }
            return .object(o)
        }
        return ["templateSessionId": .string("x"), "label": .string("Lábnap"), "fromDate": .string(day(from - weekday)), "fromTime": .string("17:30"),
                "toDate": .string(day(from + 1 - weekday)), "days": .list(days),
                "targets": .list([.string(day(from + 1 - weekday)), .string(day(from + 2 - weekday))])]
    }
    static var checkin: ChatActionPayload {
        ["date": .string(day(0)), "slotTime": .string("14:00"), "note": .string("Jobb, mint reggel."),
         "answers": .object(["energy": .number(7), "mood": .number(8), "stress": .number(3)])]
    }

    static var messages: [ChatMessage] {
        func me(_ id: String, _ t: String) -> ChatMessage { ChatMessage(id: id, mine: true, text: t) }
        func boop(_ id: String, _ t: String, _ a: [ChatAction] = []) -> ChatMessage { ChatMessage(id: id, mine: false, text: t, actions: a) }
        switch scene {
        case "meal":
            return [me("q1", "Ebédre csirkés rizst ettem, kb. egy tányérral, meg egy kis salátát."),
                    boop("a1", "Összeraktam. A rizs mennyiségét becsültem, azt érdemes megnézned.", [card("meal", lunch)])]
        case "multi":
            return [me("q1", "Ittam fél liter vizet, 82,4 voltam reggel, és ettem két tojást."),
                    boop("a1", "Három dolgot hallottam. Nézd át, és egyben beírom.", [card("water", water), card("weight", weight), card("meal", eggs)])]
        case "more":
            return [boop("a1", "Beírhatom így:", [card("checkin", checkin)]),
                    boop("a2", "A naplódba:", [card("journal", ["text": .string("Ma végre jól aludtam, és egész délelőtt éreztem a különbséget."), "date": .string(day(-1))])]),
                    boop("a3", "Lezárhatjuk a napot:", [card("day_close", ["date": .string(day(0)), "dayBalance": .number(7), "eveningEnergy": .number(5), "journalText": .string("Sűrű nap volt, de jó.")])])]
        case "skips":
            return [boop("a1", "Akkor ma pihenj:", [card("skip_workout", ["kind": .string("gym"), "label": .string("Lábnap"), "date": .string(day(0)), "time": .string("17:30"), "reason": .string("TIRED")])]),
                    boop("a2", "Korábbra tehetjük:", [card("workout_time", ["label": .string("Lábnap"), "date": .string(day(0)), "fromTime": .string("17:30"), "time": .string("16:00")])]),
                    boop("a3", "Ezt kihagyhatod:", [card("skip_meal", ["slot": .string("snack"), "ordinal": .number(1), "label": .string("Uzsonna"), "from": .string("15:30"), "to": .string("16:30"), "kcal": .number(320), "date": .string(day(0)), "reason": .string("NOT_HUNGRY")])]),
                    boop("a4", "Pihenj pár napot:", [card("recovery", ["category": .string("ILLNESS"), "estimate": .string("FEW_DAYS"), "startDate": .string(day(0))])])]
        case "states":
            return [boop("a1", "Beírva:", [card("water", water, status: "done"), card("meal", lunch, status: "undone"), card("weight", weight, status: "dismissed")]),
                    boop("a2", "Lejárt:", [card("move_workout", move, status: "expired", reason: "Azon a napon már van edzés.")]),
                    boop("a3", "A súlycélodat a saját oldalán állíthatod be:", [card("open_screen", ["screen": .string("suly"), "title": .string("Súly")])])]
        default:
            return [me("q1", "Nem tudom, menjek-e ma edzeni."),
                    boop("a1", "**5 óra 40 percet aludtál**, és ma lábnap van. Múlt kedden hasonló éjszaka után a felénél abbahagytad.\n\nFáradt vagy, vagy fáj is valami?"),
                    me("q2", "Csak fáradt vagyok."),
                    boop("a2", "Akkor nem hagynám ki, inkább holnapra tenném: 17 óra után szabad vagy.", [card("move_workout", move)])]
        }
    }
}

extension ChatAPI {
    /// Previews: a tap answers after half a second; `-chatCardFail YES` refuses it.
    func withPreviewCards() -> ChatAPI {
        let all = ChatCardPreview.messages.flatMap { $0.actionCards ?? [] }
        @Sendable func answer(_ id: String, _ status: String, _ edited: ChatActionPayload?) async throws -> ChatAction {
            try? await Task.sleep(for: .milliseconds(500))
            guard !UserDefaults.standard.bool(forKey: "chatCardFail"), let c = all.first(where: { $0.id == id }) else { throw PlanFetchError.server }
            return ChatAction(id: id, type: c.type, status: status, payload: edited ?? c.payload, undoUntil: Date().addingTimeInterval(3600))
        }
        var api = self
        api.confirmAction = { try await answer($0, "done", $1) }
        api.undoAction = { try await answer($0, "undone", nil) }
        api.dismissAction = { try await answer($0, "dismissed", nil) }
        return api
    }
}
#endif
