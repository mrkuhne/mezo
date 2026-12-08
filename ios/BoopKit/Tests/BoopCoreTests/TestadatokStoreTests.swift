import Foundation
import Testing
@testable import BoopCore

@Suite("Testadatok — the store")
@MainActor
struct TestadatokStoreTests {
    final class Clock: @unchecked Sendable { var now = Date(timeIntervalSince1970: 1_796_731_200) }   // 2026-12-08 12:00 UTC

    static var utc: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }

    static func store(_ stub: StubTransport, cache: ServerCache? = nil, clock: Clock = Clock()) -> TestadatokStore {
        let raw = EvadClientTests.raw(stub)
        return TestadatokStore(client: TestadatokClient(raw: raw), evad: EvadClient(raw: raw), cache: cache,
                               clock: { clock.now }, calendar: utc)
    }

    /// Scripts one full `load()`.
    static func scriptLoad(_ stub: StubTransport, card: Reply = .json(200, TDFixtures.cardJSON), season: Reply? = nil) {
        stub.on("getBiometricProfile", .json(200, TDFixtures.profileJSON))
        stub.on("getFuelDay", .json(200, TDFixtures.energyDayJSON))
        stub.on("getSleepGoal", .json(200, TDFixtures.sleepJSON))
        stub.on("getExpenditureHistory", .json(200, TDFixtures.historyJSON))
        stub.on("getExpenditureWeeklyCard", card)
        stub.on("getExpenditureExplanation", .status(204))
        stub.on("getSeasonOverview", season ?? .json(200, EvadFixtures.overviewJSON()))
    }
    typealias Reply = StubTransport.Reply

    static func tempDir() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("td-cache-\(UUID().uuidString)")
    }

    // MARK: load

    @Test func loadFillsEverything() async {
        let stub = StubTransport()
        Self.scriptLoad(stub)
        let s = Self.store(stub)
        await s.load()
        #expect(s.profile?.bodyFatPct == 18.5 && s.energy?.baseKcal == 2183 && s.sleep?.targetMinutes == 480)
        #expect(s.history?.weeks.count == 1 && s.card?.status == "holding" && s.explanation == nil)
        #expect(s.season?.head.week == 7 && s.hasGoal && !s.offline && s.problem == nil)
        #expect(stub.sent.first(where: { $0.op == "getFuelDay" })?.path == "/api/fuel/day/2026-12-08")
    }

    @Test func noEnergyNoSeasonIsAnAnswerNotAnError() async {
        let stub = StubTransport()
        Self.scriptLoad(stub, season: .json(404, #"{"messages":[{"code":"NOT_FOUND"}]}"#))
        stub.on("getFuelDay", .json(200, TDFixtures.noEnergyDayJSON))   // not consumed: first reply wins
        let s = Self.store(stub)
        await s.load()
        #expect(s.season == nil && !s.hasGoal && s.problem == nil)
        #expect(tdMissing(profile: s.profile ?? TDProfile(), hasGoal: s.hasGoal, sleep: s.sleep) == [.goal])
    }

    @Test func energyNullAndNoWeekShowsTheCollectingState() async {
        let stub = StubTransport()
        stub.on("getBiometricProfile", .json(200, TDFixtures.emptyProfileJSON))
        stub.on("getFuelDay", .json(200, TDFixtures.noEnergyDayJSON))
        stub.on("getSleepGoal", .json(200, TDFixtures.sleepJSON))
        stub.on("getExpenditureHistory", .json(200, #"{"learningEnabled":true,"weeks":[]}"#))
        stub.on("getExpenditureWeeklyCard", .status(204))
        stub.on("getExpenditureExplanation", .status(204))
        stub.on("getSeasonOverview", .json(404, "{}"))
        let s = Self.store(stub)
        await s.load()
        #expect(s.energy == nil && s.card == nil && s.history?.weeks.isEmpty == true)
        #expect(tdGauge(week: s.history?.weeks.last, card: s.card, usableLast28: 4) == .collecting(have: 4, need: 10))
        #expect(tdMissing(profile: s.profile ?? TDProfile(), hasGoal: s.hasGoal, sleep: s.sleep).count == 5)
    }

    @Test func cacheFirstThenOfflineKeepsValuesWithAge() async {
        let dir = Self.tempDir()
        let clock = Clock()
        let cache = ServerCache(directory: dir, clock: { clock.now })
        let online = StubTransport()
        Self.scriptLoad(online)
        await Self.store(online, cache: cache, clock: clock).load()

        clock.now = clock.now.addingTimeInterval(5 * 3600)
        let off = StubTransport()
        for op in ["getBiometricProfile", "getFuelDay", "getSleepGoal", "getExpenditureHistory",
                   "getExpenditureWeeklyCard", "getExpenditureExplanation", "getSeasonOverview"] {
            off.on(op, .fail(URLError(.notConnectedToInternet)))
        }
        let later = Self.store(off, cache: cache, clock: clock)
        await later.load()
        #expect(later.profile?.heightCm == 182 && later.energy?.targetKcal == 2133 && later.card?.status == "holding")
        #expect(later.season?.head.title == "Őszi fogyás")
        #expect(later.offline && later.problem == nil && later.ageText == "5 órás adat")
    }

    @Test func offlineWithNoCacheSaysSo() async {
        let stub = StubTransport()
        for op in ["getBiometricProfile", "getFuelDay", "getSleepGoal", "getExpenditureHistory",
                   "getExpenditureWeeklyCard", "getExpenditureExplanation", "getSeasonOverview"] {
            stub.on(op, .fail(URLError(.notConnectedToInternet)))
        }
        let s = Self.store(stub)
        await s.load()
        #expect(s.profile == nil && s.problem == .offline && s.offline)
    }

    // MARK: profile (Review Focus 1, 3)

    @Test func offlineSaveThrowsAndLeavesTheProfileAsItWas() async {
        let stub = StubTransport()
        Self.scriptLoad(stub)
        let s = Self.store(stub)
        await s.load()
        let before = s.profile
        stub.on("getBiometricProfile", .fail(URLError(.notConnectedToInternet)))
        await #expect(throws: PlanFetchError.offline) { try await s.saveProfile(TDProfileEdit(heightCm: 190)) }
        #expect(s.profile == before)
        #expect(!stub.ops.contains("upsertBiometricProfile"))
    }

    @Test func failedPutLeavesTheProfileAsItWas() async {
        let stub = StubTransport()
        Self.scriptLoad(stub)
        let s = Self.store(stub)
        await s.load()
        let before = s.profile
        stub.on("getBiometricProfile", .json(200, TDFixtures.profileJSON))
        stub.on("upsertBiometricProfile", .json(400, #"{"messages":[{"code":"HEIGHT_RANGE"}]}"#))
        await #expect(throws: PlanFetchError.rejected("HEIGHT_RANGE")) { try await s.saveProfile(TDProfileEdit(heightCm: 190)) }
        #expect(s.profile == before)
    }

    @Test func savingOnlyHeightStillSendsBodyFatAndActivity() async throws {
        let stub = StubTransport()
        Self.scriptLoad(stub)
        let s = Self.store(stub)
        await s.load()
        stub.on("getBiometricProfile", .json(200, TDFixtures.profileJSON))
        stub.on("upsertBiometricProfile", .json(200, TDFixtures.profileJSON.replacingOccurrences(of: "182.0", with: "185.0")))
        stub.on("getFuelDay", .json(200, TDFixtures.energyDayJSON.replacingOccurrences(of: "2183", with: "2200")))
        try await s.saveProfile(TDProfileEdit(heightCm: 185))
        let put = try #require(stub.sent.first(where: { $0.op == "upsertBiometricProfile" })?.body)
        #expect(put.contains(#""heightCm":185"#) && put.contains(#""bodyFatPct":18.5"#) && put.contains(#""activityLevel":"MIXED""#))
        #expect(put.contains(#""sex":"M""#) && put.contains(#""birthDate":"1990-04-12""#))
        #expect(s.profile?.heightCm == 185 && s.energy?.baseKcal == 2200, "the kcal equation is re-read after a save")
    }

    @Test func aProfileWithoutBasicsIsRoutedNotSent() async {
        let stub = StubTransport()
        stub.on("getBiometricProfile", .json(200, TDFixtures.emptyProfileJSON))
        let s = Self.store(stub)
        await #expect(throws: PlanFetchError.rejected(TestadatokStore.profileIncomplete)) {
            try await s.saveProfile(TDProfileEdit(bodyFatPct: 18))
        }
        #expect(!stub.ops.contains("upsertBiometricProfile"))
    }

    // MARK: goal (Review Focus 2)

    static func goalStore(_ stub: StubTransport) async -> (TestadatokStore, EvadDraft) {
        Self.scriptLoad(stub)
        let s = Self.store(stub)
        await s.load()
        let d = tdGoalDraft(base: EvadClientTests.draft, trajectory: "cut", targetKg: 80, tempo: .kozepes, anchor: nil)
        return (s, d)
    }

    @Test func applyGoalPreviewsThenAppliesTheFingerprint() async throws {
        let stub = StubTransport()
        let (s, d) = await Self.goalStore(stub)
        stub.on("previewSeason", .json(200, EvadFixtures.previewJSON))
        stub.on("applySeason", .json(200, EvadFixtures.seasonJSON))
        stub.on("getSeasonOverview", .json(200, EvadFixtures.overviewJSON()))
        stub.on("getSeasonOverview", .json(200, EvadFixtures.overviewJSON()))
        stub.on("getFuelDay", .json(200, TDFixtures.energyDayJSON))
        try await s.applyGoal { _ in d }
        let tail = Array(stub.ops.suffix(5))
        #expect(tail == ["getSeasonOverview", "previewSeason", "applySeason", "getSeasonOverview", "getFuelDay"])
        let apply = try #require(stub.sent.first(where: { $0.op == "applySeason" }))
        #expect(apply.path == "/api/seasons/s1" && apply.body?.contains(#""fingerprint":"fp-1""#) == true)
        #expect(apply.body?.contains(#""ratePctPerWeek":0.5"#) == true && apply.body?.contains(#""gymDays":[0,2,4,5]"#) == true)
    }

    @Test func stalePreviewIsRePreviewedOnceAndThrownWithTheNewNumbers() async {
        let stub = StubTransport()
        let (s, d) = await Self.goalStore(stub)
        stub.on("getSeasonOverview", .json(200, EvadFixtures.overviewJSON()))   // the fresh read before the draft is built
        stub.on("previewSeason", .json(200, EvadFixtures.previewJSON))
        stub.on("applySeason", .json(409, #"{"messages":[{"code":"SEASON_PREVIEW_STALE"}]}"#))
        stub.on("previewSeason", .json(200, EvadFixtures.previewJSON.replacingOccurrences(of: "fp-1", with: "fp-2")))
        do {
            try await s.applyGoal { _ in d }
            Issue.record("a stale apply must throw")
        } catch {
            guard case .stale(let p) = error else { Issue.record("expected stale, got \(error)"); return }
            #expect(p.fingerprint == "fp-2")
        }
        let ops = stub.ops.filter { $0 == "previewSeason" || $0 == "applySeason" }
        #expect(ops == ["previewSeason", "applySeason", "previewSeason"], "re-previewed once, not applied again")
    }

    @Test func otherConflictsSurfaceTheirCode() async {
        let stub = StubTransport()
        let (s, d) = await Self.goalStore(stub)
        stub.on("getSeasonOverview", .json(200, EvadFixtures.overviewJSON()))   // the fresh read before the draft is built
        stub.on("previewSeason", .json(200, EvadFixtures.previewJSON))
        stub.on("applySeason", .json(409, #"{"messages":[{"code":"SEASON_BLOCK_NEEDS_GYM_DAY"}]}"#))
        do {
            try await s.applyGoal { _ in d }
            Issue.record("a 409 must throw")
        } catch {
            #expect(error == .failed(.conflict("SEASON_BLOCK_NEEDS_GYM_DAY")))
        }
        #expect(Array(stub.ops.suffix(3)) == ["getSeasonOverview", "previewSeason", "applySeason"], "nothing is re-read as if it had been applied")
    }

    @Test func noSeasonCreatesAndActivates() async throws {
        let stub = StubTransport()
        Self.scriptLoad(stub, season: .json(404, "{}"))
        let s = Self.store(stub)
        await s.load()
        stub.on("getSeasonOverview", .json(404, "{}"))   // applyGoal asks the server once more before creating
        stub.on("getFirstSeasonDraft", .json(200, EvadFixtures.draftJSON))
        stub.on("createSeason", .json(201, EvadFixtures.seasonJSON))
        stub.on("activateSeason", .json(200, EvadFixtures.seasonJSON))
        stub.on("getSeasonOverview", .json(200, EvadFixtures.overviewJSON()))
        stub.on("getFuelDay", .json(200, TDFixtures.energyDayJSON))
        try await s.applyGoal { $0 }
        #expect(Array(stub.ops.suffix(6)) == ["getSeasonOverview", "getFirstSeasonDraft", "createSeason", "activateSeason", "getSeasonOverview", "getFuelDay"])
        #expect(s.hasGoal)
    }

    @Test func aRetryAfterAFailedActivationReusesThePlannedSeason() async throws {
        let stub = StubTransport()
        Self.scriptLoad(stub, season: .json(404, "{}"))
        let s = Self.store(stub)
        await s.load()
        stub.on("getSeasonOverview", .json(404, "{}"))
        stub.on("getFirstSeasonDraft", .json(200, EvadFixtures.draftJSON))
        stub.on("createSeason", .json(201, EvadFixtures.seasonJSON))
        stub.on("activateSeason", .fail(URLError(.notConnectedToInternet)))
        do { try await s.applyGoal { $0 }; Issue.record("must throw") } catch { #expect(error == .failed(.offline)) }
        // retry with a different draft: the already created season is activated, no second create
        stub.on("getSeasonOverview", .json(404, "{}"))
        stub.on("activateSeason", .json(200, EvadFixtures.seasonJSON))
        stub.on("getSeasonOverview", .json(200, EvadFixtures.overviewJSON()))
        stub.on("getFuelDay", .json(200, TDFixtures.energyDayJSON))
        try await s.applyGoal { var d = $0; d.weeks += 1; return d }
        #expect(stub.ops.filter { $0 == "createSeason" }.count == 1)
        #expect(stub.ops.filter { $0 == "activateSeason" }.count == 2 && s.hasGoal)
    }

    @Test func theGoalIsLaidOverTheServersCurrentDraftNotTheCachedOne() async throws {
        let stub = StubTransport()
        let (s, _) = await Self.goalStore(stub)   // s.season holds gymDays [0,2,4,5]
        let newer = EvadFixtures.overviewJSON().replacingOccurrences(of: #""gymDays":[0,2,4,5]"#, with: #""gymDays":[1,3]"#)
        try #require(newer != EvadFixtures.overviewJSON())
        stub.on("getSeasonOverview", .json(200, newer))
        stub.on("previewSeason", .json(200, EvadFixtures.previewJSON))
        stub.on("applySeason", .json(200, EvadFixtures.seasonJSON))
        stub.on("getSeasonOverview", .json(200, newer))
        stub.on("getFuelDay", .json(200, TDFixtures.energyDayJSON))
        try await s.applyGoal { tdGoalDraft(base: $0, trajectory: "maintain", targetKg: nil, tempo: nil, anchor: nil) }
        let apply = try #require(stub.sent.first(where: { $0.op == "applySeason" })?.body)
        #expect(apply.contains(#""gymDays":[1,3]"#) && apply.contains(#""trajectory":"maintain""#))
        #expect(!apply.contains(#""gymDays":[0,2,4,5]"#))
    }

    @Test func tempoPreviewsAlsoStartFromTheFreshDraft() async throws {
        let stub = StubTransport()
        let (s, _) = await Self.goalStore(stub)
        let newer = EvadFixtures.overviewJSON().replacingOccurrences(of: #""gymDays":[0,2,4,5]"#, with: #""gymDays":[1,3]"#)
        stub.on("getSeasonOverview", .json(200, newer))
        stub.on("previewSeason", .json(200, EvadFixtures.previewJSON))
        _ = await s.tempoPreviews(trajectory: "maintain", targetKg: nil)
        let body = try #require(stub.sent.first(where: { $0.op == "previewSeason" })?.body)
        #expect(body.contains(#""gymDays":[1,3]"#))
    }

    @Test func aSecondLoadWaitsForTheRunningOne() async {
        let stub = StubTransport()
        stub.on("getBiometricProfile", .slowJson(200, TDFixtures.profileJSON, ms: 150))
        stub.on("getFuelDay", .json(200, TDFixtures.energyDayJSON))
        stub.on("getSleepGoal", .json(200, TDFixtures.sleepJSON))
        stub.on("getExpenditureHistory", .json(200, TDFixtures.historyJSON))
        stub.on("getExpenditureWeeklyCard", .json(200, TDFixtures.cardJSON))
        stub.on("getExpenditureExplanation", .status(204))
        stub.on("getSeasonOverview", .json(200, EvadFixtures.overviewJSON()))
        let s = Self.store(stub)
        async let first: Void = s.load()
        try? await Task.sleep(for: .milliseconds(30))
        await s.load()
        #expect(s.profile != nil, "the second call returns only once the data is in")
        await first
        #expect(stub.ops.filter { $0 == "getBiometricProfile" }.count == 1)
    }

    @Test func seasonKnownOnlyAfterALiveAnswer() async {
        let bad = StubTransport()
        Self.scriptLoad(bad, season: .json(500, "{}"))
        let s1 = Self.store(bad)
        await s1.load()
        #expect(!s1.seasonKnown && !s1.hasGoal)
        let none = StubTransport()
        Self.scriptLoad(none, season: .json(404, "{}"))
        let s2 = Self.store(none)
        await s2.load()
        #expect(s2.seasonKnown && !s2.hasGoal)
    }

    @Test func offlineApplyChangesNothing() async {
        let stub = StubTransport()
        let (s, d) = await Self.goalStore(stub)
        stub.on("previewSeason", .fail(URLError(.notConnectedToInternet)))
        stub.on("getSeasonOverview", .json(200, EvadFixtures.overviewJSON()))
        let before = s.season
        do { try await s.applyGoal { _ in d }; Issue.record("must throw") } catch { #expect(error == .failed(.offline)) }
        #expect(s.season == before)
    }

    @Test func tempoPreviewsRunThreeInParallel() async {
        let stub = StubTransport()
        let (s, _) = await Self.goalStore(stub)
        stub.on("getSeasonOverview", .json(200, EvadFixtures.overviewJSON()))
        for _ in 0..<3 { stub.on("previewSeason", .json(200, EvadFixtures.previewJSON)) }
        let r = await s.tempoPreviews(trajectory: "cut", targetKg: 80)
        #expect(Set(r.keys) == Set(TDTempo.allCases))
        #expect(r.values.allSatisfy { if case .success = $0 { true } else { false } })
        let rates = stub.sent.filter { $0.op == "previewSeason" }.compactMap { $0.body }
        #expect(rates.contains { $0.contains(#""ratePctPerWeek":0.25"#) } && rates.contains { $0.contains(#""ratePctPerWeek":0.75"#) })
    }

    @Test func aTempoTheServerRefusesIsItsOwnFailure() async {
        let stub = StubTransport()
        let (s, _) = await Self.goalStore(stub)
        stub.on("getSeasonOverview", .json(200, EvadFixtures.overviewJSON()))
        stub.on("previewSeason", .json(200, EvadFixtures.previewJSON))
        stub.on("previewSeason", .json(200, EvadFixtures.previewJSON))
        stub.on("previewSeason", .json(400, #"{"messages":[{"code":"PACE_TOO_FAST"}]}"#))
        let r = await s.tempoPreviews(trajectory: "cut", targetKg: 80)
        let failed = r.values.filter { if case .failure = $0 { true } else { false } }
        #expect(failed.count == 1 && r.count == 3)
    }

    // MARK: week, marks, card (Review Focus 5)

    @Test func daysEndYesterdayAndAreCachedPerWeek() async {
        let stub = StubTransport()
        stub.on("getIntakeDays", .json(200, #"[{"date":"2026-12-07","kcal":2100,"status":"usable"}]"#))
        let s = Self.store(stub, cache: ServerCache(directory: Self.tempDir()))
        let d = await s.days(weekStart: "2026-12-07")
        #expect(d.count == 1 && stub.sent[0].path == "/api/goals/expenditure/days?from=2026-12-07&to=2026-12-07")
        stub.on("getIntakeDays", .fail(URLError(.notConnectedToInternet)))
        let again = await s.days(weekStart: "2026-12-07")
        #expect(again == d && s.daysProblem == .offline)
        let past = Self.store(stub)
        stub.on("getIntakeDays", .json(200, "[]"))
        _ = await past.days(weekStart: "2026-11-30")
        #expect(stub.sent.last?.path == "/api/goals/expenditure/days?from=2026-11-30&to=2026-12-06")
        let future = await past.days(weekStart: "2026-12-08")
        #expect(future.isEmpty, "today and later are never asked")
    }

    @Test func markRefreshesTheLearnedBase() async throws {
        let stub = StubTransport()
        Self.scriptLoad(stub)
        let s = Self.store(stub)
        await s.load()
        stub.on("setIntakeDayMark", .json(200, TDFixtures.markJSON))
        stub.on("getExpenditureHistory", .json(200, TDFixtures.historyJSON))
        stub.on("getExpenditureWeeklyCard", .status(204))
        stub.on("getExpenditureExplanation", .status(204))
        stub.on("getFuelDay", .json(200, TDFixtures.energyDayJSON))
        let r = try await s.mark("2026-12-02", complete: false)
        #expect(r.appliedBaseAfterKcal == 2210)
        #expect(Array(stub.ops.suffix(5)) == ["setIntakeDayMark", "getExpenditureHistory", "getExpenditureWeeklyCard",
                                              "getExpenditureExplanation", "getFuelDay"])
        #expect(s.card == nil)
    }

    @Test func clearingAMarkDeletes() async throws {
        let stub = StubTransport()
        Self.scriptLoad(stub)
        let s = Self.store(stub)
        await s.load()
        stub.on("clearIntakeDayMark", .json(200, TDFixtures.markJSON))
        stub.on("getExpenditureHistory", .json(200, TDFixtures.historyJSON))
        stub.on("getExpenditureWeeklyCard", .status(204))
        stub.on("getExpenditureExplanation", .status(204))
        stub.on("getFuelDay", .json(200, TDFixtures.energyDayJSON))
        _ = try await s.mark("2026-12-02", complete: nil)
        #expect(stub.ops.contains("clearIntakeDayMark") && !stub.ops.contains("setIntakeDayMark"))
    }

    @Test func todayAndTheFutureCannotBeMarkedAndNothingIsSent() async {
        let stub = StubTransport()
        let s = Self.store(stub)
        await #expect(throws: PlanFetchError.rejected("INTAKE_DAY_NOT_PAST")) { _ = try await s.mark("2026-12-08", complete: true) }
        #expect(stub.sent.isEmpty)
    }

    @Test func aFailedMarkChangesNothing() async {
        let stub = StubTransport()
        Self.scriptLoad(stub)
        let s = Self.store(stub)
        await s.load()
        let card = s.card
        stub.on("setIntakeDayMark", .json(409, #"{"messages":[{"code":"INTAKE_DAY_NOT_LOGGED"}]}"#))
        await #expect(throws: PlanFetchError.conflict("INTAKE_DAY_NOT_LOGGED")) { _ = try await s.mark("2026-12-03", complete: true) }
        #expect(s.card == card)
    }

    @Test func dismissedCardIsGoneNowAndStaysGone() async {
        let stub = StubTransport()
        Self.scriptLoad(stub)
        let s = Self.store(stub)
        await s.load()
        #expect(s.card != nil)
        stub.on("dismissExpenditureWeeklyCard", .status(204))
        await s.dismissCard()
        #expect(s.card == nil)
        #expect(stub.sent.last?.path == "/api/goals/expenditure/weekly-card/2026-11-30/dismiss")
        Self.scriptLoad(stub, card: .status(204))
        await s.load()
        #expect(s.card == nil)
    }

    @Test func dismissOfflineKeepsTheCard() async {
        let stub = StubTransport()
        Self.scriptLoad(stub)
        let s = Self.store(stub)
        await s.load()
        stub.on("dismissExpenditureWeeklyCard", .fail(URLError(.notConnectedToInternet)))
        await s.dismissCard()
        #expect(s.card != nil)
    }

    // MARK: Ma's light read and the new learner's count

    @Test func loadCardReadsOnlyTheCard() async {
        let stub = StubTransport()
        stub.on("getExpenditureWeeklyCard", .json(200, TDFixtures.cardJSON))
        let s = Self.store(stub)
        await s.loadCard()
        #expect(s.card?.status == "holding" && stub.ops == ["getExpenditureWeeklyCard"])
    }

    @Test func usableLast28CountsGoodAndConfirmedDaysOverFourWeeks() async {
        let stub = StubTransport()
        stub.on("getIntakeDays", .json(200, #"[{"date":"2026-11-10","kcal":2100,"status":"usable"},{"date":"2026-11-11","kcal":900,"status":"suspicious"}]"#))
        stub.on("getIntakeDays", .json(200, #"[{"date":"2026-11-17","kcal":2100,"status":"confirmed_complete"}]"#))
        stub.on("getIntakeDays", .json(200, "[]"))
        stub.on("getIntakeDays", .json(200, #"[{"date":"2026-12-01","kcal":2000,"status":"usable"}]"#))
        let s = Self.store(stub)
        let n = await s.usableLast28()
        #expect(n == 3)
        #expect(stub.sent.first?.path == "/api/goals/expenditure/days?from=2026-11-10&to=2026-11-16")
        #expect(stub.sent.last?.path == "/api/goals/expenditure/days?from=2026-12-01&to=2026-12-07")
    }

    @Test func usableLast28OfflineIsUnknown() async {
        let stub = StubTransport()
        for _ in 0..<4 { stub.on("getIntakeDays", .fail(URLError(.notConnectedToInternet))) }
        let s = Self.store(stub)
        let n = await s.usableLast28()
        #expect(n == nil)
    }
}
