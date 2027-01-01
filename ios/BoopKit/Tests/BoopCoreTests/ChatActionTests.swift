import Foundation
import Testing
@testable import BoopCore

private let now = Date(timeIntervalSince1970: 1_796_810_400)   // Wednesday 2026-12-09 10:00 UTC

private func card(_ type: String, _ payload: ChatActionPayload, id: String = "c1", status: String = "pending",
                  expires: Date? = nil, undo: Date? = nil) -> ChatAction {
    ChatAction(id: id, type: type, status: status, payload: payload, expiresAt: expires, undoUntil: undo)
}

private func words(_ type: String, _ payload: ChatActionPayload) -> ChatActionText {
    ChatActionText(card(type, payload), now: now, calendar: budapest)!
}

private let meal: ChatActionPayload = [
    "slot": .string("lunch"), "date": .string("2026-12-09"), "time": .string("12:40"),
    "items": .list([
        .object(["name": .string("Rizs"), "amount": .number(200), "unit": .string("g"), "per": .number(100), "basisUnit": .string("g"),
                 "kcal": .number(130), "proteinG": .number(3), "carbsG": .number(28), "fatG": .number(0), "amountBasis": .string("estimated")]),
        .object(["name": .string("Tojás"), "amount": .number(2), "unit": .string("db"), "per": .number(1), "basisUnit": .string("db"),
                 "kcal": .number(78), "proteinG": .number(6), "carbsG": .number(1), "fatG": .number(5), "amountBasis": .string("stated")]),
    ])]

struct ChatActionTextTests {
    @Test func testWords_readAsTheCardSaysThem() {
        let water = words("water", ["amountMl": .number(500), "date": .string("2026-12-09"), "dayTotalMl": .number(1200)])
        #expect(water.value == "0,5 liter" && water.note == "Így ma 1,7 liter" && water.line == "Víz, 0,5 liter")
        let weight = words("weight", ["weightKg": .number(80.4), "date": .string("2026-12-08"), "lastKg": .number(80.75), "lastDate": .string("2026-12-03")])
        #expect(weight.title == "Testsúly · tegnap" && weight.value == "80,4 kg" && weight.note == "Csütörtök 80,75 kg voltál")
        let skip = words("skip_workout", ["kind": .string("sport"), "label": .string("volleyball"), "date": .string("2026-12-10"), "time": .string("18:00"), "reason": .string("NONE")])
        #expect(skip.title == "Röplabda kihagyása" && skip.value == "Holnap 18:00" && skip.note == nil)
        let recovery = words("recovery", ["category": .string("ILLNESS"), "estimate": .string("FEW_DAYS"), "startDate": .string("2026-12-09")])
        #expect(recovery.value == "Betegség" && recovery.note == "Pár nap" && recovery.confirm == "Bekapcsolom")
        let checkin = words("checkin", ["date": .string("2026-12-09"), "slotTime": .string("14:00"), "answers": .object(["stress": .number(3), "energy": .number(7)])])
        #expect(checkin.title == "Kitöltés · délután" && checkin.value == "Energia 7, Feszültség 3")
    }

    @Test func testMeal_addsUpAndFollowsTheEditedAmount() {
        let t = words("meal", meal)
        #expect(t.title == "Ebéd · ma 12:40" && t.value == "416" && t.foods.map(\.guess) == [true, false])
        let edited = ChatActionText.setting(meal, food: 0, amount: 100)
        #expect(words("meal", edited).value == "286" && words("meal", edited).foods[0].guess == false)
        let one = ChatActionText.removing(meal, food: 1)
        #expect(words("meal", one).foods.map(\.name) == ["Rizs"])
        #expect(ChatActionText.removing(one, food: 0) == one)
    }

    @Test func testMove_drawsTheWeek() {
        let days = (7...13).map { d in ChatActionValue.object(["date": .string("2026-12-\(d < 10 ? "0\(d)" : "\(d)")"), "gym": .bool(d == 10)]) }
        let t = words("move_workout", ["label": .string("Láb"), "fromDate": .string("2026-12-10"), "fromTime": .string("17:30"),
                                       "toDate": .string("2026-12-12"), "days": .list(days), "targets": .list([.string("2026-12-12")])])
        #expect(t.value == "Szombat 17:30" && t.line == "Láb: szombat 17:30")
        #expect(t.week.count == 7 && t.week[3].from && t.week[3].gym && t.week[5].to && t.week[5].free && !t.week[4].free)
        #expect(ChatActionText.shifted("17:30", by: -15) == "17:15")
    }

