import Foundation
import Testing
import BoopAPI
import BoopCore
@testable import Boop

/// The live driver's pure parts (plan Task 3): the plan page shows the short setup's numbers, the tempo offers, the
/// import's states, and Health's nights and days as the findings builder takes them.
@MainActor
struct IndulasLiveTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c
    }()

    static func preview(train: Int, rest: Int?, need: Int = 465, verdict: String = "feasible", kgPerWeek: Double? = -0.4,
                        target: String? = "2027-03-01") throws -> EvadPreview {
        var after: [String: Any] = ["trainDayKcal": train, "proteinG": 150, "carbsTrainG": 220, "sleepNeedMin": need,
                                    "bedtime": "22:45", "paceVerdict": verdict]
        if let rest { after["restDayKcal"] = rest }
        if let kgPerWeek { after["kgPerWeek"] = kgPerWeek }
        if let target { after["targetDate"] = target }
        let before: [String: Any] = ["trainDayKcal": 2400, "proteinG": 140, "carbsTrainG": 250, "sleepNeedMin": need, "bedtime": "23:00"]
        let data = try JSONSerialization.data(withJSONObject: ["before": before, "after": after, "fingerprint": "f"])
        return try JSONDecoder().decode(EvadPreview.self, from: data)
    }

    @Test func planShowsTheShortSetupsNumbers() throws {
        let p = try Self.preview(train: 2_050, rest: 1_800)
        let seven = cal.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 6, minute: 30))!
        let plan = indulasPlan(p, wake: true, anchor: seven, calendar: cal)
        #expect(plan == IndulasPlan(trainDayKcal: 2_050, restDayKcal: 1_800, sleepNeedMin: 465, bedtime: "22:45", wake: "6:30"))
        let bed = cal.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 22, minute: 30))!
        #expect(indulasPlan(p, wake: false, anchor: bed, calendar: cal).wake == "6:15")
    }

    @Test func aggressivePaceIsOfferedButNotChoosable() throws {
        let offers = indulasOffers([.kimelet: .success(try Self.preview(train: 2_250, rest: nil, kgPerWeek: -0.2)),
                                    .kozepes: .success(try Self.preview(train: 2_050, rest: nil)),
                                    .gyors: .success(try Self.preview(train: 1_700, rest: nil, verdict: "aggressive", kgPerWeek: -0.9))])
        #expect(offers.map(\.tempo) == [.kimelet, .kozepes, .gyors])
        #expect(offers.map(\.ok) == [true, true, false])
        #expect(offers[1].kcal == 2_050 && offers[1].kgPerWeek == 0.4 && offers[1].arrives != nil)
    }

    @Test func aFailedPreviewIsNoOffer() throws {
        let offers = indulasOffers([.kimelet: .failure(.offline), .kozepes: .success(try Self.preview(train: 2_050, rest: nil)),
                                    .gyors: .failure(.server)])
        #expect(offers.map(\.tempo) == [.kozepes])
    }

    @Test func importPhaseMapping() {
        #expect(indulasImport(.running(progress: 0.4)).state == .running)
        #expect(indulasImport(.running(progress: 0.4)).fraction == 0.4)
        let done = indulasImport(.done(.init(nights: 58, days: 60, workouts: 23, events: 4)))
        #expect(done.state == .done && done.nights == 58 && done.days == 60 && done.workouts == 23 && done.fraction == 1)
        #expect(indulasImport(.done(.init(nights: 0, days: 0, workouts: 0, events: 9))).state == .empty)
        #expect(indulasImport(.failed(.offline)).state == .failed)
        #expect(indulasImport(.idle).state == .running)
    }

    @Test func healthNightsAndDaysForTheFindings() {
        let nights = indulasNights([.init(externalId: "a", date: "2026-12-01", bedtime: "23:40", wakeup: "07:10", durationH: 6.95)])
        #expect(nights == [IndulasNight(day: "2026-12-01", minutes: 417, bedMinute: 23 * 60 + 40)])
        let start = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 18))!
        let run = WorkoutSample(uuid: UUID(), activity: "running", start: start, end: start.addingTimeInterval(1_800),
                                kcal: 300, avgHr: nil, source: "Watch", distanceM: 5_000, bundle: "com.apple.health")
        let days = indulasDays([DayTotals(date: "2026-12-01", steps: 9_000, restingHr: 58), DayTotals(date: "2026-12-02")],
                               workouts: [run], calendar: cal)
        #expect(days == [IndulasDayRow(day: "2026-12-01", steps: 9_000, restingHr: 58, trained: true),
                         IndulasDayRow(day: "2026-12-02", steps: nil, restingHr: nil, trained: false)])
    }
}

