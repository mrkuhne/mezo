import BoopCore
import BoopDesign
import BoopShared
import Foundation
import Testing
@testable import Boop

/// The widgets and the workout card in Atlas · Porcelán (rebuild row 31, `mezo-r36n9.421.77`): what picks the hue, the
/// icon and the scene, and the words and buttons both looks of the card share.
struct PWidgetTests {
    typealias State = WorkoutActivityAttributes.ContentState
    let now = Date(timeIntervalSince1970: 1_795_089_600)

    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    var today: String { WidgetDay.dayString(now, cal) }

    /// The day's next thing, as the widget derives it: a plan row of that hue, or an open reminder.
    func thing(hue: Int, reminder: Bool = false) throws -> WidgetThing {
        let at = now.addingTimeInterval(600)
        let snap = WidgetSnapshot(
            writtenAt: now, day: today, hasPlan: true,
            items: reminder ? [] : [.init(at: at, title: "Valami", hue: hue)],
            reminders: reminder ? [.init(key: "r", day: today, at: at, title: "Valami", done: false, supplement: false)] : [])
        return try #require(WidgetDay.make(snap, at: now, calendar: cal).next)
    }

    func state(_ phase: State.Phase, rest: TimeInterval? = nil, kg: Double? = 80, reps: Int? = 8, canLog: Bool = true) -> State {
        State(phase: phase, exercise: "Fekvenyomás", setIndex: 3, setCount: 4, done: 7, total: 16, targetKg: kg, targetReps: reps,
              restEndsAt: rest.map { now.addingTimeInterval($0) }, restTotal: rest == nil ? nil : 90, canLogHere: canLog)
    }

    // MARK: the kind of a thing

    @Test func aPlanRowTakesItsKindFromTheSnapshotsHueNumber() throws {
        #expect(PWKind(try thing(hue: 3)) == .meal)
        #expect(PWKind(try thing(hue: 2)) == .gym)
        #expect(PWKind(try thing(hue: 1)) == .bed)
        #expect(PWKind(try thing(hue: 4)) == .evening)
        #expect(PWKind(try thing(hue: 0)) == .other)
        #expect(PWKind(try thing(hue: 9)) == .other)
    }

    @Test func aReminderIsABellAndASupplementAPill() throws {
        #expect(PWKind(try thing(hue: 0, reminder: true)) == .reminder)
        #expect(PWKind(try thing(hue: 0, reminder: true), supplement: true) == .pills)
        // a plan row is never a supplement, whatever the caller says
        #expect(PWKind(try thing(hue: 3), supplement: true) == .meal)
    }