    @Test func testWritable_isOffWhenTheEditLeavesNothingToWrite() {
        #expect(words("journal", ["text": .string("Jó nap.")]).writable && !words("journal", ["text": .string(" \n")]).writable)
        #expect(!words("workout_time", ["fromTime": .string("17:30"), "time": .string("17:30")]).writable)
        #expect(words("workout_time", ["fromTime": .string("17:30"), "time": .string("18:00")]).writable)
    }

    @Test func testStatus_expiresByItself_andAnUnknownCardStaysHidden() {
        #expect(card("water", [:], expires: now.addingTimeInterval(-1)).status(at: now) == .expired)
        #expect(card("water", [:], status: "done", expires: now.addingTimeInterval(-1), undo: now.addingTimeInterval(60)).canUndo(at: now))
        #expect(!card("water", [:], status: "done", undo: now).canUndo(at: now))
        let m = ChatMessage(id: "a", mine: false, text: "", actions: [card("water", [:]), card("teleport", [:])])
        #expect(m.actions.map(\.type) == ["water"])
    }

    @Test func testTick_countsWhatIsStillToWrite_andARowCanBeSwitchedOff() {
        let rows: ChatActionPayload = ["date": .string("2026-12-09"), "rows": .list([
            .object(["kind": .string("habit"), "name": .string("Nyújtás"), "id": .string("h1")]),
            .object(["kind": .string("supplement"), "name": .string("Omega-3"), "sub": .string("Reggeli mellé")]),
            .object(["kind": .string("supplement"), "name": .string("Cink"), "done": .bool(true)])])]
        #expect(words("tick", rows).value == "2" && words("tick", rows).line == "Nyújtás, Omega-3")
        let one = ChatActionText.toggling(rows, tick: 0)
        #expect(words("tick", one).value == "1" && words("tick", one).writable)
        #expect(!words("tick", ChatActionText.toggling(one, tick: 1)).writable)
        #expect(ChatActionText.toggling(one, tick: 0) == rows && ChatActionText.toggling(rows, tick: 9) == rows)
    }

    @Test func testEverydayCards_readAsTheCardSaysThem() {
        let sport = words("sport", ["sport": .string("volleyball"), "date": .string("2026-12-08"), "time": .string("18:30"),
                                    "durationMin": .number(90), "rpe": .number(7), "kcal": .number(612.4)])
        #expect(sport.title == "Sport · tegnap" && sport.value == "1 óra 30 perc" && sport.line == "Röplabda, 1 óra 30 perc, tegnap")
        #expect(sport.note == "18:30 · kb. 612 kcal · erősség 7 / 10")
        let event = words("sport_event", ["sport": .string("basketball"), "date": .string("2026-12-12"), "time": .string("16:00"), "durationMin": .number(90)])
        #expect(event.value == "Szombat 16:00" && event.confirm == "Beteszem")
        let shelf = words("pantry", ["name": .string("Skyr"), "kcal": .number(63), "per": .number(100), "unit": .string("g")])
        #expect(shelf.note == "63 kcal / 100 g" && shelf.line == "Kamra: Skyr")
        for (action, confirm) in [("add", "Felveszem"), ("change", "Átírom"), ("remove", "Leveszem")] {
            #expect(words("supplement", ["action": .string(action), "name": .string("Cink")]).confirm == confirm)
        }
        let change: ChatActionValue = .list([.object(["label": .string("Tojás"), "from": .string("2 db"), "to": .string("3 db")])])
        let fix = words("fix", ["target": .string("meal"), "rows": change])
        #expect(fix.title == "Étkezés javítása" && fix.line == "Tojás: 3 db" && fix.changes[0].from == "2 db")
        #expect(words("food_settings", ["rows": change]).confirm == "Átállítom")
        let remove = words("remove", ["target": .string("habit"), "name": .string("Nyújtás")])
        #expect(remove.title == "Szokáspipa törlése" && remove.line == "Törölve: Nyújtás" && remove.confirm == "Törlöm")
        #expect(ChatActionText.length(45) == "45 perc" && ChatActionText.length(120) == "2 óra")
    }

