import Foundation
import Testing
@testable import BoopCore

/// Rutin wizard model (`mezo-r36n9.317`). Every figure is invented ("például").
@Suite("Rutin — draft, flow, warnings, verdict, client")
struct RutinTests {
    static let monday = ISO8601DateFormatter().date(from: "2026-12-07T10:00:00Z")!   // a Monday
    static var utc: Calendar { var c = Calendar(identifier: .iso8601); c.timeZone = TimeZone(identifier: "UTC")!; return c }

    // MARK: his sports (mezo-r36n9.640)

    static func volley(_ day: Int, _ time: String = "19:00", _ minutes: Int = 90, kind: String? = nil, location: String? = nil) -> EvadSportSlot {
        EvadSportSlot(dayOfWeek: day, time: time, durationMin: minutes, sport: "volleyball", kind: kind, location: location)
    }
    /// Two sports, three different hours, a match and a place.
    static let sports = [volley(0, "18:00", 120, kind: "match", location: "Sportcsarnok"), EvadSportSlot(dayOfWeek: 2, time: "06:30",
        durationMin: 45, sport: "running", kind: "training", intensityLabel: "easy"), volley(5, "10:00", 90, kind: "training"),
        volley(5, "18:00", 60, kind: "match", location: "Strand")]

    @Test func aRutinOpenedAndSavedKeepsEverySportSlot() {
        var server = RutinDraft().serverDraft(today: Self.monday, calendar: Self.utc)
        server.sport = Self.sports
        let back = RutinDraft(modifying: server, seasonId: "s1")
        #expect(back.serverDraft(today: Self.monday, calendar: Self.utc).sport == Self.sports)
        #expect(back.sportOn && back.sportSessions == 4 && back.sportDays == [0, 2, 5])
    }

    @Test func theSportStepChangesOnlyItsSport() {
        var d = RutinDraft(); d.sportOn = true; d.sportSlots = Self.sports
        var run = d.sportPlans.first { $0.sport == "running" }!
        run.toggle(4)
        d.replaceSport(run)
        #expect(d.sportSlots.filter { $0.sport == "volleyball" } == Self.sports.filter { $0.sport == "volleyball" })
        #expect(d.sportSlots.filter { $0.sport == "running" }.map(\.dayOfWeek) == [2, 4])
        #expect(d.sportSlots.filter { $0.sport == "running" }.allSatisfy { $0.time == "06:30" && $0.durationMin == 45 })
        #expect(d.sportSlots.first { $0.sport == "running" }?.intensityLabel == "easy")
        d.replaceSport(SportPlan(sport: "running"))
        #expect(d.sportSlots == Self.sports.filter { $0.sport == "volleyball" })
    }

    /// The talk names no kind: the server keeps today's kind and place for it, until he edits that sport himself.
    @Test func aSlotWithoutAKindStaysWithoutOneWhileAnotherSportIsEdited() {
        var d = RutinDraft(); d.sportOn = true; d.sportSlots = [Self.volley(1)]
        d.replaceSport(SportPlan(sport: "running", days: [SportPlanDay(dayOfWeek: 3, time: "07:00", durationMin: 30)]))
        #expect(d.sportSlots[0] == Self.volley(1) && d.sportSlots[1].kind == "training")
    }

    @Test func noAndThenYesBringsHisSportsBack() {
        var d = RutinDraft(); d.sportOn = true; d.sportSlots = Self.sports
        d.sportOn = false
        #expect(d.sportDays.isEmpty && d.sportSessions == 0 && d.serverDraft().sport.isEmpty)
        d.sportOn = true
        #expect(d.serverDraft().sport == Self.sports)
    }

    @Test func theWeeksSportNumbersComeFromTheSlots() {
        var d = RutinDraft(); d.sportOn = true; d.sportSlots = Self.sports
        #expect(d.sportName == "Sport" && d.sportEnd == 20 * 60 && d.sportHardSessions == 2)
        d.replaceSport(SportPlan(sport: "running"))
        #expect(d.sportName == "Röplabda" && d.sportSessions == 3 && d.sportDays == [0, 5])
        d.sportSlots = [Self.volley(0, "18:00", 120), Self.volley(2, "20:00", 60), Self.volley(4, "20:00", 60)]
        #expect(d.sportStart == 20 * 60 && d.sportMinutes == 60, "the most frequent one")
        d.sportIntensity = "hard"
        #expect(d.sportHardSessions == 3)
    }

