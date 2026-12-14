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
    private static func card(_ type: String, _ payload: ChatActionPayload, status: String = "pending", reason: String? = nil, id: String = "") -> ChatAction {
        ChatAction(id: "pc-\(type)-\(status)\(id)", type: type, status: status, payload: payload, reason: reason,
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

    static var habit: ChatActionPayload {
        ["title": .string("Nyújtás, 5 perc"), "why": .string("Kevésbé húzódik a hátad edzés után"), "anchorCopy": .string("Reggeli kávé után"),
         "chainKey": .string("morning"), "chainTitle": .string("Reggeli lánc"), "chains": .list([
            .object(["key": .string("morning"), "title": .string("Reggeli lánc")]),
            .object(["key": .string("day"), "title": .string("Napközben"), "full": .bool(true)]),
            .object(["key": .string("evening"), "title": .string("Esti lánc")])])]
    }
    static var experiment: ChatActionPayload {
        ["title": .string("Nincs kávé 14 óra után"), "lengthDays": .number(14), "startDate": .string(day(0)),
         "watch": .string("Mennyi idő alatt alszol el, és mennyit alszol mélyen")]
    }
    static var recipe: ChatActionPayload {
        ["name": .string("Citromos csirke kuszkusszal"), "category": .string("dinner"), "servings": .number(2), "items": .list([
            food("Csirkemell", 350, "g", per: 100, [110, 23, 0, 1.5], "stated"), food("Kuszkusz, száraz", 120, "g", per: 100, [360, 12, 72, 1], "stated"),
            food("Cukkini", 250, "g", per: 100, [17, 1.2, 3, 0.3], "stated"), food("Görög joghurt", 100, "g", per: 100, [97, 9, 4, 5], "stated"),
            food("Olívaolaj", 10, "ml", per: 100, [884, 0, 0, 100], "stated"), food("Citrom", 1, "db", per: 1, [17, 0.6, 5, 0.2], "stated"),
            food("Petrezselyem", 10, "g", per: 100, [36, 3, 6, 0.8], "stated")]),
         "changed": .list([.string("item:Cukkini")]),
         "steps": .list([.string("Kockázd fel a csirkét, sózd, és pirítsd 6–8 percig a fele olajon."), .string("Add hozzá a cukkinit, és süsd még 5 percig."),
                         .string("Öntsd le a kuszkuszt forró vízzel, és hagyd állni lefedve 5 percig."),
                         .string("Keverd össze a joghurtot a citrom levével, és tálald a tetején a petrezselyemmel.")])]
    }
    static var menu: ChatActionPayload {
        let monday = 7 - (Calendar.current.component(.weekday, from: Date()) + 5) % 7
        let lunch = ["Csirkés rizs", "Lencsefőzelék", "Pulykás tészta", "Lazac burgonyával", "Zöldséges curry", "Marhapörkölt", "Sült csirkecomb"]
        let dinner = ["Túrós tál", "Sütőtökkrémleves", "Tojásos szendvics", "Görög saláta", "Humuszos pita", "Tonhalsaláta", "Zöldségleves"]
        func meal(_ slot: String, _ n: String, _ k: Double, _ c: Bool = false) -> ChatActionValue {
            .object(["slot": .string(slot), "name": .string(n), "kcal": .number(k), "changed": .bool(c)])
        }
        return ["weekStart": .string(day(monday)), "shoppingCount": .number(24), "days": .list((0..<7).map { i in
            .object(["date": .string(day(monday + i)), "meals": .list([meal("breakfast", i % 2 == 0 ? "Zabkása bogyókkal" : "Tojásrántotta", 420),
                meal("lunch", lunch[i], 720, i == 1 || i == 4), meal("snack", "Joghurt és alma", 210), meal("dinner", dinner[i], 560)])]) })]
    }
    static var rutin: ChatActionPayload {
        ["goalKind": .string("cut"), "startKg": .number(82.4), "targetWeightKg": .number(79.4), "weeks": .number(8),
         "startDate": .string(day(2)), "gymDays": .list([.number(0), .number(2), .number(4)]), "sportDays": .list([.number(1)]),
         "kcal": .number(2350), "sleepMinutes": .number(480), "guess": .string("Három edzésnap, mert az elmúlt hetekben ennyi fért bele"),
         "draft": .object(["title": .string("Rutin"), "trajectory": .string("cut"), "targetWeightKg": .number(80),
                           "startDate": .string("2026-12-14"), "weeks": .number(8), "gymDays": .list([.number(0), .number(2), .number(4)]),
                           "gymTime": .string("17:00"), "sport": .list([]), "allowedRecipeIds": .list([]),
                           "sleepAnchor": .object(["anchor": .string("WAKE"), "time": .string("06:30")]),
                           "rutin": .object(["goalKind": .string("cut"), "sleepMinutes": .number(460)])])]
    }

    private static func row(_ o: [String: String]) -> ChatActionValue {
        .object(o.mapValues { .string($0) }.merging(o["done"] == nil ? [:] : ["done": .bool(true)]) { $1 })
    }
    private static var saturday: Int { let n = 7 - Calendar.current.component(.weekday, from: Date()); return n == 0 ? 7 : n }
    static var supplement: ChatActionPayload {
        let slots = [("wake", "Ébredéskor"), ("breakfast", "Reggel"), ("lunch", "Délben"), ("dinner", "Vacsoránál"), ("evening", "Este"), ("bedtime", "Lefekvéskor")]
        return ["action": .string("change"), "name": .string("Magnézium"), "dose": .string("1 tabletta"), "fromDose": .string("1 tabletta"),
                "slotKey": .string("bedtime"), "slotTitle": .string("Lefekvéskor"), "fromSlotTitle": .string("Reggel"),
                "slots": .list(slots.map { .object(["key": .string($0.0), "title": .string($0.1)]) })]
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
        case "habit":
            return [me("q1", "Szeretnék többet nyújtani, de mindig elfelejtem."), boop("a1", "Akkor kössük valamihez, ami úgyis megvan. A kávéd minden reggel megvan.", [card("habit", habit)])]
        case "habit2":
            return [me("q2", "Inkább este, fogmosás után."), boop("a2", "Áttettem estére.", [card("habit", habit.merging([
                "anchorCopy": .string("Esti fogmosás után"), "chainKey": .string("evening"), "chainTitle": .string("Esti lánc"),
                "changed": .list([.string("anchorCopy"), .string("chainKey")])]) { $1 })])]
        case "experiment":
            return [me("q1", "Nem tudom, a délutáni kávé miatt alszom-e rosszul."), boop("a1", "Könnyű kipróbálni. Két hét alatt látszani fog, ha számít.", [card("experiment", experiment)])]
        case "recipe":
            return [me("q1", "Valami gyors, fehérjés vacsora kéne csirkéből."), boop("a1", "Ezt a kamrádból raktam össze, kb. 25 perc.", [card("recipe", recipe)])]
        case "menu":
            return [me("q1", "Tervezd meg a jövő hetem, kevesebb hússal."), boop("a1", "Kedden és pénteken hús nélkül. A többi a kedvenceidből van.", [card("menu", menu)])]
        case "rutin":
            return [me("q1", "Leadnék pár kilót, de nem akarok éhezni."), boop("a1", "Akkor lassabb tempót vettem, hogy az edzésed se sínylse meg.", [card("rutin", rutin)])]
        case "plans":
            return [boop("a1", "Felvettem:", [card("habit", habit, status: "done"), card("recipe", recipe, status: "done"), card("menu", menu, status: "undone")]),
                    boop("a2", "Heti menühöz futó Rutin kell, és olyan receptek, amelyeket beválogattál. Összerakjuk most a Rutinodat? Három kérdés.")]
        case "tick":
            return [me("q1", "Bevettem a reggeli vitaminokat, és megvolt a nyújtás."), boop("a1", "Nézd át, és egyben kipipálom.", [card("tick", ["date": .string(day(0)), "rows": .list([
                row(["kind": "supplement", "name": "D-vitamin", "sub": "Reggel · 1 kapszula"]), row(["kind": "supplement", "name": "Omega-3", "sub": "Reggel · 2 kapszula"]),
                row(["kind": "habit", "name": "Nyújtás, 5 perc", "sub": "Reggeli lánc"]), row(["kind": "habit", "name": "Reggeli fény", "done": "1"])])])])]
        case "sport":
            return [me("q1", "Este kosaraztam másfél órát, elég kemény volt."), boop("a1", "Szép. A kalóriát becsültem.", [card("sport", ["sport": .string("basketball"), "date": .string(day(0)), "time": .string("18:00"), "durationMin": .number(90), "rpe": .number(8), "kcal": .number(720)])])]
        case "event":
            return [me("q2", "Szombaton 10-kor röpizek."), boop("a2", "Beteszem a naptáradba.", [card("sport_event", ["sport": .string("volleyball"), "date": .string(day(saturday)), "time": .string("10:00"), "durationMin": .number(120)])])]
        case "shelf":
            return [me("q1", "Vettem zabtejet."), boop("a1", "Nem volt még a kamrádban, az értékeket becsültem.", [card("pantry", ["name": .string("Zabtej"), "source": .string("estimate"), "per": .number(100), "unit": .string("ml"), "kcal": .number(46), "proteinG": .number(1), "carbsG": .number(6.7), "fatG": .number(1.5)])])]
        case "supplement":
            return [me("q2", "A magnéziumot inkább lefekvéskor szedem."), boop("a2", "Rendben, átteheted lefekvésre.", [card("supplement", supplement)])]
        case "settings":
            return [me("q1", "Legyen napi három étkezés."), boop("a1", "Akkor egy-egy étkezés nagyobb lesz.", [card("food_settings", ["rows": .list([row(["label": "Étkezések naponta", "from": "4", "to": "3"])]), "effect": .string("A napi kereted nem változik, csak másképp oszlik el.")])])]
        case "weaken":
            return [me("q2", "Már nem vagyok érzékeny a tejre."), boop("a2", "Leveszem, ha biztos vagy benne.", [card("food_settings", ["weakens": .bool(true), "ask": .string("Biztosan leveszed a tejérzékenységet?"), "rows": .list([row(["label": "Tej", "from": "Érzékenység", "to": "Nincs korlátozás"])]), "warning": .string("Ezután Boop tejet tartalmazó ételt is ajánlhat.")], id: "weak")])]
        case "fix":
            return [me("q1", "A reggeli súlyom 81,9 volt, nem 82,9."), boop("a1", "Kijavítom.", [card("fix", ["target": .string("weight"), "date": .string(day(0)), "rows": .list([row(["label": "Ma reggel", "from": "82,9 kg", "to": "81,9 kg"])])])])]
        case "remove":
            return [me("q2", "A tegnapi vacsora nem is volt."), boop("a2", "Erre gondolsz?", [card("remove", ["target": .string("meal"), "name": .string("Csirkés rizs, vegyes saláta"), "date": .string(day(-1)), "time": .string("19:20"), "sub": .string("640 kcal"), "warning": .string("A fotó nem hozható vissza.")])])]
        case "dailydone":
            return [boop("a1", "Kész:", [card("tick", ["date": .string(day(0)), "rows": .list([row(["name": "D-vitamin"]), row(["name": "Nyújtás, 5 perc"])])], status: "done"), card("menu", menu, status: "done"),
                    card("remove", ["target": .string("meal"), "name": .string("Csirkés rizs"), "date": .string(day(-1))], status: "done"), card("sport", ["sport": .string("basketball"), "date": .string(day(0)), "durationMin": .number(90)], status: "undone")]),
                    boop("a2", "Két tegnapi vacsorát látok: csirkés rizs 19:20-kor, és túrós tál 21:05-kor. Melyiket töröljem?")]
        case "workoutq", "workoutq2":
            func q(_ id: String, _ t: String, _ opts: [(String, String)], _ answer: String?) -> ChatActionValue {
                var o: [String: ChatActionValue] = ["id": .string(id), "text": .string(t),
                    "options": .list(opts.map { .object(["id": .string($0.0), "label": .string($0.1)]) })]
                if let answer, scene == "workoutq2" { o["answer"] = .string(answer) }
                return .object(o)
            }
            let qs: ChatActionPayload = ["title": .string("Pár kérdés az edzéshez"), "topic": .string("workout"), "questions": .list([
                q("time", "Mennyi időd van?", [("30", "30 perc"), ("45", "45 perc"), ("60", "1 óra"), ("75", "75 perc vagy több")], "60"),
                q("feel", "Hogy érzed magad?", [("fresh", "Friss"), ("ok", "Átlagos"), ("tired", "Fáradt"), ("sore", "Fáj valami")], "ok"),
                q("effort", "Mennyire nyomnád?", [("easy", "Könnyedén"), ("medium", "Közepesen"), ("hard", "Keményen")], "hard"),
                q("planned", "Ma a Vállak és hát van betervezve. Ezt helyette csinálnád, vagy mellé?", [("replace", "Helyette"), ("extra", "Mellé")], "replace")])]
            return [me("q1", "Csinálj mára egy váll–mell edzést."),
                    boop("a1", "Szívesen. Pár gyors kérdés, hogy tényleg a mai napodhoz illjen:", [card("questions", qs)])]
        case "workout", "workoutdone":
            func ex(_ n: String, _ sets: Int, _ lo: Int, _ hi: Int, _ kg: Double?, rir: Int = 2, tech: String? = nil, challenge: Bool = false) -> ChatActionValue {
                var o: [String: ChatActionValue] = ["name": .string(n), "sets": .number(Double(sets)), "repMin": .number(Double(lo)), "repMax": .number(Double(hi)), "rir": .number(Double(rir))]
                if let kg { o["weightKg"] = .number(kg) }
                if let tech { o["technique"] = .string(tech) }
                if challenge { o["challenge"] = .bool(true) }
                return .object(o)
            }
            var w: ChatActionPayload = ["name": .string("Mell–váll · \(ChatStore2Title.todayLong.split(separator: ",").first ?? "")"), "date": .string(day(0)),
                     "minutes": .number(55), "style": .string("balanced"), "replacesPlanned": .bool(true), "planned": .object(["label": .string("Vállak és hát")]),
                     "exercises": .list([ex("Fekvenyomás", 4, 6, 10, 60), ex("Ferdepados nyomás kézisúlyzóval", 3, 8, 12, 24),
                                         ex("Oldalemelés", 4, 12, 20, 8, rir: 1, tech: "myo"), ex("Vállból nyomás gépen", 3, 8, 12, 35, challenge: true),
                                         ex("Tárogatás csigán", 3, 12, 15, nil, rir: 1, tech: "rest_drop"), ex("Hátsóváll-tárogatás", 3, 12, 20, 7, rir: 1)])]
            if scene == "workoutdone" {
                w["workoutId"] = .string("p-custom-1")
                return [me("q1", "Csinálj mára egy váll–mell edzést."),
                        boop("a1", "Elmentettem, a Vállak és hát mára kimarad:", [card("custom_workout", w, status: "done")])]
            }
            return [me("q1", "Csinálj mára egy váll–mell edzést."),
                    boop("a1", "Ma a Vállak és hát van betervezve 17:30-ra. Ezt az edzést helyette csinálnád, vagy mellé?"),
                    me("q2", "Helyette."),
                    boop("a2", "Holnap két óra röplabdád lesz, ezért a vállat nem hajtom ki: az oldalemelésnél és a hátsó vállnál a sok ismétlés a cél.",
                         [card("custom_workout", w)])]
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
