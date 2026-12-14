import Foundation

/// What an action card says (mezo-r36n9.407): every word and number of the cards, from the payload, so the views only
/// draw. `payload` is the card as he is editing it.
public struct ChatActionText {
    public let kind: ChatAction.Kind
    public let payload: ChatActionPayload
    let today: String
    let calendar: Calendar

    public init?(_ action: ChatAction, payload: ChatActionPayload? = nil, now: Date, calendar: Calendar = .current) {
        guard let kind = action.kind else { return nil }
        self.kind = kind
        self.payload = payload ?? action.payload
        var greg = Calendar(identifier: .gregorian)
        greg.timeZone = calendar.timeZone
        self.calendar = greg
        today = Self.iso(now, greg)
    }

    // MARK: Words

    /// The card's head.
    public var title: String {
        switch kind {
        case .water: "Víz" + daySuffix
        case .weight: "Testsúly" + daySuffix
        case .journal: "Naplóbejegyzés" + daySuffix
        case .checkin: "Kitöltés · " + (isToday ? "" : day + " ") + slotName
        case .dayClose: "Esti zárás" + daySuffix
        case .meal: mealName + " · " + day + (time("time").map { " " + $0 } ?? "")
        case .moveWorkout: label + " áthelyezése"
        case .workoutTime: label + " · " + day
        case .skipWorkout, .skipMeal: label + " kihagyása"
        case .recovery: "Kímélő mód"
        case .openScreen: text("title") ?? "Megnyitom"
        case .habit: "Új szokás"
        case .experiment: "Kísérlet"
        case .recipe: "Recept"
        case .menu: "Heti menü · " + dates(text("weekStart"), days: 7)
        case .rutin: payload["editing"] == .bool(true) ? "A Rutinod módosítása" : "Rutin"
        case .customWorkout: "Edzés" + (isToday ? " · ma" : daySuffix)
        case .questions: text("title") ?? "Pár kérdés"
        case .tick: "Kipipálom" + daySuffix
        case .sport: "Sport · " + day
        case .sportEvent: "Sport a naptárba"
        case .pantry: "Kamra"
        case .supplement:
            switch text("action") { case "change": "Kiegészítő módosítása"; case "remove": "Kiegészítő levétele"; default: "Új kiegészítő" }
        case .foodSettings: "Étrendi beállítás"
        case .fix: "\(targetName) javítása"
        case .remove: "\(targetName) törlése"
        }
    }

    /// The primary button.
    public var confirm: String {
        switch kind {
        case .water, .weight, .journal, .checkin: "Beírom"
        case .dayClose: "Lezárom"
        case .meal: "Rögzítem"
        case .moveWorkout: "Áthelyezem"
        case .workoutTime: "Átírom"
        case .skipWorkout, .skipMeal: "Kihagyom"
        case .recovery: payload["editing"] == .bool(true) ? "Átírom" : "Bekapcsolom"
        case .openScreen: "Megnyitom"
        case .habit: "Felveszem"
        case .experiment: "Elindítom"
        case .recipe, .customWorkout: "Elmentem"
        case .questions: "Kész, rakd össze"
        case .menu: "Jóváhagyom"
        case .rutin: "Átnézem a végigvezetőben"
        case .tick: "Kipipálom"
        case .sport: "Rögzítem"
        case .sportEvent: "Beteszem"
        case .pantry: "Felveszem"
        case .supplement:
            switch text("action") { case "change": "Átírom"; case "remove": "Leveszem"; default: "Felveszem" }
        case .foodSettings: "Átállítom"
        case .fix: "Kijavítom"
        case .remove: "Törlöm"
        }
    }

