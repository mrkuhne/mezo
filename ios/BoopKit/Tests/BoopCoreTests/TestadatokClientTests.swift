import Foundation
import Testing
@testable import BoopCore

/// Invented, real-looking payloads ("például") — never the owner's figures.
enum TDFixtures {
    static let profileJSON = #"{"sex":"M","heightCm":182.0,"birthDate":"1990-04-12","bodyFatPct":18.5,"activityLevel":"MIXED","tdeeBootstrap":{"bmr":1800},"newField":1}"#
    static let emptyProfileJSON = #"{"sex":null,"heightCm":null,"birthDate":null,"bodyFatPct":null,"activityLevel":null,"tdeeBootstrap":null}"#
    static let energyDayJSON = #"{"date":"2026-12-08","energy":{"baseKcal":2183,"plannedMovementKcal":300,"extraMovementKcal":50,"balanceKcal":-400,"targetKcal":2133,"pendingMovementKcal":120,"baseSource":"learned","formulaBaseKcal":2371,"baseSdKcal":60,"baseConfidence":"medium"},"meals":[]}"#
    static let noEnergyDayJSON = #"{"date":"2026-12-08","energy":null,"meals":[]}"#
    static let cardJSON = #"{"weekStart":"2026-11-30","weekEnd":"2026-12-06","status":"holding","confidence":"medium","appliedBaseKcal":2183,"posteriorSdKcal":60,"stepKcal":0,"usableDays":3,"weighInDays":2,"minUsableDays":4,"minWeighInDays":2,"excludedDays":[{"date":"2026-12-02","kcal":640,"reason":"suspicious"}]}"#
    static let historyJSON = #"{"learningEnabled":true,"weeks":[{"weekStart":"2026-11-23","status":"updated","confidence":"low","formulaBaseKcal":2371,"posteriorBaseKcal":2200,"posteriorSdKcal":90,"appliedBaseKcal":2243,"stepKcal":-60,"usableDays":5,"weighInDays":3}]}"#
    static let sleepJSON = #"{"isSet":true,"targetMinutes":480,"anchor":"WAKE","anchorTime":"06:30","wakeTime":"06:30","bedTime":"22:30","regularityBandMin":15}"#
    static let markJSON = #"{"day":{"date":"2026-12-02","kcal":640,"status":"marked_incomplete","mark":"incomplete"},"appliedBaseBeforeKcal":2183,"appliedBaseAfterKcal":2210,"recomputed":true}"#
}

