#if DEBUG
import Foundation
import HTTPTypes
import OpenAPIRuntime
import UIKit

/// Simulator review only (`-preview shell|onboarding`): the Wearable endpoints and the morning brief answer locally,
/// so the connect flow can be walked without a server (the Mac's firewall blocks the simulator app).
struct PreviewTransport: ClientTransport {
    /// What the review has changed so far (DEBUG preview only): a moved session and the judged observations.
    nonisolated(unsafe) private static var movedTime: String?
    nonisolated(unsafe) private static var decided: Set<String> = []
    /// B7: his event labels in the review (event key → drains | neutral | feeds).
    /// The event labels the preview "server" holds. `-previewCapacityLabelled YES` starts with two already stored (as
    /// if he labelled them before a relaunch): the rows must show them from the brief, not from this session's taps.
    nonisolated(unsafe) private static var capacityLabels: [String: String] =
        UserDefaults.standard.bool(forKey: "previewCapacityLabelled")
            ? ["prev-cal-1": "drains", "prev-cal-2/x:y": "neutral"] : [:]
    /// Today's Boop conversation in the review (role, text); `-previewOpen chatAnswer` starts with one answered question.
    nonisolated(unsafe) private static var chatTurns: [(String, String)] =
        UserDefaults.standard.string(forKey: "previewOpen") == "chatAnswer" ? [("user", tiredQuestion), ("assistant", answers[tiredQuestion]!)] : []
    private static let chatId = "7a3c1e52-4b6d-4f0e-9a52-1d9d4c1a0b00"

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
        // `-previewOpen chatAsk`: Boop takes his time, so the waiting look can be seen.
        let slowAnswer = operationID == "sendMessage" && UserDefaults.standard.string(forKey: "previewOpen") == "chatAsk"
        // „Ezt főztem" reads for a while, so its working face can be looked at
        // `-receptState slow|error|writing|failed`: the recipe evaluation's loading / unavailable look; its explanation
        // still being written (after `RecipeProsePoll.maxWait` the late look) or given up by the server (mezo-r36n9.231).
        // `defaults write` switches it while the app runs.
        let receptState = operationID == "getRecipeBreakdown" ? UserDefaults.standard.string(forKey: "receptState") : nil
        try await Task.sleep(for: .milliseconds(slowAnswer || receptState == "slow" ? 8_000 : operationID == "cookedRecipe" ? 3_000 : 400))
        if receptState == "error" { throw URLError(.notConnectedToInternet) }
        // `-previewOffline YES`: the daily loop's writes and Boop's lines find no net (they stay on the phone).
        if UserDefaults.standard.bool(forKey: "previewOffline"), Self.ritmusOps.contains(operationID) {
            throw URLError(.notConnectedToInternet)
        }
        // `-previewEdzesState nincs|hiba|offline` (mezo-r36n9.197.2): the Edzés room with no running block, a failed load,
        // no net — the Mezociklus tab's hero states.
        switch UserDefaults.standard.string(forKey: "previewEdzesState") {
        case "nincs" where operationID == "listMesocycles":
            var h = HTTPFields(); h[.contentType] = "application/json"
            return (HTTPResponse(status: .ok, headerFields: h), HTTPBody("[]"))
        case "hiba" where Self.trainOps.contains(operationID): return (HTTPResponse(status: .internalServerError), nil)
        case "offline" where Self.trainOps.contains(operationID): throw URLError(.notConnectedToInternet)
        default: break
        }
        // `previewFoodOffline` (set it at runtime with `defaults write` to cut the net while the app runs): drafting and
        // saving a meal find no net, so the capture stays on the phone.
        if UserDefaults.standard.bool(forKey: "previewFoodOffline"), ["draftMealFromAi", "createMeal", "lookupPantryItem"].contains(operationID) {
            throw URLError(.notConnectedToInternet)
        }
        // `-previewFail listRecipes,getPantry` (Átépítés 28b): the named operations find no net
        if let f = UserDefaults.standard.string(forKey: "previewFail"), f.split(separator: ",").map(String.init).contains(operationID) {
            throw URLError(.notConnectedToInternet)
        }
        // `-previewFoodSettings loadfail|savefail|previewfail|nogoal|rutin` (mezo-r36n9.421.62): the food-setting sheets cannot
        // be read / saved / previewed, there is no goal to count from, or the Rutin holds the protein too.
        switch (UserDefaults.standard.string(forKey: "previewFoodSettings"), operationID) {
        case ("loadfail", "getDietSettings"), ("loadfail", "getFuelSettings"), ("savefail", "setDietSettings"),
             ("savefail", "setFuelSettings"), ("previewfail", "previewDietSettings"): throw URLError(.notConnectedToInternet)
        case ("nogoal", "previewDietSettings"):
            return Self.json(#"{"kcal":2200,"proteinG":150,"carbsG":250,"fatG":67,"source":"config"}"#)
        case ("rutin", "getDietSettings"):
            return Self.json(#"{"splitPreset":"high_carb","proteinTier":"moderate","proteinGkgX10":18,"waterMl":2500,"fiberG":30,"dayTypeShiftKcal":0,"learningEnabled":true}"#)
        default: break
        }
        // `-etelDay error|deletefail` (mezo-r36n9.184): the Étel day and plan fail / the meal delete is refused.
        let etelDay = UserDefaults.standard.string(forKey: "etelDay")
        if etelDay == "error", ["getFuelDay", "getFuelPlan"].contains(operationID) { return (HTTPResponse(status: .internalServerError), nil) }
        if etelDay == "deletefail", operationID == "deleteMeal" { return (HTTPResponse(status: .internalServerError), nil) }
        // `-previewRefuse YES`: the server refuses the daily loop's writes (the "nem sikerült elküldeni · Újra" rows).
        if UserDefaults.standard.bool(forKey: "previewRefuse"), ["saveCheckIn", "addFocus", "putDayClose", "createJournalEntry"].contains(operationID) {
            return (HTTPResponse(status: .badRequest), nil)
        }
        var sent = ""
        if (["setSessionTime", "addFocus", "sendMessage", "changeWorkoutExercise", "putGymProfile", "setExerciseVideo", "updateFact", "updatePersonFact", "submitCharacterClaimFeedback", "startLearningPause"] + Self.foodWriteOps + Self.testadatokWriteOps).contains(operationID), let body {
            sent = String(decoding: try await Data(collecting: body, upTo: 1 << 16), as: UTF8.self)
        }
        // `-previewOffline YES` cuts the Testadatok reads and writes too (the page shows its cache and its age)
        if UserDefaults.standard.bool(forKey: "previewOffline"), Self.testadatokOps.contains(operationID) {
            throw URLError(.notConnectedToInternet)
        }
        if let reply = Self.testadatokReply(operationID, request, sent: sent) { return reply }
        // „Mit tud rólam Boop” (mezo-r36n9.319): `-tudas offline` / `-previewOffline YES` cut it off
        if TudasPreview.ops.contains(operationID) {
            if TudasPreview.state == "offline" || UserDefaults.standard.bool(forKey: "previewOffline") { throw URLError(.notConnectedToInternet) }
            if let reply = TudasPreview.reply(operationID, request, sent: sent) { return reply }
        }
        // Boop szakértői (mezo-r36n9.362): `-szakertok offline` / `-previewOffline YES` cut it off
        if SzakertokPreview.ops.contains(operationID) {
            if SzakertokPreview.state == "offline" || UserDefaults.standard.bool(forKey: "previewOffline") { throw URLError(.notConnectedToInternet) }
            if let reply = SzakertokPreview.reply(operationID, request, sent: sent) { return reply }
        }
        if let reply = Self.dayReviewReply(operationID, request) { return reply }
        if operationID == "getDailyMessages" {
            if PMaUzenetPreview.state == "lassu" { try await Task.sleep(for: .seconds(600)) }
            guard let json = PMaUzenetPreview.json(request.path ?? "") else { throw URLError(.notConnectedToInternet) }
            return (HTTPResponse(status: .ok), HTTPBody(json))
        }
        // `-previewNoBrief YES`: the morning brief fails, for the scores' no-data state (mezo-r36n9.421.12)
        if UserDefaults.standard.bool(forKey: "previewNoBrief"), ["getBoopBrief", "regenerateBoopBrief"].contains(operationID) {
            throw URLError(.badServerResponse)
        }
        // `-previewNight failed`: the nights do not answer; the page stands on the brief's own copy (mezo-r36n9.595)
        if operationID == "getBoopNight", UserDefaults.standard.string(forKey: "previewNight") == "failed" { throw URLError(.notConnectedToInternet) }
        if let reply = Self.morningReply(operationID, request, sent: sent) { return reply }
        if let reply = Self.chatReply(operationID, sent: sent) { return reply }
        if let reply = Self.foodReply(operationID, request, sent: sent) { return reply }
        if let reply = Self.trainReply(operationID, request, sent: sent) { return reply }
        assert(!Self.foodOps.contains(operationID), "PreviewTransport: unanswered op \(operationID)")
        assert(!Self.trainOps.contains(operationID), "PreviewTransport: unanswered op \(operationID)")
        if request.method == .put { return (HTTPResponse(status: .noContent), nil) }
        var h = HTTPFields(); h[.contentType] = "application/json"
        return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(#"{"inserted":0,"updated":0}"#))
    }

    /// The B3 daily-loop operations (`-previewOffline` cuts them off).
    private static let ritmusOps: Set<String> = [
        "saveCheckIn", "generateCheckInLine", "getCheckInPlan", "listCheckInsForDay", "addFocus", "removeFocus",
        "createJournalEntry", "transcribeVoiceNote", "putDayClose", "getDayClose", "generateDayCloseLine",
        "getDayContext", "listDayCloses", "listConversations", "createConversation", "listMessages", "sendMessage",
    ]

    // MARK: - Boop's chat (invented day: a short night, low HRV, volleyball at 19:00)

    private static let tiredQuestion = "Miért vagyok fáradtabb, mint tegnap?"
    private static let answers: [String: String] = [
        tiredQuestion: "Három dolog együtt: az éjjel 6ó 10 percet aludtál, tegnap 7ó 40-et, és ebből 38 perccel kevesebb volt a mély. A HRV-d 41, a szokásos 50 alatt. Délben már 6-os energiát mondtál a workshop után. Nem vagy beteg — kevesebb a tartalék, ma este korábban feküdj le.",
        "Mennyit egyek a röpi előtt?": "A röpi 19:00-kor kezdődik, eddig 1 240 kcal-t ettél a mai 2 450-ből. 17:30 körül egyél 40–60 g szénhidrátot kis fehérjével: egy banán és egy pohár joghurt elég. A vacsora a játék után jöjjön, 21:00 előtt.",
        "Mire figyeljek ma az edzésen?": "A HRV-d lejjebb van, a délutáni energiád 5. Az első 20 percben ne ugorj maximális erővel, a bemelegítés legyen hosszabb. Ha a második szettnél a pulzusod 165 fölött ragad, vegyél vissza.",
    ]

    /// Invented sample memories and facts (például) — two built on, two only offered, two used facts.
    private static let recalledSample = #"""
    [{"kind":"daily_summary","label":"napi összefoglaló","gist":"Rövid éjszaka után sűrű délelőtt, az esti edzésen korábban abbahagytad.","occurredOn":"2026-12-01","similarity":0.86,"retrievalRunId":"11111111-1111-1111-1111-111111111111","retrievalResultId":"21111111-1111-1111-1111-111111111111","used":true},
     {"kind":"chat_turn","label":"beszélgetés","gist":"Felhasználó: múlt héten is fáradt voltam egy workshop után. Boop: akkor a korai fekvés segített.","occurredOn":"2026-11-27","similarity":0.74,"retrievalRunId":"11111111-1111-1111-1111-111111111111","retrievalResultId":"21111111-1111-1111-1111-111111111112","used":true},
     {"kind":"journal_entry","label":"napló","gist":"Ha délután nem eszel rendesen, az edzés végére elfogy az erőd.","occurredOn":"2026-11-24","similarity":0.61,"retrievalRunId":"11111111-1111-1111-1111-111111111111","retrievalResultId":"21111111-1111-1111-1111-111111111113","used":false},
     {"kind":"weekly_summary","label":"heti összefoglaló","gist":"A héten háromszor edzettél, kétszer aludtál hét óra alatt.","occurredOn":"2026-11-23","similarity":0.57,"retrievalRunId":"11111111-1111-1111-1111-111111111111","retrievalResultId":"21111111-1111-1111-1111-111111111114","used":false},
     {"kind":"knowledge_fact","label":"health","gist":"A rövid alvás után a HRV-d jellemzően 45 alá esik.","similarity":1,"refId":"31111111-1111-1111-1111-111111111111"},
     {"kind":"knowledge_fact","label":"train","gist":"Hetente háromszor röplabdázol, esténként.","similarity":1,"refId":"31111111-1111-1111-1111-111111111112"}]
    """#

    private static func chatReply(_ op: String, sent: String) -> (HTTPResponse, HTTPBody?)? {
        func quoted(_ t: String) -> String {
            String(decoding: (try? JSONEncoder().encode(t)) ?? Data(#""""#.utf8), as: UTF8.self)
        }
        func message(_ role: String, _ text: String) -> String {
            // mezo-r36n9.371: the tiredness answer shows what it built on („Erre építettem” / „Ezeket is megkaptam”)
            let attributed = role == "assistant" && text == answers[tiredQuestion]
            let recalled = attributed ? recalledSample : "[]"
            let attribution = attributed ? #","attribution":"done""# : ""
            return #"{"id":"\#(UUID().uuidString.lowercased())","role":"\#(role)","content":\#(quoted(text)),"createdAt":"\#(ISO8601DateFormatter().string(from: Date()))","tools":[],"refs":[],"recalled":\#(recalled),"degraded":false\#(attribution)}"#
        }
        let conversation = #"{"id":"\#(chatId)","title":"\#(todayTitle())","startedAt":"\#(ISO8601DateFormatter().string(from: Date()))"}"#
        switch op {
        case "getDayContext":
            return json(#"""
            {"chips":[{"key":"sleep","label":"Alvás","value":"6ó 10p","sub":"előző éjjel 7ó 40p"},
             {"key":"hrv","label":"HRV","value":"41","sub":"szokott 50"},
             {"key":"session","label":"Röpi","value":"19:00","sub":"90 perc"},
             {"key":"checkins","label":"Kitöltés","value":"2 kitöltés","sub":"energia 6"},
             {"key":"fuel","label":"Étkezés","value":"1 240 kcal","sub":"cél 2 450"},
             {"key":"goal","label":"A nap célja","value":"Ügyfélprezentáció","sub":null},
             {"key":"calendar","label":"Naptár","value":"még 2 esemény","sub":"következő 14:00"}],
             "questions":["Mennyit egyek a röpi előtt?","Mire figyeljek ma az edzésen?","Miért vagyok fáradtabb, mint tegnap?"],
             "generatedAt":"2026-11-12T15:00:00Z"}
            """#)
        case "listConversations": return json(chatTurns.isEmpty ? "[]" : "[\(conversation)]")
        case "createConversation":
            var h = HTTPFields(); h[.contentType] = "application/json"
            return (HTTPResponse(status: .created, headerFields: h), HTTPBody(conversation))
        case "listMessages": return json("[" + chatTurns.map { message($0.0, $0.1) }.joined(separator: ",") + "]")
        case "sendMessage":
            let question = ((try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any])?["content"] as? String ?? ""
            let answer = answers[question] ?? "Ezt a mai adataid alapján nézem: az éjjel 6ó 10 percet aludtál, a HRV-d 41, a szokásos 50 alatt. Ma inkább a pihenés felé billenj."
            chatTurns += [("user", question), ("assistant", answer)]
            return json(message("assistant", answer))
        default: return nil
        }
    }

    /// "2026. november 12." — how the server titles today's Boop conversation.
    private static func todayTitle() -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu"); f.dateFormat = "y. MMMM d."
        return f.string(from: Date())
    }

    private static func json(_ text: String) -> (HTTPResponse, HTTPBody?) {
        var h = HTTPFields(); h[.contentType] = "application/json"
        return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(text))
    }

    // MARK: - Étel (B4): an invented food day, so the room can be walked without a server

    private static let foodWriteOps = ["createMeal", "setKajaGoal", "updateMeal", "logWater", "upsertPlannedSkip", "setSensitivityProfile", "logIntake",
                                       "importRecipeFromUrl", "importRecipeFromText", "createRecipe", "workshopTurn", "scrapePantryItem", "importPantryItem",
                                       "createPantryItem", "addPantryItemFromCatalog",
                                       "setDietSettings", "previewDietSettings", "setFuelSettings", "addProtocolItem", "patchProtocolItem",
                                       "upsertRecovery", "recoveryCheckIn", "quickAddPantryItem", "updatePantryItem"]
    /// Every Étel operation the app can call; one of these falling through unanswered is a bug in this file.
    private static let foodOps: Set<String> = [
        "getFuelDay", "getFuelPlan", "draftMealFromAi", "createMeal", "updateMeal", "deleteMeal", "logWater", "upsertPlannedSkip", "listRecipes", "getRecipe",
        "importRecipeFromUrl", "importRecipeFromText", "importRecipeFromPhoto", "getPantry", "searchPantryCatalog",
        "lookupPantryItem", "getSensitivityProfile", "setSensitivityProfile", "getDietSettings", "getProtocol", "logIntake",
        "getMealPhoto", "putMealPhoto", "deleteMealPhoto", "deleteAllMealPhotos", "getMealCoachForDay", "deleteIntake",
        "createRecipe", "recipeLogs", "getRecipeBreakdown", "workshopTurn", "getRecipeImage", "putRecipeImage", "deleteRecipeImage",
        "getFuelWeek", "getUsualMeals", "scrapePantryItem", "photoExtractPantryItem", "importPantryItem", "createPantryItem",
        "addPantryItemFromCatalog", "setDietSettings", "previewDietSettings", "getFuelSettings", "setFuelSettings", "addProtocolItem",
        "patchProtocolItem", "deleteProtocolItem", "getRecovery", "upsertRecovery", "deleteRecovery", "recoveryCheckIn",
        "listPlannedSkips", "undoPlannedSkip",
        "cookedRecipe", "quickAddPantryItem", "updatePantryItem", "getPantryItemBreakdown", "getPantryCatalogBreakdown",
        "listFeedback", "putFeedback", "deleteFeedback",
    ]
    /// Kaja goals set in this preview run (mezo-r36n9.288.8): the next day read shows them as set by hand.
    nonisolated(unsafe) private static var kajaOwn: [String: Double] = [:]
    private static let seedMealId = "5b0e8a52-1c3d-4e0e-9a52-7d9d4c1a0b01"
    private static let recipeId = "7d2a0c74-3e5f-4a2a-9c74-9f1f6e3c2d03"
    private static let oatsId = "6c1f9b63-2d4e-4f1f-8b63-8e0e5d2b1c02"
    /// What the review has logged so far: meals added through `createMeal` (JSON), water in ml, skipped slots (`slot#n`),
    /// and the sensitivity profile as last saved.
    nonisolated(unsafe) private static var foodMeals: [String] = []
    nonisolated(unsafe) private static var foodWater = 500
    /// Corrections (id → the meal as re-saved) and deletions the review made (`mezo-r36n9.184`).
    nonisolated(unsafe) private static var foodEdits: [String: String] = [:]
    nonisolated(unsafe) private static var foodDeleted: Set<String> = []
    nonisolated(unsafe) private static var foodSkips: Set<String> = []
    nonisolated(unsafe) private static var foodSensitivity =
        #"{"items":[{"key":"milk","level":"intolerance","note":"laktózmentes"},{"key":"gluten","level":"avoid"}],"novaRule":{"enabled":true,"maxLevel":2}}"#
    /// The settings, the supplement list and kímélő mode as the review has changed them (Task 14).
    nonisolated(unsafe) private static var foodDiet = #"{"splitPreset":"balanced","proteinTier":"moderate","waterMl":2500,"fiberG":30,"dayTypeShiftKcal":0,"learningEnabled":true}"#
    nonisolated(unsafe) private static var foodFuel = #"{"mealsPerDay":5,"caffeineCutoff":"14:00"}"#
    /// The start date and category of the open kímélő period; nil = none.
    /// `-previewRecovery YES` starts with a cold already on (the Étel room's kímélő day, mezo-r36n9.184).
    nonisolated(unsafe) private static var foodKimelo: (start: String, category: String)? =
        UserDefaults.standard.bool(forKey: "previewRecovery") ? (dayString(offset: 0), "ILLNESS") : nil
    /// Protocol rows (JSON) and the supplements the review has made (id, name, dose).
    nonisolated(unsafe) private static var foodProtocol: [String] = [
        #"{"id":"dd805c3a-94b5-4080-9c3a-5f7fce9c8d09","pantryItemId":"22b49e70-d8f9-44c4-9a7e-93b1c0cdc12d","slotKey":"morning","pinned":false,"placementSource":"rule"}"#,
        #"{"id":"ab036d4c-0aa1-4aa1-8c4b-6a8aaed0a00b","pantryItemId":"11a38d6f-c7e8-43b3-8f6d-82a0bfbcb01c","slotKey":"morning","pinned":false,"placementSource":"rule"}"#,
        #"{"id":"ee916d4b-a5c6-4191-ad4b-608d0fad9e0a","pantryItemId":"ff027e5c-b6d7-42a2-be5c-719e1abeaf0b","slotKey":"evening","dose":"2 db","pinned":true,"placementSource":"user"}"#,
    ]
    nonisolated(unsafe) private static var foodStashExtra: [(id: String, name: String, dose: String)] = []
    /// The "photo" of every meal that claims one: a small warm gradient with a plate-like disc, drawn once.
    private static let pixel: Data = UIGraphicsImageRenderer(size: CGSize(width: 480, height: 240)).jpegData(withCompressionQuality: 0.8) { ctx in
        let cg = ctx.cgContext
        let colors = [UIColor(red: 0.78, green: 0.62, blue: 0.42, alpha: 1).cgColor, UIColor(red: 0.45, green: 0.30, blue: 0.20, alpha: 1).cgColor]
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1]) {
            cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 480, y: 240), options: [])
        }
        UIColor(white: 0.96, alpha: 0.9).setFill(); cg.fillEllipse(in: CGRect(x: 110, y: 20, width: 260, height: 200))
        UIColor(red: 0.85, green: 0.72, blue: 0.5, alpha: 1).setFill(); cg.fillEllipse(in: CGRect(x: 150, y: 50, width: 180, height: 140))
    }
    /// What the phone's camera really sends: an upright 1200×1600 photo (`-etelDay photo`, mezo-r36n9.227).
    private static let uprightPhoto: Data = {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 1600), format: format).jpegData(withCompressionQuality: 0.8) { ctx in
            UIColor(red: 0.55, green: 0.38, blue: 0.26, alpha: 1).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 1200, height: 1600))
            UIColor(white: 0.96, alpha: 0.9).setFill(); ctx.cgContext.fillEllipse(in: CGRect(x: 150, y: 350, width: 900, height: 900))
        }
    }()
    /// The eight dimensions of a scored plate. `degraded` lists the ids that could not see it (weight 0 = "nincs adat").
    private static func dimensions(_ scores: [String: Double], degraded: Set<String> = []) -> String {
        let spec: [(String, String, String)] = [
            ("macro", "Kcal & makró arány", "A fehérje a helyén, a zsír kicsit kevesebb a keretnél."),
            ("micro", "Rost & mikro", "A rost a napi cél harmadát hozza."),
            ("who", "Ajánlások · WHO", "A cukor és a só is az ajánlott sávban marad."),
            ("fat_quality", "Zsírminőség", "A zsír nagyobb része telítetlen."),
            ("nova", "Feldolgozottság · NOVA", "A tányér kalóriáinak nagy része nyers vagy minimálisan feldolgozott alapanyagból jön."),
            ("plant_diversity", "Növényi diverzitás", "Három féle növényi alapanyag van a tányéron."),
            ("energy_density", "Energia-sűrűség", "Közepes energiasűrűségű étkezés."),
            ("context", "Időzítés & kontextus", "Ehhez még nincs elég adatom a mai napról."),
        ]
        return spec.map { id, label, detail in
            let off = degraded.contains(id)
            return #"{"id":"\#(id)","label":"\#(label)","weight":\#(off ? 0 : 0.12),"score":\#(off ? 0 : scores[id] ?? 0.7),"detail":"\#(detail)","coverage":\#(off ? 0 : 0.85)}"#
        }.joined(separator: ",")
    }
    private static func breakdown(_ value: Double, _ scores: [String: Double], degraded: Set<String> = []) -> String {
        #"{"value":\#(value),"confidence":0.85,"improve":[],"tools":[],"dimensions":[\#(dimensions(scores, degraded: degraded))]}"#
    }

    private static func pathDate(_ request: HTTPRequest) -> String {
        let last = (request.path ?? "").split(separator: "?").first?.split(separator: "/").last.map(String.init) ?? ""
        return last.count == 10 ? last : dayString(offset: 0)
    }

    private static func macros(_ k: Double, _ p: Double, _ c: Double, _ f: Double) -> String { #"{"kcal":\#(k),"p":\#(p),"c":\#(c),"f":\#(f)}"# }

    /// `-previewDrinks YES`: two drinks on the day, so the ITALOK group is reviewable (`mezo-r36n9.160`).
    private static func previewDrinks(date: String) -> [String] {
        guard UserDefaults.standard.bool(forKey: "previewDrinks") else { return [] }
        func drink(_ id: String, _ title: String, _ time: String, _ k: Double, _ p: Double, _ c: Double, _ f: Double) -> String {
            #"{"id":"\#(id)","slot":"drink","loggedAt":"\#(date)T\#(time):00+01:00","mealDate":"\#(date)","title":"\#(title)","macros":\#(macros(k, p, c, f)),"score":{"value":null,"breakdown":null},"items":[],"hasPhoto":false}"#
        }
        return [drink("d1d1d1d1-0000-4000-8000-000000000001", "Gombakávé zabtejjel mézzel", "09:40", 95, 2, 14, 3),
                drink("d1d1d1d1-0000-4000-8000-000000000002", "Fehérjeturmix", "16:10", 180, 24, 9, 4)]
    }

    private static func seedMeal(date: String) -> String {
        #"{"id":"\#(seedMealId)","slot":"breakfast","loggedAt":"\#(date)T08:10:00+01:00","mealDate":"\#(date)","title":"Zabkása gyümölccsel","macros":\#(macros(420, 22, 62, 9)),"score":{"value":0.74,"breakdown":\#(breakdown(0.74, ["macro": 0.86, "micro": 0.64, "who": 0.78, "fat_quality": 0.81, "nova": 0.92, "plant_diversity": 0.55, "energy_density": 0.88, "context": 0.9]))},"items":[{"source":"pantry","pantryItemId":"\#(oatsId)","amount":60,"unit":"g","lineOrder":0,"name":"Zabpehely","nova":1,"contribution":\#(macros(228, 8, 40, 4))},{"source":"pantry","amount":120,"unit":"g","lineOrder":1,"name":"Banán","nova":1,"contribution":\#(macros(106, 1, 27, 0))}],"hasPhoto":true}"#
    }

    /// `-mealCase …` (mezo-r36n9.227): what the `-etelDay photo` meal and its coach words look like. All invented.
    private static var mealCase: String? { UserDefaults.standard.string(forKey: "mealCase") }
    private static let photoMealId = "0e0e0e0e-0000-4000-8000-000000000002"

    /// The photographed meal. Without a case: estimates only, so its sugar and fibre are unknown.
    private static func photoMeal(date: String) -> String {
        func item(_ n: Int, _ name: String, _ amount: Double, _ unit: String, _ m: String, sugar: Double? = nil, fiber: Double? = nil,
                  recipe: Bool = false) -> String {
            let facts = [sugar.map { #""sugarG":\#($0)"# }, fiber.map { #""fiberG":\#($0)"# }].compactMap { $0 }.joined(separator: ",")
            let part = recipe ? #","recipeId":"7d2a0c74-3e5f-4a2a-9c74-9f1f6e3c2d03","recipeName":"Csirkés rizstál""# : ""
            return #"{"source":"\#(recipe ? "pantry" : "estimate")","amount":\#(amount),"unit":"\#(unit)","lineOrder":\#(n),"name":"\#(name)","contribution":\#(m)\#(facts.isEmpty ? "" : #","nutrients":{\#(facts)}"#)\#(part)}"#
        }
        var title = "Csirkés tortilla salátával", slot = "dinner", total = macros(640, 41, 58, 24), hasPhoto = true
        var items = [item(0, "Csirkemell", 150, "g", macros(248, 33, 0, 5)), item(1, "Tortilla lap", 2, "db", macros(392, 8, 58, 19))]
        switch mealCase {
        case "low":
            title = "Csirkés saláta"; total = macros(430, 42, 22, 18)
            items = [item(0, "Csirkemell", 180, "g", macros(298, 38, 0, 6), sugar: 0, fiber: 0),
                     item(1, "Csicseriborsós saláta", 220, "g", macros(132, 4, 22, 12), sugar: 5, fiber: 7)]
        case "mid":
            title = "Túrós palacsinta"; total = macros(460, 28, 46, 16)
            items = [item(0, "Palacsinta", 2, "db", macros(260, 8, 36, 9), sugar: 5, fiber: 3), item(1, "Túró", 120, "g", macros(200, 20, 10, 7), sugar: 4, fiber: 0)]
        case "sweet":
            title = "Mézes kalács kakaóval"; total = macros(620, 12, 98, 18)
            items = [item(0, "Kalács", 120, "g", macros(400, 9, 62, 12), sugar: 16, fiber: 3), item(1, "Kakaó mézzel", 300, "ml", macros(220, 3, 36, 6), sugar: 36, fiber: 1)]
        case "nofibre":
            items = [item(0, "Csirkemell", 150, "g", macros(248, 33, 0, 5), sugar: 0), item(1, "Tortilla lap", 2, "db", macros(392, 8, 58, 19), sugar: 4)]
        case "zerocarb":
            title = "Sült csirkemell"; total = macros(298, 56, 0, 7)
            items = [item(0, "Csirkemell", 180, "g", total, sugar: 0, fiber: 0)]
        case "noitems": total = macros(640, 41, 0, 24); items = []
        case "parts":
            items = [item(0, "Csirkemell", 120, "g", macros(198, 37, 0, 4), recipe: true), item(1, "Barna rizs", 90, "g", macros(111, 3, 23, 1), recipe: true),
                     item(2, "Brokkoli", 80, "g", macros(27, 2, 5, 0), recipe: true), item(3, "Joghurtos öntet", 40, "g", macros(60, 2, 4, 4)),
                     item(4, "Teljes kiőrlésű pita hagymás magvakkal", 60, "g", macros(160, 5, 26, 3)), item(5, "Kesudió", 15, "g", macros(84, 3, 4, 7))]
        case "longtitle": title = "Fokhagymás-citromos csirkecomb sült édesburgonyával, párolt brokkolival és joghurtos öntettel"
        case "drink":
            title = "Banános fehérjeturmix"; slot = "drink"; total = macros(280, 27, 34, 4); hasPhoto = false
            items = [item(0, "Banán", 120, "g", macros(107, 1, 27, 0), sugar: 15, fiber: 3), item(1, "Fehérjepor tejjel", 250, "ml", macros(173, 26, 7, 4), sugar: 6, fiber: 0)]
        default: break
        }
        let score = switch mealCase {
        case "noscore": #"{"value":null,"breakdown":null}"#
        case "noenvelope": #"{"value":0.67,"breakdown":null}"#
        default: #"{"value":0.67,"breakdown":\#(photoEnvelope())}"#
        }
        return #"{"id":"\#(photoMealId)","slot":"\#(slot)","loggedAt":"\#(date)T20:30:00+01:00","mealDate":"\#(date)","title":"\#(title)","macros":\#(total),"score":\#(score),"items":[\#(items.joined(separator: ","))],"hasPhoto":\#(hasPhoto)}"#
    }

    /// Its score, with whole-percent macro shares. `missing`: two dimensions left out, two at weight 0. `english`: the
    /// English labels some stored meals still carry.
    private static func photoEnvelope() -> String {
        let missing = mealCase == "missing"
        var all = breakdown(0.67, ["macro": 0.72, "micro": 0.5, "who": 0.6, "fat_quality": 0.64, "nova": 0.55, "plant_diversity": 0.6,
                                   "energy_density": 0.7, "context": 0.8], degraded: missing ? ["context", "nova"] : [])
        guard var envelope = (try? JSONSerialization.jsonObject(with: Data(all.utf8))) as? [String: Any],
              var dims = envelope["dimensions"] as? [[String: Any]] else { return all }
        if missing { dims.removeAll { ["plant_diversity", "energy_density"].contains($0["id"] as? String ?? "") } }
        let english = ["macro": "Macros", "micro": "Fibre", "who": "WHO", "fat_quality": "Fat quality", "nova": "Processing",
                       "plant_diversity": "Plant diversity", "energy_density": "Energy density", "context": "Context"]
        for i in dims.indices {
            let id = dims[i]["id"] as? String ?? ""
            if mealCase == "english" { dims[i]["label"] = english[id] }
            if id == "macro" {
                dims[i]["macro"] = ["ratioP": 27, "ratioC": 38, "ratioF": 35, "targetP": "30%", "targetC": "45%", "targetF": "25%", "kcalShareOfDay": 0.27]
            }
        }
        envelope["dimensions"] = dims
        if let data = try? JSONSerialization.data(withJSONObject: envelope) { all = String(decoding: data, as: UTF8.self) }
        return all
    }

    /// Boop's words on it: `sweet` has no blood-sugar tips (null), `mid` has an empty list.
    private static func photoCoach() -> String {
        let tips = switch mealCase {
        case "sweet", "noscore", "noenvelope": "null"
        case "mid": "[]"
        default: #"[{"title":"Zöldséggel kezdd","body":"Ha a salátát eszed meg először, a tortilla lassabban szívódik fel."}]"#
        }
        let words = ["noscore", "noenvelope"].contains(mealCase) ? #""tagline":null,"summary":null"#
            : #""tagline":"Laktató vacsora, kevés rosttal","summary":"A fehérje rendben van, rostból viszont kevés jutott bele. Egy adag zöldség sokat javítana rajta.""#
        return #",{"mealId":"\#(photoMealId)",\#(words),"improve":[],"dimensionNotes":{"micro":"A rost itt a leggyengébb: egy adag zöldség sokat adna hozzá."},"glucoseTips":\#(tips)}"#
    }

    /// A meal as `createMeal` would answer it: the sent title and slot, the sent lines' macros summed.
    private static func createdMeal(from sent: String, date: String, id: String? = nil, at loggedAt: String? = nil) -> String {
        let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
        let items = obj?["items"] as? [[String: Any]] ?? []
        func num(_ i: [String: Any], _ k: String) -> Double { (i[k] as? Double) ?? 0 }
        let lines = items.enumerated().map { n, i -> (String, Double, Double, Double, Double) in
            let share = num(i, "per") > 0 ? num(i, "amount") / num(i, "per") : 1
            return ((i["name"] as? String ?? "Étel"), num(i, "kcal") * share, num(i, "proteinG") * share, num(i, "carbsG") * share, num(i, "fatG") * share)
        }
        let sum = lines.reduce((0.0, 0.0, 0.0, 0.0)) { ($0.0 + $1.1, $0.1 + $1.2, $0.2 + $1.3, $0.3 + $1.4) }
        let title = (obj?["title"] as? String).map { String(decoding: (try? JSONEncoder().encode($0)) ?? Data(), as: UTF8.self) } ?? "null"
        let jsonItems = lines.enumerated().map { n, l in
            let name = String(decoding: (try? JSONEncoder().encode(l.0)) ?? Data(), as: UTF8.self)
            return #"{"source":"estimate","amount":1,"unit":"adag","lineOrder":\#(n),"name":\#(name),"contribution":\#(macros(l.1.rounded(), l.2.rounded(), l.3.rounded(), l.4.rounded()))}"#
        }.joined(separator: ",")
        let at = loggedAt ?? ISO8601DateFormatter().string(from: Date())
        return #"{"id":"\#(id ?? UUID().uuidString.lowercased())","slot":"\#(obj?["slot"] as? String ?? "snack")","loggedAt":"\#(at)","mealDate":"\#(date)","title":\#(title),"macros":\#(macros(sum.0.rounded(), sum.1.rounded(), sum.2.rounded(), sum.3.rounded())),"score":{"value":0.68,"breakdown":\#(breakdown(0.68, ["macro": 0.71, "micro": 0.42, "who": 0.6, "fat_quality": 0.55, "nova": 0.38, "plant_diversity": 0.3, "energy_density": 0.74], degraded: ["context"]))},"items":[\#(jsonItems)],"hasPhoto":false}"#
    }

    private static func foodPlan(date: String) -> String {
        func window(_ slot: String, _ kind: String, _ label: String, _ from: String, _ to: String, _ key: String, _ budget: String,
                    state: String, logged: String = "", suggestion: String = "") -> String {
            let budget = foodKimelo == nil ? budget : "null"
            let st = foodSkips.contains(key) ? "skipped" : state
            let sug = (st == "now" || st == "pending") && !suggestion.isEmpty ? #","suggestion":\#(suggestion)"# : ""
            return #"{"slot":"\#(slot)","kind":"\#(kind)","label":"\#(label)","from":"\#(from)","to":"\#(to)","budget":\#(budget),"state":"\#(st)","loggedMealIds":[\#(logged)]\#(sug)}"#
        }
        let recipe = #"{"kind":"recipe","recipeId":"\#(recipeId)","text":"Csirkés rizs zöldségekkel","reason":"belefér a fehérjébe, és laktózmentes"}"#
        let fish = #"{"kind":"ingredients","text":"Lazac, burgonya és saláta","reason":"a nap fehérjéjéből még 38 g hiányzik"}"#
        // `-etelDay pair`: the photo meal too is in the breakfast window, so one card holds two meals (mezo-r36n9.227).
        let breakfast = #""\#(seedMealId)""# + (UserDefaults.standard.string(forKey: "etelDay") == "pair" ? #","\#(photoMealId)""# : "")
        let windows = [
            UserDefaults.standard.string(forKey: "etelDay") == "empty"
                ? window("breakfast", "meal", "Reggeli", "07:00", "09:00", "breakfast#1", macros(600, 40, 70, 18), state: "missed")
                : window("breakfast", "meal", "Reggeli", "07:00", "09:00", "breakfast#1", macros(600, 40, 70, 18), state: "done", logged: breakfast),
            window("snack", "snack", "Tízórai", "10:00", "11:00", "snack#1", macros(200, 15, 20, 6), state: "missed"),
            UserDefaults.standard.string(forKey: "etelDay") == "over"
                ? window("lunch", "meal", "Ebéd", "12:00", "14:00", "lunch#1", macros(700, 50, 80, 20), state: "done", logged: #""0e0e0e0e-0000-4000-8000-000000000001""#)
                : window("lunch", "meal", "Ebéd", "12:00", "14:00", "lunch#1", macros(700, 50, 80, 20), state: "now", suggestion: recipe),
            window("snack", "snack", "Uzsonna", "16:00", "17:00", "snack#2", macros(200, 15, 20, 6), state: "pending"),
            window("dinner", "meal", "Vacsora", "19:00", "21:00", "dinner#1", macros(700, 50, 80, 20), state: "pending", suggestion: fish),
        ].joined(separator: ",")
        let skipped = foodSkips.count * 200
        return #"{"date":"\#(date)","windows":[\#(windows)],"remaining":\#(UserDefaults.standard.string(forKey: "etelDay") == "over" ? macros(-120, 50, -12, -37) : macros(Double(1980 - skipped), 128, 218, 56)),"tip":{"text":"Ebédre tegyél fehérjét: a reggeli után még sok hiányzik.","reason":"a fehérje a nap célja alatt jár"}}"#
    }

    /// The `id` of a meal JSON (its first field).
    private static func mealId(of json: String) -> String {
        guard let r = json.range(of: #""id":""#), let end = json[r.upperBound...].firstIndex(of: "\"") else { return "" }
        return String(json[r.upperBound..<end])
    }

    /// A stable id per skipped window key, so the review can undo the right one.
    private static func skipId(_ key: String) -> String {
        let hex = key.utf8.suffix(6).map { String(format: "%02x", $0) }.joined()
        return "5c0a1e00-0000-4000-8000-\(hex)"
    }

    private static func foodReply(_ op: String, _ request: HTTPRequest, sent: String) -> (HTTPResponse, HTTPBody?)? {
        func created(_ text: String) -> (HTTPResponse, HTTPBody?) {
            var h = HTTPFields(); h[.contentType] = "application/json"
            return (HTTPResponse(status: .created, headerFields: h), HTTPBody(text))
        }
        let date = pathDate(request)
        switch op {
        case "getKajaDay":
            // The Kaja page (mezo-r36n9.288.8) on an invented day: three meals, a score of 74, every card filled.
            // `-etelDay empty`: nothing eaten yet, so the score is locked.
            let empty = UserDefaults.standard.string(forKey: "etelDay") == "empty"
            // (key, group, unit, today's value, automatic target); a goal set in this run keeps its own target.
            let rows: [(String, String, String, String, Double)] = [
                ("kcal", "ENERGY", "kcal", empty ? "0" : "1820", 2400), ("protein", "ENERGY", "g", empty ? "0" : "118", 150),
                ("carbs", "ENERGY", "g", empty ? "0" : "196", 260), ("fat", "ENERGY", "g", empty ? "0" : "58", 70),
                ("fiber", "TARGET", "g", empty ? "null" : "29", 35), ("water", "TARGET", "ml", empty ? "null" : "1750", 2500),
                ("creatine", "TARGET", "g", empty ? "null" : "5", 20), ("sugar", "LIMIT", "g", empty ? "null" : "41", 60),
                ("salt", "LIMIT", "g", empty ? "null" : "5.6", 5), ("satfat", "LIMIT", "g", empty ? "null" : "17", 26),
            ]
            let goals = "[" + rows.map { r in
                let own = kajaOwn[r.0]
                return #"{"key":"\#(r.0)","group":"\#(r.1)","unit":"\#(r.2)","value":\#(r.3),"target":\#(own ?? r.4),"autoTarget":\#(r.4),"own":\#(own != nil)}"#
            }.joined(separator: ",") + "]"
            let lunch = "0e0e0e0e-0000-4000-8000-0000000000a2", dinner = "0e0e0e0e-0000-4000-8000-0000000000a3"
            let meals = empty ? "[]" : #"[{"id":"\#(seedMealId)","at":"\#(date)T07:40:00+01:00","name":"Zabkása áfonyával","slot":"breakfast","kcal":520,"p":28,"c":74,"f":12,"score":82,"glucoseBand":"low","hasPhoto":false},{"id":"\#(lunch)","at":"\#(date)T12:50:00+01:00","name":"Csirkés bulgursaláta","slot":"lunch","kcal":740,"p":52,"c":78,"f":22,"score":76,"glucoseBand":"mid","hasPhoto":false},{"id":"\#(dinner)","at":"\#(date)T19:10:00+01:00","name":"Tonhalas tészta","slot":"dinner","kcal":560,"p":38,"c":44,"f":24,"score":58,"glucoseBand":"high","hasPhoto":false}]"#
            let contributors = empty ? "[]" : #"[{"key":"fiber","sign":1,"points":8.3,"max":10,"valueText":"29 g a 35 g-os célból","mealIds":["\#(seedMealId)","\#(lunch)"]},{"key":"protein","sign":1,"points":12.1,"max":15,"valueText":"118 g a 150 g-os célból","mealIds":["\#(lunch)","\#(dinner)"]},{"key":"plants","sign":1,"points":9,"max":12,"valueText":"14 féle növény","mealIds":["\#(seedMealId)","\#(lunch)"]},{"key":"protein-spread","sign":1,"points":8,"max":10,"valueText":"3 étkezésből 3-ban elég fehérje","mealIds":[]},{"key":"unprocessed","sign":1,"points":10.5,"max":12,"valueText":"a kalória 81 %-a feldolgozatlan ételből","mealIds":[]},{"key":"water","sign":1,"points":5.6,"max":8,"valueText":"1,75 l a 2,5 l-es célból","mealIds":[]},{"key":"regularity","sign":1,"points":7,"max":8,"valueText":"mindhárom étkezés a szokásos idődben","mealIds":[]},{"key":"macro-balance","sign":1,"points":9.5,"max":10,"valueText":"közel a célarányhoz","mealIds":[]},{"key":"legumes","sign":1,"points":6,"max":8,"valueText":"dió a reggeliben","mealIds":["\#(seedMealId)"]},{"key":"salt","sign":-1,"points":3,"max":6,"valueText":"5,6 g, 0,6 g-mal a határ fölött","mealIds":["\#(dinner)"]},{"key":"glucose-spike","sign":-1,"points":4,"max":8,"valueText":"1 étkezés okozhatott kiugrást","mealIds":["\#(dinner)"]},{"key":"late-eating","sign":-1,"points":0,"max":6,"valueText":"nem ettél lefekvés előtt","mealIds":[]}]"#
            var cal = Calendar(identifier: .gregorian); cal.firstWeekday = 2
            let f = DateFormatter(); f.calendar = cal; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
            let picked = f.date(from: date) ?? Date()
            // Each day its own invented points, so the factor page's 7-day timeline varies (mezo-r36n9.298).
            // Today's points add up to today's score (76 earned − 2 lost = 74), so „why" pages read true.
            let isToday = cal.isDateInToday(picked)
            let k = isToday ? 1.0 : [1.0, 0.55, 0.85, 0.35, 0.95, 0.7, 0.8][cal.component(.day, from: picked) % 7]
            let points = !isToday ? contributors : contributors
                .replacingOccurrences(of: #""sign":-1,"points":3,"#, with: #""sign":-1,"points":1,"#)
                .replacingOccurrences(of: #""sign":-1,"points":4,"#, with: #""sign":-1,"points":1,"#)
            var varied = points
            if let re = try? NSRegularExpression(pattern: #""points":([0-9.]+)"#) {
                for m in re.matches(in: points, range: NSRange(points.startIndex..., in: points)).reversed() {
                    guard let r = Range(m.range(at: 1), in: varied), let v = Double(varied[r]) else { continue }
                    varied.replaceSubrange(r, with: String(format: "%.1f", v * k))
                }
            }
            let monday = cal.dateInterval(of: .weekOfYear, for: picked)?.start ?? picked
            let week = (0..<7).map { i -> String in
                let d = cal.date(byAdding: .day, value: i, to: monday) ?? monday
                let s: Int? = d > picked ? nil : (d == cal.startOfDay(for: picked) ? (empty ? nil : 74) : [68, 81, 59, 77, 63, 70, 72][i])
                return #"{"date":"\#(f.string(from: d))","score":\#(s.map(String.init) ?? "null"),"locked":false}"#
            }.joined(separator: ",")
            return json(#"{"date":"\#(date)","locked":\#(empty),"kcalToUnlock":\#(empty ? 960 : 0),"score":\#(empty ? "null" : "74"),"quality":\#(empty ? "null" : #"{"word":"jó","fraction":0.76}"#),"glucose":\#(empty ? "null" : #"{"word":"egy kiugrás","spikes":1}"#),"energy":{"eatenKcal":\#(empty ? 0 : 1820),"activeKcal":640,"netKcal":\#(empty ? -640 : 1180)},"macros":{"p":\#(empty ? 0 : 118),"c":\#(empty ? 0 : 196),"f":\#(empty ? 0 : 58),"targetP":150,"targetC":260,"targetF":70},"goals":\#(goals),"contributors":\#(varied),"meals":\#(meals),"week":[\#(week)]}"#)
        case "setKajaGoal":
            let key = request.path?.split(separator: "?").first?.split(separator: "/").last.map(String.init) ?? "kcal"
            let body = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
            let v = (body?["value"] as? NSNumber)?.doubleValue
            kajaOwn[key] = v
            return json(#"{"key":"\#(key)","group":"TARGET","unit":"g","value":null,"target":\#(v ?? 0),"autoTarget":0,"own":\#(v != nil)}"#)
        case "getFuelDay":
            // `-etelDay empty`: nothing logged yet; `-etelDay over`: a big lunch puts the day over its budget.
            let etelDay = UserDefaults.standard.string(forKey: "etelDay")
            if etelDay == "empty" {
                return json(#"{"date":"\#(date)","targets":{"kcal":2400,"p":150,"c":260,"f":70,"water":2500},"consumed":{"kcal":0,"p":0,"c":0,"f":0,"water":0},"meals":[],"skippedKcal":0,"energy":\#(testadatokEnergy)}"#)
            }
            let over = etelDay == "over" ? [#"{"id":"0e0e0e0e-0000-4000-8000-000000000001","slot":"lunch","loggedAt":"\#(date)T12:30:00+01:00","mealDate":"\#(date)","title":"Rántott hús hasábburgonyával","macros":\#(macros(2100, 78, 210, 98)),"score":{"value":0.41,"breakdown":null},"items":[],"hasPhoto":false}"#] : []
            // `-etelDay photo`: a photographed meal of estimates only, claimed by no window (mezo-r36n9.227).
            let photo = etelDay == "photo" || etelDay == "pair" ? [photoMeal(date: date)] : []
            let all = ([seedMeal(date: date)] + over + photo + previewDrinks(date: date) + foodMeals).compactMap { m -> String? in
                let id = mealId(of: m)
                return foodDeleted.contains(id) ? nil : (foodEdits[id] ?? m)
            }
            let meals = all.joined(separator: ",")
            let mode = foodKimelo.map { "\"fuelMode\":\"GUIDANCE\",\"recoveryCategory\":\"\($0.category)\",\"recoveryDay\":1," } ?? ""
            return json(#"{"date":"\#(date)","targets":{"kcal":2400,"p":150,"c":260,"f":70,"water":2500},"consumed":\#(etelDay == "over" ? #"{"kcal":2520,"p":100,"c":272,"f":107"# : #"{"kcal":420,"p":22,"c":62,"f":9"#),"water":\#(foodWater)},"meals":[\#(meals)],\#(mode)"skippedKcal":\#(foodSkips.count * 200),"energy":\#(testadatokEnergy)}"#)
        case "getFuelPlan": return json(foodPlan(date: date))
        case "getMealCoachForDay":
            if mealCase == "nocoach" { return (HTTPResponse(status: .internalServerError), nil) }
            return json(#"{"verdicts":[{"mealId":"\#(seedMealId)","tagline":"Jó kezdés","summary":"Jó kezdés: a fehérje a helyén, a rost viszont elmarad a napi harmadától.","improve":[],"dimensionNotes":{"micro":"Egy evőkanál chiamag vagy egy adag hüvelyes +6 g rostot ad.","nova":"Ez a tányér szinte csupa alapanyag — itt nincs mit javítani."},"glucoseTips":[{"title":"Legközelebb laposabb","body":"Tegyél bele egy evőkanál chiamagot: lassítja a felszívódást."}]}\#(photoCoach())]}"#)
        case "draftMealFromAi":
            return json(#"{"draftId":"\#(UUID().uuidString.lowercased())","slot":"lunch","title":"Csirkés rizs","note":null,"items":[{"source":"pantry","pantryItemId":"\#(oatsId)","name":"Csirkemell","amount":150,"unit":"g","per":100,"basisUnit":"g","kcal":165,"proteinG":31,"carbsG":0,"fatG":3.6,"nova":1,"confidence":0.9,"needsReview":false},{"source":"estimate","name":"Barna rizs","amount":180,"unit":"g","per":100,"basisUnit":"g","kcal":123,"proteinG":2.7,"carbsG":26,"fatG":1,"confidence":0.5,"needsReview":true}]}"#)
        case "createMeal":
            let meal = createdMeal(from: sent, date: dayString(offset: 0))
            foodMeals.append(meal)
            return created(meal)
        case "updateMeal":
            let id = String((request.path ?? "").split(separator: "/").last ?? "")
            let at = (try? JSONSerialization.jsonObject(with: Data(sent.utf8)) as? [String: Any])?["capturedAt"] as? String
            foodEdits[id] = createdMeal(from: sent, date: dayString(offset: 0), id: id, at: at)
            return (HTTPResponse(status: .noContent), nil)
        case "deleteMeal":
            foodDeleted.insert(String((request.path ?? "").split(separator: "/").last ?? ""))
            return (HTTPResponse(status: .noContent), nil)
        case "putMealPhoto": return json(#"{"bytes":\#(pixel.count),"width":1,"height":1}"#)
        case "getMealPhoto":
            var h = HTTPFields(); h[.contentType] = "image/png"
            return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(UserDefaults.standard.string(forKey: "etelDay") == "photo" ? uprightPhoto : pixel))
        case "deleteMealPhoto", "deleteAllMealPhotos", "deleteIntake": return (HTTPResponse(status: .noContent), nil)
        case "logWater":
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
            let ml = obj?["amountMl"] as? Int ?? 250
            foodWater += ml
            return created(#"{"id":"\#(UUID().uuidString.lowercased())","date":"\#(obj?["date"] as? String ?? dayString(offset: 0))","amountMl":\#(ml)}"#)
        case "upsertPlannedSkip":
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
            let key = obj?["sessionKey"] as? String ?? ""
            foodSkips.insert(key)
            return json(#"{"id":"\#(UUID().uuidString.lowercased())","date":"\#(obj?["date"] as? String ?? dayString(offset: 0))","kind":"MEAL","sessionKey":"\#(key)","reasonCategory":"\#(obj?["reasonCategory"] as? String ?? "NONE")","source":"USER","serious":false,"freePass":false,"excused":false,"plannedKcal":\#(obj?["plannedKcal"] as? Int ?? 0)}"#)
        case "lookupPantryItem":
            let q = request.path?.split(separator: "?").last.flatMap { $0.split(separator: "=").last }.map(String.init) ?? ""
            if q.hasSuffix("0000") { return json(#"{"source":"NONE","results":[]}"#) }
            if q.hasSuffix("1111") {
                return json(#"{"source":"CATALOG","results":[{"name":"Zabpehely","per":100,"unit":"g","kcal":370,"proteinG":13,"carbsG":60,"fatG":7,"nova":1,"allergens":{"gluten":"contains"}}]}"#)
            }
            return json(#"{"source":"OFF","results":[{"name":"Protein szelet","brand":"Pelda","barcode":"5997001234567","per":100,"unit":"g","kcal":380,"proteinG":30,"carbsG":35,"fatG":12,"nova":4,"allergens":{"milk":"contains","nuts":"traces","soybeans":"unknown"},"servingSize":"40 g","servingQuantity":40}]}"#)
        case "listRecipes":
            if UserDefaults.standard.string(forKey: "previewRecipes") == "empty" { return json(#"{"recipes":[]}"#) }
            return json(#"{"recipes":[\#((previewLibrary + foodRecipes).joined(separator: ","))]}"#)
        case "getRecipe":
            let id = request.path?.split(separator: "/").last.map(String.init) ?? recipeId
            let all = previewLibrary + foodRecipes
            return json(all.first { $0.contains(id) } ?? all[0])
        case "createRecipe":
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
            let lines = (obj?["ingredients"] as? [[String: Any]] ?? [])
            let name = (obj?["name"] as? String ?? "Recept").replacingOccurrences(of: "\"", with: "\\\"")
            let grams = lines.reduce(0.0) { $0 + ($1["amount"] as? Double ?? 0) }
            let json = recipeJSON(id: UUID().uuidString.lowercased(), name: name, category: obj?["category"] as? String ?? "lunch",
                                  servings: obj?["servings"] as? Int ?? 1, kcal: grams * 1.4, p: grams * 0.09, c: grams * 0.15, f: grams * 0.04)
            foodRecipes.append(json)
            return created(json)
        case "recipeLogs":
            return json(#"{"recentLogs":[{"mealId":"\#(seedMealId)","slot":"lunch","loggedAt":"\#(ISO8601DateFormatter().string(from: Date().addingTimeInterval(-3 * 86400)))","kcal":660,"p":50,"c":75,"f":15,"score":0.78},{"mealId":"\#(UUID().uuidString.lowercased())","slot":"dinner","loggedAt":"\#(ISO8601DateFormatter().string(from: Date().addingTimeInterval(-9 * 86400)))","kcal":640,"p":48,"c":70,"f":16,"score":0.71}]}"#)
        case "getRecipeBreakdown":
            func dim(_ id: String, _ label: String, _ w: Double, _ score: Double, _ detail: String, _ note: String? = nil, extra: String = "") -> String {
                #"{"id":"\#(id)","label":"\#(label)","weight":\#(w),"score":\#(score),"detail":"\#(detail)","coverage":1\#(note.map { #","note":"\#($0)""# } ?? "")\#(extra)}"#
            }
            func src(_ name: String, _ nutrient: String, _ amount: Double, _ unit: String, _ share: Double) -> String {
                #"{"name":"\#(name)","nutrient":"\#(nutrient)","amount":\#(amount),"unit":"\#(unit)","share":\#(share)}"#
            }
            let dims = [dim("macro", "Makrók", 0.25, 0.82, "A fehérje a recept energiájának 28%-a, a szénhidrát 45%, a zsír 27%.", "A fehérje aránya pont ott van, ahol egy edzés utáni tányérnál szeretném.",
                            extra: #","macro":{"ratioP":28,"ratioC":45,"ratioF":27,"targetP":"30%","targetC":"45%","targetF":"25%","kcalShareOfDay":0.22}"#),
                        dim("micro", "Rost", 0.1, 0.7, "Adagonként 7 g rost: a barna rizs és a brokkoli adja a zömét, a csirke semmit.",
                            extra: #","micros":[{"name":"Rost","value":"7 g","pct":70,"status":"ok"}],"contributors":[\#(src("Barna rizs", "fiber", 3.9, "g", 0.56)),\#(src("Brokkoli", "fiber", 2.6, "g", 0.37))]"#),
                        dim("who", "Só és cukor", 0.15, 0.48, "A cukorral nincs gond, a sót viszont a szójaszósz viszi: egy adagban 1,4 g, ami az étkezésre jutó keret kétszerese. A rizs és a csirke szinte sómentes.",
                            extra: #","context":[{"label":"Cukor","value":"az energia 4%-a"},{"label":"Só","value":"1,4 g"}],"contributors":[\#(src("Szójaszósz", "salt", 0.9, "g", 0.64)),\#(src("Fokhagymasó", "salt", 0.4, "g", 0.29)),\#(src("Csirkemell", "salt", 0.1, "g", 0.07))]"#),
                        dim("fat_quality", "Zsírminőség", 0.1, 0.74, "A zsír kétharmada telítetlen."),
                        dim("nova", "Feldolgozottság", 0.15, 0.95, "Minden összetevő nyers vagy minimálisan feldolgozott."),
                        dim("plant_diversity", "Növényi változatosság", 0.1, 0.5, "Két különböző növényi összetevő van benne.", "Egy marék zöld vagy egy színes zöldség sokat dobna rajta."),
                        dim("energy_density", "Energiasűrűség", 0.05, 0.8, "1,3 kcal jut egy grammra."),
                        dim("portion", "Adagméret", 0.1, 0.77, "Egy adag a reggeli kereted 92%-a.")].joined(separator: ",")
            let written = #"{"fitsFor":["post_workout","lunch"],"breakdown":{"value":0.78,"confidence":0.9,"tagline":"Jó fehérjeforrás, kiegyensúlyozott tányér","summary":"A recept fehérjében erős, a zsír mértékletes, és nincs benne feldolgozott összetevő. A növényi oldala a leggyengébb: kevés benne a különböző zöldség.","dimensions":[\#(dims)],"improve":[{"text":"A szójaszósz felét cseréld citromlére: a só 1,4 g-ról 0,9 g-ra esik.","impact":"-só","dimension":"who"},{"text":"Tegyél mellé egy marék spenótot (30 g).","impact":"+1 zöld","dimension":"plant_diversity"}],"tools":[]}}"#
            let state = UserDefaults.standard.string(forKey: "receptState")
            guard state == "writing" || state == "failed",
                  var reply = (try? JSONSerialization.jsonObject(with: Data(written.utf8))) as? [String: Any],
                  var card = reply["breakdown"] as? [String: Any] else { return json(written) }
            card["tagline"] = nil; card["summary"] = nil; card["improve"] = [Any]()
            reply["breakdown"] = card; reply["fitsFor"] = [String](); reply["prosePending"] = state == "writing"
            return json(String(decoding: (try? JSONSerialization.data(withJSONObject: reply)) ?? Data(), as: UTF8.self))
        case "workshopTurn":
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
            let asked = (obj?["message"] as? String ?? "").replacingOccurrences(of: "\"", with: "")
            return json(#"{"reply":"Ezt találtam ki: \#(asked.isEmpty ? "egy gyors vacsorát" : "„" + asked.prefix(40) + "”") alapján egy túrós-zabos tálat, 32 g fehérjével adagonként. Mondd, ha cserélnél valamit.","draft":{"name":"Túrós-zabos tál","category":"breakfast","servings":1,"steps":["Keverd össze a túrót a zabbal.","Add hozzá a gyümölcsöt."],"lines":[{"source":"pantry","pantryItemId":"\#(oatsId)","name":"Zabpehely","amount":60,"unit":"g"},{"source":"estimate","name":"Tehéntúró","amount":200,"unit":"g"}]}}"#)
        case "getRecipeImage":
            var h = HTTPFields(); h[.contentType] = "image/png"
            return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(pixel))
        case "putRecipeImage": return json(#"{"bytes":\#(pixel.count),"width":1,"height":1}"#)
        case "deleteRecipeImage": return (HTTPResponse(status: .noContent), nil)
        case "listFeedback": return json("[]")
        case "putFeedback":
            return json(#"{"artifactKind":"recipe_breakdown","artifactId":"\#(recipeId)","verdict":"up","updatedAt":"2026-11-28T10:00:00Z"}"#)
        case "deleteFeedback": return (HTTPResponse(status: .noContent), nil)
        case "importRecipeFromUrl", "importRecipeFromText", "importRecipeFromPhoto":
            return json(#"{"result":{"name":"Tejszínes gombás tészta","category":"dinner","servings":2,"steps":["Főzd meg a tésztát.","Pirítsd meg a gombát.","Keverd össze a kettőt."],"sourceUrl":null,"structured":true,"needsReview":true,"lines":[{"source":"estimate","name":"tészta","amount":200,"unit":"g","match":{"state":"matched","onShelf":false,"amountDoubt":false,"alternatives":[],"catalogId":"33359b8f-e90a-45d5-8b8f-a4c13d1d0f2f","confidence":0.9,"needsReview":false},"sourceText":"20 dkg tészta"},{"source":"estimate","name":"Tejszín","amount":2,"unit":"dl","match":{"state":"confirm","onShelf":false,"amountDoubt":false,"alternatives":[],"catalogId":"33359b8f-e90a-45d5-8b8f-a4c13d1d0f2f","confidence":0.5,"needsReview":true},"sourceText":"2 dl főzőtejszín","allergens":{"milk":"contains"}},{"source":"estimate","name":"gomba","amount":250,"unit":"g","match":{"state":"missing","onShelf":false,"amountDoubt":false,"alternatives":[],"confidence":0.2,"needsReview":true},"sourceText":"25 dkg gomba"}]}}"#)
        case "getPantry":
            if UserDefaults.standard.string(forKey: "previewPantry") == "empty" { return json(#"{"ingredients":[],"stash":[],"imports":[],"suggestions":[]}"#) }
            return json(#"{"ingredients":[\#(pantryShelf.joined(separator: ","))],"stash":[\#(stashRow("22b49e70-d8f9-44c4-9a7e-93b1c0cdc12d", "D3-vitamin", "4000 NE")),\#(stashRow("ff027e5c-b6d7-42a2-be5c-719e1abeaf0b", "Magnézium-glicinát", "400 mg")),\#(stashRow("11a38d6f-c7e8-43b3-8f6d-82a0bfbcb01c", "Omega-3", "2 g"))\#(foodStashExtra.map { "," + stashRow($0.id, $0.name, $0.dose) }.joined())],"imports":[],"suggestions":[]}"#)
        case "searchPantryCatalog":
            return json(#"[{"id":"33359b8f-e90a-45d5-8b8f-a4c13d1d0f2f","kind":"food","name":"Zabpehely","source":"manual","category":"grains","per":100,"unit":"g","kcal":370,"proteinG":13,"carbsG":60,"fatG":7,"fiberG":10,"nova":1,"score":0.86,"estimated":false,"allergens":{"gluten":"contains"}},{"id":"44460c9f-fa56-46e6-9c9f-b5d24e2e1a30","kind":"food","name":"Zabkása, instant","brand":"Pelda","source":"openfoodfacts","category":"grains","per":100,"unit":"g","kcal":385,"proteinG":11,"carbsG":64,"fatG":7.5,"nova":3,"authorName":"Anna","barcode":"5997001230000","score":0.52,"estimated":false,"allergens":{"gluten":"contains","milk":"traces"}}]"#)
        case "getFuelWeek": return json(foodWeek(start: pathDate(request)))
        case "getUsualMeals":
            let now = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-86_400))
            // The drink bucket (`mezo-r36n9.160`): two usual drinks for the Ital sheet's chips.
            if (request.path ?? "").contains("slot=drink") {
                return json(#"{"usuals":[{"key":"drink:fehérjeturmix","title":"Fehérjeturmix","slot":"drink","count":4,"lastLoggedAt":"\#(now)","mealId":null,"kcal":180,"items":[]},{"key":"drink:gombakávé zabtejjel mézzel","title":"Gombakávé zabtejjel mézzel","slot":"drink","count":9,"lastLoggedAt":"\#(now)","mealId":null,"kcal":95,"items":[]},{"key":"drink:fekete kávé","title":"Fekete kávé","slot":"drink","count":12,"lastLoggedAt":"\#(now)","mealId":null,"kcal":0,"items":[]}]}"#)
            }
            return json(#"{"usuals":[{"key":"lunch:csirke rizzsel","title":"Csirke rizzsel","slot":"lunch","count":5,"lastLoggedAt":"\#(now)","mealId":"\#(seedMealId)","kcal":361,"items":[{"source":"pantry","pantryItemId":"\#(oatsId)","amount":150,"unit":"g","name":"Csirkemell","per":100,"basisUnit":"g","kcal":165,"proteinG":31,"carbsG":0,"fatG":3.6,"nova":1},{"source":"estimate","amount":180,"unit":"g","name":"Barna rizs","per":100,"basisUnit":"g","kcal":123,"proteinG":2.7,"carbsG":26,"fatG":1}]},{"key":"breakfast:zabkása gyümölccsel","title":"Zabkása gyümölccsel","slot":"breakfast","count":4,"lastLoggedAt":"\#(now)"},{"key":"dinner:tojásrántotta","title":"Tojásrántotta","slot":"dinner","count":2,"lastLoggedAt":"\#(now)"}]}"#)
        case "scrapePantryItem":
            let url = ((try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any])?["url"] as? String ?? ""
            if url.contains("nincs") { return json(#"{"result":null}"#) }
            return json(#"{"result":{"name":"Skyr natúr","brand":"Mizo","per":100,"unit":"g","kcal":63,"proteinG":11,"carbsG":4,"fatG":0.2,"nova":3,"category":"dairy","source":"web","sourceUrl":"\#(url)","confidence":0.85,"needsReview":false}}"#)
        case "photoExtractPantryItem":
            return json(#"{"result":{"name":"Étcsokoládé 85%","per":100,"unit":"g","kcal":590,"proteinG":10,"carbsG":22,"fatG":47,"fiberG":13,"saltG":0.02,"category":"snacks","source":"photo","confidence":0.55,"needsReview":true}}"#)
        case "importPantryItem", "createPantryItem":
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
            let name = obj?["name"] as? String ?? "Új étel"
            let kind = obj?["kind"] as? String ?? "food"
            let newId = UUID().uuidString.lowercased()
            if kind == "supplement" { foodStashExtra.append((newId, name, obj?["dose"] as? String ?? "")) }
            let source = op == "createPantryItem" ? "manual" : (obj?["origin"] as? String == "photo" ? "photo" : (obj?["sourceUrl"] != nil ? "web" : "openfoodfacts"))
            let allergens = (obj?["allergens"] as? [String: String]).flatMap { try? JSONSerialization.data(withJSONObject: $0) }.flatMap { String(data: $0, encoding: .utf8) } ?? "null"
            return created(#"{"id":"\#(newId)","catalogId":"\#(newId)","kind":"\#(kind)","name":"\#(name)","source":"\#(source)","allergens":\#(allergens),"barcode":\#(obj?["barcode"].flatMap { $0 as? String }.map { "\"\($0)\"" } ?? "null")}"#)
        case "addPantryItemFromCatalog":
            let catalog = (((try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any])?["catalogId"] as? String) ?? oatsId
            return json(#"{"id":"\#(UUID().uuidString.lowercased())","catalogId":"\#(catalog)","kind":"food","name":"Zabkása, instant"}"#)
        case "cookedRecipe": return json(cookedDraft)
        case "quickAddPantryItem":
            let name = ((try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any])?["name"] as? String ?? "Új étel"
            // a name that belongs to a supplement: the quick way may not bind it
            if name.lowercased().contains("kapszula") { return (HTTPResponse(status: .conflict), nil) }
            let known = quickFacts[name.lowercased()] ?? (300, 5, 40, 10, "g")
            let id = quickIds[name.lowercased()] ?? UUID().uuidString.lowercased()
            quickIds[name.lowercased()] = id
            return json(#"{"id":"\#(id)","catalogId":"\#(id)","kind":"food","name":"\#(name.prefix(1).uppercased() + name.dropFirst())","source":"ai_estimate","estimated":true,"per":100,"unit":"\#(known.4)","kcal":\#(known.0),"proteinG":\#(known.1),"carbsG":\#(known.2),"fatG":\#(known.3)}"#)
        case "updatePantryItem":
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any] ?? [:]
            let id = request.path?.split(separator: "?").first?.split(separator: "/").last.map(String.init) ?? UUID().uuidString.lowercased()
            func n(_ k: String) -> String { (obj[k] as? Double).map { String($0) } ?? "null" }
            let source = obj["source"] as? String ?? "manual"
            refinedIds.insert(id)
            return json(#"{"id":"\#(id)","catalogId":"\#(id)","kind":"food","name":"\#(obj["name"] as? String ?? "Étel")","source":"\#(source)","estimated":false,"per":\#(n("per")),"unit":"\#(obj["unit"] as? String ?? "g")","kcal":\#(n("kcal")),"proteinG":\#(n("proteinG")),"carbsG":\#(n("carbsG")),"fatG":\#(n("fatG"))\#((obj["barcode"] as? String).map { #","barcode":"\#($0)""# } ?? "")}"#)
        case "getPantryItemBreakdown", "getPantryCatalogBreakdown":
            let id = request.path?.split(separator: "?").first?.split(separator: "/").dropLast().last.map(String.init) ?? ""
            if id.hasSuffix("0007") { return json(#"{"breakdown":null}"#) }   // the jam: too few facts to score
            let seed = Double(id.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 30) / 100
            return json(#"{"breakdown":\#(foodBreakdown(0.55 + seed))}"#)
        case "getSensitivityProfile": return json(foodSensitivity)
        case "setSensitivityProfile": foodSensitivity = sent; return json(sent)
        case "getDietSettings": return json(foodDiet)
        case "setDietSettings": foodDiet = sent; return json(sent)
        case "previewDietSettings":
            // a projection that follows the draft: a higher protein tier and a lower-carb split move the grams
            let sent = sent.filter { !$0.isWhitespace }      // the client sends it pretty-printed
            let high = sent.contains(#""proteinTier":"high""#), low = sent.contains(#""proteinTier":"low""#)
            let carbs = sent.contains("low_carb") ? 190 : (sent.contains("high_carb") ? 340 : 280)
            let fat = sent.contains("low_fat") ? 55 : 75
            return json(#"{"kcal":2650,"proteinG":\#(high ? 205 : (low ? 150 : 175)),"carbsG":\#(carbs),"fatG":\#(fat),"source":"goal"}"#)
        case "getFuelSettings": return json(foodFuel)
        case "setFuelSettings": foodFuel = sent; return json(sent)
        case "getProtocol":
            return json(#"{"active":{"id":"cc7f5b29-83a4-4f7f-8b29-4e6ebd8b7c08","version":3,"builtAt":"2026-11-01T06:00:00Z","status":"active","items":[\#(foodProtocol.joined(separator: ","))]},"history":[]}"#)
        case "addProtocolItem":
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
            let dose = (obj?["dose"] as? String).map { "\"dose\":\"\($0)\"," } ?? ""
            let row = #"{"id":"\#(UUID().uuidString.lowercased())","pantryItemId":"\#(obj?["pantryItemId"] as? String ?? oatsId)","slotKey":"\#(obj?["slotKey"] as? String ?? "morning")",\#(dose)"pinned":true,"placementSource":"user"}"#
            foodProtocol.append(row)
            return created(row)
        case "patchProtocolItem":
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
            let id = request.path?.split(separator: "?").first?.split(separator: "/").last.map(String.init) ?? ""
            guard let k = foodProtocol.firstIndex(where: { $0.contains(id) }),
                  var row = (try? JSONSerialization.jsonObject(with: Data(foodProtocol[k].utf8))) as? [String: Any] else { return (HTTPResponse(status: .notFound), nil) }
            if let dose = obj?["dose"] as? String { row["dose"] = dose }
            let text = String(decoding: (try? JSONSerialization.data(withJSONObject: row)) ?? Data(), as: UTF8.self)
            foodProtocol[k] = text
            return json(text)
        case "deleteProtocolItem":
            let id = request.path?.split(separator: "?").first?.split(separator: "/").last.map(String.init) ?? ""
            foodProtocol.removeAll { $0.contains(id) }
            return (HTTPResponse(status: .noContent), nil)
        case "getRecovery":
            guard let k = foodKimelo else { return json(#"{"protectedDates":[]}"#) }
            return json(#"{"period":{"id":"22249a7e-d8f9-44c4-9a7e-93b03cd0c12e","category":"\#(k.category)","estimate":"TODAY","startDate":"\#(k.start)","dayIndex":1,"estimateExpired":false,"checkedInToday":false,"releasedDates":[],"releasedUnlightened":[]},"protectedDates":["\#(k.start)"]}"#)
        case "upsertRecovery":
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
            let category = obj?["category"] as? String ?? "ILLNESS"
            foodKimelo = (dayString(offset: 0), category)
            return json(#"{"period":{"id":"22249a7e-d8f9-44c4-9a7e-93b03cd0c12e","category":"\#(category)","estimate":"TODAY","startDate":"\#(dayString(offset: 0))","dayIndex":1,"estimateExpired":false,"checkedInToday":false,"releasedDates":[],"releasedUnlightened":[]},"protectedDates":["\#(dayString(offset: 0))"]}"#)
        case "listPlannedSkips":
            let rows = foodSkips.sorted().map { key in
                #"{"id":"\#(skipId(key))","date":"\#(dayString(offset: 0))","kind":"MEAL","sessionKey":"\#(key)","reasonCategory":"NONE","source":"USER","serious":false,"freePass":false,"excused":false}"#
            }
            return json("[\(rows.joined(separator: ","))]")
        case "undoPlannedSkip":
            let id = request.path?.split(separator: "?").first?.split(separator: "/").last.map(String.init) ?? ""
            foodSkips = foodSkips.filter { skipId($0) != id }
            return (HTTPResponse(status: .noContent), nil)
        case "deleteRecovery": foodKimelo = nil; return (HTTPResponse(status: .noContent), nil)
        case "recoveryCheckIn": foodKimelo = nil; return json(#"{"protectedDates":[]}"#)
        case "logIntake":
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
            return created(#"{"id":"\#(UUID().uuidString.lowercased())","pantryItemId":"\#(obj?["pantryItemId"] as? String ?? oatsId)","takenAt":"\#(ISO8601DateFormatter().string(from: Date()))","takenDate":"\#(dayString(offset: 0))"}"#)
        default: return nil
        }
    }

    /// One invented shelf food (the Kamra): honest nulls where the server would have none, allergens only when known.
    private static func shelfRow(_ id: String, _ name: String, brand: String? = nil, source: String, category: String?, kcal: Double,
                                 p: Double, c: Double, f: Double, fiber: Double? = nil, nova: Int?, allergens: String? = nil,
                                 barcode: String? = nil, sharedFrom: String? = nil, catalog: String? = nil, score: Double? = nil,
                                 estimated: Bool = false) -> String {
        func q(_ s: String?) -> String { s.map { "\"\($0)\"" } ?? "null" }
        return #"{"id":"\#(id)","kind":"food","name":"\#(name)","brand":\#(q(brand)),"source":"\#(source)","category":\#(q(category)),"per":100,"unit":"g","macros":{"kcal":\#(kcal),"p":\#(p),"c":\#(c),"f":\#(f)},"price":null,"priceUnit":null,"pkg":null,"micros":[],"nova":\#(nova.map(String.init) ?? "null"),"lastUsed":"-","usedInRecipes":0,"catalogId":"\#(catalog ?? id)","catalogEditable":true,"fiberG":\#(fiber.map { String($0) } ?? "null"),"score":\#(score.map { String($0) } ?? "null"),"estimated":\#(estimated)\#(allergens.map { ",\"allergens\":\($0)" } ?? "")\#(barcode.map { ",\"barcode\":\"\($0)\"" } ?? "")\#(sharedFrom.map { ",\"sharedFrom\":{\"authorName\":\"\($0)\"}" } ?? "")}"#
    }

    // MARK: „Ezt főztem" (mezo-r36n9.63)

    /// Quick-added foods by name (a second tap answers the same food) and foods whose facts the review replaced.
    nonisolated(unsafe) private static var quickIds: [String: String] = [:]
    nonisolated(unsafe) private static var refinedIds: Set<String> = []
    /// Plausible per-100 estimates for the names the review fixture uses (kcal, p, c, f, unit).
    private static let quickFacts: [String: (Double, Double, Double, Double, String)] = [
        "kurkuma": (354, 7.8, 64.9, 9.9, "g"), "kókusztej": (185, 1.8, 2.9, 18.5, "ml"),
    ]
    private static let kurkumaId = "0a1b2c3d-0001-4a00-8000-000000000008"

    /// The spike's six rows as the server would answer them: two found, two to confirm (an AI pick; a piece against a
    /// gram food), two not in the pantry (one with a runner-up).
    private static var cookedDraft: String {
        func line(_ name: String, _ amount: Double, _ unit: String, said: String, state: String, catalog: String?, onShelf: Bool,
                  basis: String?, doubt: Bool, conf: Double, alternatives: String = "[]", allergens: String = "null") -> String {
            #"{"source":"\#(catalog == nil ? "estimate" : "pantry")","name":"\#(name)","amount":\#(amount),"unit":"\#(unit)","sourceText":"\#(said)","allergens":\#(allergens),"match":{"state":"\#(state)","onShelf":\#(onShelf),"basisUnit":\#(basis.map { "\"\($0)\"" } ?? "null"),"amountDoubt":\#(doubt),"alternatives":\#(alternatives),"catalogId":\#(catalog.map { "\"\($0)\"" } ?? "null"),"confidence":\#(conf),"needsReview":\#(state != "matched")}}"#
        }
        let lines = [
            line("Csirkemell filé", 500, "g", said: "fél kiló csirkemell", state: "matched", catalog: "0a1b2c3d-0001-4a00-8000-000000000001", onShelf: true, basis: "g", doubt: false, conf: 1),
            line("Barna rizs", 300, "g", said: "30 deka rizs", state: "matched", catalog: "0a1b2c3d-0001-4a00-8000-000000000005", onShelf: true, basis: "g", doubt: false, conf: 1),
            line("Olívaolaj, extra szűz", 30, "g", said: "két evőkanál olaj", state: "confirm", catalog: "0a1b2c3d-0002-4a00-8000-000000000001", onShelf: false, basis: "g", doubt: true, conf: 0.5,
                 alternatives: #"[{"catalogId":"0a1b2c3d-0002-4a00-8000-000000000002","name":"Napraforgóolaj","basisUnit":"ml"},{"catalogId":"0a1b2c3d-0002-4a00-8000-000000000003","name":"Kókuszolaj, szűz","brand":"Pelda","basisUnit":"g"}]"#),
            line("Vöröshagyma", 1, "g", said: "egy fej hagyma", state: "confirm", catalog: "0a1b2c3d-0002-4a00-8000-000000000004", onShelf: false, basis: "g", doubt: true, conf: 1,
                 alternatives: #"[{"catalogId":"0a1b2c3d-0002-4a00-8000-000000000005","name":"Lilahagyma","basisUnit":"g"}]"#),
            line("Kurkuma", 1, "tk", said: "egy teáskanál kurkuma", state: "missing", catalog: nil, onShelf: false, basis: nil, doubt: true, conf: 0),
            line("Kókusztej", 1, "doboz", said: "egy doboz kókusztej", state: "missing", catalog: nil, onShelf: false, basis: nil, doubt: true, conf: 0,
                 alternatives: #"[{"catalogId":"0a1b2c3d-0002-4a00-8000-000000000006","name":"Kókusztejszín, 20%","basisUnit":"ml"}]"#),
        ].joined(separator: ",")
        return #"{"result":{"name":"Kurkumás csirkés rizs","category":"lunch","servings":4,"steps":[],"sourceUrl":null,"structured":false,"needsReview":true,"lines":[\#(lines)]}}"#
    }

    /// A single food's own breakdown: the five dimensions a food is judged on by itself (no prose — the server has none).
    private static func foodBreakdown(_ value: Double) -> String {
        let dims: [(String, String, Double)] = [("micro", "Rost & mikro", value - 0.12), ("who", "Ajánlások · WHO", value + 0.08),
                                               ("fat_quality", "Zsírminőség", value - 0.04), ("nova", "Feldolgozottság · NOVA", min(0.98, value + 0.2)),
                                               ("energy_density", "Energia-sűrűség", value - 0.1)]
        let body = dims.map { #"{"id":"\#($0.0)","label":"\#($0.1)","weight":0.2,"score":\#((max(0.05, min(1, $0.2)) * 100).rounded() / 100),"detail":"","coverage":1}"# }
        return #"{"value":\#((value * 100).rounded() / 100),"confidence":1,"improve":[],"tools":[],"dimensions":[\#(body.joined(separator: ","))]}"#
    }

    private static var pantryShelf: [String] {
        let kurkumaEstimated = !refinedIds.contains(kurkumaId)
        return [shelfRow(kurkumaId, "Kurkuma, őrölt", source: kurkumaEstimated ? "ai_estimate" : "manual", category: "condiments", kcal: 354, p: 7.8, c: 64.9, f: 9.9,
                  nova: nil, score: 0.62, estimated: kurkumaEstimated),
         shelfRow(oatsId, "Zabpehely", source: "manual", category: "grains", kcal: 370, p: 13, c: 60, f: 7, fiber: 10, nova: 1,
                  allergens: #"{"gluten":"traces"}"#, catalog: "33359b8f-e90a-45d5-8b8f-a4c13d1d0f2f", score: 0.86),
         shelfRow("0a1b2c3d-0001-4a00-8000-000000000001", "Csirkemell filé", source: "manual", category: "meat", kcal: 110, p: 23, c: 0, f: 1.5, nova: 1, score: 0.81),
         shelfRow("0a1b2c3d-0001-4a00-8000-000000000002", "Görög joghurt 2%", brand: "Pelda", source: "openfoodfacts", category: "dairy", kcal: 73, p: 9.5,
                  c: 4, f: 2, fiber: 0, nova: 1, allergens: #"{"milk":"contains"}"#, barcode: "5997001234001", score: 0.78),
         shelfRow("0a1b2c3d-0001-4a00-8000-000000000003", "Lazacfilé", source: "manual", category: "fish", kcal: 208, p: 20, c: 0, f: 13, nova: 1,
                  allergens: #"{"fish":"contains"}"#, score: 0.74),
         shelfRow("0a1b2c3d-0001-4a00-8000-000000000004", "Proteinszelet · karamell", brand: "Pelda", source: "photo", category: "snacks", kcal: 380, p: 30,
                  c: 35, f: 12, nova: 4, allergens: #"{"milk":"contains","nuts":"traces","soybeans":"unknown"}"#, score: 0.38),
         shelfRow("0a1b2c3d-0001-4a00-8000-000000000005", "Barna rizs", source: "kifli.hu", category: "grains", kcal: 123, p: 2.7, c: 26, f: 1, fiber: 1.8, nova: 1, score: 0.8),
         shelfRow("0a1b2c3d-0001-4a00-8000-000000000006", "Tojás", source: "manual", category: "eggs", kcal: 143, p: 12.6, c: 0.7, f: 9.5, nova: 1,
                  allergens: #"{"eggs":"contains"}"#, score: 0.72),
         shelfRow("0a1b2c3d-0001-4a00-8000-000000000007", "Házi lekvár", source: "manual", category: nil, kcal: 250, p: 0.4, c: 62, f: 0.1, nova: nil,
                  sharedFrom: "Anna")]
    }

    /// The last seven days from `start`: a training day, a skipped meal, a stomach-bug day, today still going.
    private static func foodWeek(start: String) -> String {
        let parts = start.split(separator: "-").compactMap { Int($0) }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = .current
        let base = parts.count == 3 ? (cal.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) ?? Date()) : Date()
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.calendar = cal; f.timeZone = cal.timeZone
        let kcal: [Double] = [2200, 2620, 2390, 2150, 2410, 2280, 420]
        let rows = (0..<7).map { i -> String in
            let d = f.string(from: cal.date(byAdding: .day, value: i, to: base) ?? base)
            let target = i == 1 ? 2650 : 2350
            let tail = i == 1 ? #","energy":{"baseKcal":2000,"plannedMovementKcal":300,"extraMovementKcal":0,"balanceKcal":0,"targetKcal":2650}"#
                : i == 3 ? #","fuelMode":"GUIDANCE","recoveryCategory":"STOMACH","recoveryDay":1"#
                : i == 2 ? #","skippedKcal":300"# : ""
            let skipped = i == 2 ? "" : #","skippedKcal":0"#
            return #"{"date":"\#(d)","targets":{"kcal":\#(target),"p":165,"c":280,"f":70,"water":3000},"consumed":{"kcal":\#(kcal[i]),"p":\#(i == 6 ? 22 : 142),"c":220,"f":70,"water":2000}\#(tail)\#(skipped)}"#
        }
        return #"{"start":"\#(start)","days":[\#(rows.joined(separator: ","))],"mealScoreAvg":0.71}"#
    }

    private static func stashRow(_ id: String, _ name: String, _ dose: String) -> String {
        #"{"id":"\#(id)","name":"\#(name)","brand":null,"type":"supplement","category":null,"dose":"\#(dose)","form":null,"protocol":"","timing":"","taken":false,"macros":\#(macros(0, 0, 0, 0)),"catalogId":"\#(id)","catalogEditable":false}"#
    }

    /// What the review has saved as recipes so far (JSON).
    nonisolated(unsafe) private static var foodRecipes: [String] = []

    private static func recipeJSON(id: String, name: String, category: String, servings: Int, kcal: Double, p: Double, c: Double, f: Double,
                                   allergens: String = "{}", hasImage: Bool = false, steps: String = #"["Süsd meg a csirkét.","Főzd meg a rizst.","Keverd össze."]"#) -> String {
        #"{"id":"\#(id)","name":"\#(name)","slot":"\#(category)","category":"\#(category)","servings":\#(servings),"prepMins":15,"cookMins":25,"tags":[],"starred":false,"role":"standard","createdDate":"2026-10-01","novaDominant":1,"macros":\#(macros(kcal, p, c, f)),"mezoFit":{"score":0.78,"fitsFor":[]},"timesLogged":0,"avgScore":0,"lastLogged":"—","hasImage":\#(hasImage),"allergens":\#(allergens),"ingredients":[{"pantryItemId":"\#(oatsId)","amount":300,"unit":"g","note":null,"lineOrder":0,"name":"Csirkemell","contribution":\#(macros(kcal * 0.6, p * 0.8, c * 0.1, f * 0.4))},{"pantryItemId":"\#(oatsId)","amount":150,"unit":"g","note":null,"lineOrder":1,"name":"Rizs","contribution":\#(macros(kcal * 0.4, p * 0.2, c * 0.9, f * 0.6))}],"steps":\#(steps)}"#
    }

    private static var previewLibrary: [String] {
        [recipeJSON(id: recipeId, name: "Görög csirkesaláta", category: "lunch", servings: 2, kcal: 960, p: 92, c: 40, f: 44, hasImage: true),
         recipeJSON(id: "1e4b7a85-5a10-4c4b-8a85-b1a28a5e4f05", name: "Sült lazac barna rizzsel", category: "dinner", servings: 2, kcal: 1280, p: 84, c: 120, f: 52, hasImage: true),
         recipeJSON(id: "2f5c8b96-6b21-4d5c-9b96-c2b39b6f5a06", name: "Túrós zabkása áfonyával", category: "breakfast", servings: 1, kcal: 523, p: 25, c: 60, f: 18,
                    allergens: #"{"milk":"contains","gluten":"contains"}"#),
         recipeJSON(id: "3a6d9ca7-7c32-4e6d-8ca7-d3c4ac7a6b07", name: "Rántotta avokádóval, egy nagyon hosszú névvel, hogy lássuk, hova törik", category: "breakfast", servings: 1, kcal: 480, p: 28, c: 12, f: 36,
                    allergens: #"{"egg":"contains"}"#)]
    }

    /// Canned morning brief (invented numbers) and its session/pattern operations.
    private static func morningReply(_ op: String, _ request: HTTPRequest, sent: String) -> (HTTPResponse, HTTPBody?)? {
        switch op {
        case "getBoopBrief", "regenerateBoopBrief": return json(morningBrief(date: queryDate(request)))
        case "getBoopNight": return json(PAlvasPreview.night(date: queryDate(request)))
        case "setSessionTime":
            // Echo the requested date and time (the request body is the JSON the client sent).
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: String]
            movedTime = obj?["time"]
            return json(#"{"date":"\#(obj?["date"] ?? queryDate(request))","time":"\#(obj?["time"] ?? "19:00")","plannedTime":"17:30"}"#)
        case "generateCheckInLine":
            return json(#"{"line":"Délben még 6 voltál, most 5, és a HRV-d is a szokott alatt. Egyél 17:00 körül egy banánt joghurttal, hogy az edzésre maradjon erőd."}"#)
        case "addFocus":
            // The focus as the server would keep it: the sent text, a fresh id.
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
            let text = (obj?["text"] as? String ?? "").replacingOccurrences(of: "\"", with: "\\\"")
            return json(#"{"id":"\#(UUID().uuidString.lowercased())","focusDate":"\#(obj?["date"] as? String ?? queryDate(request))","text":"\#(text)"}"#)
        case "removeFocus":
            return (HTTPResponse(status: .noContent), nil)
        case "putDayClose":
            return json(#"{"date":"\#(queryDate(request))","closedAt":"\#(ISO8601DateFormatter().string(from: Date()))","planGoals":[],"source":"boop"}"#)
        case "createJournalEntry":
            var h = HTTPFields(); h[.contentType] = "application/json"
            return (HTTPResponse(status: .created, headerFields: h),
                    HTTPBody(#"{"id":"\#(UUID().uuidString.lowercased())","occurredOn":"\#(queryDate(request))","text":"x","source":"boop","createdAt":"2026-11-12T20:31:00Z"}"#))
        case "transcribeVoiceNote":
            return json(#"{"text":"Jól ment a prezentáció, a röpi után kellemesen elfáradtam."}"#)
        case "getDayClose":
            return (HTTPResponse(status: .notFound), nil)
        case "listDayCloses": return json(pastCloses())
        case "listCheckInsForDay": return json(pastCheckIns(on: queryDate(request)))
        case "generateDayCloseLine":
            return json(#"{"line":"Jó nap volt: a prezentáció sikerült, a fehérje és az edzés is megvolt. Délután leeresztettél, de estére összeszedted magad."}"#)
        case "putCapacityEventFeedback":
            let obj = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: String]
            if let key = obj?["eventKey"], let effect = obj?["effect"] { capacityLabels[key] = effect }
            return (HTTPResponse(status: .noContent), nil)
        case "getCapacitySeason":
            // Invented, spike-shaped figures (the Évad page, B7 K2); `-capacitySeason none` = no active season (404).
            if UserDefaults.standard.string(forKey: "capacitySeason") == "none" { return (HTTPResponse(status: .notFound), nil) }
            if UserDefaults.standard.string(forKey: "capacitySeason") == "oneweek" {
                // `-capacitySeason oneweek`: the season's first week — only week 1 is lived (one recovery figure)
                let plan = [3.1, 3.6, 3.6, 3.8, 3.4, 3.6, 3.9, 3.0]
                let weeks = (1...8).map { w -> String in
                    w == 1 ? #"{"week":1,"load":1.4,"recovery":1.9,"planned":false,"over":false,"trainingOnly":false}"#
                        : #"{"week":\#(w),"load":\#(plan[w - 1]),"recovery":null,"planned":true,"over":false,"trainingOnly":true}"#
                }.joined(separator: ",")
                return json(#"{"weeks":[\#(weeks)],"nowWeek":1,"stats":{"overloadedDays4w":1,"moves":0,"movesGood":0},"headline":null}"#)
            }
            let loads = [4.2, 4.6, 5.0, 5.4, 6.0, 6.3, 6.6, 3.6, 3.9, 3.0, 3.8, 3.4]
            let rests = [5.0, 5.1, 5.0, 5.1, 5.0, 4.7, 4.4]
            let weeks = (1...12).map { w -> String in
                let past = w <= 7
                let rest = past ? "\(rests[w - 1])" : "null"
                return #"{"week":\#(w),"load":\#(loads[w - 1]),"recovery":\#(rest),"planned":\#(!past),"over":\#(w >= 4 && w <= 7),"trainingOnly":\#(!past)}"#
            }.joined(separator: ",")
            return json(#"{"weeks":[\#(weeks)],"nowWeek":7,"stats":{"overloadedDays4w":2,"moves":11,"movesGood":8},"headline":"Az utóbbi három hétben a terhed gyorsabban nőtt, mint ahogy pihensz.",\#(Self.capacitySeasonK4)}"#)
        case "getCapacitySeasonHints":
            // B7 K4: the Új évad step-2 hints (invented, „például")
            return json(#"{"hints":[{"key":"weekday-overload:THURSDAY","line":"A csütörtök a gyenge pontod.","body":"Az elmúlt 8 hét 6 csütörtökéből 4 volt túl sok.","evidence":6,"consistent":4,"weekday":"THURSDAY"}]}"#)
        case "clearSessionTime":
            movedTime = nil
            return (HTTPResponse(status: .noContent), nil)
        case "decidePattern":
            let parts = (request.path ?? "").split(separator: "/")
            if let i = parts.firstIndex(of: "pattern"), i + 1 < parts.count { decided.insert(String(parts[i + 1])) }
            return json(#"{"id":"6f1d7a52-2b7e-4c0e-8a52-7d9d4c1a0001","kind":"statistical","pairKey":"minta","category":"trigger","categoryLabel":"Kiváltó","title":"Minta","evidence":[],"status":"confirmed","lastDetectedAt":"2026-11-10T05:00:00Z","evidenceHits":4,"evidenceMisses":1}"#)
        default: return nil
        }
    }

    /// B7 K4 season fields (invented): the shown patterns and the advisory lighter-week card (decision #121).
    static let capacitySeasonK4 = #""patterns":[{"key":"weekday-overload:THURSDAY","line":"A csütörtök a gyenge pontod.","body":"Az elmúlt 8 hét 6 csütörtökéből 4 volt túl sok.","evidence":6,"consistent":4,"weekday":"THURSDAY"},{"key":"move-kind-works:MOVE_SESSION_DAY","line":"Az áttett edzések beválnak.","body":"5 áttett edzésből 4 után jó napod volt.","evidence":5,"consistent":4,"weekday":null}],"deloadForward":{"fromWeek":10,"toWeek":8,"title":"Előrébb hoznám a könnyebb hetet.","body":"Három hete több a teher, mint amennyit a pihenés visszaad. A tervben a 10. hét a könnyebb, de már a jövő hét (a 8.) jobban jönne. Ha gondolod, beszéljük meg."}"#

    // MARK: - Past days for Napló (invented; offsets from today)

    // MARK: - Edzés (B5): an invented training day, so the room can be walked without a server

    /// Every training operation the room can call; one of these falling through unanswered is a bug in this file
    /// (the simulator's network is blocked, so an unanswered call is silence, not an error the screen could show).
    private static let trainOps: Set<String> = ["getTodayWorkout", "listWorkouts", "getExerciseCatalog",
                                                "getExerciseRecords", "listMesocycles", "getMesocycleVolumeArc",
                                                "changeWorkoutExercise", "startWorkout", "logWorkoutSet",
                                                "saveWorkoutFeedback", "skipWorkoutExercise", "finishWorkout",
                                                "getGymProfile", "putGymProfile", "markExerciseDiscomfort",
                                                "clearExerciseDiscomfort", "getExerciseSubstitutes", "setExerciseVideo",
                                                "getDayMovement", "listMovementDays"]
    /// Technique videos saved in the review, by catalog id (mezo-r36n9.234). `-previewTechniqueVideo yt|ig` gives the
    /// first exercise of the day an invented one to start with.
    nonisolated(unsafe) private static var previewVideos: [String: String?] = {
        guard let kind = UserDefaults.standard.string(forKey: "previewTechniqueVideo"),
              let id = previewRows.first(where: { $0.name == previewDay.first?.name })?.id else { return [:] }
        return [id: kind == "ig" ? "https://www.instagram.com/reel/PROBA0000/" : "https://www.youtube.com/watch?v=M7lc1UVf-VE"]
    }()
    /// What the review has swapped so far: the plan's index → the replacement the sheet asked for.
    nonisolated(unsafe) private static var swapped: [Int: (name: String, muscle: String, slug: String)] = [:]

    /// `-previewEdzesRest YES` makes today a rest day; `-previewEdzesPlain YES` turns the hypertrophy engine off
    /// (no per-set targets and no reasoning at all), which is the state that must never print an invented weight.
    private static func trainReply(_ op: String, _ request: HTTPRequest, sent: String = "") -> (HTTPResponse, HTTPBody?)? {
        func json(_ text: String) -> (HTTPResponse, HTTPBody?) {
            var h = HTTPFields(); h[.contentType] = "application/json"
            return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(text))
        }
        guard trainOps.contains(op) else { return nil }
        switch op {
        case "getDayMovement":
            // Aznapi mozgás (mezo-r36n9.326): yesterday and 2026-12-08 a gym + run day, three days ago a run.
            let date = (request.path ?? "").split(separator: "/").last.map(String.init) ?? dayString(offset: -1)
            if date == dayString(offset: -1) || date == "2026-12-08" { return json(NapiMozgasFixtures.gymAndRun(date: date)) }
            if date == dayString(offset: -3) { return json(NapiMozgasFixtures.runOnly(date: date)) }
            return json(NapiMozgasFixtures.empty(date: date))
        case "listMovementDays":
            return json(#"{"dates":["2026-12-08","\#(dayString(offset: -3))","\#(dayString(offset: -1))"]}"#)
        case "getTodayWorkout":
            let done = dayString(offset: -2)
            if UserDefaults.standard.bool(forKey: "previewEdzesRest") {
                return json(#"{"weekDoneDates":["\#(done)"]}"#)
            }
            let plain = UserDefaults.standard.bool(forKey: "previewEdzesPlain")
            let list = previewDay.enumerated()
                .map { i, e in previewExercise(e, index: i, plain: plain) }
                .joined(separator: ",")
            // The cross-day start (mezo-r36n9.163): `?templateSessionId=` answers with that day of the preview block;
            // without it, today's own weekday.
            let path = request.path ?? ""
            let picked = previewBlockDays.indices.first { path.contains("c1c2c3d4-001\($0)-") }
            let weekday = (Calendar.current.component(.weekday, from: Date()) + 5) % 7
            let (label, title) = picked.map { (previewBlockDays[$0].0, previewBlockDays[$0].1) } ?? (previewBlockDays[weekday].0, "Vállak és hát")
            // `-previewEdzesComeback YES` (mezo-r36n9.421.42): the first of two lighter sessions after kímélő mód.
            let comeback = UserDefaults.standard.bool(forKey: "previewEdzesComeback") ? #","comeback":{"index":1,"total":2,"mode":"RAMP"}"# : ""
            let id = picked.map { "c1c2c3d4-001\($0)-4a2b-9c3d-111122223333" } ?? previewSessionId
            return json(#"{"templateSessionId":"\#(id)","dayLabel":"\#(label)","title":"\#(title)","durationEst":68,"exercises":[\#(list)],"weekDoneDates":["\#(done)"],"overloadSummary":{"weightUp":2,"weightDown":0,"repUp":1,"hold":2}\#(comeback)}"#)
        case "listMesocycles": return json("[\(previewMesocycle)]")
        case "getMesocycleVolumeArc": return json(previewVolumeArc)
        case "getExerciseCatalog": return json(previewCatalog)
        case "setExerciseVideo":
            // `/api/train/exercises/<id>/video` with `{"videoUrl": … | null}`; the answer is the row as saved.
            let parts = (request.path ?? "").split(separator: "/").map(String.init)
            guard parts.count >= 2, let row = previewRows.first(where: { $0.id == parts[parts.count - 2] }) else {
                return (HTTPResponse(status: .notFound), nil)
            }
            struct Body: Decodable { let videoUrl: String? }
            previewVideos[row.id] = .some((try? JSONDecoder().decode(Body.self, from: Data(sent.utf8)))?.videoUrl)
            return json(previewRowJSON(row))
        case "getExerciseRecords": return json(previewRecords)
        case "startWorkout":
            // The review starts a real-shaped workout, so the player's online path (the swap) can be walked:
            // without an id from the server there is nothing to change.
            return (HTTPResponse(status: .created, headerFields: {
                var h = HTTPFields(); h[.contentType] = "application/json"; return h
            }()), HTTPBody(#"{"id":"\#(previewWorkoutId)","templateSessionId":"\#(previewSessionId)","date":"\#(dayString(offset: 0))","status":"active","sets":[]}"#))
        case "logWorkoutSet":
            return (HTTPResponse(status: .created), nil)
        case "saveWorkoutFeedback", "skipWorkoutExercise", "finishWorkout":
            return (HTTPResponse(status: .noContent), nil)
        case "changeWorkoutExercise":
            // The review's own swap: remember what the sheet asked for, and answer with the refreshed day —
            // the same shape the server sends, so the player's „the server mints the new id" path is exercised.
            // The generated client pretty-prints its bodies (`"name" : "…"`), so the separator is matched
            // loosely rather than assuming the compact form.
            func field(_ key: String) -> String? {
                guard let k = sent.range(of: "\"\(key)\"") else { return nil }
                let after = sent[k.upperBound...].drop { $0 == " " }
                guard after.first == ":" else { return nil }
                let value = after.dropFirst().drop { $0 == " " }
                guard value.first == "\"" else { return nil }
                return value.dropFirst().prefix { $0 != "\"" }.description
            }
            guard let name = field("name"), let muscle = field("muscle"),
                  let replaced = field("replacesExerciseId"),
                  let index = (0..<previewDay.count).first(where: { previewExerciseId($0) == replaced })
            else { return (HTTPResponse(status: .badRequest), nil) }
            let slug = previewSlug(for: name)
            swapped[index] = (name, muscle, slug)
            let list = previewDay.enumerated().map { i, e in previewExercise(e, index: i, plain: false) }
                .joined(separator: ",")
            let today = #"{"templateSessionId":"\#(previewSessionId)","dayLabel":"Hét","title":"Vállak és hát","durationEst":68,"exercises":[\#(list)],"weekDoneDates":[]}"#
            return json(#"{"exerciseId":"\#(previewExerciseId(index))","today":\#(today)}"#)
        case "getGymProfile": return json(previewGymJSON)
        case "putGymProfile":
            // `-previewEdzesGymFail YES`: the save is refused, and the switch goes back with its *Újra* row.
            if UserDefaults.standard.bool(forKey: "previewEdzesGymFail") { return (HTTPResponse(status: .serviceUnavailable), nil) }
            // Remember what was saved, so the swap sheet re-ranks and the settings page reads it back.
            if let data = sent.data(using: .utf8),
               let body = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                previewGym = (Set(body["offKinds"] as? [String] ?? []), Set(body["missingExerciseIds"] as? [String] ?? []))
            }
            return json(previewGymJSON)
        case "markExerciseDiscomfort", "clearExerciseDiscomfort":
            if let i = (0..<previewDay.count).first(where: { request.path?.contains(previewExerciseId($0)) == true }) {
                if op == "markExerciseDiscomfort" { previewSore.insert(i) } else { previewSore.remove(i) }
            }
            return (HTTPResponse(status: .noContent), nil)
        case "getExerciseSubstitutes":
            // `-previewEdzesSwapFail YES`: the suggestions cannot be fetched, and the sheet falls back.
            if UserDefaults.standard.bool(forKey: "previewEdzesSwapFail") {
                return (HTTPResponse(status: .serviceUnavailable), nil)
            }
            guard let i = (0..<previewDay.count).first(where: { request.path?.contains(previewExerciseId($0)) == true })
            else { return (HTTPResponse(status: .notFound), nil) }
            return json(previewSubstitutes(for: i))
        case "listWorkouts": return json("[]")
        default: return json("{}")
        }
    }

    private static let previewBlockId = "c1c2c3d4-0004-4a2b-9c3d-111122223333"
    /// The eight weeks the owner's own blocks run: build, build, peak, easy week, repeated.
    private static let previewPhases = ["MEV", "MAV", "MAV", "MRV", "Deload", "MAV", "MRV", "MRV"]
    private static var previewPhaseList: String { previewPhases.map { #""\#($0)""# }.joined(separator: ",") }
    private static let previewCurrentWeek = 3

    /// A running block, so the timeline, the week carousel and the load page have something
    /// real-shaped to draw. The numbers are invented and the room says their age like any
    /// other answer — nothing here reaches a screen that claims to be his own data.
    private static let previewBlockDays = [("Hét", "Vállak és hát", "váll · hát", 5), ("Ke", "Láb", "comb · far", 6),
                    ("Sze", "Pihenő", "regeneráció", 0), ("Csü", "Mell és kar", "mell · tricepsz", 5),
                    ("Pé", "Hát és bicepsz", "hát · bicepsz", 5), ("Szo", "Röplabda", "egész test", 0),
                    ("Vas", "Pihenő", "regeneráció", 0)]

    private static var previewMesocycle: String {
        let profiles = previewMuscles.map { m in
            #""\#(m.key)":{"mev":\#(m.mev),"mav":\#(m.mav),"mrv":\#(m.mrv),"current":\#(previewCurrent(m)),"source":{"baseline":{"name":"\#(m.key)","mev":\#(m.mev),"mav":\#(m.mav),"mrv":\#(m.mrv)},"adjustments":[],"confidence":0.8}}"#
        }.joined(separator: ",")
        let days = previewBlockDays
            .enumerated().map { i, d in
                #"{"id":"c1c2c3d4-001\#(i)-4a2b-9c3d-111122223333","day":"\#(d.0)","type":"\#(d.1)","muscle":"\#(d.2)","exerciseCount":\#(d.3),"exercises":[],"current":\#(d.0 == "Hét")}"#
            }.joined(separator: ",")
        return #"{"id":"\#(previewBlockId)","title":"Hypertrophy · Ősz","shortTitle":"Ősz","status":"active","goal":"Izomtömeg","startDate":"\#(dayString(offset: -16))","endDate":"\#(dayString(offset: -16 + 56))","weeks":8,"currentWeek":\#(previewCurrentWeek),"split":"5 napos","style":"hypertrophy","hasReport":false,"weeklyReviewMode":"manual","musclePriorities":{"chest":"emphasize","back":"emphasize","calf":"maintain"},"phaseCurve":[\#(previewPhaseList)],"volumePerMuscle":{\#(profiles)},"days":[\#(days)]}"#
    }

    /// What the invented block is doing with each muscle.
    private static func previewTier(_ key: String) -> String {
        switch key {
        case "chest", "back": "emphasize"
        case "calf": "maintain"
        default: "grow"
        }
    }

    /// This week's planned sets, never past what the tier's ceiling allows.
    private static func previewCurrent(_ m: (key: String, mev: Int, mav: Int, mrv: Int, current: Int, region: String)) -> Int {
        let ceiling = switch previewTier(m.key) {
        case "emphasize": m.mrv
        case "maintain": m.mev
        default: m.mav
        }
        return min(m.current, ceiling)
    }

    private static let previewMuscles: [(key: String, mev: Int, mav: Int, mrv: Int, current: Int, region: String)] = [
        ("chest", 8, 14, 20, 16, "coral"), ("back", 10, 16, 22, 18, "sky"),
        ("shoulder", 6, 12, 18, 13, "lav"), ("biceps", 6, 10, 16, 9, "rose"),
        ("triceps", 6, 10, 16, 10, "rose"), ("quad", 8, 14, 20, 15, "sage"),
        ("ham", 6, 10, 16, 11, "sage"), ("glute", 6, 12, 18, 12, "sage"),
        ("calf", 8, 12, 18, 8, "sage"), ("core", 6, 10, 14, 7, "amber"),
    ]

    /// Per-muscle, per-week: the planned scaffold throughout, and what was logged up to the
    /// week he is in. The weeks after that carry **no** actual at all — a future week is not
    /// zero sets, and the row has to show that difference.
    private static var previewVolumeArc: String {
        let muscles = previewMuscles.map { m in
            // A muscle's ceiling is its TIER's landmark, not its MRV, and the engine never
            // plans past it — so neither does the invented block, or the page would promise
            // room it then contradicts a row later.
            let ceiling = switch previewTier(m.key) {
            case "emphasize": m.mrv
            case "maintain": m.mev
            default: m.mav
            }
            let weeks = (1...8).map { w -> String in
                let phase = previewPhases[w - 1]
                let nominal: Int = switch phase {
                case "MEV": m.mev
                case "MAV": m.mav
                case "MRV": m.mrv
                default: max(4, m.mev - 2)
                }
                let planned = min(nominal, ceiling)
                let actual = w < previewCurrentWeek ? ",\"actual\":\(max(0, planned - (w % 3)))"
                    : (w == previewCurrentWeek ? ",\"actual\":\(max(0, planned - 4))" : "")
                return #"{"week":\#(w),"phase":"\#(phase)","planned":\#(planned)\#(actual),"isCurrent":\#(w == previewCurrentWeek)}"#
            }.joined(separator: ",")
            return #"{"muscle":"\#(m.key)","region":"\#(m.region)","mrv":\#(m.mrv),"weeks":[\#(weeks)]}"#
        }.joined(separator: ",")
        return #"{"mesocycleId":"\#(previewBlockId)","title":"Hypertrophy · Ősz","currentWeek":\#(previewCurrentWeek),"weeks":8,"startDate":"\#(dayString(offset: -16))","endDate":"\#(dayString(offset: 40))","status":"active","phaseCurve":[\#(previewPhaseList)],"muscles":[\#(muscles)]}"#
    }

    private static let previewSessionId = "c1c2c3d4-0001-4a2b-9c3d-111122223333"
    private static let previewWorkoutId = "c1c2c3d4-0005-4a2b-9c3d-111122223333"

    /// One exercise of the invented day. The names, the muscle keys and the picture paths are the **real
    /// catalog's** (`/exercises/<slug>-a.jpg` on the same origin as the API), because a demo still that does not
    /// exist would make the photo work look finished when it is not. Everything numeric is invented, and the
    /// room says the answer's age like any other.
    private struct PreviewExercise {
        let name: String, muscle: String, slug: String
        let warmups: Int, working: Int, repMin: Int, repMax: Int
        /// Last week's working weight, and what the engine asks for today. Equal = „hold", so no mission.
        let last: Double?, target: Double?
        let lastReps: Int, targetReps: Int
        let lever: String
        let rationale: String
        let note: String?
        let warning: String?
    }

    /// „Vállak és hát", the Monday of the invented block: two missions on weight, one on reps, two holds.
    private static let previewDay: [PreviewExercise] = [
        .init(name: "Weighted Pull-Up", muscle: "back-wide", slug: "weighted-pull-up",
              warmups: 2, working: 4, repMin: 6, repMax: 10, last: 10, target: 12.5, lastReps: 8, targetReps: 8,
              lever: "weight", rationale: "Múlt héten 10 kg × 8 ment a tartomány tetején (RIR 2) → +2,5 kg.",
              note: "Lassú leengedés, a lapockát előbb húzd le.", warning: nil),
        .init(name: "Barbell Row", muscle: "back-mid", slug: "barbell-row",
              warmups: 1, working: 3, repMin: 8, repMax: 12, last: 72.5, target: 75, lastReps: 10, targetReps: 10,
              lever: "weight", rationale: "Három hete emelkedik a legnehezebb szett → +2,5 kg.",
              note: nil, warning: nil),
        .init(name: "Cable Rear-Delt Fly", muscle: "shoulder-rear", slug: "cable-rear-delt-fly",
              warmups: 0, working: 3, repMin: 12, repMax: 15, last: 12.5, target: 10, lastReps: 12, targetReps: 12,
              lever: "deload", rationale: "A jobb vállad két hete jelez → ma könnyítve megy.",
              note: nil, warning: "A jobb vállad két hete érzékeny: ma könnyítve, és ha fáj, hagyd ki."),
        .init(name: "Incline DB Curl", muscle: "biceps-long", slug: "incline-db-curl",
              warmups: 0, working: 3, repMin: 10, repMax: 14, last: 16, target: 16, lastReps: 12, targetReps: 13,
              lever: "rep", rationale: "A súly stabil, a tartomány alja megvan → +1 ismétlés.",
              note: nil, warning: nil),
        .init(name: "Lateral Raise", muscle: "shoulder-side", slug: "lateral-raise",
              warmups: 0, working: 3, repMin: 12, repMax: 15, last: 10, target: 10, lastReps: 14, targetReps: 14,
              lever: "hold", rationale: "Tartjuk a súlyt, a technika még épül.", note: nil, warning: nil),
    ]

    private static func previewExerciseId(_ i: Int) -> String {
        String(format: "c1c2c3d4-01%02d-4a2b-9c3d-111122223333", i)
    }

    /// `plain` is the engine-off case: counts only, **no weights and no reasoning**, so the room can be checked
    /// against the rule that it never invents a number.
    /// The slug of a catalog row by name — the review's catalog is a fixed list, so a swap keeps its picture.
    private static func previewSlug(for name: String) -> String {
        if let own = previewDay.first(where: { $0.name == name }) { return own.slug }
        return name.lowercased()
            .replacingOccurrences(of: " · ", with: "-")
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "°", with: "")
    }

    /// `-previewEdzesTechnique YES` (mezo-r36n9.84): today's first exercise carries the owner's rest drop, the
    /// second is the day's challenge with a best of 7, the last a myo set — the three moments of the player, each
    /// reached in a few taps. Names are real stable catalog rows; every number is invented.
    private static let techniqueDay: [Int: (PreviewExercise, technique: String, challenge: Bool)] = [
        0: (.init(name: "Lat Pulldown · Neutral", muscle: "back-wide", slug: "lat-pulldown-neutral",
                  warmups: 0, working: 2, repMin: 8, repMax: 12, last: 57.5, target: 60, lastReps: 10, targetReps: 10,
                  lever: "weight", rationale: "Múlt héten 57,5 kg × 10 ment → +2,5 kg.", note: nil, warning: nil),
            "rest_drop", false),
        1: (.init(name: "Preacher Curl", muscle: "biceps-short", slug: "preacher-curl",
                  warmups: 0, working: 2, repMin: 10, repMax: 15, last: 30, target: 30, lastReps: 11, targetReps: 11,
                  lever: "hold", rationale: "Tartjuk a súlyt, a tartomány közepén vagy.", note: nil, warning: nil),
            "partials", true),
        4: (.init(name: "Cable Lateral Raise", muscle: "shoulder-side", slug: "cable-lateral-raise",
                  warmups: 0, working: 2, repMin: 12, repMax: 20, last: 7.5, target: 7.5, lastReps: 15, targetReps: 15,
                  lever: "hold", rationale: "Tartjuk a súlyt.", note: nil, warning: nil),
            "myo", true),   // a technique and the challenge on one set (owner 2026-11-19)
    ]

    private static func techniqueSet(_ technique: String, target: Double, reps: Int, challenge: Bool = false) -> String {
        var legs: String
        switch technique {
        case "rest_drop":
            let drop = ((target * 0.7) / 2.5).rounded(.down) * 2.5
            legs = #"[{"kind":"drop","weightKg":\#(nkRound(drop)),"reps":\#(reps),"toFailure":false,"restBeforeSec":30,"dropPercent":30}]"#
        case "myo":
            let mini = #"{"kind":"mini","weightKg":\#(nkRound(target)),"reps":5,"minReps":3,"toFailure":false,"restBeforeSec":20}"#
            legs = "[" + Array(repeating: mini, count: 4).joined(separator: ",") + "]"
        case "rest_pause":
            let mini = #"{"kind":"mini","weightKg":\#(nkRound(target)),"reps":5,"toFailure":false,"restBeforeSec":10}"#
            legs = "[" + Array(repeating: mini, count: 4).joined(separator: ",") + "]"
        default:
            legs = #"[{"kind":"partials","toFailure":true,"restBeforeSec":0}]"#
        }
        if challenge && technique != "partials" {
            legs = String(legs.dropLast()) + #",{"kind":"partials","toFailure":true,"restBeforeSec":0}]"#
        }
        let rir = technique == "myo" ? 1 : (technique == "partials" ? 1 : 0)
        return #"{"kind":"working","targetWeightKg":\#(nkRound(target)),"targetReps":\#(reps),"targetRIR":\#(rir),"restSec":90,"technique":"\#(technique)","legs":\#(legs)}"#
    }

    /// The catalog row a review exercise is (by name), with its saved video.
    private static func previewCatalogFields(_ name: String) -> String {
        guard let id = previewRows.first(where: { $0.name == name })?.id else { return "" }
        return #","catalogId":"\#(id)""# + previewVideoField(id)
    }

    private static func previewExercise(_ raw: PreviewExercise, index: Int, plain: Bool) -> String {
        let technique = UserDefaults.standard.bool(forKey: "previewEdzesTechnique") ? techniqueDay[index] : nil
        var e = technique?.0 ?? raw
        if let s = swapped[index] { e = PreviewExercise(name: s.name, muscle: s.muscle, slug: s.slug,
                                                        warmups: raw.warmups, working: raw.working,
                                                        repMin: raw.repMin, repMax: raw.repMax,
                                                        last: raw.last, target: raw.target,
                                                        lastReps: raw.lastReps, targetReps: raw.targetReps,
                                                        lever: raw.lever, rationale: raw.rationale,
                                                        note: nil, warning: raw.warning) }
        let images = #","imageStartUrl":"/exercises/\#(e.slug)-a.jpg","imageEndUrl":"/exercises/\#(e.slug)-b.jpg""#
        let note = e.note.map { #","note":"\#($0)""# } ?? ""
        let warning = e.warning.map { #","warning":"\#($0)""# } ?? ""
        let head = #"{"id":"\#(previewExerciseId(index))","name":"\#(e.name)","muscle":"\#(e.muscle)","warmupSets":\#(e.warmups),"workingSets":\#(e.working),"repMin":\#(e.repMin),"repMax":\#(e.repMax),"targetRIR":2,"type":"compound","planSlot":true"# + images + note + warning + previewCatalogFields(e.name)
        if plain { return head + "}" }
        guard let target = e.target, let last = e.last else { return head + "}" }
        // Warm-ups land on real plates, not on 6,2 kg — the engine rounds too, and an unroundable number on the
        // big display is exactly the kind of detail that makes the review look wrong.
        let warm = (0..<e.warmups).map { k in
            let w = (target * (k == 0 ? 0.5 : 0.75) / 2.5).rounded() * 2.5
            return #"{"kind":"warmup","targetWeightKg":\#(nkRound(max(2.5, w))),"targetReps":\#(k == 0 ? 8 : 5)}"#
        }
        var work = (0..<e.working).map { _ in
            #"{"kind":"working","targetWeightKg":\#(nkRound(target)),"targetReps":\#(e.targetReps),"targetRIR":2}"#
        }
        var flags = ""
        // `-previewEdzesSkipped deload|gentle|sport` (mezo-r36n9.195): with `-previewEdzesTechnique YES`, today
        // leaves the plan out the way the server does on that day, and says so in `skippedToday`.
        if let technique, !work.isEmpty,
           let why = UserDefaults.standard.string(forKey: "previewEdzesSkipped")?.uppercased() {
            let own = technique.challenge && technique.technique == "partials" ? "null" : #""\#(technique.technique)""#
            if why == "SPORT" {
                guard technique.challenge else { return previewHead(head, e, target, last, warm, work, flags) }
                if technique.technique != "partials" {
                    work[work.count - 1] = techniqueSet(technique.technique, target: target, reps: e.targetReps)
                    flags = #","technique":"\#(technique.technique)","techniqueSource":"owner""#
                }
                flags += #","challenge":false,"skippedToday":{"technique":null,"challenge":true,"reason":"SPORT"}"#
            } else {
                flags = #","challenge":false,"skippedToday":{"technique":\#(own),"challenge":\#(technique.challenge),"reason":"\#(why)"}"#
            }
            return previewHead(head, e, target, last, warm, work, flags)
        }
        if let technique, !work.isEmpty {
            work[work.count - 1] = techniqueSet(technique.technique, target: target, reps: e.targetReps,
                                                challenge: technique.challenge)
            flags = technique.challenge
                ? #","technique":"\#(technique.technique)","techniqueSource":"planner","challenge":true,"challengeBest":7"#
                : #","technique":"\#(technique.technique)","techniqueSource":"planner","challenge":false"#
        }
        return previewHead(head, e, target, last, warm, work, flags)
    }

    private static func previewHead(_ head: String, _ e: PreviewExercise, _ target: Double, _ last: Double,
                                    _ warm: [String], _ work: [String], _ flags: String) -> String {
        let sets = "[" + (warm + work).joined(separator: ",") + "]"
        let delta = e.lever == "weight" ? #","deltaKg":\#(nkRound(target - last))"#
            : (e.lever == "rep" ? #","deltaReps":\#(e.targetReps - e.lastReps)"# : "")
        let progression = #","progression":{"lever":"\#(e.lever)"\#(delta),"targetWeightKg":\#(nkRound(target)),"targetReps":\#(e.targetReps),"rationale":"\#(e.rationale)"}"#
        return head + #","anchorWeightKg":\#(nkRound(last)),"prescribedSets":\#(sets),"lastWeek":{"weightKg":\#(nkRound(last)),"reps":\#(e.lastReps),"rir":2},"rationale":"\#(e.rationale)""# + progression + flags + "}"
    }

    /// The swap sheet's list: today's own exercises plus a handful of real alternatives per muscle.
    /// The kit and the role of every row of the review's catalogue — copied from the real catalogue
    /// (`content/exercise-catalog.json`), so the swap sheet's chips behave as they will on his phone.
    private static let previewKit: [String: (type: String, gear: [String])] = [
        "Weighted Pull-Up": ("compound", ["pullup-bar"]), "Barbell Row": ("compound", ["barbell"]),
        "Cable Rear-Delt Fly": ("isolation", ["cable"]), "Incline DB Curl": ("isolation", ["dumbbell", "bench"]),
        "Lateral Raise": ("isolation", ["dumbbell"]), "Lat Pulldown · Neutral": ("compound", ["cable"]),
        "Chin-Up": ("compound", ["pullup-bar"]), "T-Bar Row": ("compound", ["specialty"]),
        "Seated Cable Row · Neutral": ("compound", ["cable"]), "Single-Arm DB Row": ("compound", ["dumbbell", "bench"]),
        "Face Pull": ("isolation", ["cable"]), "Bent-Over Reverse Fly": ("isolation", ["dumbbell"]),
        "Cable Lateral Raise": ("isolation", ["cable"]), "Preacher Curl": ("isolation", ["specialty"]),
        "Cable Curl": ("isolation", ["cable"]), "Machine High Row": ("compound", ["machine"]),
        "Machine Pullover": ("isolation", ["machine"]), "Machine Lateral Raise": ("isolation", ["machine"]),
        "Reverse Pec Deck": ("isolation", ["machine"]),
    ]

    private struct PreviewRow { let name: String, muscle: String, slug: String, id: String }

    private static var previewRows: [PreviewRow] {
        let extras: [(String, String, String)] = [
            ("Lat Pulldown · Neutral", "back-wide", "lat-pulldown-neutral"),
            ("Chin-Up", "back-wide", "chin-up"),
            ("T-Bar Row", "back-mid", "t-bar-row"),
            ("Seated Cable Row · Neutral", "back-mid", "seated-cable-row-neutral"),
            ("Single-Arm DB Row", "back-mid", "single-arm-db-row"),
            ("Face Pull", "shoulder-rear", "face-pull"),
            ("Bent-Over Reverse Fly", "shoulder-rear", "bent-over-reverse-fly"),
            ("Cable Lateral Raise", "shoulder-side", "cable-lateral-raise"),
            ("Preacher Curl", "biceps-short", "preacher-curl"),
            ("Cable Curl", "biceps-long", "cable-curl"),
            ("Machine High Row", "back-mid", "machine-high-row"),
            ("Machine Pullover", "back-wide", "machine-pullover"),
            ("Machine Lateral Raise", "shoulder-side", "machine-lateral-raise"),
            ("Reverse Pec Deck", "shoulder-rear", "reverse-pec-deck"),
        ]
        let own = previewDay.enumerated().map { i, e in PreviewRow(name: e.name, muscle: e.muscle, slug: e.slug, id: previewExerciseId(i)) }
        let rest = extras.enumerated().map { i, e in
            PreviewRow(name: e.0, muscle: e.1, slug: e.2, id: String(format: "c1c2c3d4-02%02d-4a2b-9c3d-111122223333", i))
        }
        return own + rest
    }

    private static func previewRowJSON(_ r: PreviewRow) -> String {
        let kit = previewKit[r.name] ?? ("compound", [])
        let gear = "[" + kit.gear.map { #""\#($0)""# }.joined(separator: ",") + "]"
        return #"{"id":"\#(r.id)","slug":"\#(r.slug)","name":"\#(r.name)","muscle":"\#(r.muscle)","type":"\#(kit.type)","stim":0.8,"fatigue":0.5,"imageStartUrl":"/exercises/\#(r.slug)-a.jpg","imageEndUrl":"/exercises/\#(r.slug)-b.jpg","editable":false,"mediaEditable":true,"authoredByMe":false,"allowedTechniques":[],"gear":\#(gear)\#(previewVideoField(r.id))}"#
    }

    private static func previewVideoField(_ catalogId: String?) -> String {
        guard let catalogId, let video = previewVideos[catalogId] else { return "" }
        return video.map { #","videoUrl":"\#($0)""# } ?? #","videoUrl":null"#
    }

    private static var previewCatalog: String {
        "[" + previewRows.map(previewRowJSON).joined(separator: ",") + "]"
    }

    // MARK: The reasoned swap's review answers (mezo-r36n9.66)

    /// What the review's gym lacks (kinds off, catalogue ids missing) and which of today's exercises he said
    /// „nem esik jól" about. Both start empty, like his real profile.
    /// `-previewEdzesGymSeed YES`: two kinds off and one machine missing, as after a few swaps.
    nonisolated(unsafe) private static var previewGym: (off: Set<String>, missing: Set<String>) =
        UserDefaults.standard.bool(forKey: "previewEdzesGymSeed")
        ? (["smith", "specialty"], [previewExerciseId(0)]) : ([], [])
    nonisolated(unsafe) private static var previewSore: Set<Int> = []
    /// Invented history: a top set for some rows (the chin-up's is bodyweight — no weight, never „0 kg") and two
    /// rows that hurt last time.
    private static let previewHistory: [String: (kg: Double?, reps: Int)] = [
        "Lat Pulldown · Neutral": (57.5, 10), "Chin-Up": (nil, 9), "Seated Cable Row · Neutral": (65, 10),
        "Face Pull": (22.5, 15), "Cable Curl": (20, 12), "Machine High Row": (70, 10), "Cable Lateral Raise": (7.5, 15),
    ]
    private static let previewHurt: Set<String> = ["Bent-Over Reverse Fly", "Single-Arm DB Row"]

    private static var previewGymJSON: String {
        let off = previewGym.off.sorted().map { #""\#($0)""# }.joined(separator: ",")
        let missing = previewGym.missing.sorted().map { #""\#($0)""# }.joined(separator: ",")
        return #"{"offKinds":[\#(off)],"missingExerciseIds":[\#(missing)]}"#
    }

    /// A toy ranker in the server's shape (the real one is `ExerciseSubstituteRanker`): the same muscle, widened to
    /// the body region when that leaves too few; what the gym lacks or what hurt is left out and labelled; after
    /// „nem esik jól" guided kit comes first; history breaks ties.
    private static func previewSubstitutes(for index: Int) -> String {
        let useTechnique = UserDefaults.standard.bool(forKey: "previewEdzesTechnique")
        func current(_ i: Int) -> (name: String, muscle: String) {
            if let s = swapped[i] { return (s.name, s.muscle) }
            if useTechnique, let t = techniqueDay[i] { return (t.0.name, t.0.muscle) }
            return (previewDay[i].name, previewDay[i].muscle)
        }
        let out = current(index)
        let today = Set((0..<previewDay.count).map { current($0).name })
        let rows = previewRows.filter { !today.contains($0.name) }
        let outType = previewKit[out.name]?.type ?? "compound"
        func gear(_ name: String) -> [String] { previewKit[name]?.gear ?? [] }
        func lacks(_ r: PreviewRow) -> Bool {
            previewGym.missing.contains(r.id) || gear(r.name).contains { previewGym.off.contains($0) }
        }
        let outLacks = gear(out.name).contains { previewGym.off.contains($0) }
            || previewRows.contains { $0.name == out.name && previewGym.missing.contains($0.id) }
        var pool = rows.filter { $0.muscle == out.muscle }
        if pool.filter({ !lacks($0) && !previewHurt.contains($0.name) }).count < 3 {
            let region = out.muscle.split(separator: "-").first.map(String.init) ?? out.muscle
            pool += rows.filter { $0.muscle != out.muscle && $0.muscle.hasPrefix(region) }
        }
        let sore = previewSore.contains(index)
        func guided(_ r: PreviewRow) -> Bool { gear(r.name).contains { $0 == "machine" || $0 == "cable" } }
        func score(_ r: PreviewRow) -> Int {
            var s = previewKit[r.name]?.type == outType ? 40 : 0
            if sore && guided(r) { s += 30 }
            if guided(r) { s += 10 }
            if previewHistory[r.name] != nil { s += 8 }
            return s
        }
        let picks = pool.filter { !lacks($0) && !previewHurt.contains($0.name) }.sorted { score($0) > score($1) }.prefix(5)
        let items = picks.map { r -> String in
            let type = previewKit[r.name]?.type ?? "compound"
            var sentence = type == outType ? "Ugyanazt a munkát végzi a tervben"
                : "Ugyanazt az izmot éri, de \(type == "compound" ? "összetett" : "izolált") mozgásként"
            if sore && guided(r) { sentence += ", vezetett mozgás, kíméletesebb az ízületnek" }
            else if guided(r) { sentence += ", stabil, könnyű benne terhelni — izomépítéshez jó" }
            else if previewHistory[r.name] != nil { sentence += ", ezt már csináltad, így látod, hol tartasz" }
            else if outLacks { sentence += ", és ehhez van eszközöd" }
            let last = previewHistory[r.name].map { h in
                #"{"weightKg":\#(h.kg.map { nkRound($0) } ?? "null"),"reps":\#(h.reps)}"#
            } ?? "null"
            return #"{"exercise":\#(previewRowJSON(r)),"reasonText":"\#(sentence).","signals":["same-role"],"lastTopSet":\#(last)}"#
        }
        let labels = rows.compactMap { r -> String? in
            if lacks(r) { return #"{"catalogId":"\#(r.id)","label":"NO_EQUIPMENT"}"# }
            if previewHurt.contains(r.name) { return #"{"catalogId":"\#(r.id)","label":"HURT_BEFORE"}"# }
            return nil
        }
        return #"{"suggestions":[\#(items.joined(separator: ","))],"labels":[\#(labels.joined(separator: ","))]}"#
    }

    /// His history on today's exercises — enough for the records sheet, and for one of the missions to be a
    /// real record attempt (the pull-up's best is 10 kg, today asks for 12,5).
    private static var previewRecords: String {
        let rows = previewDay.enumerated().map { i, e -> String in
            // All-time best: above last week for most of them, and exactly last week for the first — so the
            // invented day has one real record attempt and one plain overload, which is the honest mix.
            let best = (e.last ?? 0) * (i == 0 ? 1 : 1.1)
            let day = dayString(offset: -7)
            let set = #"{"weightKg":\#(nkRound(best)),"reps":\#(e.lastReps),"date":"\#(day)"}"#
            return #"{"catalogId":"\#(previewExerciseId(i))","name":"\#(e.name)","muscle":"\#(e.muscle)","type":"compound","bestSet":\#(set),"bestE1rm":{"value":\#(nkRound(best * 1.3)),"set":\#(set)},"bestSessionVolume":{"volumeKg":\#(nkRound(best * Double(e.working * e.lastReps))),"date":"\#(day)"},"totalVolume":\#(nkRound(best * 420)),"totalSets":\#(42 + i * 7),"totalReps":\#(380 + i * 30),"sessionCount":\#(12 + i),"repRecords":[\#(set)],"recentTopSets":[\#(set)],"e1rmSeries":[]}"#
        }
        return "[" + rows.joined(separator: ",") + "]"
    }

    /// A weight on the wire without a trailing `.0`, so the invented day reads like the server's own numbers.
    private static func nkRound(_ v: Double) -> String {
        v.rounded() == v ? String(Int(v)) : String(format: "%.1f", v)
    }

    private static func dayString(offset: Int) -> String {
        var greg = Calendar(identifier: .gregorian); greg.timeZone = .current
        let d = greg.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let c = greg.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }

    /// Closes of the days before today: a phone close with a journal line, a web close without a rating, and a few more.
    private static func pastCloses() -> String {
        func close(_ offset: Int, rating: Int?, energy: Int?, goal: String?, outcome: String?, journal: String?, web: Bool = false) -> String {
            let at = ISO8601DateFormatter().string(from: Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date())
            func q(_ s: String?) -> String { s.map { String(decoding: (try? JSONEncoder().encode($0)) ?? Data(), as: UTF8.self) } ?? "null" }
            return #"{"date":"\#(dayString(offset: offset))","closedAt":"\#(at)","eveningEnergy":\#(energy.map(String.init) ?? "null"),"dayRating":\#(rating.map(String.init) ?? "null"),"goalText":\#(q(goal)),"goalOutcome":\#(q(outcome)),"planGoals":[{"id":"protein","title":"150 g fehérje","result":"152 g","met":true}],"journalText":\#(q(journal)),"source":"\#(web ? "web" : "boop")"}"#
        }
        return "[" + [
            close(-1, rating: 4, energy: 4, goal: "Ügyfélprezentáció 14:00", outcome: "done",
                  journal: "Jól ment a prezentáció, a röpi után kellemesen elfáradtam."),
            close(-2, rating: nil, energy: nil, goal: "Meal prep a hétre", outcome: "partial",
                  journal: "Fáradt voltam, a főzés fele kimaradt.\nHolnap folytatom.", web: true),
            close(-4, rating: 2, energy: 3, goal: "Vállak és hát edzés", outcome: "no", journal: nil),
            close(-5, rating: 5, energy: 8, goal: nil, outcome: nil, journal: "Hosszú séta, jó nap."),
            close(-9, rating: 3, energy: 5, goal: "Beadandó vázlata", outcome: "done", journal: nil),
        ].joined(separator: ",") + "]"
    }

    private static let pastCheckInDays: [Int: [(slot: String, hour: Int, energy: Int)]] = [
        -1: [("06:30", 7, 7), ("10:00", 12, 6), ("14:00", 16, 5)],
        -2: [("06:30", 8, 5), ("14:00", 15, 4)],
        -3: [("06:30", 7, 6), ("10:00", 11, 7)],
        -4: [("06:30", 7, 4), ("10:00", 12, 3), ("14:00", 16, 4)],
        -5: [("06:30", 7, 8), ("10:00", 12, 8)],
        -9: [("10:00", 12, 5)],
    ]

    private static func pastCheckIns(on date: String) -> String {
        guard let offset = pastCheckInDays.keys.first(where: { dayString(offset: $0) == date }), let list = pastCheckInDays[offset] else { return "[]" }
        let items = list.map { c -> String in
            let at = Calendar.current.date(bySettingHour: c.hour, minute: 10, second: 0, of: Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()) ?? Date()
            return #"{"id":"\#(UUID().uuidString.lowercased())","date":"\#(date)","slotTime":"\#(c.slot)","state":"done","energy":\#(c.energy),"mood":\#(min(10, c.energy + 1)),"stress":\#(max(1, 10 - c.energy)),"body":\#(c.energy),"savedAt":"\#(ISO8601DateFormatter().string(from: at))"}"#
        }
        return "[" + items.joined(separator: ",") + "]"
    }

    private static func queryDate(_ request: HTTPRequest) -> String {
        let q = request.path?.split(separator: "?").last.map(String.init) ?? ""
        let hit = q.split(separator: "&").first { $0.hasPrefix("date=") }.map { String($0.dropFirst(5)) }
        if let hit { return hit }
        var greg = Calendar(identifier: .gregorian); greg.timeZone = .current
        let c = greg.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }

    private static func morningBrief(date: String) -> String {
        let hourly = [0.35, 0.5, 0.68, 0.82, 0.9, 0.86, 0.74, 0.6, 0.52, 0.44, 0.5, 0.62, 0.7, 0.66, 0.55, 0.45, 0.36, 0.28, 0.2]
            .map { String($0) }.joined(separator: ",")
        // 06:00–24:00 in quarter hours: a 10:00–11:00 meeting and a 16:00–17:00 meeting just before the 17:30 session.
        let time = movedTime ?? "17:30"
        let conflict = movedTime == nil
            ? #"{"text":"A 16:00-s megbeszélés 17:00-ig tart, alig fél órával az edzés előtt.","suggestedTime":"18:30"}"#
            : "null"
        let observations = [
            #"{"id":"6f1d7a52-2b7e-4c0e-8a52-7d9d4c1a0001","lead":"Úgy látszik, ha későn eszel,","bold":"kevesebb mély alvásod","tail":"van másnap.","strength":3}"#,
            #"{"id":"6f1d7a52-2b7e-4c0e-8a52-7d9d4c1a0002","lead":"Az edzésnapokon","bold":"délután 3-kor mélyebb a hullámvölgyed","tail":", ha ebédre kevés a fehérje.","strength":3}"#,
            #"{"id":"6f1d7a52-2b7e-4c0e-8a52-7d9d4c1a0003","lead":"Hétfőnként","bold":"a feszültséged átlagosan 2-vel magasabb","tail":"a hét többi napjánál.","strength":4}"#,
        ].filter { o in !decided.contains { o.contains($0) } }.joined(separator: ",")
        let slots = (0..<72).map { i in (16..<20).contains(i) || (40..<44).contains(i) ? "true" : "false" }.joined(separator: ",")
        // `-previewEvening YES`: the day is behind (check-ins, meals, the session done); `-previewRecovery YES`: kímélő
        // mód, day 2 of a cold, no session.
        let evening = UserDefaults.standard.bool(forKey: "previewEvening")
        let recovering = UserDefaults.standard.bool(forKey: "previewRecovery")
        // `-previewLearning YES`: Forma unknown (nine nights of fourteen) — the ring must blank Forma alone (mezo-r36n9.152).
        let learning = UserDefaults.standard.bool(forKey: "previewLearning")
        // `-previewEaten YES`: the day's food so far is filled in (a mid-day state for Ma's stills, mezo-r36n9.532).
        let eaten = UserDefaults.standard.bool(forKey: "previewEaten")
        let formaKnown = recovering
            ? #"{"key":"forma","score":42,"display":"42","caption":"kímélő","headline":"Ma csak pihenj","sentence":"A pulzusod még öt ütéssel magasabb. Edzés helyett ma víz, alvás és egy rövid séta, ha jólesik."}"#
            : evening
            ? #"{"key":"forma","score":78,"display":"78","caption":"jó formában","headline":"Szép nap volt","sentence":"Megvolt az edzés és 9 200 lépés. Egy esti check-in és 22:30-kor ágy, hogy holnap is így ébredj."}"#
            : HangjaSpike.returning
            ? #"{"key":"forma","score":74,"display":"74","caption":"jó formában","headline":"Jó újra látni","sentence":"Az éjszakád és a pulzusod rendben van. Ma edzésnap lenne: megtartod, vagy könnyebbre vegyük?"}"#
            : #"{"key":"forma","score":74,"display":"74","caption":"jó formában","headline":"Elég jó reggel","sentence":"Az utolsó 14 éjszakádhoz mértem a mait: az alvásod és a pulzusod rendben, az edzésnapot bírni fogod."}"#
        let forma = Self.previewRegenForma ?? (learning
            ? #"{"key":"forma","score":null,"display":"–","headline":"Ma még nincs elég adatom","sentence":"Nem látom a tegnapi éjszakádat, és pulzus sem jött ma az órádról. Ha beírod az alvásod, azonnal kiszámolom."}"#
            : formaKnown)
        let alvas = evening && !recovering
            ? #"{"key":"alvas","score":78,"display":"6ó 11p","caption":"mély 1ó 24p","headline":"Hamarosan lassíts","sentence":"22:30-kor ágy: tíz órakor tedd le a telefont, és jöhet a levezetés."}"#
            : #"{"key":"alvas","score":78,"display":"6ó 11p","caption":"mély 1ó 24p","headline":"Rövid, de mély éjszaka","sentence":"A mély alvásod a heti átlag fölött volt."}"#
        let steps = evening ? 9200 : 3240
        let sessionTime = evening ? "18:30" : time
        // S6 (`mezo-r36n9.206`): `-previewDaySport both|done|sportonly|sieles` puts tonight's volleyball on the brief's day —
        // next to the gym (both), logged (done), or on a day without a gym session (sportonly)
        let daySport = UserDefaults.standard.string(forKey: "previewDaySport")
        let sportJSON = daySport.map { m in
            // skiing and a walk logged from the Ma card, the evening's volleyball still ahead (`mezo-r36n9.581`)
            m == "sieles" ? #","sport":[{"sport":"walking","time":"09:10","minutes":38,"done":true,"doneMinutes":38},{"sport":"skiing","time":"12:25","minutes":70,"done":true,"doneMinutes":70,"avgHr":124},{"sport":"volleyball","time":"19:00","minutes":90,"done":false}]"#
                : m == "done" ? #","sport":[{"sport":"volleyball","time":"19:00","minutes":90,"done":true,"doneMinutes":95,"avgHr":131}]"#
                        : #","sport":[{"sport":"volleyball","time":"19:00","minutes":90,"done":false}]"#
        } ?? ""
        let session = recovering || daySport == "sportonly"
            ? "null"
            : #"{"title":"Vállak és hát","time":"\#(sessionTime)","plannedTime":"17:30","minutes":60,\#(evening ? #""done":true,"doneMinutes":62,"avgHr":128,"# : "")"exercises":[{"name":"Húzódzkodás","sets":4},{"name":"Evezés rúddal","sets":4},{"name":"Vállnyomás","sets":3},{"name":"Oldalemelés","sets":3}]}"#
        let logged = evening ? "true" : "false"
        let meals = #"[{"time":"08:00","title":"Zabkása gyümölccsel","kcal":420,"proteinG":22,"logged":\#(logged)},{"time":"12:30","title":"Csirkés rizs","kcal":650,"proteinG":48,"logged":\#(logged)},{"time":"19:30","title":"Lazac salátával","kcal":450,"proteinG":38,"logged":\#(logged)}]"#
        let checkins = evening
            ? #"[{"slot":"morning","time":"08:00","done":true,"summary":"energia 8 · hangulat 8"},{"slot":"midday","time":"13:00","done":true,"summary":"fókusz 7"},{"slot":"evening","time":"21:30","done":false}]"#
            : #"[{"slot":"morning","time":"08:00","done":false},{"slot":"midday","time":"13:00","done":false},{"slot":"evening","time":"21:30","done":false}]"#
        let recovery = recovering ? #"{"reason":"megfázás","day":2}"# : "null"
        let briefLines = recovering
            ? #"[{"text":"Jó reggelt! Még dolgozik benned a megfázás, ezért ma kímélő napot tartunk.","link":"heart"},{"text":"Az edzés ma szünetel, holnap újra megnézzük.","link":"day"}]"#
            : #"[{"text":"Jó reggelt! Hét órát meghaladó alvás után nyugodt napnak nézel elébe.","link":"sleep"},{"text":"A nyugalmi pulzusod a megszokott alatt van.","link":"heart"},{"text":"Ma vállak és hát edzés van, 17:30-kor.","link":"day"}]"#
        let tonightTip = recovering ? "Ma 22:00-kor feküdj le: a regeneráció alvás közben történik."
            : "Ma 22:30 körül érdemes lefeküdni, hogy a holnapi edzés előtt kipihent legyél."
        return #"""
        {"date":"\#(date)","generatedAt":"\#(date)T05:40:00Z","state":"\#(learning ? "learning" : "okay")","nightsKnown":\#(learning ? 9 : 12),
         "metrics":[
          \#(forma),
          \#(alvas),
          {"key":"mozgas","score":52,"display":"3 240","caption":"lépés eddig","headline":"Lassan indul a nap","sentence":"Délutánra a séta behozza a célt."},
          {"key":"fuel","score":null,"display":"–","caption":null,"headline":"Még nincs étkezés","sentence":"Az első étkezés után látszik majd."},
          {"key":"pulzus","score":66,"display":"57","caption":"nyugalmi","headline":"Nyugodt szív","sentence":"Két ütéssel a heti átlag alatt."}],
         "brief":\#(briefLines),
         "energy":{"hourly":[\#(hourly)],"dipHour":15},
         "tonightTip":"\#(tonightTip)",
         "nextMealTip":"Ebédre tegyél be egy jó adag fehérjét.",\#(Self.previewTerheles(learning: learning))\#(Self.previewRegen)
         "conflict":\#(evening || recovering ? "null" : conflict),
         "day":{"sleep":\#(PAlvasPreview.briefSleep),
          "bedtimeTarget":"\#(recovering ? "22:00" : "22:30")","deepSleepWeek":[72,64,null,80,70,76,88],"restingHrWeek":[59,58,60,null,58,59,57],
          "hrToday":{"min":54,"avg":66,"max":92},"steps":\#(steps),"stepsGoal":10000,"activeKcal":210,
          "session":\#(session),
          "meals":\#(meals),
          "kcalSoFar":\#(eaten ? 1520 : 0),"kcalTarget":2400,"proteinG":\#(evening ? 152 : eaten ? 96 : 0),"proteinTarget":150,"carbsG":\#(eaten ? 170 : 0),"fatG":\#(eaten ? 48 : 0),
          "checkins":\#(checkins),
          "intention":{"creed":"Egyenletesen, nem erőből.","foci":["Nyugodt tempó","Vizet inni"]},
          "observations":[\#(observations)],
          "calendar":{"count":2,"busySlots":[\#(slots)]},
          "weight":{"kg":78.4,"trendKg":78.1},"recovery":\#(recovery)\#(sportJSON)}\#(previewCapacity(date: date))}
        """#
    }

    /// B7 `-previewCapacity szoros|tulSok|laza|nocal`: the brief's capacity block on invented figures (absent without
    /// the switch, so every older review looks as it did). `nocal` = no calendar: only the session and the body.
    /// A label sent from the day page re-scores its row here as the server would (feeds → „tölt") and rides back on the
    /// row as `effect`.
    private static func previewCapacity(date: String) -> String {
        guard let mode = UserDefaults.standard.string(forKey: "previewCapacity") else { return "" }
        let verdict = ["tulSok", "laza", "rendben"].contains(mode) ? mode : "szoros"
        let ratio = ["tulSok": "1.18", "laza": "0.45", "rendben": "0.75"][verdict] ?? "0.94"
        func level(_ key: String, _ base: String) -> String {
            switch capacityLabels[key] {
            case "feeds": "tolt"
            case "neutral": "kicsi"
            case "drains": base == "kicsi" || base == "tolt" ? "kozepes" : base
            default: base
            }
        }
        func effect(_ key: String) -> String { capacityLabels[key].map { #""\#($0)""# } ?? "null" }
        let calendar = mode != "nocal"
        var demand: [String] = []
        if calendar {
            demand.append(#"{"label":"Négy megbeszélés egymás után","start":"\#(date)T08:00:00Z","kind":"meeting","level":"\#(level("prev-cal-1", "nagy"))","eventKey":"prev-cal-1","effect":\#(effect("prev-cal-1"))}"#)
            demand.append(#"{"label":"1:1 Petrával","start":"\#(date)T14:00:00Z","kind":"social","level":"\#(level("prev-cal-2/x:y", "kicsi"))","eventKey":"prev-cal-2/x:y","effect":\#(effect("prev-cal-2/x:y"))}"#)
        }
        demand.append(#"{"label":"Vállak és hát","start":"\#(date)T16:30:00Z","kind":"training","level":"kozepes","eventKey":null}"#)
        if calendar {
            demand.append(#"{"label":"Vacsora a családdal","start":"\#(date)T18:30:00Z","kind":"social","level":"\#(level("prev-cal-3", "tolt"))","eventKey":"prev-cal-3","effect":\#(effect("prev-cal-3"))}"#)
        }
        let factors = [
            #"{"key":"sleep","label":"Alvás","value":"6 ó 05 p · kevesebb a szokásosnál","effect":"rossz"}"#,
            #"{"key":"rhr","label":"Pihenő pulzus","value":"58 · kicsit magasabb a szokásosnál","effect":"rossz"}"#,
            #"{"key":"yesterday","label":"Tegnapi edzés","value":"pihenőnap volt","effect":"jo"}"#,
            #"{"key":"fuel","label":"Tegnapi evés","value":"a keretben, elég fehérje","effect":"jo"}"#,
            #"{"key":"checkin","label":"Reggeli bejelentkezés","value":"energia 6 / 10 · fejtisztaság 5 / 10","effect":"semleges"}"#,
        ].joined(separator: ",")
        let reason = calendar ? "rövid éjszaka · 4 megbeszélés délelőtt · edzés este" : "rövid éjszaka · edzés este"
        return #","capacity":{"verdict":"\#(verdict)","reason":"\#(reason)","ratio":\#(ratio),"tanulo":true,"labelledDays":9,"calendarKnown":\#(calendar),"demand":[\#(demand.joined(separator: ","))],"factors":[\#(factors)]}"#
    }
}

extension PreviewTransport {
    /// `-previewRegen full|nopulse|estimate|warning|nodata|kimelo|absent` (`mezo-r36n9.288.21`): the Regeneráció breakdown with
    /// invented numbers that follow the server's formula; absent (the default) is an older server without the block.
    private static var previewRegenState: String? {
        UserDefaults.standard.string(forKey: "previewRegen").flatMap { $0 == "absent" ? nil : $0 }
    }

    static var previewRegenForma: String? {
        func metric(_ score: Int?, _ caption: String?, _ headline: String, _ sentence: String) -> String {
            let n = score.map(String.init)
            return #"{"key":"forma","score":\#(n ?? "null"),"display":"\#(n ?? "–")","caption":\#(caption.map { "\"\($0)\"" } ?? "null"),"headline":"\#(headline)","sentence":"\#(sentence)"}"#
        }
        return switch previewRegenState {
        case "full": metric(83, nil, "Kipihent vagy", "Az éjszakád és a pulzusod is rendben van, belefér egy keményebb edzés.")
        case "nopulse": metric(72, nil, "Jó alap", "Az alvásod rendben volt, de fáradtan ébredtél. Figyeld a délutánt.")
        case "estimate": metric(77, "Becslés, 2 adatból", "Jó alap", "A tegnapi éjszakádat nem látom, ezért az előző napokból becsülök. Ha beírod az alvásod, pontosabb lesz.")
        case "warning": metric(45, nil, "Fáradt nap", "Keveset aludtál, és a pulzusod is magasabb. Ma elég egy könnyű mozgás, este pedig feküdj le időben.")
        case "kimelo": metric(45, nil, "Ma kíméld magad", "Kímélő módban vagy. Ma a pihenés a feladat, nem a teljesítmény.")
        case "nodata": metric(nil, nil, "Ma még nincs elég adatom", "Ha beírod az alvásod, azonnal kiszámolom.")
        default: nil
        }
    }

    static var previewRegen: String {
        func rows(_ r: [(String, String, Int?, String)]) -> String {
            r.map { #"{"key":"\#($0.0)","label":"\#($0.1)","points":\#($0.2.map(String.init) ?? "null"),"detail":"\#($0.3)","status":"\#($0.2 == nil ? "missing" : "used")"}"# }
                .joined(separator: ",")
        }
        func block(_ state: String, _ used: Int, _ avg: Int?, _ warning: String?, _ r: [(String, String, Int?, String)],
                   pulseWait: String = "") -> String {
            #""regeneracio":{"state":"\#(state)","usedSignals":\#(used),"possibleSignals":4,"warning":\#(warning.map { "\"\($0)\"" } ?? "null"),"sleepWeekAvgMin":\#(avg.map(String.init) ?? "null"),"sleepTargetMin":480,"contributors":[\#(rows(r))]\#(pulseWait)},"#
        }
        let (a, p, t, c) = ("Alvás", "Nyugalmi pulzus", "Tegnapi terhelés", "Reggeli kérdések")
        let noPulse = "Ma még nem jött pulzus az órádról"
        return switch previewRegenState {
        case "full": block("ok", 4, 413, nil, [("alvas", a, 6, "Tegnap 7 ó 10 p, az előző napok átlaga 6 ó 50 p"), ("pulzus", p, 3, "Kicsit nyugodtabb a szokásosnál"),
                                          ("terheles", t, 1, "Közepes nap volt"), ("checkin", c, 3, "Kipihenten ébredtél, jó az energiád")])
        case "nopulse": block("ok", 3, 409, nil, [("alvas", a, 4, "Tegnap 6 ó 40 p, az előző napok átlaga 6 ó 50 p"), ("pulzus", p, nil, noPulse),
                                             ("terheles", t, 2, "Közepes nap volt"), ("checkin", c, -4, "Fáradtan ébredtél")])
        case "estimate": block("estimate", 2, 410, nil, [("alvas", a, 5, "A tegnapi éjszaka hiányzik, az előző napok átlaga 6 ó 50 p"), ("pulzus", p, nil, noPulse),
                                                    ("terheles", t, 2, "Közepes nap volt"), ("checkin", c, nil, "Ma még nem válaszoltál")],
                               pulseWait: #","pulseWait":{"state":"collecting","counts":[{"have":3,"need":7,"unit":"night"}]}"#)
        case "warning": block("ok", 4, 396, "Több jel egyszerre tér el a szokásostól. Ma inkább vegyél vissza, és figyeld, hogyan érzed magad.",
                              [("alvas", a, -6, "Tegnap 5 ó 10 p, az előző napok átlaga 6 ó 50 p"), ("pulzus", p, -12, "Jóval magasabb a szokásosnál"),
                               ("terheles", t, -1, "Keményebb nap volt"), ("checkin", c, -6, "Fáradtan ébredtél, erős izomláz")])
        case "kimelo": block("ok", 3, 420, nil, [("alvas", a, 5, "Tegnap 7 ó 0 p, az előző napok átlaga 7 ó 0 p"), ("pulzus", p, nil, noPulse),
                                            ("terheles", t, 6, "Könnyű nap volt"), ("checkin", c, -3, "Fáradtan ébredtél"), ("kimelo", "Kímélő mód", -33, "Legfeljebb 45 lehet, amíg tart")])
        case "nodata": block("nodata", 0, nil, nil, [("alvas", a, nil, "Az elmúlt hétről túl kevés éjszakát látok"), ("pulzus", p, nil, noPulse),
                                                ("terheles", t, nil, "Könnyű nap volt, de ebből magában nem számolok"), ("checkin", c, nil, "Ma még nem válaszoltál")])
        default: ""
        }
    }

    /// The brief's Terhelés block (`mezo-r36n9.288.3`): `-previewTerheles over|nodata|learning|absent`, default a
    /// 34 % day inside a 20–40 % band; a learning brief has no band.
    static func previewTerheles(learning: Bool) -> String {
        switch UserDefaults.standard.string(forKey: "previewTerheles") {
        case "absent": return ""
        case "nodata": return #""terheles":{"score":null,"targetMin":null,"targetMax":null,"state":"nodata"},"#
        case "over": return #""terheles":{"score":112,"targetMin":45,"targetMax":75,"state":"over","personal":true,"week":{"percent":146,"state":"more"}},"#
        case "learning": return #""terheles":{"score":28,"targetMin":null,"targetMax":null,"state":"learning","personal":true,"week":null,"weekWait":{"state":"collecting","counts":[{"have":4,"need":6,"unit":"trainingDay"}]}},"#
        default:
            return learning ? #""terheles":{"score":28,"targetMin":null,"targetMax":null,"state":"learning"},"#
                : #""terheles":{"score":34,"targetMin":20,"targetMax":40,"state":"in","personal":true,"week":{"percent":104,"state":"usual"}},"#
        }
    }
}

// MARK: - Testadatok és célok (`mezo-r36n9.288.29`): invented body data, a learned base, a reviewed week

/// `-previewTestadatok page|wizard|het|macard|nudge` answers a set-up user (178 cm, 18 %, Vegyes, a learned base of
/// 2183 kcal after 12 weeks, last week's Monday card with a suspicious Tuesday); `-previewTestadatok empty` a new user
/// (no profile, no learned week, 6 usable days of 10 — pair it with `-evadState empty` for no season). The writes are
/// kept for the run, so a save or a mark shows its effect. Invented figures only — never the owner's.
extension PreviewTransport {
    nonisolated(unsafe) private static var tdProfile: String? = nil
    nonisolated(unsafe) private static var tdMarks: [String: String] = [:]
    nonisolated(unsafe) private static var tdDismissed = false
    private static var tdEmpty: Bool { UserDefaults.standard.string(forKey: "previewTestadatok") == "empty" }
    static let testadatokWriteOps = ["upsertBiometricProfile", "setIntakeDayMark"]
    static let testadatokOps: Set<String> = ["getBiometricProfile", "upsertBiometricProfile", "getSleepGoal", "getExpenditureHistory",
                                             "getExpenditureWeeklyCard", "dismissExpenditureWeeklyCard", "getExpenditureExplanation",
                                             "getIntakeDays", "setIntakeDayMark", "clearIntakeDayMark"]

    static var testadatokEnergy: String {
        tdEmpty ? "null"
            : #"{"baseKcal":2183,"plannedMovementKcal":320,"extraMovementKcal":0,"balanceKcal":-454,"targetKcal":2049,"pendingMovementKcal":null,"baseSource":"learned","formulaBaseKcal":2371,"baseSdKcal":90,"baseConfidence":"high"}"#
    }

    private static func tdJSON(_ text: String) -> (HTTPResponse, HTTPBody?) {
        var h = HTTPFields(); h[.contentType] = "application/json"
        return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(text))
    }

    private static func tdDay(_ offset: Int, from: String? = nil) -> String {
        var greg = Calendar(identifier: .gregorian); greg.timeZone = .current
        var base = Date()
        if let from {
            let p = from.split(separator: "-").compactMap { Int($0) }
            if p.count == 3, let d = greg.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) { base = d }
        }
        let d = greg.date(byAdding: .day, value: offset, to: base) ?? base
        let c = greg.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }

    /// The Monday of last week — the latest reviewed week.
    private static var tdLastWeek: String {
        var greg = Calendar(identifier: .gregorian); greg.timeZone = .current
        let wd = (greg.component(.weekday, from: Date()) + 5) % 7      // 0 = Monday
        return tdDay(-wd - 7)
    }

    private static func tdDaysBetween(_ a: String, _ b: String) -> Int {
        var greg = Calendar(identifier: .gregorian); greg.timeZone = .current
        func d(_ s: String) -> Date? {
            let p = s.split(separator: "-").compactMap { Int($0) }
            return p.count == 3 ? greg.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) : nil
        }
        guard let x = d(a), let y = d(b) else { return 0 }
        return greg.dateComponents([.day], from: x, to: y).day ?? 0
    }

    /// One day's invented intake: the latest week follows the spike's story, older days a calm pattern.
    private static func tdIntake(_ date: String) -> String {
        let fromLatest = tdDaysBetween(tdLastWeek, date)
        var kcal: Int?
        var status: String
        if tdEmpty {
            let back = tdDaysBetween(date, tdDay(0))
            (kcal, status) = back % 4 == 0 ? (2050 + back * 7, "usable") : (nil, "unlogged")
        } else if (0...6).contains(fromLatest) {
            let story: [(Int?, String)] = [(2140, "usable"), (980, "suspicious"), (2260, "usable"), (nil, "unlogged"),
                                           (2050, "usable"), (2410, "usable"), (1300, "marked_incomplete")]
            (kcal, status) = story[fromLatest]
        } else {
            let n = abs(fromLatest)
            (kcal, status) = n % 5 == 3 ? (nil, "unlogged") : (n % 7 == 2 ? (1020, "suspicious") : (2080 + (n % 4) * 45, "usable"))
        }
        var mark: String? = status == "marked_incomplete" ? "incomplete" : nil
        if let m = tdMarks[date] {
            if m == "clear" { mark = nil; if status == "marked_incomplete" || status == "confirmed_complete" { status = "suspicious" } }
            else { mark = m; status = m == "complete" ? "confirmed_complete" : "marked_incomplete" }
        }
        return #"{"date":"\#(date)","kcal":\#(kcal.map(String.init) ?? "null"),"status":"\#(status)","mark":\#(mark.map { "\"\($0)\"" } ?? "null")}"#
    }

    private static func tdQuery(_ request: HTTPRequest, _ key: String) -> String? {
        let q = request.path?.split(separator: "?").last.map(String.init) ?? ""
        return q.split(separator: "&").first { $0.hasPrefix("\(key)=") }.map { String($0.dropFirst(key.count + 1)) }
    }

    static func testadatokReply(_ op: String, _ request: HTTPRequest, sent: String) -> (HTTPResponse, HTTPBody?)? {
        guard UserDefaults.standard.string(forKey: "preview") == "shell" || PlanPreviewTransport.walking || op != "getBiometricProfile" else { return nil }
        let latest = tdLastWeek
        switch op {
        case "getBiometricProfile":
            if let p = tdProfile { return tdJSON(p) }
            return tdJSON(tdEmpty ? #"{"sex":null,"heightCm":null,"birthDate":null,"bodyFatPct":null,"activityLevel":null}"#
                          : #"{"sex":"M","heightCm":178,"birthDate":"1990-03-14","bodyFatPct":18.0,"activityLevel":"MIXED"}"#)
        case "upsertBiometricProfile":
            tdProfile = sent
            return tdJSON(sent)
        case "getSleepGoal":
            return tdJSON(tdEmpty ? #"{"targetMinutes":480,"anchor":null,"anchorTime":null,"isSet":false}"#
                          : #"{"targetMinutes":490,"anchor":"WAKE","anchorTime":"06:30","isSet":true}"#)
        case "getExpenditureHistory":
            if tdEmpty { return tdJSON(#"{"learningEnabled":true,"weeks":[]}"#) }
            let bases = [2371, 2371, 2340, 2318, 2318, 2290, 2262, 2262, 2240, 2213, 2213, 2183]
            let stat = ["learning", "learning", "updated", "updated", "holding", "updated", "updated", "stable", "updated", "updated", "holding", "updated"]
            let good = [3, 2, 5, 4, 2, 5, 6, 5, 4, 5, 3, 4], weigh = [1, 2, 3, 2, 1, 3, 3, 4, 2, 3, 2, 3]
            let sds = [220, 210, 180, 160, 160, 140, 130, 120, 110, 100, 100, 90]
            let markedFull = tdMarks.contains { $0.value == "complete" && (0...6).contains(tdDaysBetween(latest, $0.key)) }
            let weeks = (0..<12).map { i -> String in
                let start = tdDay((i - 11) * 7, from: latest)
                var applied = bases[i]
                if i == 11 && markedFull { applied -= 12 }
                let step = applied - (i == 0 ? 2371 : bases[i - 1])
                return #"{"weekStart":"\#(start)","status":"\#(stat[i])","confidence":"\#(i > 8 ? "high" : i > 4 ? "medium" : "low")","formulaBaseKcal":2371,"posteriorBaseKcal":\#(applied),"posteriorSdKcal":\#(sds[i]),"appliedBaseKcal":\#(applied),"stepKcal":\#(step),"usableDays":\#(good[i] + (i == 11 && markedFull ? 1 : 0)),"weighInDays":\#(weigh[i])}"#
            }
            return tdJSON(#"{"learningEnabled":true,"weeks":[\#(weeks.joined(separator: ","))]}"#)
        case "getExpenditureWeeklyCard":
            if tdEmpty || tdDismissed { return (HTTPResponse(status: .noContent), nil) }
            return tdJSON(#"{"weekStart":"\#(latest)","weekEnd":"\#(tdDay(6, from: latest))","status":"updated","confidence":"high","appliedBaseKcal":2183,"posteriorSdKcal":90,"stepKcal":-30,"usableDays":4,"weighInDays":3,"minUsableDays":4,"minWeighInDays":2,"excludedDays":[{"date":"\#(tdDay(1, from: latest))","kcal":980,"reason":"suspicious"}]}"#)
        case "dismissExpenditureWeeklyCard":
            tdDismissed = true
            return (HTTPResponse(status: .noContent), nil)
        case "getExpenditureExplanation":
            if tdEmpty { return (HTTPResponse(status: .noContent), nil) }
            return tdJSON(#"{"weekStart":"\#(latest)","status":"updated","confidence":"high","formulaBaseKcal":2371,"posteriorBaseKcal":2183,"posteriorSdKcal":90,"appliedBaseKcal":2183,"stepKcal":-30,"startBaseKcal":2371,"usableDays":4,"weighInDays":3,"unloggedDays":1,"historyWeeks":12,"excludedDays":[{"date":"\#(tdDay(1, from: latest))","kcal":980,"reason":"suspicious"},{"date":"\#(tdDay(6, from: latest))","kcal":1300,"reason":"marked_incomplete"}],"waterEvents":[{"date":"\#(tdDay(2, from: latest))","kg":0.8}]}"#)
        case "getIntakeDays":
            guard let from = tdQuery(request, "from"), let to = tdQuery(request, "to") else { return tdJSON("[]") }
            let n = max(0, tdDaysBetween(from, to))
            return tdJSON("[" + (0...n).map { tdIntake(tdDay($0, from: from)) }.joined(separator: ",") + "]")
        case "setIntakeDayMark", "clearIntakeDayMark":
            let date = (request.path ?? "").split(separator: "/").dropLast().last.map(String.init) ?? tdDay(-1)
            let complete = sent.contains("\"complete\"")
            tdMarks[date] = op == "clearIntakeDayMark" ? "clear" : (complete ? "complete" : "incomplete")
            let after = complete && op == "setIntakeDayMark" ? 2171 : 2183
            return tdJSON(#"{"day":\#(tdIntake(date)),"appliedBaseBeforeKcal":2183,"appliedBaseAfterKcal":\#(after),"recomputed":true}"#)
        default: return nil
        }
    }
}
#endif