    /// The one thing the card is about, large.
    public var value: String {
        switch kind {
        case .water: Self.decimal((number("amountMl") ?? 0) / 1000) + " liter"
        case .weight: Self.decimal(number("weightKg") ?? 0) + " kg"
        case .journal: text("text") ?? ""
        case .checkin: answers.map { "\($0.label) \($0.value)" }.joined(separator: ", ")
        case .dayClose: "\(whole("dayBalance") ?? 0) / 10"
        case .meal: "\(Int(kcal.rounded()))"
        case .moveWorkout: Self.capital(dayName(text("toDate"))) + (moveTime.map { " " + $0 } ?? "")
        case .workoutTime: time("time") ?? ""
        case .skipWorkout: Self.capital(day) + (time("time").map { " " + $0 } ?? "")
        case .skipMeal: [time("from"), time("to")].compactMap(\.self).joined(separator: "–")
        case .tick: "\(ticks.count { $0.on && !$0.done })"
        case .sport: Self.length(whole("durationMin") ?? 60)
        case .sportEvent: Self.capital(day) + (time("time").map { " " + $0 } ?? "")
        case .pantry, .supplement, .remove: text("name") ?? ""
        case .foodSettings, .fix: changes.first?.to ?? ""
        case .recovery: category
        case .openScreen: ""
        case .habit, .experiment: text("title") ?? ""
        case .recipe: text("name") ?? "Recept"
        case .customWorkout: text("name") ?? "Edzés"
        case .questions: ""
        case .menu: "\(menuDays.count) nap"
        case .rutin: rutinGoal
        }
    }

    /// A quiet line under the value.
    public var note: String? {
        switch kind {
        case .water:
            guard let before = number("dayTotalMl") else { return nil }
            return "Így \(isToday ? "ma" : "aznap") " + Self.decimal((before + (number("amountMl") ?? 0)) / 1000) + " liter"
        case .weight:
            guard let last = number("lastKg"), let on = text("lastDate") else { return nil }
            return Self.capital(dayName(on)) + " " + Self.decimal(last) + " kg voltál"
        case .checkin: return text("note")
        case .dayClose:
            let energy = whole("eveningEnergy").map { "Esti energia \($0) / 10" }
            return [energy, text("journalText")].compactMap(\.self).joined(separator: "\n").nilIfEmpty
        case .skipWorkout: return reason
        case .skipMeal:
            let kcal = number("kcal").map { "Kb. \(Int($0)) kcal lekerül a mai tervből" }
            return [kcal, reason].compactMap(\.self).joined(separator: "\n").nilIfEmpty
        case .recovery:
            return Self.capital(estimate) + (text("startDate") == today ? "" : ", \(dayName(text("startDate"))) óta")
        case .sport:
            let kcal = number("kcal").map { "kb. \(Int($0.rounded())) kcal" }
            return [time("time"), kcal, whole("rpe").map { "erősség \($0) / 10" }].compactMap(\.self).joined(separator: " · ")
        case .sportEvent:
            return [Self.length(whole("durationMin") ?? 90), text("location")].compactMap(\.self).joined(separator: " · ")
        case .pantry: return "\(Int((number("kcal") ?? 0).rounded())) kcal / \(Self.decimal(number("per") ?? 100)) \(text("unit") ?? "g")"
        default: return nil
        }
    }

    /// The closed card in one line.
    public var line: String {
        switch kind {
        case .water: "Víz, " + value + (isToday ? "" : ", " + day)
        case .weight: "Súly, " + value + (isToday ? "" : ", " + day)
        case .journal: "Napló: " + Self.short(text("text") ?? "", 70)
        case .checkin: "Kitöltés: " + value
        case .dayClose: "A nap mérlege " + value
        case .meal: mealName + ", kb. " + value + " kcal" + (isToday ? "" : ", " + day)
        case .moveWorkout: label + ": " + dayName(text("toDate")) + (moveTime.map { " " + $0 } ?? "")
        case .workoutTime: label + ": " + day + " " + value
        case .skipWorkout: label + " kimarad, " + day
        case .skipMeal: label + " kimarad"
        case .recovery: "Kímélő mód: " + category.lowercased() + ", " + estimate
        case .openScreen: title
        case .habit: "Szokás: " + value
        case .experiment: "Kísérlet: " + value + ", \(whole("lengthDays") ?? 14) nap"
        case .recipe: "Recept: " + value
        case .customWorkout: "Edzés: " + value + (isToday ? "" : ", " + day)
        case .questions: questions.compactMap { q in q.options.first { $0.id == q.answer }?.label }.joined(separator: " · ")
        case .menu: "Heti menü, " + dates(text("weekStart"), days: 7)
        case .tick: ticks.filter { $0.on && !$0.done }.map(\.name).joined(separator: ", ")
        case .sport: sportName + ", " + value + (isToday ? "" : ", " + day)
        case .sportEvent: sportName + ": " + value
        case .pantry: "Kamra: " + value
        case .supplement: "Kiegészítő: " + value
        case .foodSettings, .fix: changes.map { "\($0.label): \($0.to)" }.joined(separator: ", ")
        case .remove: "Törölve: " + value
        case .rutin: "Rutin: " + [rutinGoal, whole("weeks").map { "\($0) hét" }].compactMap(\.self).joined(separator: ", ")
        }
    }