@Suite("Testadatok — the client")
struct TestadatokClientTests {
    static func client(_ stub: StubTransport) -> TestadatokClient {
        TestadatokClient(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }

    @Test func profileDecodesFullAndAllNull() async throws {
        let stub = StubTransport()
        stub.on("getBiometricProfile", .json(200, TDFixtures.profileJSON))
        stub.on("getBiometricProfile", .json(200, TDFixtures.emptyProfileJSON))
        let c = Self.client(stub)
        let full = try await c.profile()
        #expect(full.sex == "M" && full.heightCm == 182 && full.birthDate == "1990-04-12")
        #expect(full.bodyFatPct == 18.5 && full.activityLevel == "MIXED")
        let none = try await c.profile()
        #expect(none == TDProfile() && none.sex == nil && none.activityLevel == nil)
    }

    @Test func mergedKeepsBodyFatAndActivityWhenEditingOnlyHeight() {
        let old = TDProfile(sex: "M", heightCm: 182, birthDate: "1990-04-12", bodyFatPct: 18.5, activityLevel: "MIXED")
        let m = old.merged(TDProfileEdit(heightCm: 184))
        #expect(m.heightCm == 184 && m.bodyFatPct == 18.5 && m.activityLevel == "MIXED")
        #expect(m.sex == "M" && m.birthDate == "1990-04-12")
        let cleared = old.merged(TDProfileEdit(clearBodyFat: true))
        #expect(cleared.bodyFatPct == nil && cleared.activityLevel == "MIXED")
    }

    @Test func saveProfileSendsTheWholeProfile() async throws {
        let stub = StubTransport()
        stub.on("upsertBiometricProfile", .json(200, TDFixtures.profileJSON))
        let p = TDProfile(sex: "M", heightCm: 184, birthDate: "1990-04-12", bodyFatPct: 18.5, activityLevel: "MIXED")
        let saved = try await Self.client(stub).saveProfile(p)
        #expect(saved.heightCm == 182)
        let body = try #require(stub.sent[0].body)
        #expect(body.contains(#""bodyFatPct":18.5"#) && body.contains(#""activityLevel":"MIXED""#))
        #expect(body.contains(#""sex":"M""#) && body.contains(#""birthDate":"1990-04-12""#))
        #expect(stub.sent[0].path == "/api/biometrics/profile")
    }

    @Test func dayEnergyDecodesAndIsNilWhenNull() async throws {
        let stub = StubTransport()
        stub.on("getFuelDay", .json(200, TDFixtures.energyDayJSON))
        stub.on("getFuelDay", .json(200, TDFixtures.noEnergyDayJSON))
        let c = Self.client(stub)
        let e = try #require(try await c.dayEnergy(date: "2026-12-08"))
        #expect(e.baseKcal == 2183 && e.targetKcal == 2133 && e.balanceKcal == -400 && e.pendingMovementKcal == 120)
        #expect(e.baseSource == "learned" && e.formulaBaseKcal == 2371 && e.baseSdKcal == 60 && e.baseConfidence == "medium")
        #expect(stub.sent[0].path == "/api/fuel/day/2026-12-08")
        #expect(try await c.dayEnergy(date: "2026-12-08") == nil)
    }

    @Test func weeklyCardIs204ThenNil() async throws {
        let stub = StubTransport()
        stub.on("getExpenditureWeeklyCard", .json(200, TDFixtures.cardJSON))
        stub.on("getExpenditureWeeklyCard", .status(204))
        let c = Self.client(stub)
        let card = try #require(try await c.weeklyCard())
        #expect(card.status == "holding" && card.usableDays == 3 && card.excludedDays.first?.reason == "suspicious")
        #expect(try await c.weeklyCard() == nil)
    }

    @Test func explanationIs204ThenNil() async throws {
        let stub = StubTransport()
        stub.on("getExpenditureExplanation", .status(204))
        stub.on("getExpenditureExplanation", .json(200, #"{"weekStart":"2026-11-30","status":"updated","confidence":"high","formulaBaseKcal":2371,"posteriorBaseKcal":2190,"posteriorSdKcal":50,"appliedBaseKcal":2183,"stepKcal":20,"startBaseKcal":2163,"usableDays":5,"weighInDays":3,"unloggedDays":2,"historyWeeks":6,"excludedDays":[{"date":"2026-12-02","kcal":640,"reason":"marked"}],"waterEvents":[{"date":"2026-12-01","kg":1.2}],"series":[{"date":"2026-12-01","status":"usable"}],"future":1}"#))
        let c = Self.client(stub)
        #expect(try await c.explanation() == nil)
        let x = try #require(try await c.explanation())
        #expect(x.usableDays == 5 && x.weighInDays == 3 && x.unloggedDays == 2 && x.waterEvents.first?.kg == 1.2)
        #expect(x.excludedDays.first?.reason == "marked" && x.startBaseKcal == 2163)
    }

    @Test func historyAsksForTwelveWeeks() async throws {
        let stub = StubTransport()
        stub.on("getExpenditureHistory", .json(200, TDFixtures.historyJSON))
        let h = try await Self.client(stub).history()
        #expect(h.learningEnabled && h.weeks.count == 1 && h.weeks[0].appliedBaseKcal == 2243 && h.weeks[0].stepKcal == -60)
        #expect(stub.sent[0].path == "/api/goals/expenditure/weeks?limit=12")
    }

    @Test func sleepGoalDecodes() async throws {
        let stub = StubTransport()
        stub.on("getSleepGoal", .json(200, TDFixtures.sleepJSON))
        let s = try await Self.client(stub).sleepGoal()
        #expect(s.isSet && s.targetMinutes == 480 && s.anchor == "WAKE" && s.anchorTime == "06:30")
    }

    @Test func daysAreReadByRange() async throws {
        let stub = StubTransport()
        stub.on("getIntakeDays", .json(200, #"[{"date":"2026-12-02","kcal":640,"status":"suspicious","mark":null},{"date":"2026-12-03","status":"unlogged"}]"#))
        let d = try await Self.client(stub).days(from: "2026-12-01", to: "2026-12-07")
        #expect(d.count == 2 && d[0].kcal == 640 && d[0].mark == nil && d[1].kcal == nil && d[1].status == "unlogged")
        #expect(stub.sent[0].path == "/api/goals/expenditure/days?from=2026-12-01&to=2026-12-07")
    }

    @Test func markSendsStatusAndClearDeletes() async throws {
        let stub = StubTransport()
        stub.on("setIntakeDayMark", .json(200, TDFixtures.markJSON))
        stub.on("setIntakeDayMark", .json(200, TDFixtures.markJSON))
        let c = Self.client(stub)
        let r = try await c.mark(date: "2026-12-02", complete: false)
        #expect(r.recomputed && r.appliedBaseBeforeKcal == 2183 && r.appliedBaseAfterKcal == 2210 && r.day.mark == "incomplete")
        #expect(stub.sent[0].path == "/api/goals/expenditure/days/2026-12-02/mark")
        #expect(stub.sent[0].body == #"{"status":"incomplete"}"#)
        _ = try await c.mark(date: "2026-12-02", complete: true)
        #expect(stub.sent[1].body == #"{"status":"complete"}"#)
    }

    @Test func clearMarkAndDismissUseTheirPaths() async throws {
        let stub = StubTransport()
        stub.on("clearIntakeDayMark", .json(200, TDFixtures.markJSON))
        stub.on("dismissExpenditureWeeklyCard", .status(204))
        let c = Self.client(stub)
        _ = try await c.clearMark(date: "2026-12-02")
        try await c.dismissCard(weekStart: "2026-11-30")
        #expect(stub.sent[0].path == "/api/goals/expenditure/days/2026-12-02/mark")
        #expect(stub.sent[1].path == "/api/goals/expenditure/weekly-card/2026-11-30/dismiss")
    }

    @Test func markOnAnUnloggedDayIsAServerConflict() async {
        let stub = StubTransport()
        stub.on("setIntakeDayMark", .json(409, #"{"messages":[{"code":"INTAKE_DAY_NOT_LOGGED"}]}"#))
        await #expect(throws: PlanFetchError.conflict("INTAKE_DAY_NOT_LOGGED")) {
            _ = try await Self.client(stub).mark(date: "2026-12-03", complete: true)
        }
    }

    @Test func offlineIsTyped() async {
        let stub = StubTransport()
        stub.on("getBiometricProfile", .fail(URLError(.notConnectedToInternet)))
        await #expect(throws: PlanFetchError.offline) { _ = try await Self.client(stub).profile() }
    }
}
