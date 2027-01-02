import Foundation
import Testing
@testable import BoopCore

/// Two alternating weeks in a plan (mezo-r36n9.593): full rounds and a light week, one workout on many days.
@Suite("BlockDraft — A and B weeks")
struct BlockWeeksTests {
    private func on(_ length: Int? = nil, weeks: Int = 8) -> BlockDraft {
        var d = AbFixtures.oneWeek(weeks: weeks)
        d.turnOnWeeks(length: length)
        return d
    }

    private func sets(_ d: BlockDraft, _ i: Int) -> [Int] { d.days[i].exercises.map(\.sets) }

    // MARK: length and rounds

    @Test func theLetterFollowsTheWeekNumber() {
        #expect([1, 2, 3, 6, 7].map(BlockWeek.of) == [.a, .b, .a, .b, .a])
        #expect(BlockWeek.a.title == "A\u{00A0}hét" && BlockWeek.b.the == "a\u{00A0}B")
    }

    @Test(arguments: [(8, [7, 9]), (7, [7]), (6, [5, 7]), (5, [5]), (4, [5])])
    func onlyFullRoundsAndALightWeekAreOffered(weeks: Int, offered: [Int]) {
        #expect(AbFixtures.oneWeek(weeks: weeks).roundLengths == offered)
    }

    @Test func aRoundSharesItsPhaseAndTheLastWeekIsLight() {
        #expect(on(5).phaseCurve == ["MEV", "MEV", "MRV", "MRV", "Deload"])
        #expect(on(7).phaseCurve == ["MEV", "MEV", "MAV", "MAV", "MRV", "MRV", "Deload"])
        #expect(on(9).phaseCurve == ["MEV", "MEV", "MAV", "MAV", "MAV", "MAV", "MRV", "MRV", "Deload"])
        #expect(on(9).weeks == 9)
    }

    @Test func theLengthGoesByARoundAndNeverCutsAStartedWeek() {
        #expect(on(7).weekRange(started: 0) == 5...9)
        #expect(on(7).weekRange(started: 3) == 5...9)
        #expect(on(7).weekRange(started: 5) == 7...9)
        #expect(on(7).weekRange(started: 7) == 7...7, "in the light week the length is closed")
        #expect(AbFixtures.oneWeek().weekRange(started: 0) == 4...8, "a one-week block keeps its own rule")
    }

    @Test func aBegunRoundKeepsItsPhase() {
        var d = on(7)
        d.setWeeks(5, lightWeek: 5, started: 3)
        #expect(d.phaseCurve == ["MEV", "MEV", "MAV", "MAV", "Deload"])
        d.setWeeks(9, lightWeek: 9, started: 3)
        #expect(d.phaseCurve == ["MEV", "MEV", "MAV", "MAV", "MAV", "MAV", "MRV", "MRV", "Deload"])
    }

    // MARK: on and off

    @Test func weekBStartsAsWeekA() {
        let d = on(7)
        #expect(d.alternates && d.sameWeeks && d.onlyInB.isEmpty)
        #expect(d.indices(in: .a).count == 5 && d.indices(in: .b).count == 5)
        #expect(d.indices(in: .b).map { d.days[$0].title } == AbFixtures.weekA)
        #expect(d.workouts.map(\.title) == ["A edzés", "Kar 1", "B edzés", "Kar 2"], "Monday's and Friday's are one workout")
        #expect(d.workouts[0].days.count == 4)
        #expect(d.workouts.allSatisfy { UUID(uuidString: $0.id) != nil }, "the server takes uuids only")
        #expect(d.twin(of: 1).map { d.days[$0].weekday } == "Kedd")
    }

    @Test func switchingOffBringsHisPlanBack() {
        let before = AbFixtures.oneWeek()
        var d = before
        d.turnOnWeeks(length: 9)
        d.turnOffWeeks()
        #expect(d.changes(since: before).isEmpty)
        #expect(d.weeks == 8 && d.phaseCurve == before.phaseCurve)
    }

    @Test func aSavedBlockSwitchedOffGetsTheUsualClimb() {
        var d = AbFixtures.draft()
        #expect(d.weeksAfterOff == 7)
        d.turnOffWeeks()
        #expect(d.phaseCurve == ["MEV", "MAV", "MAV", "MAV", "MAV", "MRV", "Deload"])
        #expect(d.days.count == 5 && d.days.allSatisfy { $0.week == nil && $0.workoutKey == nil })
        var nine = AbFixtures.draft()
        nine.setWeeks(9, lightWeek: 9, started: 0)
        nine.turnOffWeeks()
        #expect(nine.weeks == 8 && nine.phaseCurve.count == 8)
    }