    /// false when the edited card has nothing to write: an emptied text, a start time that is already the planned one.
    public var writable: Bool {
        switch kind {
        case .habit, .experiment: !(text("title") ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .tick: ticks.contains { $0.on && !$0.done }
        case .journal: !(text("text") ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .workoutTime: time("time") != nil && time("time") != time("fromTime")
        case .customWorkout: !workoutRows.isEmpty
        case .questions: !questions.isEmpty && questions.allSatisfy { $0.answer != nil }
        default: true
        }
    }

    // MARK: Parts

    public var isToday: Bool { date == nil || date == today }
    public var date: String? { payload["date"]?.text }
    /// „ma", „tegnap", „holnap", a weekday within a week, else „dec. 3."
    public var day: String { dayName(date) }
    private var daySuffix: String { isToday ? "" : " · " + day }

    /// The session's or the window's name; a sport comes as its wire key.
    public var label: String {
        let raw = text("label") ?? ""
        if kind == .skipWorkout, text("kind") == "sport" { return SportKind(wire: raw).name }
        if kind == .skipMeal { return raw.isEmpty ? "Étkezés" : raw }
        return raw.isEmpty ? "Edzés" : raw
    }

    public func text(_ key: String) -> String? { payload[key]?.text.flatMap(\.nilIfEmpty) }
    public func number(_ key: String) -> Double? { payload[key]?.number }
    public func whole(_ key: String) -> Int? { number(key).map { Int($0.rounded()) } }
    /// `07:05` → `7:05`.
    public func time(_ key: String) -> String? {
        text(key).map { $0.hasPrefix("0") ? String($0.dropFirst()) : $0 }
    }

    private var moveTime: String? { time("time") ?? time("fromTime") }

    private var slotName: String {
        switch text("slotTime") ?? "" {
        case "06:30": "reggel"; case "10:00": "délelőtt"; case "14:00": "délután"; case "20:00": "este"
        default: time("slotTime") ?? "most"
        }
    }

    private var mealName: String {
        switch text("slot") { case "breakfast": "Reggeli"; case "lunch": "Ebéd"; case "dinner": "Vacsora"; default: "Nasi" }
    }

    private var reason: String? { text("reason").flatMap(Self.reasonName) ?? nil }
    private var category: String { text("category").flatMap { Self.categoryName($0) } ?? "Kímélő mód" }
    private var estimate: String { text("estimate").flatMap { Self.estimateName($0) } ?? "még nem tudni, meddig" }

    /// The reasons a skip card offers, in order (`NONE` = not said).
    public static func reasons(meal: Bool) -> [(wire: String, name: String)] {
        (meal ? ["NOT_HUNGRY", "NO_TIME", "STOMACH", "ILLNESS", "TRAVEL"]
              : ["TIRED", "NO_TIME", "NO_MOOD", "ILLNESS", "STOMACH", "INJURY", "TRAVEL"])
            .compactMap { w in reasonName(w).map { (w, $0) } }
    }
    static func reasonName(_ wire: String) -> String? {
        wire == "NOT_HUNGRY" ? "Nem vagyok éhes" : SportSkipReason(wire: wire)?.label
    }
    public static let categories = ["ILLNESS", "STOMACH", "INJURY", "TRAVEL"].map { ($0, categoryName($0) ?? $0) }
    static func categoryName(_ wire: String) -> String? {
        switch wire { case "ILLNESS": "Betegség"; case "STOMACH": "Gyomorrontás"; case "INJURY": "Sérülés"; case "TRAVEL": "Utazás"; default: nil }
    }
    public static let estimates = ["TODAY", "FEW_DAYS", "WEEK", "UNKNOWN"].map { ($0, capital(estimateName($0) ?? $0)) }
    static func estimateName(_ wire: String) -> String? {
        switch wire { case "TODAY": "csak ma"; case "FEW_DAYS": "pár nap"; case "WEEK": "kb. egy hét"; case "UNKNOWN": "még nem tudni, meddig"; default: nil }
    }

    // MARK: Check-in

    public struct Answer: Equatable, Identifiable, Sendable {
        public let id: String
        public let label: String
        public let value: Int
    }

    /// The check-in's answers in the check-in's own order and words.
    public var answers: [Answer] {
        let given = payload["answers"]?.object ?? [:]
        return ["energy", "mood", "stress", "body", "mental", "motivation", "rested", "soreness", "hunger", "craving",
                "digestion", "connection"].compactMap { key in
            given[key]?.number.map { Answer(id: key, label: CheckInQuestions.copy[key]?.label ?? key, value: Int($0)) }
        }
    }

    // MARK: Meal

    public struct Food: Equatable, Identifiable, Sendable {
        /// Its place in the payload.
        public let id: Int
        public let name: String
        public let amount: Double
        public let unit: String
        /// The amount is a guess (not his words, not his usual): shown with „kb.".
        public let guess: Bool
        public let kcal, protein, carbs, fat: Double

        public var amountText: String { ChatActionText.decimal(amount) + " " + unit }
        /// What one tap of − / + changes.
        public var step: Double {
            guard ["g", "ml"].contains(unit.lowercased()) else { return amount < 1 ? 0.25 : 0.5 }
            return amount <= 50 ? 5 : 10
        }
    }

    public var foods: [Food] {
        (payload["items"]?.list ?? []).enumerated().compactMap { i, v in
            guard let o = v.object, let amount = o["amount"]?.number else { return nil }
            let per = max(0.0001, o["per"]?.number ?? 1)
            func part(_ key: String) -> Double { (o[key]?.number ?? 0) * amount / per }
            return Food(id: i, name: o["name"]?.text ?? "Étel", amount: amount, unit: o["unit"]?.text ?? "g",
                        guess: o["amountBasis"]?.text == "estimated",
                        kcal: part("kcal"), protein: part("proteinG"), carbs: part("carbsG"), fat: part("fatG"))
        }
    }

    public var kcal: Double { foods.reduce(0) { $0 + $1.kcal } }
    public var protein: Double { foods.reduce(0) { $0 + $1.protein } }
    public var carbs: Double { foods.reduce(0) { $0 + $1.carbs } }
    public var fat: Double { foods.reduce(0) { $0 + $1.fat } }

    /// The payload with one food's amount changed. An amount he set is no longer a guess.
    public static func setting(_ payload: ChatActionPayload, food: Int, amount: Double) -> ChatActionPayload {
        guard var items = payload["items"]?.list, items.indices.contains(food), var item = items[food].object else { return payload }
        item["amount"] = .number(amount)
        item["amountBasis"] = .string("stated")
        items[food] = .object(item)
        var out = payload
        out["items"] = .list(items)
        return out
    }

    /// The payload without one food (the last one stays: an empty meal is *Mégse*).
    public static func removing(_ payload: ChatActionPayload, food: Int) -> ChatActionPayload {
        guard var items = payload["items"]?.list, items.count > 1, items.indices.contains(food) else { return payload }
        items.remove(at: food)
        var out = payload
        out["items"] = .list(items)
        return out
    }

    // MARK: Own workout (mezo-r36n9.449)

    public struct WorkoutRow: Equatable, Identifiable, Sendable {
        public let id: Int
        public let name: String
        /// „4 × 6–10"
        public let sets: String
        /// „kb. 60 kg", nil when he never did it
        public let weight: String?
        /// „2 tartalék": the reserve the app recommends
        public let reserve: String?
        /// The last set's technique the app recommends („Myo set"), nil for straight sets
        public let technique: String?
        public let challenge: Bool
        public let changed: Bool
    }

    public var workoutRows: [WorkoutRow] {
        (payload["exercises"]?.list ?? []).enumerated().compactMap { i, v -> WorkoutRow? in
            guard let o = v.object, let name = o["name"]?.text else { return nil }
            let sets = Int(o["sets"]?.number ?? 3)
            let lo = Int(o["repMin"]?.number ?? 8), hi = o["repMax"]?.number.map { Int($0) } ?? lo
            let reps = lo == hi ? "\(lo)" : "\(lo)–\(hi)"
            let weight = o["weightKg"]?.number.map { "kb. " + Self.decimal($0) + " kg" }
            let reserve = o["rir"]?.number.map { "\(Int($0)) tartalék" }
            let tech = SetTechnique(wire: o["technique"]?.text)
            return WorkoutRow(id: i, name: name, sets: "\(sets) × \(reps)", weight: weight, reserve: reserve,
                              technique: tech == .none ? nil : tech.name, challenge: o["challenge"] == .bool(true),
                              changed: changed("item:" + name))
        }
    }
    /// The training style the rows were set by („Kiegyensúlyozott"), nil when none.
    public var workoutStyle: String? {
        switch text("style") {
        case "balanced": "Kiegyensúlyozott"; case "volume": "Sok ismétlés"; case "heavy": "Nagyobb súly"; case "allout": "Két sorozat bukásig"
        default: nil
        }
    }
    /// The estimated length in minutes.
    public var workoutMinutes: Int? { whole("minutes") }
    /// The planned workout this one comes on top of, nil when it replaces it or nothing was planned.
    public var besideWorkout: String? {
        guard payload["replacesPlanned"] != .bool(true) else { return nil }
        return payload["planned"]?.object?["label"]?.text
    }
    /// The Edzés page's line under the title: what it does to today's plan.
    public var workoutPlanLine: String {
        if let r = replacedWorkout { return "Boop rakta össze, a(z) \(r) helyett" }
        if let b = besideWorkout { return "Boop rakta össze, a(z) \(b) mellé" }
        return "Boop rakta össze mára"
    }
    /// „6 gyakorlat · 20 sorozat · kb. 60 perc"
    public var workoutStatsLine: String {
        let rows = payload["exercises"]?.list?.compactMap(\.object) ?? []
        let sets = rows.reduce(0) { $0 + Int($1["sets"]?.number ?? 0) }
        var parts = ["\(rows.count) gyakorlat", "\(sets) sorozat"]
        if let m = workoutMinutes { parts.append("kb. \(m) perc") }
        return parts.joined(separator: " · ")
    }
    /// The planned workout this one takes the place of (it is skipped by the same tap), nil when it comes on top.
    public var replacedWorkout: String? {
        guard payload["replacesPlanned"] == .bool(true) else { return nil }
        return payload["planned"]?.object?["label"]?.text ?? "A betervezett edzés"
    }
    /// The card's rows as the workout editor's (Módosítom): one new custom workout, nothing stored yet.
    public static func workoutExercises(_ payload: ChatActionPayload) -> [WireExercise] {
        (payload["exercises"]?.list ?? []).compactMap { v -> WireExercise? in
            guard let o = v.object, let name = o["name"]?.text else { return nil }
            func int(_ k: String) -> Int? { o[k]?.number.map { Int($0) } }
            return WireExercise(id: nil, name: name, muscle: o["muscle"]?.text ?? "", warmupSets: int("warmupSets"),
                                workingSets: int("sets") ?? 3, repMin: int("repMin"), repMax: int("repMax"),
                                targetRIR: int("rir"), anchorWeightKg: o["weightKg"]?.number, type: o["type"]?.text,
                                warning: nil, catalogId: o["catalogId"]?.text, countsTowardVolume: nil, trainingStyle: nil,
                                effectiveTrainingStyle: nil, restSec: int("restSec"), overrides: nil,
                                technique: o["technique"]?.text, techniqueSource: o["technique"] == nil ? nil : "planner",
                                challenge: o["challenge"] == .bool(true))
        }
    }

    /// The card's payload with what he set in the editor: its name and rows (the server checks every number again).
    /// The editor sends an untouched row without its technique trio and rest (nil = carried over): those come back
    /// from the card's own row, so Boop's technique, challenge and rest survive a save that changed only the name.
    public static func workoutPayload(_ payload: ChatActionPayload, name: String, rows: [WireExerciseInput]) -> ChatActionPayload {
        var out = payload
        out["name"] = .string(name)
        let before = (payload["exercises"]?.list ?? []).compactMap(\.object)
        func card(_ r: WireExerciseInput) -> [String: ChatActionValue]? {
            if let id = r.catalogId?.lowercased(), let o = before.first(where: { $0["catalogId"]?.text?.lowercased() == id }) { return o }
            return before.first { $0["name"]?.text == r.name }
        }
        out["exercises"] = .list(rows.map { r in
            let old = card(r)
            var o: [String: ChatActionValue] = [
                "name": .string(r.name), "muscle": .string(r.muscle), "type": .string(r.type),
                "warmupSets": .number(Double(r.warmupSets)), "sets": .number(Double(r.workingSets)),
                "repMin": .number(Double(r.repMin)), "repMax": .number(Double(r.repMax)), "rir": .number(Double(r.targetRIR)),
                "challenge": .bool(r.challenge ?? (old?["challenge"] == .bool(true)))]
            if let id = r.catalogId { o["catalogId"] = .string(id) }
            if let kg = r.anchorWeightKg { o["weightKg"] = .number(kg) }
            if let rest = r.restSec { o["restSec"] = .number(Double(rest)) } else if let rest = old?["restSec"] { o["restSec"] = rest }
            if r.challenge == nil {
                if let t = old?["technique"] { o["technique"] = t }   // pick untouched: the card's
            } else if let t = r.technique, t != "none" { o["technique"] = .string(t) }
            return .object(o)
        })
        return out
    }

    /// His answers on the questions card as the message the phone sends for him.
    public static func answerMessage(_ payload: ChatActionPayload) -> String {
        let qs = (payload["questions"]?.list ?? []).compactMap { v -> String? in
            guard let o = v.object, let text = o["text"]?.text, let answer = o["answer"]?.text else { return nil }
            let label = (o["options"]?.list ?? []).compactMap(\.object).first { $0["id"]?.text == answer }?["label"]?.text ?? answer
            return text + " " + label
        }
        return "A kérdéskártya válaszai: " + qs.joined(separator: " · ")
    }

    /// The saved workout's id (after the tap): *Indítom* starts it.
    public var workoutId: String? { text("workoutId") }

    // MARK: Questions before a plan (mezo-r36n9.449)

    public struct Question: Equatable, Identifiable, Sendable {
        public struct Option: Equatable, Identifiable, Sendable { public let id: String; public let label: String }
        public let id: String
        public let text: String
        public let options: [Option]
        public let answer: String?
    }

    public var questions: [Question] {
        (payload["questions"]?.list ?? []).compactMap { v in
            guard let o = v.object, let id = o["id"]?.text, let text = o["text"]?.text else { return nil }
            let options = (o["options"]?.list ?? []).compactMap { opt -> Question.Option? in
                guard let p = opt.object, let oid = p["id"]?.text, let label = p["label"]?.text else { return nil }
                return Question.Option(id: oid, label: label)
            }
            return Question(id: id, text: text, options: options, answer: o["answer"]?.text)
        }
    }

    /// The payload with one question answered.
    public static func answering(_ payload: ChatActionPayload, question: String, option: String) -> ChatActionPayload {
        guard var qs = payload["questions"]?.list else { return payload }
        for i in qs.indices {
            guard var o = qs[i].object, o["id"]?.text == question else { continue }
            o["answer"] = .string(option)
            qs[i] = .object(o)
        }
        var out = payload
        out["questions"] = .list(qs)
        return out
    }

    // MARK: Plans (mezo-r36n9.414)

    /// A field Boop changed since the card this one replaces.
    public func changed(_ key: String) -> Bool { (payload["changed"]?.list ?? []).contains(.string(key)) }

    public var servings: Int { max(1, whole("servings") ?? 1) }
    public var steps: [String] { (payload["steps"]?.list ?? []).compactMap(\.text) }

    public struct MenuMeal: Equatable, Identifiable, Sendable {
        public let id: Int
        public let slot: String
        public let name: String
        public let kcal: Int
        public let changed: Bool
    }
    public struct MenuDay: Equatable, Identifiable, Sendable {
        public let id: String
        public let short: String
        public let name: String
        public let meals: [MenuMeal]
        public var kcal: Int { meals.reduce(0) { $0 + $1.kcal } }
        /// What the day's line shows: its lunch and dinner.
        public var main: String { meals.filter { $0.slot == "Ebéd" || $0.slot == "Vacsora" }.map(\.name).joined(separator: ", ") }
    }
    public var menuDays: [MenuDay] {
        let shorts = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
        return (payload["days"]?.list ?? []).prefix(7).compactMap { v in
            // a day without meals is left out of the list: the name comes from the date, not from its place
            guard let o = v.object, let iso = o["date"]?.text, let day = Self.date(iso, calendar) else { return nil }
            let i = (calendar.component(.weekday, from: day) + 5) % 7
            let meals = (o["meals"]?.list ?? []).enumerated().compactMap { n, m -> MenuMeal? in
                guard let m = m.object, let name = m["name"]?.text else { return nil }
                let slot = switch m["slot"]?.text { case "breakfast": "Reggeli"; case "lunch": "Ebéd"; case "dinner": "Vacsora"; default: "Nasi" }
                return MenuMeal(id: n, slot: slot, name: name, kcal: Int(m["kcal"]?.number ?? 0), changed: m["changed"] == .bool(true))
            }
            return MenuDay(id: iso, short: shorts[i], name: Self.capital(Self.weekday(i)), meals: meals)
        }
    }

    // MARK: Everyday cards (mezo-r36n9.417)

    /// One thing to tick: a habit, a supplement, a line of the shopping list.
    public struct Tick: Identifiable, Equatable, Sendable {
        public let id: Int
        public let kind: String
        public let name: String
        public let sub: String?
        /// Already ticked: shown, nothing to write.
        public let done: Bool
        public let on: Bool
    }
    public var ticks: [Tick] {
        (payload["rows"]?.list ?? []).enumerated().compactMap { i, v in
            guard let o = v.object, let name = o["name"]?.text else { return nil }
            return Tick(id: i, kind: o["kind"]?.text ?? "habit", name: name, sub: o["sub"]?.text,
                        done: o["done"] == .bool(true), on: o["off"] != .bool(true))
        }
    }
    /// The payload with one row taken off the card, or put back.
    public static func toggling(_ payload: ChatActionPayload, tick: Int) -> ChatActionPayload {
        guard var rows = payload["rows"]?.list, rows.indices.contains(tick), var o = rows[tick].object else { return payload }
        if o["off"] == .bool(true) { o["off"] = nil } else { o["off"] = .bool(true) }
        rows[tick] = .object(o)
        var p = payload
        p["rows"] = .list(rows)
        return p
    }

    /// What a setting or a correction changes: „Étkezések naponta, 4 → 3".
    public struct Change: Identifiable, Equatable, Sendable {
        public let id: Int
        public let label: String
        public let from: String?
        public let to: String
    }
    public var changes: [Change] {
        (payload["rows"]?.list ?? []).enumerated().compactMap { i, v in
            guard let o = v.object, let label = o["label"]?.text, let to = o["to"]?.text else { return nil }
            return Change(id: i, label: label, from: o["from"]?.text, to: to)
        }
    }

    public var sportName: String { SportKind(wire: text("sport")).name }

    /// What a correction or a deletion is about.
    public var targetName: String {
        switch text("target") {
        case "meal": "Étkezés"; case "water": "Víz"; case "weight": "Súly"; case "journal": "Naplóbejegyzés"
        case "sport": "Sport"; case "supplement": "Kiegészítő-pipa"; case "habit": "Szokáspipa"; default: "Bejegyzés"
        }
    }

    /// „1 óra 30 perc", „45 perc"
    public static func length(_ minutes: Int) -> String {
        [minutes >= 60 ? "\(minutes / 60) óra" : nil, minutes % 60 > 0 || minutes < 60 ? "\(minutes % 60) perc" : nil]
            .compactMap(\.self).joined(separator: " ")
    }

    public var rutinGoal: String {
        guard let to = number("targetWeightKg") else { return text("goalKind") == "maintain" ? "Súlytartás" : "Rutin" }
        return [number("startKg").map(Self.decimal), Self.decimal(to)].compactMap(\.self).joined(separator: " → ") + " kg"
    }
    /// Monday-based weekday indexes.
    public func weekdays(_ key: String) -> Set<Int> { Set((payload[key]?.list ?? []).compactMap { $0.number.map { Int($0) } }) }

    /// An experiment's first and last day.
    public var span: String {
        dates(text("startDate") ?? today, days: whole("lengthDays") ?? 14)
    }
    /// „dec. 14–20." or „dec. 14. – febr. 7."
    public func dates(_ from: String?, days: Int) -> String {
        guard let start = Self.date(from ?? today, calendar),
              let end = calendar.date(byAdding: .day, value: max(0, days - 1), to: start) else { return "\(days) nap" }
        let a = calendar.dateComponents([.month, .day], from: start), b = calendar.dateComponents([.month, .day], from: end)
        return a.month == b.month ? "\(Self.months[(a.month ?? 1) - 1]) \(a.day ?? 1)–\(b.day ?? 1)."
            : "\(Self.months[(a.month ?? 1) - 1]) \(a.day ?? 1). – \(Self.months[(b.month ?? 1) - 1]) \(b.day ?? 1)."
    }

    // MARK: Moving a workout

    public struct WeekDay: Equatable, Identifiable, Sendable {
        public let id: String
        /// „H", „K", „Sze"…
        public let short: String
        public let name: String
        public let gym: Bool
        public let other: Bool
        public let from: Bool
        public let to: Bool
        /// The session can go here.
        public let free: Bool
    }

    public var week: [WeekDay] {
        let targets = Set((payload["targets"]?.list ?? []).compactMap(\.text))
        let shorts = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
        return (payload["days"]?.list ?? []).prefix(7).enumerated().compactMap { i, v in
            guard let o = v.object, let iso = o["date"]?.text else { return nil }
            let gym = o["gym"] == .bool(true)
            return WeekDay(id: iso, short: shorts[i], name: Self.weekday(i), gym: gym, other: !gym && o["label"]?.text != nil,
                           from: iso == text("fromDate"), to: iso == text("toDate"), free: targets.contains(iso))
        }
    }

    // MARK: Days and numbers

    public func dayName(_ iso: String?) -> String {
        guard let iso, let d = Self.date(iso, calendar), let t = Self.date(today, calendar),
              let gap = calendar.dateComponents([.day], from: t, to: d).day else { return "ma" }
        switch gap {
        case 0: return "ma"
        case -1: return "tegnap"
        case 1: return "holnap"
        case -6 ... -2, 2 ... 6: return Self.weekday((calendar.component(.weekday, from: d) + 5) % 7)
        default:
            return "\(Self.months[calendar.component(.month, from: d) - 1]) \(calendar.component(.day, from: d))."
        }
    }

    static let months = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]
    static func weekday(_ mondayBased: Int) -> String {
        ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"][mondayBased]
    }

    private static func parts(_ iso: String) -> [Int]? {
        let p = iso.split(separator: "-").compactMap { Int($0) }
        return p.count == 3 ? p : nil
    }
    static func date(_ iso: String, _ calendar: Calendar) -> Date? {
        parts(iso).flatMap { calendar.date(from: DateComponents(year: $0[0], month: $0[1], day: $0[2])) }
    }
    static func iso(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// „0,5", „82,4", „2", „0,25": at most two decimals, a comma, no trailing zeros.
    public static func decimal(_ v: Double) -> String {
        let r = (v * 100).rounded() / 100
        var s = String(format: "%.2f", r)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s.replacingOccurrences(of: ".", with: ",")
    }

    public static func capital(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
    static func short(_ s: String, _ n: Int) -> String {
        let one = s.replacingOccurrences(of: "\n", with: " ")
        return one.count <= n ? one : String(one.prefix(n)).trimmingCharacters(in: .whitespaces) + "…"
    }

    /// `17:30` moved by minutes, kept between 5:00 and 23:00.
    public static func shifted(_ time: String?, by minutes: Int) -> String {
        let p = (time ?? "17:30").split(separator: ":").compactMap { Int($0) }
        let now = p.count >= 2 ? p[0] * 60 + p[1] : 17 * 60 + 30
        let m = min(23 * 60, max(5 * 60, now + minutes))
        return String(format: "%02d:%02d", m / 60, m % 60)
    }
}