    @Test func everyKindHasAnAreaHueAnIconAndAScene() {
        #expect(PWKind.meal.hue == .food && PWKind.pills.hue == .food)
        #expect(PWKind.gym.hue == .load)
        #expect(PWKind.bed.hue == .lavender)
        for k in [PWKind.evening, .reminder, .other, .done, .closed] { #expect(k.hue == .recovery) }
        #expect(PWKind.gym.icon == "edzes" && PWKind.meal.icon == "etel" && PWKind.reminder.icon == "bell")
        #expect(PWKind.done.scene == "piheno" && PWKind.closed.scene == "reggel" && PWKind.gym.scene == "suly")
    }

    @Test func theDaysKindIsItsNextThingOrItsState() throws {
        let pill = WidgetSnapshot.ReminderRow(key: "a", day: today, at: now.addingTimeInterval(300), title: "Magnézium", done: false, supplement: true)
        let snap = WidgetSnapshot(writtenAt: now, day: today, hasPlan: true,
                                  items: [.init(at: now.addingTimeInterval(900), title: "Ebéd", hue: 3)], reminders: [pill])
        let day = WidgetDay.make(snap, at: now, calendar: cal)
        #expect(PWKind(day) == .pills)            // the open supplement reminder comes first
        #expect(day.isSupplement(try #require(day.next)))
        let later = WidgetDay.make(snap, at: now.addingTimeInterval(86_400 * 2), calendar: cal)
        #expect(PWKind(later) == .closed)         // not today's plan
        #expect(PWKind(WidgetDay.make(nil, at: now, calendar: cal)) == .closed)   // signed out
        let empty = WidgetSnapshot(writtenAt: now, day: today, hasPlan: true, items: [], reminders: [])
        #expect(PWKind(WidgetDay.make(empty, at: now, calendar: cal)) == .done)
    }

    @Test func threeRemindersAtMostOpenOnesFirstInClockOrder() {
        func row(_ k: String, _ m: Double, done: Bool) -> WidgetSnapshot.ReminderRow {
            .init(key: k, day: today, at: now.addingTimeInterval(m * 60), title: k, done: done, supplement: false)
        }
        let snap = WidgetSnapshot(writtenAt: now, day: today, hasPlan: true, items: [],
                                  reminders: [row("a", -30, done: true), row("b", -20, done: true), row("c", 10, done: false), row("d", 20, done: false)])
        #expect(WidgetDay.make(snap, at: now, calendar: cal).shownReminders.map(\.key) == ["a", "c", "d"])
    }

    // MARK: the card's words and buttons

    @Test func theSublineFollowsThePhase() {
        #expect(state(.set).subline(stale: false) == "3. sorozat a 4-ből")
        #expect(state(.rest, rest: 60).subline(stale: false) == "Következik: 3. sorozat a 4-ből")
        #expect(state(.rest, rest: -5).subline(stale: true) == "3. sorozat a 4-ből")
        #expect(state(.technique).subline(stale: false) == "Technikás sorozat — az Atlasban folytatod")
        #expect(state(.debrief).subline(stale: false) == "Három gyors kérdés az Atlasban")
    }

    @Test func theTargetIsWeightTimesRepsOrRepsAlone() {
        #expect(state(.set).target == "80 kg × 8")
        #expect(state(.set, kg: 82.5).target == "82,5 kg × 8")
        #expect(state(.rest, rest: 30, kg: nil).target == "8 ism.")
        #expect(state(.technique).target == nil)
        #expect(state(.debrief).target == nil)
        #expect(state(.set, reps: nil).target == nil)
    }

    @Test func theButtonsFollowTheState() {
        #expect(state(.rest, rest: 60).buttons(stale: false) == .rest)
        #expect(state(.technique, rest: 40).buttons(stale: false) == .next)
        #expect(state(.technique).buttons(stale: false) == .none)
        #expect(state(.set).buttons(stale: false) == .log("80 kg × 8"))
        #expect(state(.rest, rest: -5).buttons(stale: true) == .log("80 kg × 8"))     // the rest ran out
        #expect(state(.set, canLog: false).buttons(stale: false) == .none)            // a technique set's steps need the player
        #expect(state(.debrief).buttons(stale: false) == .none)
    }

    @Test func theProgressIsSpokenInWords() {
        #expect(state(.set).progressSpoken == "Edzés, 7 sorozat kész a 16-ból")
    }

    // MARK: the look flag

    @Test func aStateWithoutTheFlagIsTheShippingCard() throws {
        // what a card written before this change (or by the builder alone) carries
        var s = state(.set)
        #expect(s.porcelan == nil)
        let old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as? [String: Any]
        #expect(old?["porcelan"] == nil)
        #expect(try JSONDecoder().decode(State.self, from: JSONEncoder().encode(s)).porcelan == nil)
        s.porcelan = true
        #expect(try JSONDecoder().decode(State.self, from: JSONEncoder().encode(s)).porcelan == true)
    }

    @MainActor @Test func theBuilderNeverSetsTheLookItself() throws {
        // the look is the controller's line: the builder's state stays what it was before this change
        let set = PrescribedSet(kind: .working, targetKg: 80, targetReps: 8, targetRIR: 2)
        let e = PlannedExercise(id: UUID(), name: "Fekvenyomás", muscle: "chest", type: .compound, sets: [set, set],
                                warmupCount: 0, workingCount: 2, repMin: 6, repMax: 10, targetRIR: 2, anchorKg: 80)
        let session = WorkoutSession(TodayWorkout(exercises: [e]), startedAt: now)
        let st = try #require(WorkoutActivityState.state(session, now: now))
        #expect(st.porcelan == nil)
    }
}