    /// In the Rutin's wizard the block was saved on the way: the Rutin still knows how long it was before.
    @Test func switchingOffCanGoBackToALengthHeHadBefore() {
        var d = AbFixtures.draft()
        d.turnOffWeeks(to: 8)
        #expect(d.weeks == 8)
        #expect(d.phaseCurve == ["MEV", "MAV", "MAV", "MAV", "MAV", "MAV", "MRV", "Deload"])
        let before = AbFixtures.oneWeek()
        var own = before
        own.turnOnWeeks(length: 9)
        own.turnOffWeeks(to: 8)
        #expect(own.phaseCurve == before.phaseCurve, "his own curve comes back when it is that long")
    }

    // MARK: one workout, many days

    @Test func aLoadedDayKeepsItsOwnRowIds() {
        let d = AbFixtures.draft()
        #expect(d.days[4].exercises.map(\.id) == [AbFixtures.rowId(4, 0), AbFixtures.rowId(4, 1)])
        #expect(d.days[4].exercises.map(\.rowKey) == d.days[0].exercises.map(\.rowKey), "Friday's rows are Monday's rows")
        let ids = d.days.flatMap(\.exercises).map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func anEditHoldsOnEveryDayOfTheWorkout() {
        let d = AbFixtures.edit({ $0.step(day: 4, exercise: 0, by: 2) }, on: AbFixtures.draft())
        #expect([0, 4, 7].map { sets(d, $0) } == [[5, 3], [5, 3], [5, 3]])
        #expect(sets(d, 2) == [3, 3], "the other workout stays")
        #expect(d.days[4].exercises[0].id == AbFixtures.rowId(4, 0), "Friday's row is still Friday's")
    }

    @Test func oneChangeOnTwoDaysCountsEachRowOnce() {
        let d = AbFixtures.edit({ d in
            d.step(day: 0, exercise: 0, by: 1)
            d.step(day: 4, exercise: 0, by: 1)
            d.step(day: 4, exercise: 1, by: -1)
        }, on: AbFixtures.draft())
        #expect([0, 4, 7].map { sets(d, $0) } == [[4, 2], [4, 2], [4, 2]])
    }

    @Test func aNewNameAndALineUpHoldOnEveryDayToo() {
        var d = AbFixtures.edit({ $0.renameDay(7, to: "Alsó") }, on: AbFixtures.draft())
        #expect([0, 4, 7].allSatisfy { d.days[$0].title == "Alsó" })
        d = AbFixtures.edit({ $0.remove(day: 7, at: 0) }, on: d)
        #expect([0, 4, 7].allSatisfy { d.days[$0].exercises.map(\.name) == ["Román felhúzás"] })
        d = AbFixtures.edit({ $0.add(day: 0, catalog: Self.curl, prescription: nil) }, on: d)
        #expect([0, 4, 7].allSatisfy { d.days[$0].exercises.map(\.name) == ["Román felhúzás", "Cable Curl"] })
        let ids = d.days.flatMap(\.exercises).map(\.id)
        #expect(Set(ids).count == ids.count, "a tap on a row finds that day's row")
        #expect(d.days[4].exercises[1].isNew)
    }

    static let curl = CatalogExercise(id: UUID(uuidString: "C0000000-0000-4000-8000-0000000000FF")!, slug: "x", name: "Cable Curl",
                                      muscle: "biceps", type: .isolation, stim: 0.5, fatigue: 0.3)

    @Test func aSeparateCopyStopsFollowing() {
        let start = AbFixtures.draft()
        var d = AbFixtures.edit({ $0.detach(4) }, on: start)
        #expect(d.days[4].title == "A edzés másolat" && d.days[0].title == "A edzés")
        #expect(d.days[4].exercises.map(\.name) == d.days[0].exercises.map(\.name))
        #expect(d.workout(at: 4)?.days == [4] && d.workout(at: 0)?.days == [0, 7])
        d = AbFixtures.edit({ $0.step(day: 4, exercise: 0, by: 1) }, on: d)
        #expect(sets(d, 4) == [4, 3] && sets(d, 0) == [3, 3])
        #expect(UUID(uuidString: d.days[4].workoutKey ?? "") != nil)
    }

    @Test func aCopyNameStaysWithinTheLimit() {
        let long = String(repeating: "x", count: 40)
        let d = AbFixtures.edit({ $0.detach(4) }, on: AbFixtures.edit({ $0.renameDay(0, to: long) }, on: AbFixtures.draft()))
        #expect(d.days[4].title.count <= BlockDraft.dayNameMax)
    }

    @Test func anotherWorkoutARestDayAndANewOne() {
        let start = AbFixtures.draft()
        var d = AbFixtures.edit({ $0.put(AbFixtures.key("Kar 1"), on: 0) }, on: start)
        #expect(d.days[0].title == "Kar 1" && d.days[0].exercises.map(\.name) == ["Ferde nyomás", "Kalapács"])
        #expect(d.workout(at: 0)?.days == [0, 1, 6] && d.workouts.first { $0.title == "A edzés" }?.days == [4, 7])
        d = AbFixtures.edit({ $0.rest(on: 0) }, on: d)
        #expect(d.days[0].exercises.isEmpty && d.days[0].workoutKey == nil && d.days[0].title == "Pihenőnap")
        d = AbFixtures.edit({ $0.add(day: 0, catalog: Self.curl, prescription: nil) }, on: d)
        #expect(d.days[0].title == "Új edzés" && d.workout(at: 0)?.days == [0], "an exercise on a rest day starts a workout")
        d = AbFixtures.edit({ $0.startNew(on: 1) }, on: d)
        #expect(d.days[1].exercises.isEmpty && d.days[1].workoutKey != nil && d.days[6].exercises.count == 2)
    }

    @Test func whatGoesWhenTheWeeksAreSwitchedOffIsNamed() {
        let d = AbFixtures.edit({ $0.detach(7) }, on: AbFixtures.draft())
        #expect(d.onlyInB == ["A edzés másolat"] && !d.sameWeeks)
    }

    // MARK: what is asked and carried over

    @Test func theEvaluatorGetsTheWholePlanAndTheWeek() {
        let r = AbFixtures.draft().evaluateRequest(week: .b)
        #expect(r.weekVariant == "B" && r.days.count == 10)
        #expect(r.days.map(\.weekVariant) == Array(repeating: "A", count: 5) + Array(repeating: "B", count: 5))
        #expect(r.days[0].workoutKey == AbFixtures.key("A edzés") && r.days[7].workoutKey == r.days[0].workoutKey)
        let one = AbFixtures.oneWeek().evaluateRequest(week: nil)
        #expect(one.weekVariant == nil && one.days.allSatisfy { $0.weekVariant == nil && $0.workoutKey == nil })
    }

    @Test func whatChangedIsNamedByWorkout() {
        let start = AbFixtures.draft()
        let step = AbFixtures.edit({ $0.step(day: 0, exercise: 0, by: 1) }, on: start).changes(since: start)
        #expect(step.days == [0, 4, 7] && step.moved.isEmpty && !step.weeks && !step.shape)
        let moved = AbFixtures.edit({ $0.put(AbFixtures.key("Kar 1"), on: 0) }, on: start).changes(since: start)
        #expect(moved.moved == [0] && !moved.weeks)
        #expect(on(7).changes(since: AbFixtures.oneWeek()).shape)
    }

    @Test func anUnsavedSwitchSurvivesAReRead() {
        let before = AbFixtures.oneWeek()
        var mine = before
        mine.turnOnWeeks(length: 7)
        mine = AbFixtures.edit({ $0.step(day: 6, exercise: 0, by: 1) }, on: mine)
        let after = mine.carryEdits(onto: before, original: before)
        #expect(after.days == mine.days && after.weeks == 7 && after.phaseCurve == mine.phaseCurve)
        #expect(mine.carryEdits(onto: AbFixtures.draft(), original: before).days == AbFixtures.draft().days, "the server took it")
    }

    @Test func anUnsavedMoveSurvivesAReRead() {
        let before = AbFixtures.draft()
        let mine = AbFixtures.edit({ $0.detach(4); $0.step(day: 4, exercise: 0, by: 1) }, on: before)
        let after = mine.carryEdits(onto: before, original: before)
        #expect(after.days[4].workoutKey == mine.days[4].workoutKey && after.days[4].title == "A edzés másolat")
        #expect(after.days[4].exercises[0].sets == 4 && after.days[0].exercises[0].sets == 3)
    }

    @Test func aCopyOnTheSameWeekdayIsNotMistakenForTheOtherWeeks() {
        // The save re-minted Wednesday B's row ids: it is found by weekday *and* week, never as Wednesday A.
        let before = AbFixtures.draft()
        let mine = AbFixtures.edit({ $0.remove(day: 7, at: 0) }, on: before)
        let reread = AbFixtures.blocksJSON().replacing("ab200000", with: "ab290000").replacing("ab300000", with: "ab390000")
        let after = mine.carryEdits(onto: BlockDraft(block: AbFixtures.block(reread), catalog: []), original: before)
        #expect(after.days[7].exercises.count == 1 && after.days[2].exercises.count == 2)
    }

    /// A day put on another workout has no row of its own there: the server would lose what it carries over by omission.
    @Test func aWholeDayCarriesWhatTheServerKnows() {
        let d = AbFixtures.oneWeek()
        let light = d.dayInput(d.days[0], forSave: true).exercises[0]
        #expect(light.overrides == nil && light.technique == nil && light.restSec == nil)
        let whole = d.dayInput(d.days[0], forSave: true, whole: true).exercises[0]
        #expect(whole.overrides == ["repRange"] && whole.technique == "drop" && whole.techniqueSource == "planner")
    }

    @Test func twoCopiesAndTwoNewWorkoutsAreToldApart() {
        var d = AbFixtures.edit({ $0.detach(4) }, on: AbFixtures.draft())
        d = AbFixtures.edit({ $0.detach(7) }, on: d)
        #expect(d.days[7].title == "A edzés másolat 2")
        d = AbFixtures.edit({ $0.startNew(on: 1) }, on: d)
        d = AbFixtures.edit({ $0.startNew(on: 3) }, on: d)
        #expect(d.days[1].title == "Új edzés" && d.days[3].title == "Új edzés 2")
    }

    // MARK: the small faults of the first release (mezo-r36n9.623)

    @Test func theLightWeekIsNobodysTurnAndAPastLetterDoesNotComeAgain() {
        // started 2026-11-16: 7 weeks, A B A B A B and the light one
        let second = AbFixtures.draft(today: "2026-11-25"), sixth = AbFixtures.draft(today: "2026-12-23"), light = AbFixtures.draft(today: "2026-12-30")
        #expect(AbFixtures.oneWeek().turn(of: .b) == .first)
        #expect(second.turn(of: .b) == .now && second.turn(of: .a) == .next)
        #expect(sixth.turn(of: .b) == .now && sixth.turn(of: .a) == .over, "only the light week is left, and it is not an A")
        #expect(light.turn(of: .a) == .over && light.turn(of: .b) == .over)
    }

    @Test func takingAnExerciseBackLeavesEveryDayItsOwnRow() throws {
        let start = AbFixtures.draft()
        var row: DraftExercise?
        var d = AbFixtures.edit({ row = $0.remove(day: 4, at: 0) }, on: start)
        #expect(d.days[0].exercises.count == 1 && d.days[7].exercises.count == 1)
        let back = try #require(row)
        d = AbFixtures.edit({ $0.insert(day: 4, back, at: 0) }, on: d)
        #expect([0, 4, 7].allSatisfy { d.days[$0].exercises.map(\.id) == start.days[$0].exercises.map(\.id) })
        #expect(d.changes(since: start).isEmpty)
    }

    @Test func aWorkoutPutBackOnItsDayFindsItsOwnRows() {
        let start = AbFixtures.draft()
        var d = AbFixtures.edit({ $0.rest(on: 4) }, on: start)
        d = AbFixtures.edit({ $0.put(AbFixtures.key("A edzés"), on: 4) }, on: d)
        #expect(d.days[4].exercises.map(\.id) == start.days[4].exercises.map(\.id))
        #expect(d.changes(since: start).isEmpty)
    }

    /// „Külön másolat", and then the workout itself put back: the day is what it was.
    @Test func aCopyTakenBackIsNoChange() {
        let start = AbFixtures.draft()
        var d = AbFixtures.edit({ $0.detach(4) }, on: start)
        d = AbFixtures.edit({ $0.put(AbFixtures.key("A edzés"), on: 4) }, on: d)
        #expect(d.days[4].exercises.map(\.id) == start.days[4].exercises.map(\.id))
        #expect(d.changes(since: start).isEmpty)
    }

    /// The other days' rows point at the workout's first day; when that one leaves, they are still the same rows.
    @Test func separatingTheFirstDaySendsOnlyThatDay() {
        let base = AbFixtures.draft()
        let d = AbFixtures.edit({ $0.detach(0) }, on: base)
        #expect(d.daySaves(since: base).saves.map(\.day) == [0])
        // a settings save in between re-reads the block: his edits move onto the fresh one
        let onFresh = d.carryEdits(onto: base, original: base)
        #expect(onFresh.changes(since: base).days.isEmpty && onFresh.daySaves(since: base).saves.map(\.day) == [0])
    }

    /// „Új edzés" that he never filled is a rest day, wherever it is sent or left.
    @Test func anEmptyNewWorkoutGoesOutAsARestDay() throws {
        let d = AbFixtures.edit({ $0.startNew(on: 1) }, on: AbFixtures.draft())
        let sent = d.planRequest().days[1]
        #expect(sent.type == BlockDraft.restTitle && sent.workoutKey == nil && sent.weekVariant == "A" && sent.exercises.isEmpty)
        var off = d
        off.turnOffWeeks()
        #expect(off.days[1].title == BlockDraft.restTitle)
    }
}