/// A driver whose writes fail on demand, for the model's error paths.
@MainActor final class ScriptedDriver: IndulasDriver {
    var failProfile = 0, failWeight = 0, failFinish = 0
    var weights = 0, finishes = 0, imports = 0, offerCalls = 0, planCalls = 0
    var planResult: IndulasPlan? = IndulasPlan(trainDayKcal: 2000, restDayKcal: 1800, sleepNeedMin: 450, bedtime: "22:30", wake: "6:00")
    var importResult = IndulasImport(state: .done, fraction: 1, nights: 40, days: 40, workouts: 10)
    let problem = IndulasProblem(text: "Most nem érem el a szervert.")

    func saveProfile(sex: String, birth: Date, heightCm: Int) async throws(IndulasProblem) {
        if failProfile > 0 { failProfile -= 1; throw problem }
    }
    func logWeight(_ kg: Double) async throws(IndulasProblem) {
        if failWeight > 0 { failWeight -= 1; throw problem }
        weights += 1
    }
    func saveLifestyle(_ activity: TDActivity) async throws(IndulasProblem) {}
    func offers(trajectory: TDTrajectory, targetKg: Double) async -> [IndulasTempoOffer] { offerCalls += 1; return [] }
    func plan(trajectory: TDTrajectory, targetKg: Double, tempo: TDTempo, wake: Bool, anchor: Date) async throws(IndulasProblem) -> IndulasPlan? {
        planCalls += 1; return planResult
    }
    func applyPlan(trajectory: TDTrajectory, targetKg: Double, tempo: TDTempo, wake: Bool, anchor: Date) async throws(IndulasProblem) {}
    func askHealth() async -> Bool { true }
    func runImport(_ report: @escaping @MainActor (IndulasImport) -> Void) async { imports += 1; report(importResult) }
    func insights() async -> [IndulasInsight] { [] }
    func askCalendar() async {}
    func askNotifications() async {}
    func finish() async throws(IndulasProblem) {
        if failFinish > 0 { failFinish -= 1; throw problem }
        finishes += 1
    }
}

@MainActor
struct IndulasErrorPathTests {
    func model(_ d: ScriptedDriver, start: IndulasPage, onDone: @escaping @MainActor () -> Void = {}) -> IndulasModel {
        IndulasModel(name: "Teszt", driver: d, start: start, onDone: onDone)
    }

    @Test func aFailedWeightStaysAndIsLoggedOnceOnRetry() async {
        let d = ScriptedDriver(); d.failWeight = 1
        let m = model(d, start: .suly)
        await m.logWeight()
        #expect(m.page == .suly && m.problem != nil && !m.hasWeight && d.weights == 0)
        await m.logWeight()
        #expect(m.page == .miert && m.problem == nil && m.hasWeight && d.weights == 1)
        m.back()
        await m.logWeight()
        #expect(d.weights == 1)
    }

    @Test func aFailedProfileKeepsTheAnswers() async {
        let d = ScriptedDriver(); d.failProfile = 1
        let m = model(d, start: .magassag)
        m.pick(sex: "F"); m.heightCm = 168
        await m.saveProfile()
        #expect(m.page == .magassag && m.problem != nil && m.sex == "F" && m.heightCm == 168)
    }

    @Test func anEmptyImportSkipsTheFindings() async {
        let d = ScriptedDriver(); d.importResult = IndulasImport(state: .empty, fraction: 1)
        let m = model(d, start: .egeszseg)
        await m.connectHealth()
        #expect(m.page == .behuzas && m.imp.state == .empty)
        m.next()
        #expect(m.page == .naptar)
    }

    @Test func aFailedFinishDoesNotOpenTheShell() async {
        let d = ScriptedDriver(); d.failFinish = 1
        var done = 0
        let m = model(d, start: .rutin) { done += 1 }
        await m.finish()
        #expect(done == 0 && m.page == .rutin && m.problem != nil)
        await m.finish()
        #expect(done == 1 && d.finishes == 1 && m.problem == nil)
    }
}