    @Test func testPayload_survivesTheWayThereAndBack() throws {
        let back = try JSONDecoder().decode(ChatActionPayload.self, from: JSONEncoder().encode(meal))
        #expect(back == meal)
        #expect(String(decoding: try JSONEncoder().encode(["a": ChatActionValue.number(500)]), as: UTF8.self) == #"{"a":500}"#)
    }
}

@MainActor
struct ChatActionStoreTests {
    private final class Script: @unchecked Sendable {
        var confirm: (String, ChatActionPayload?) throws -> ChatAction = { _, _ in throw PlanFetchError.server }
        var undo: (String) throws -> ChatAction = { _ in throw PlanFetchError.server }
        var confirms = 0
    }

    private func open(_ cards: [ChatAction], _ script: Script) async -> ChatStore2 {
        var api = ChatAPI(threads: { [ChatThread(id: "t", title: "x", daily: false, web: false, lastAt: now)] },
                          create: { _ in throw PlanFetchError.server },
                          messages: { _ in [ChatMessage(id: "a1", mine: false, text: "Itt a kártya.", actions: cards)] },
                          send: { _, _, _ in throw PlanFetchError.server })
        api.confirmAction = { id, p in script.confirms += 1; return try script.confirm(id, p) }
        api.undoAction = { try script.undo($0) }
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, clock: { now }, calendar: budapest, sleep: { _ in })
        await s.open("t")
        return s
    }

    @Test func testConfirm_sendsTheEdit_showsDone_andTellsTheApp() async {
        let script = Script()
        script.confirm = { id, p in card("water", p ?? [:], id: id, status: "done", undo: now.addingTimeInterval(60)) }
        let s = await open([card("water", ["amountMl": .number(300)])], script)
        var written: [[String]] = []
        s.onActionsWritten = { written.append($0.map(\.type)) }
        await s.confirm(s.messages[0].actions, edited: ["c1": ["amountMl": .number(400)]], online: true)
        #expect(s.messages[0].actions[0].payload["amountMl"] == .number(400))
        #expect(s.messages[0].actions[0].status(at: now) == .done && written == [["water"]] && s.busyActions.isEmpty)
    }

    @Test func testConfirm_oneOfTwoFails_theOtherIsWritten() async {
        let script = Script()
        script.confirm = { id, _ in
            if id == "c2" { throw PlanFetchError.server }
            return card(id == "c3" ? "meal" : "water", [:], id: id, status: "done")
        }
        let s = await open([card("water", [:]), card("weight", [:], id: "c2"), card("meal", [:], id: "c3")], script)
        var written: [[String]] = []
        s.onActionsWritten = { written.append($0.map(\.type)) }
        await s.confirm(s.messages[0].actions, online: true)
        #expect(written == [["water", "meal"]], "the written cards of one answer are told once, the failed one is not")
        #expect(s.messages[0].actions.map(\.rawStatus) == ["done", "pending", "done"])
        #expect(s.actionProblems == ["c2": .failed])
    }

    @Test func testOffline_sendsNothing() async {
        let script = Script()
        let s = await open([card("water", [:])], script)
        await s.confirm(s.messages[0].actions, online: false)
        #expect(script.confirms == 0 && s.actionProblems["c1"] == .offline && s.messages[0].actions[0].rawStatus == "pending")
    }

    @Test func testUndo_changedElsewhere_staysDoneAndSaysWhy() async {
        let script = Script()
        script.undo = { _ in throw PlanFetchError.conflict("CHAT_ACTION_CHANGED") }
        let s = await open([card("meal", meal, status: "done", undo: now.addingTimeInterval(60))], script)
        await s.undo(s.messages[0].actions[0], online: true)
        #expect(s.messages[0].actions[0].rawStatus == "done")
        #expect(s.actionProblems["c1"] == .refused("Ezt közben máshol módosítottad, ezért nem vonom vissza innen."))
    }

    @Test func testDismiss_andReopen() async {
        let s = await open([card("water", [:])], Script())
        await s.dismiss(s.messages[0].actions)
        #expect(s.messages[0].actions[0].status(at: now) == .dismissed)
        s.reopen(s.messages[0].actions[0])
        #expect(s.messages[0].actions[0].status(at: now) == .pending)
    }
}

// MARK: - Own workout and its questions (mezo-r36n9.449)