    @Test func aNewRutinStartsFromTheWeekHeHas() {
        var d = RutinDraft()
        d.takeSchedule([SportSlot(id: "a", dayOfWeek: 1, time: "18:00", durationMin: 120, kind: "match", location: "Csarnok")])
        #expect(d.sportOn && d.sportSlots == [Self.volley(1, "18:00", 120, kind: "match", location: "Csarnok")])
        d.takeSchedule([])
        #expect(!d.sportOn)
    }

    /// „Igen" was said but no day yet: the sport step asks for it, instead of a week silently without sport.
    @Test func aVersionThreeDraftWithoutSportDaysGoesBackToTheSportStep() throws {
        var d = RutinDraft(); d.sportOn = true; d.version = 3; d.step = RutinStep.flow.firstIndex(of: .het)!
        d.migrate()
        #expect(RutinStep.flow[d.step] == .sport)
    }

    /// A half-filled wizard of the earlier shape: one sport, its days on one start and length.
    @Test func aVersionThreeDraftKeepsItsSportDays() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("rutin-\(UUID().uuidString)")
        let store = RutinDraftStore(directory: dir)
        store.save(RutinDraft())
        let file = dir.appendingPathComponent("rutin-draft.json")
        var old = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        old["version"] = 3; old["sportWeek"] = nil; old["sportOn"] = true; old["sport"] = "volleyball"
        old["sportDays"] = [1, 4]; old["sportStart"] = 1110; old["sportMinutes"] = 120; old["sportKind"] = "match"; old["sportSessions"] = 2
        try JSONSerialization.data(withJSONObject: old).write(to: file)
        #expect(store.load()?.sportSlots == [Self.volley(1, "18:30", 120, kind: "match"), Self.volley(4, "18:30", 120, kind: "match")])
    }

    // MARK: draft

    @Test func draftRoundTripsAndKeepsTheStep() throws {
        var d = RutinDraft()
        d.goal = .cut; d.paceIndex = 2; d.weeks = 6; d.step = 11; d.gymDays = [0: 1, 2: 2]; d.sportOn = true; d.sportSlots = [Self.volley(1)]
        d.goalOverrides = ["creatine": 5]; d.supplements = [RutinSupplement(key: "creatine", on: true, gramsPerDay: 5)]
        let back = try JSONDecoder().decode(RutinDraft.self, from: JSONEncoder().encode(d))
        #expect(back == d && back.step == 11)
    }

    @Test func storeDropsAnOlderVersionAndClears() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("rutin-\(UUID().uuidString)")
        let store = RutinDraftStore(directory: dir)
        #expect(store.load() == nil)
        var d = RutinDraft(); d.step = 7
        store.save(d)
        #expect(store.load()?.step == 7)
        try Data(#"{"version":0,"step":3}"#.utf8).write(to: dir.appendingPathComponent("rutin-draft.json"))
        #expect(store.load() == nil, "a draft of an older shape is dropped, not half-read")
        store.save(d); store.clear()
        #expect(store.load() == nil)
    }

    @Test func serverDraftCarriesTheChoices() {
        var d = RutinDraft()
        d.goal = .leanBulk; d.paceIndex = 1; d.weeks = 8; d.gymDays = [0: 0, 2: 1, 4: 1, 5: 2]; d.sportOn = true
        d.sportSlots = [Self.volley(1, kind: "match"), Self.volley(3, kind: "match")]; d.sportIntensity = "hard"
        d.nutritionMode = "strong_cycle"; d.wake = 390; d.sleepMinutes = 465; d.sessionMinutes = 75
        d.blockTemplateId = "t1"; d.allowedRecipeIds = ["r1"]
        let e = d.serverDraft(today: Self.monday, calendar: Self.utc)
        #expect(e.trajectory == "bulk" && e.ratePctPerWeek == 0.15 && e.weeks == 8)
        #expect(e.startDate == "2026-12-14", "next Monday by default")
        #expect(e.gymDays == [0, 2, 4, 5] && e.gymTime == "17:00", "the most used slot is the season's gym time")
        #expect(e.sport.map(\.dayOfWeek) == [1, 3] && e.sport[0].time == "19:00" && e.sport[0].durationMin == 90)
        #expect(e.sleepAnchor == EvadSleepAnchor(anchor: "WAKE", time: "06:30"))
        #expect(e.block == EvadBlockChoice(source: "template", mesocycleId: nil, templateId: "t1"))
        #expect(e.rutin?.goalKind == "lean_bulk" && e.rutin?.nutritionMode == "strong_cycle" && e.rutin?.sleepMinutes == 465)
        #expect(e.rutin?.gymTimes.first == EvadRutinGymTime(dayOfWeek: 0, time: "07:00"))
        #expect(e.rutin?.sportDetails.first == EvadRutinSportDetail(dayOfWeek: 1, intensity: "hard", kind: "match"))
        #expect(e.allowedRecipeIds == ["r1"])
        d.goal = .maintain; d.startToday = true; d.sportOn = false
        let m = d.serverDraft(today: Self.monday, calendar: Self.utc)
        #expect(m.trajectory == "maintain" && m.ratePctPerWeek == nil && m.startDate == "2026-12-07" && m.sport.isEmpty)
    }

    @Test func goalsCarryTheApprovedPaces() {
        #expect(RutinGoal.cut.paces == [0.25, 0.5, 0.75] && RutinGoal.maintain.paces.isEmpty)
        #expect(RutinGoal.leanBulk.paces == [0.1, 0.15, 0.25] && RutinGoal.bulk.paces == [0.25, 0.4, 0.5])
        #expect(RutinGoal.allCases.map(\.title) == ["Fogyás", "Tartás", "Lean bulk", "Izomépítés"])
    }

    // MARK: flow

    @Test func lancaidIsNumberedAfterAlvas() {
        let numbered = RutinStep.flow.compactMap { s in s.number.map { ($0, s) } }
        #expect(numbered.map(\.0) == Array(1...22))
        #expect(numbered.map(\.1) == [.rolad, .cel, .eletmod, .edzes, .sport, .het, .hangsuly, .program, .mezo, .napok,
                                      .izmok, .arany, .hatas, .etkezes, .celok, .kiegeszitok, .receptek, .kamra, .menu, .alvas,
                                      .lancaid, .jovahagy])
        #expect(RutinStep.flow.first == .intro && RutinStep.flow.last == .kesz)
        #expect(RutinStep.intro.number == nil && RutinStep.etelKoz.number == nil)
        #expect(RutinStep.resume(index: 99) == RutinStep.flow.firstIndex(of: .jovahagy), "never resumes past the approve step")
        #expect(RutinStep.resume(index: -1) == 0)
        let l = RutinStep.flow.firstIndex(of: .lancaid)!
        #expect(RutinStep.resume(index: l) == l)
        #expect(RutinStep.resume(index: l, lancaidOn: false) == l + 1, "a hidden Láncaid step never opens on resume")
    }

    // MARK: warnings

    @Test func warningsNameEachWeekProblem() {
        func keys(_ gym: [Int: Int], sport: [Int] = [], need: Int? = nil, sportEnd: Int = 20 * 60 + 30, bed: Int = 22 * 60 + 30,
                  hard: Bool = true) -> [String] {
            WeekWarnings.check(gymDays: gym, gymWanted: need ?? gym.count, sportDays: sport,
                               sportEndMinute: sportEnd, sportHard: hard, bedMinute: bed).map(\.key)
        }
        #expect(keys([0: 1, 2: 1, 4: 1]).isEmpty)
        #expect(keys([0: 1, 1: 1, 2: 1]).contains("row0"), "three gym days in a row")
        #expect(keys([0: 2, 1: 0, 4: 1]).contains("gap0"), "evening then next morning")
        #expect(keys([0: 1, 3: 1], sport: [3]).contains("double3"))
        #expect(keys([0: 1]).contains("idle"), "more than three days without training")
        #expect(keys([0: 1, 3: 1], sport: [5], sportEnd: 21 * 60, bed: 22 * 60 + 30).contains("late"))
        #expect(!keys([0: 1, 3: 1], sport: [5], sportEnd: 19 * 60, bed: 22 * 60 + 30).contains("late"))
        #expect(keys([0: 1, 3: 1], need: 4).contains("few") && keys([0: 1, 2: 1, 4: 1], need: 2).contains("many"))
        #expect(keys([0: 2], sport: [1], hard: true).contains("hard0") == false, "an evening gym and next-evening sport are 24 h apart")
        #expect(keys([0: 2], sport: [0, 1]).contains("double0"))
    }

    // MARK: meal verdict

    @Test func verdictRatesTheMealSplit() {
        // wake 6:30, bed 22:30, gym 17:00–18:15
        func rate(_ meals: [Int]) -> MealVerdict {
            MealVerdict.rate(meals: meals, wake: 390, bed: 1350, sessions: [(1020, 1095)])
        }
        let good = rate([420, 720, 930, 1140])          // 7:00 · 12:00 · 15:30 (1,5 h before) · 19:00 (45 min after)
        #expect(good.level == .optimal)
        let late = rate([420, 720, 930, 1320])          // last meal 30 min before bed
        #expect(late.level == .acceptable && late.reason.contains("lefekvés"))
        let two = rate([720, 1260])
        #expect(two.level == .poor && two.reason.contains("fehérjét"))
        let crowded = rate([420, 480, 930, 1140])
        #expect(crowded.level == .acceptable && crowded.reason.contains("3 óra"))
        #expect(MealVerdict.best(count: 4, wake: 390, bed: 1350, sessions: [(1020, 1095)]).count == 4)
        #expect(rate(MealVerdict.best(count: 4, wake: 390, bed: 1350, sessions: [(1020, 1095)])).level == .optimal)
        #expect(MealVerdict.rate(meals: MealVerdict.best(count: 3, wake: 390, bed: 1350, sessions: []), wake: 390, bed: 1350,
                                 sessions: []).level == .optimal)
    }

    // MARK: supplements

    @Test func creatineSplitsIntoDosesOfAtMostFiveGrams() {
        #expect(SupplementDosing.doses(gramsPerDay: 5, cap: 5) == [5])
        #expect(SupplementDosing.doses(gramsPerDay: 20, cap: 5) == [5, 5, 5, 5])
        #expect(SupplementDosing.doses(gramsPerDay: 12, cap: 5) == [4, 4, 4])
        #expect(SupplementDosing.slots(count: 1, meals: 4) == ["breakfast"])
        #expect(SupplementDosing.slots(count: 4, meals: 4) == ["breakfast", "lunch", "post_workout", "dinner"])
        #expect(SupplementDosing.slots(count: 3, meals: 3) == ["breakfast", "lunch", "dinner"])
    }

    // MARK: client

    static func raw(_ stub: StubTransport) -> RawJSONClient {
        RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" })
    }

    static let dayJSON = #"{"kcal":2600,"proteinG":165,"carbsG":320,"fatG":70,"movementKcal":320}"#
    static var previewJSON: String {
        let n = #"{"trainDayKcal":2600,"restDayKcal":2280,"proteinG":165,"carbsTrainG":320,"sleepNeedMin":480,"bedtime":"22:15","gymPerWeek":4,"sportPerWeek":2,"weekKcal":17400,"days":[\#(Array(repeating: dayJSON, count: 7).joined(separator: ","))]}"#
        return #"{"before":\#(n),"after":\#(n),"todo":[],"warnings":[],"fingerprint":"fp-2"}"#
    }

    @Test func previewDecodesTheSevenDays() async throws {
        let stub = StubTransport()
        stub.on("previewSeasonDraft", .json(200, Self.previewJSON))
        let draft = RutinDraft().serverDraft(today: Self.monday, calendar: Self.utc)
        let p = try await RutinClient(raw: Self.raw(stub)).preview(draft)
        #expect(p.after.days?.count == 7 && p.after.days?[0].carbsG == 320)
        #expect(stub.sent[0].path == "/api/seasons/draft/preview")
        #expect(stub.sent[0].body?.contains(#""nutritionMode":"by_day""#) == true)
    }

    @Test func approveSendsOneBodyAndRetriesOnceWhenStale() async throws {
        let stub = StubTransport()
        stub.on("approveRutin", .json(409, #"{"messages":[{"code":"SEASON_PREVIEW_STALE","text":"stale"}]}"#))
        stub.on("previewSeason", .json(200, Self.previewJSON))
        stub.on("approveRutin", .json(200, EvadFixtures.seasonJSON))
        let draft = RutinDraft().serverDraft(today: Self.monday, calendar: Self.utc)
        let body = RutinApproveBody(seasonId: "s1", fingerprint: "fp-old", draft: draft, mealsPerDay: 4,
                                    goalOverrides: [RutinGoalOverride(key: "creatine", value: 5), RutinGoalOverride(key: "fiber", value: nil)])
        let season = try await RutinClient(raw: Self.raw(stub)).approveFresh(body)
        #expect(season.id == "s1" && stub.sent.count == 3)
        #expect(stub.sent[0].path == "/api/seasons/rutin" && stub.sent[1].path == "/api/seasons/s1/preview")
        let first = try #require(stub.sent[0].body), last = try #require(stub.sent[2].body)
        #expect(first.contains(#""fingerprint":"fp-old""#) && last.contains(#""fingerprint":"fp-2""#))
        #expect(first.contains(#""mealsPerDay":4"#) && first.contains(#""key":"fiber","value":null"#))
    }

    @Test func approveFailureIsThrownForANewRutin() async {
        let stub = StubTransport()
        stub.on("approveRutin", .json(409, #"{"messages":[{"code":"SEASON_PREVIEW_STALE"}]}"#))
        let draft = RutinDraft().serverDraft(today: Self.monday, calendar: Self.utc)
        await #expect(throws: PlanFetchError.conflict("SEASON_PREVIEW_STALE")) {
            _ = try await RutinClient(raw: Self.raw(stub)).approveFresh(RutinApproveBody(draft: draft))
        }
        #expect(stub.sent.count == 1, "no fingerprint to refresh: the failure goes to the caller, who keeps the draft")
    }

    // MARK: Food settings the approve writes

    @Test func sensitivityKeepsWhatTheWizardDoesNotOffer() {
        let now = RutinSensitivity(items: [.init(key: "milk", level: "allergy", note: "erős"), .init(key: "eper", level: "avoid"),
                                           .init(key: "fish", level: "avoid")],
                                   novaRule: .init(enabled: true, maxLevel: 3))
        let out = RutinFood.sensitivity(current: now, excluded: ["milk", "gluten"])
        #expect(out.items == [.init(key: "milk", level: "allergy", note: "erős"), .init(key: "eper", level: "avoid"),
                              .init(key: "gluten", level: "avoid")])
        #expect(out.novaRule == .init(enabled: true, maxLevel: 3))
        // a first profile: lactose is an intolerance, the rest are „kerülöm"
        let first = RutinFood.sensitivity(current: nil, excluded: ["milk", "nuts"])
        #expect(first.items == [.init(key: "milk", level: "intolerance"), .init(key: "nuts", level: "avoid")])
        #expect(first.novaRule == .init(enabled: false, maxLevel: 4))
    }

    @Test func goalOverridesSendOnlyWhatDiffersAndResetWhatWentBack() {
        let out = RutinFood.overrides(values: ["fiber": 30, "salt": 5, "sugar": 66, "iron": 11],
                                      reference: ["fiber": 25, "salt": 5, "sugar": 66, "iron": 11], own: ["salt"])
        #expect(out == [RutinGoalOverride(key: "fiber", value: 30), RutinGoalOverride(key: "salt", value: nil)])
    }

    @Test func supplementDosesNeverPassTheCap() {
        for s in RutinSupplementKind.all {
            var amount = s.min
            while amount <= s.max {
                let doses = SupplementDosing.doses(gramsPerDay: amount, cap: s.cap)
                #expect(doses.allSatisfy { $0 <= s.cap + 0.0001 } && abs(doses.reduce(0, +) - amount) < 0.0001, "\(s.key) \(amount)")
                amount += s.step
            }
        }
        #expect(RutinSupplementKind.all.map(\.key) == ["creatine", "vitd", "omega3", "caffeine"])
        let c = RutinSupplementKind.all[0], caf = RutinSupplementKind.all[3]
        #expect(c.standard == 5 && c.cap == 5 && c.max == 20 && c.defaultOn)
        #expect(caf.cap == 200 && caf.max == 400 && !caf.defaultOn)
        #expect(RutinSupplementKind.doseText(2.5, unit: "g") == "2,5 g" && RutinSupplementKind.doseText(200, unit: "mg") == "200 mg")
    }

    @Test func olderDraftWithoutTheNewFieldsStillLoads() throws {
        var d = RutinDraft(); d.excluded = ["milk"]
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(d)) as? [String: Any])
        json.removeValue(forKey: "excluded"); json.removeValue(forKey: "blockKey")
        let back = try JSONDecoder().decode(RutinDraft.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(back.excluded == nil && back.goal == d.goal)
    }

    // MARK: Modify: the running Rutin back into the wizard

    // MARK: two alternating weeks (mezo-r36n9.593)

    private var picked: RutinDraft {
        var d = RutinDraft()
        d.gymDays = [0: 1, 1: 1, 2: 1, 3: 1, 4: 1]
        d.blockTemplateId = "t1"; d.blockKey = d.blockInputs
        return d
    }

    @Test func theAlternatingWeeksChangeTheLengthButNotTheProgramme() {
        var d = picked
        d.setWeeks(7, alternates: true)
        #expect(d.weeks == 7)
        #expect(d.alternates)
        #expect(d.blockFresh, "the switch does not ask for another programme")
        #expect(d.programmeWeeks == 8, "the choices still stand for the length he picked them with")
        d.stepWeeks(1)
        #expect(d.weeks == 9)
        #expect(d.blockFresh)
        #expect(d.programmeWeeks == 8)
        d.stepWeeks(1)
        #expect(d.weeks == 9, "nine weeks is the longest")
        d.stepWeeks(-1); d.stepWeeks(-1); d.stepWeeks(-1)
        #expect(d.weeks == 5, "and five the shortest")
        d.setWeeks(8, alternates: false)
        #expect(!d.alternates)
        #expect(d.blockFresh)
        #expect(d.programmeWeeks == 8)
    }

    @Test func oneKindOfWeekKeepsFourToEightWeeksAndAsksAgain() {
        var d = picked
        d.stepWeeks(1)
        #expect(d.weeks == 8)
        for _ in 0..<6 { d.stepWeeks(-1) }
        #expect(d.weeks == 4)
        #expect(!d.blockFresh)
        #expect(d.programmeWeeks == 4)
    }

    @Test func anotherDayStillMakesTheAlternatingProgrammeStale() {
        var d = picked
        d.setWeeks(7, alternates: true)
        d.gymDays = [0: 1, 2: 1]
        #expect(!d.blockFresh)
        d.setWeeks(9, alternates: true)
        #expect(!d.blockFresh, "a new length does not hide the changed days")
    }

    @Test func anotherProgrammeIsOneKindOfWeekAgain() {
        var d = picked
        d.setWeeks(7, alternates: true)
        d.pick(templateId: "t2", name: "Felső-alsó")
        #expect(!d.alternates)
        #expect(d.weeks == 8)
        #expect(d.blockFresh)
        d.setWeeks(7, alternates: true)
        d.pick(templateId: "t2", name: "Felső-alsó")
        #expect(d.alternates, "the same programme stays the same block")
        #expect(d.weeks == 7)
    }

    @Test func anAlternatingBlockStartsOnAMonday() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Budapest")!
        let day = { (d: Int) in cal.date(from: DateComponents(year: 2027, month: 1, day: d, hour: 9))! }
        var d = picked
        d.startToday = true
        #expect(d.startsToday(day(6), calendar: cal))                       // a Wednesday
        d.setWeeks(7, alternates: true)
        #expect(!d.startsToday(day(6), calendar: cal))
        #expect(d.serverDraft(today: day(6), calendar: cal).startDate == "2027-01-11")
        #expect(d.startsToday(day(11), calendar: cal), "a Monday is today")
    }

    @Test func aRunningRutinSaysItsBlockAlternates() throws {
        var d = RutinDraft(modifying: RutinDraft().serverDraft(), seasonId: "s1", alternates: true)
        d.weeks = 7
        #expect(d.alternates)
        d.stepWeeks(1)
        #expect(d.weeks == 9)
        #expect(d.blockFresh, "the running block is kept")
    }

    @Test func modifyRefillsTheWizardAndKeepsTheRunningBlock() throws {
        var d = RutinDraft()
        d.goal = .cut; d.paceIndex = 2; d.weeks = 6; d.gymDays = [0: 0, 2: 1, 4: 2]; d.sessionMinutes = 75
        d.sportOn = true; d.sportSlots = [Self.volley(5, "18:00", 120, kind: "match")]
        d.sportIntensity = "hard"; d.nutritionMode = "strong_cycle"; d.sleepMinutes = 480
        d.anchor = "BED"; d.bed = 23 * 60; d.allowedRecipeIds = ["r1"]; d.blockTemplateId = "t1"
        let cal = Calendar(identifier: .gregorian)
        let today = cal.date(from: DateComponents(year: 2026, month: 12, day: 9))!
        let server = d.serverDraft(today: today, calendar: cal)
        let back = RutinDraft(modifying: server, seasonId: "s1")
        #expect(back.seasonId == "s1" && back.step == RutinStep.resume(index: 99))
        #expect(back.goal == .cut && back.paceIndex == 2 && back.weeks == 6)
        #expect(back.gymDays == [0: 0, 2: 1, 4: 2] && back.sessionMinutes == 75)
        #expect(back.sportOn && back.sportDays == [5] && back.sportStart == 18 * 60 && back.sportMinutes == 120)
        #expect(back.sportIntensity == "hard" && back.sportSlots[0].kind == "match" && back.nutritionMode == "strong_cycle")
        #expect(back.sleepMinutes == 480 && back.anchor == "BED" && back.bed == 23 * 60 && back.allowedRecipeIds == ["r1"])
        // the running block stays: no template, so the approve sends no block choice and nothing asks to re-pick
        #expect(back.blockTemplateId == nil && back.serverDraft(today: today, calendar: cal).block == nil)
        #expect(back.blockFresh)
        // a running Rutin keeps its first day: modifying it a week later must not move the start to next Monday
        let later = cal.date(byAdding: .day, value: 9, to: today)!
        #expect(back.serverDraft(today: later, calendar: cal).startDate == server.startDate)
    }

    @Test func cardStateFollowsTheDraftAndTheDates() throws {
        let json = #"{"id":"s1","title":"T","status":"active","startDate":"2026-12-14","endDate":"2027-02-07","weeks":8,"rules":{"processedFoodMaxNova":4,"deloadMaintain":true,"useLearnedExpenditure":true,"proposeExperiments":false,"menuTime":"18:00"},"draft":{"title":"T","trajectory":"bulk","startDate":"2026-12-14","weeks":8,"gymDays":[],"sport":[],"allowedRecipeIds":[]}}"#
        let season = try JSONDecoder().decode(EvadSeason.self, from: Data(json.utf8))
        #expect(RutinCardState.of(season: nil, week: nil, saved: nil, today: "2026-12-09") == .none)
        #expect(RutinCardState.of(season: season, week: nil, saved: nil, today: "2026-12-09") == .planned(start: "2026-12-14"))
        #expect(RutinCardState.of(season: season, week: 3, saved: nil, today: "2026-12-30") == .active(week: 3, weeks: 8))
        #expect(RutinCardState.of(season: season, week: 8, saved: nil, today: "2027-02-08") == .ended)
        var d = RutinDraft(); d.step = RutinStep.flow.firstIndex(of: .cel)!
        #expect(RutinCardState.of(season: season, week: 3, saved: d, today: "2026-12-30") == .halfDone(step: RutinStep.cel.number!))
    }

    /// Final review C2: what he already takes is recognised by name, so approve never adds a second D-vitamin.
    @Test func supplementsHeAlreadyTakesAreRecognised() {
        let names = ["D3 & K2 Vitamin", "Esszenciális Omega-3", "Kreatin monohidrát", "Magnézium"]
        #expect(RutinFood.alreadyTakes("vitd", names: names))
        #expect(RutinFood.alreadyTakes("omega3", names: names))
        #expect(RutinFood.alreadyTakes("creatine", names: names))
        #expect(!RutinFood.alreadyTakes("caffeine", names: names))
        #expect(RutinFood.alreadyTakes("caffeine", names: ["Koffein tabletta"]))
        #expect(!RutinFood.alreadyTakes("vitd", names: ["B-vitamin komplex", "Kreatin"]))
    }

    /// Final review I1: modifying a Rutin without touching meals never resets his meals per day.
    @Test func modifySendsMealsOnlyWhenHeChangedThem() throws {
        let d = RutinDraft()
        let server = d.serverDraft()
        var modify = RutinDraft(modifying: server, seasonId: "s1")
        #expect(modify.approveBody(fingerprint: "f").mealsPerDay == nil)
        modify.meals = 5; modify.mealsTouched = true
        #expect(modify.approveBody(fingerprint: "f").mealsPerDay == 5)
        #expect(RutinDraft().approveBody(fingerprint: nil).mealsPerDay == 4)    // a new Rutin always sends its value
    }

    // MARK: Macro style (mezo-r36n9.339) — the same cases as the server's GoalEvaluationServiceIT

    @Test func macroMathMatchesTheServerCases() {
        let o = MacroMath.split(style: "balanced", kcal: 2400, weightKg: 80, proteinGkgX10: 24, fatPctX10: nil)
        #expect(Int(o.p.rounded()) == 192)
        let hp = MacroMath.split(style: "high_protein", kcal: 2400, weightKg: 80, proteinGkgX10: 23, fatPctX10: nil)
        #expect(Int(hp.f.rounded()) == Int((2400 * 0.25 / 9).rounded()))
        let c = MacroMath.split(style: "custom", kcal: 2500, weightKg: 80, proteinGkgX10: 18, fatPctX10: 350)
        #expect(Int(c.p.rounded()) == 144 && Int(c.f.rounded()) == Int((2500 * 0.35 / 9).rounded()))
    }

    @Test func ketoCapsCarbsAt50() {
        let k = MacroMath.split(style: "keto", kcal: 2400, weightKg: 80, proteinGkgX10: 20, fatPctX10: nil)
        #expect(Int(k.p.rounded()) == 160 && Int(k.c.rounded()) == 50)
        #expect(Int(k.f.rounded()) == Int(((2400.0 - 640 - 200) / 9).rounded()))
        #expect(!k.tight)
    }

    @Test func lowKcalClampsCarbsAndFlagsTight() {
        let o = MacroMath.split(style: "high_protein", kcal: 1400, weightKg: 110, proteinGkgX10: 26, fatPctX10: nil)
        #expect(o.f >= 66 && o.c >= 0 && o.p >= 176 && o.tight)
        #expect(4 * o.p + 4 * o.c + 9 * o.f <= 1400 + 9)
    }

    @Test func ketoAtLowKcalLetsProteinYieldInsteadOfOvershooting() {
        let k = MacroMath.split(style: "keto", kcal: 1800, weightKg: 150, proteinGkgX10: 22, fatPctX10: nil)
        #expect(Int(k.c.rounded()) == 0 && Int(k.f.rounded()) == 90 && k.p < 250 && k.tight)
        #expect(4 * k.p + 4 * k.c + 9 * k.f <= 1800 + 1)
    }

    @Test func nonCustomStyleSendsProteinForTheCurrentGoal() {
        var d = RutinDraft(); d.goal = .cut; d.gymDays = [0: 1, 2: 1, 4: 1]; d.macroStyle = "high_protein"; d.proteinGkgX10 = 26
        d.goal = .maintain                                       // he went back and changed the goal
        #expect(d.serverDraft().rutin?.proteinGkgX10 == MacroMath.proteinGkgX10(goal: "maintain", gymDays: 3, sportDays: 0, style: "high_protein"))
        d.macroStyle = "custom"; d.proteinGkgX10 = 19
        #expect(d.serverDraft().rutin?.proteinGkgX10 == 19)
    }

    @Test func recommendFollowsTheRuleOrder() {
        #expect(MacroMath.recommend(goal: "cut", gymDays: 4, intenseSportDays: 3, sportDays: 3) == "high_carb")
        #expect(MacroMath.recommend(goal: "cut", gymDays: 3, intenseSportDays: 1, sportDays: 2) == "high_protein")
        #expect(MacroMath.recommend(goal: "lean_bulk", gymDays: 4, intenseSportDays: 0, sportDays: 0) == "high_protein")
        #expect(MacroMath.recommend(goal: "bulk", gymDays: 3, intenseSportDays: 0, sportDays: 0) == "balanced")
        #expect(MacroMath.proteinGkgX10(goal: "cut", gymDays: 4, sportDays: 0, style: "high_protein") == 26)
        #expect(MacroMath.proteinGkgX10(goal: "maintain", gymDays: 0, sportDays: 2, style: "balanced") == 16)
    }

    @Test func version1DraftReopensOnTheSamePage() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("rutin-\(UUID().uuidString)")
        let store = RutinDraftStore(directory: dir)
        var d = RutinDraft(); d.step = 13                      // the old „Így oszlik el a heted"
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(d)) as? [String: Any])
        json["version"] = 1
        ["macroStyle", "proteinGkgX10", "fatPctX10", "macroTouched"].forEach { json.removeValue(forKey: $0) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: json).write(to: dir.appendingPathComponent("rutin-draft.json"))
        let back = try #require(store.load())
        #expect(RutinStep.flow[back.step] == .hatas && back.version == RutinDraft.currentVersion)
        json["step"] = 12                                       // before the new step: unchanged
        try JSONSerialization.data(withJSONObject: json).write(to: dir.appendingPathComponent("rutin-draft.json"))
        #expect(store.load().map { RutinStep.flow[$0.step] } == .izmok)
        json["step"] = 23                                       // v1 „Jóváhagyás": both inserts apply
        try JSONSerialization.data(withJSONObject: json).write(to: dir.appendingPathComponent("rutin-draft.json"))
        #expect(store.load().map { RutinStep.flow[$0.step] } == .jovahagy)
    }

    /// A version-2 draft (before „Láncaid") written at `step`, read back by today's store.
    private func reopenV2(step: Int) throws -> RutinStep? {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("rutin-\(UUID().uuidString)")
        var d = RutinDraft(); d.step = step
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(d)) as? [String: Any])
        json["version"] = 2
        json.removeValue(forKey: "lancaid")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: json).write(to: dir.appendingPathComponent("rutin-draft.json"))
        return RutinDraftStore(directory: dir).load().map { RutinStep.flow[$0.step] }
    }

    @Test func modifyingARutinLeavesTheChainsAlone() {
        let server = RutinDraft().serverDraft(today: Date(), calendar: Calendar(identifier: .gregorian))
        #expect(RutinDraft(modifying: server, seasonId: "s1").lancaid == .skip)
    }

    @Test func migratesV2DraftPastAlvas() throws {
        #expect(try reopenV2(step: 24) == .jovahagy)            // v2's approve page reopens on the approve page
    }

    @Test func migratesV2DraftBeforeAlvasUnchanged() throws {
        #expect(try reopenV2(step: 23) == .alvas)
        #expect(try reopenV2(step: 16) == .etkezes)
    }

    @Test func modifySendsStyleOnlyWhenTouched() throws {
        var d = RutinDraft(); d.macroStyle = "keto"; d.proteinGkgX10 = 22
        #expect(d.serverDraft().rutin?.macroStyle == "keto")    // a new Rutin sends what he picked
        var modify = RutinDraft(modifying: d.serverDraft(), seasonId: "s1")
        #expect(modify.macroStyle == "keto" && modify.proteinGkgX10 == 22)
        #expect(modify.serverDraft().rutin?.macroStyle == nil)
        modify.macroStyle = "balanced"; modify.macroTouched = true
        #expect(modify.serverDraft().rutin?.macroStyle == "balanced")
    }
}