/// The final review's findings (plan Task 8): skipping a failed import, reopening on a page that loads, the plan's
/// numbers after the lifestyle answer, a reinstall's answers, the Rutin after its wizard, the import's counts.
@MainActor
struct IndulasReviewFixTests {
    func model(_ d: ScriptedDriver, start: IndulasPage, weighed: Bool = true, known: IndulasKnown? = nil) -> IndulasModel {
        IndulasModel(name: "Teszt", driver: d, start: start, weighed: weighed, known: known, onDone: {})
    }

    @Test func skippingAFailedImportMovesOnToTheCalendar() async {
        let d = ScriptedDriver(); d.importResult = IndulasImport(state: .failed, fraction: 1)
        let m = model(d, start: .egeszseg)
        await m.connectHealth()
        #expect(m.page == .behuzas && m.imp.state == .failed)
        m.skipImport()
        #expect(m.page == .naptar)
        m.back()
        #expect(m.page == .egeszseg)
    }

    @Test func reopeningOnTheImportPageRunsItAgain() async {
        let d = ScriptedDriver()
        let m = model(d, start: .behuzas)
        await m.opened()
        #expect(d.imports == 1 && m.imp.state == .done && m.page == .behuzas)
    }

    @Test func reopeningOnTheFindingsPageGoesBackToTheImport() {
        let saved = IndulasSaved(page: .latom, sex: "F", birth: .now, heightCm: 168, weightKg: 64, weightLogged: true,
                                 weightSkipped: false, trajectory: "cut", targetKg: 60, tempo: 1, activity: "MIXED", wake: true,
                                 anchorMinute: 390, healthSkipped: false, planApplied: true)
        #expect(indulasStart(saved: saved, hasProfile: true, hasWeight: true, hasGoal: true) == .behuzas)
    }

    @Test func reopeningOnThePlanOrTempoPageLoadsIt() async {
        let d = ScriptedDriver()
        let plan = model(d, start: .terv)
        await plan.opened()
        #expect(d.planCalls == 1 && plan.plan != nil && plan.problem == nil)
        let tempo = model(d, start: .tempo)
        await tempo.opened()
        #expect(d.offerCalls == 1)
    }

    @Test func theLifestyleAnswerIsPartOfThePreviewKey() {
        #expect(indulasPreviewKey(trajectory: .cut, targetKg: 70, activity: .desk)
                != indulasPreviewKey(trajectory: .cut, targetKg: 70, activity: .physical))
        #expect(indulasPreviewKey(trajectory: .cut, targetKg: 70, activity: nil)
                != indulasPreviewKey(trajectory: .cut, targetKg: 70, activity: .mixed))
    }

    @Test func aReinstallStartsFromWhatTheServerKnows() {
        let birth = Date(timeIntervalSince1970: 631_152_000)
        let m = model(ScriptedDriver(), start: .egeszseg,
                      known: IndulasKnown(sex: "F", heightCm: 168, birth: birth, weightKg: 92.4))
        #expect(m.sex == "F" && m.heightCm == 168 && m.birth == birth && m.weightKg == 92.4)
        #expect(!m.goalAnswered)
    }

    @Test func theGoalCountsAsAnsweredOnlyOnceAsked() async {
        let m = model(ScriptedDriver(), start: .cel)
        #expect(!m.goalAnswered)
        m.next()
        #expect(m.goalAnswered)
    }

    @Test func afterTheWizardTheMainButtonEndsTheRun() {
        let m = model(ScriptedDriver(), start: .rutin)
        #expect(m.rutinAction(canBuild: true) == .build)
        m.rutinOpened = true
        #expect(m.rutinAction(canBuild: true) == .finish)
        #expect(model(ScriptedDriver(), start: .rutin).rutinAction(canBuild: false) == .finish)
    }

    @Test func theImportCountsAreEverythingSyncedSoFar() {
        let changed = HealthSync.Summary(nights: 0, days: 3, workouts: 0, events: 0)
        let all = HealthSync.Summary(nights: 58, days: 60, workouts: 23, events: 4)
        let done = indulasImport(.done(changed), totals: all)
        #expect(done.state == .done && done.nights == 58 && done.days == 60 && done.workouts == 23)
        #expect(indulasImport(.done(changed), totals: HealthSync.Summary(nights: 0, days: 0, workouts: 0, events: 0)).state == .empty)
    }
}