private let workout: ChatActionPayload = [
    "name": .string("Mell–váll"), "date": .string("2026-12-09"), "minutes": .number(55), "style": .string("balanced"),
    "replacesPlanned": .bool(true), "planned": .object(["label": .string("Vállak és hát")]), "workoutId": .string("w1"),
    "exercises": .list([
        .object(["name": .string("Fekvenyomás"), "catalogId": .string("k1"), "muscle": .string("chest-mid"), "type": .string("compound"),
                 "warmupSets": .number(1), "sets": .number(4), "repMin": .number(6), "repMax": .number(10), "rir": .number(2),
                 "restSec": .number(150), "challenge": .bool(true), "weightKg": .number(60)]),
        .object(["name": .string("Oldalemelés"), "catalogId": .string("k2"), "muscle": .string("shoulder-side"), "type": .string("isolation"),
                 "sets": .number(3), "repMin": .number(12), "repMax": .number(12), "rir": .number(1), "technique": .string("myo")]),
    ])]

struct ChatActionWorkoutTests {
    @Test func testWorkoutCard_readsItsRowsAndWhatItReplaces() {
        let t = words("custom_workout", workout)
        #expect(t.title == "Edzés · ma" && t.value == "Mell–váll" && t.line == "Edzés: Mell–váll" && t.confirm == "Elmentem")
        #expect(t.workoutRows.map(\.sets) == ["4 × 6–10", "3 × 12"])
        #expect(t.workoutRows[0].weight == "kb. 60 kg" && t.workoutRows[0].reserve == "2 tartalék" && t.workoutRows[0].challenge)
        #expect(t.workoutRows[1].technique == "Myo set" && t.workoutRows[1].weight == nil)
        #expect(t.replacedWorkout == "Vállak és hát" && t.workoutStyle == "Kiegyensúlyozott" && t.workoutId == "w1")
    }

    @Test func testWorkoutEditor_roundTripsTheRows() {
        let rows = ChatActionText.workoutExercises(workout)
        #expect(rows.count == 2 && rows[0].workingSets == 4 && rows[0].anchorWeightKg == 60 && rows[1].technique == "myo")
        let input = WireExerciseInput(name: "Fekvenyomás", muscle: "chest-mid", warmupSets: 1, workingSets: 2, repMin: 8, repMax: 12,
                                      targetRIR: 1, anchorWeightKg: 62.5, type: "compound", warning: nil, catalogId: "k1",
                                      countsTowardVolume: true, trainingStyle: nil, restSec: nil, overrides: nil,
                                      technique: nil, techniqueSource: nil, challenge: false)
        let out = ChatActionText.workoutPayload(workout, name: "Mell", rows: [input])
        let first = out["exercises"]?.list?.first?.object
        #expect(out["name"] == .string("Mell") && out["replacesPlanned"] == .bool(true))
        #expect(first?["sets"] == .number(2) && first?["weightKg"] == .number(62.5) && first?["technique"] == nil)
        #expect(first?["challenge"] == .bool(false), "his explicit no-challenge stays")
        var untouched = input
        untouched.challenge = nil
        untouched.technique = nil
        let kept = ChatActionText.workoutPayload(workout, name: "Mell", rows: [untouched])["exercises"]?.list?.first?.object
        #expect(kept?["challenge"] == .bool(true) && kept?["restSec"] == .number(150), "an untouched row keeps the card's pick and rest")
    }

    @Test func testQuestions_needEveryAnswerAndSayThem() {
        let q: ChatActionPayload = ["questions": .list([
            .object(["id": .string("time"), "text": .string("Mennyi időd van?"),
                     "options": .list([.object(["id": .string("60"), "label": .string("1 óra")])])]),
            .object(["id": .string("feel"), "text": .string("Hogy érzed magad?"),
                     "options": .list([.object(["id": .string("ok"), "label": .string("Átlagos")])])]),
        ])]
        #expect(!words("questions", q).writable)
        let one = ChatActionText.answering(q, question: "time", option: "60")
        #expect(!words("questions", one).writable)
        let both = ChatActionText.answering(one, question: "feel", option: "ok")
        #expect(words("questions", both).writable && words("questions", both).line == "1 óra · Átlagos")
        #expect(ChatActionText.answerMessage(both) == "A kérdéskártya válaszai: Mennyi időd van? 1 óra · Hogy érzed magad? Átlagos")
    }
}
