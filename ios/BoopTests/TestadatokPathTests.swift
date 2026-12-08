import Foundation
import Testing
import BoopCore
@testable import Boop

/// The guided setup's route, the one-time nudge and reading the tempo back from a season draft (`mezo-r36n9.288.29`).
struct TestadatokPathTests {
    @Test func fullPathHasEightStepsAndTartasSkipsTempo() {
        #expect(TDWizardPath(first: 1, maintain: false).steps == [1, 2, 3, 4, 5, 6, 7, 8])
        let keep = TDWizardPath(first: 1, maintain: true)
        #expect(keep.steps == [1, 2, 3, 4, 5, 7, 8])
        #expect(keep.next(after: 5) == 7)
        #expect(keep.back(from: 7) == 5)
        #expect(keep.position(of: 7) == (index: 6, count: 7))
    }

    @Test func afterOnboardingThePathStartsAtStepFourAndNeverGoesBackBeforeIt() {
        let path = TDWizardPath(first: 4, maintain: false)
        #expect(path.steps == [4, 5, 6, 7, 8])
        #expect(path.back(from: 4) == nil)
        #expect(path.next(after: 8) == nil)
        #expect(path.position(of: 4) == (index: 1, count: 5))
    }

    @Test func tempoAfterSwitchingToTartasLandsOnTheNextStep() {
        let keep = TDWizardPath(first: 1, maintain: true)
        #expect(keep.landing(6) == 7)
        #expect(keep.landing(3) == 3)
    }

    @Test func nudgeShowsOnceForAMissingGoalOrActivity() {
        let full = TDProfile(sex: "M", heightCm: 180, birthDate: "1990-01-01", activityLevel: "MIXED")
        let noActivity = TDProfile(sex: "M", heightCm: 180, birthDate: "1990-01-01")
        #expect(TDNudge.shouldShow(profile: full, hasGoal: false, loaded: true, offline: false, done: false))
        #expect(TDNudge.shouldShow(profile: noActivity, hasGoal: true, loaded: true, offline: false, done: false))
        #expect(!TDNudge.shouldShow(profile: full, hasGoal: true, loaded: true, offline: false, done: false))
        #expect(!TDNudge.shouldShow(profile: full, hasGoal: false, loaded: true, offline: false, done: true))
        #expect(!TDNudge.shouldShow(profile: full, hasGoal: false, loaded: false, offline: false, done: false))
        #expect(!TDNudge.shouldShow(profile: full, hasGoal: false, loaded: true, offline: true, done: false))
        #expect(!TDNudge.shouldShow(profile: full, hasGoal: false, seasonKnown: false, loaded: true, offline: false, done: false),
                "a failed season read is not 'no goal'")
        #expect(TDNudge.shouldShow(profile: noActivity, hasGoal: false, seasonKnown: false, loaded: true, offline: false, done: false))
        #expect(!TDNudge.shouldShow(profile: nil, hasGoal: false, loaded: true, offline: false, done: false))
    }

    @Test func nudgeKeyIsPerAccount() {
        let a = UUID(), b = UUID()
        #expect(TDNudge.key(a) != TDNudge.key(b))
        #expect(TDNudge.key(a).hasPrefix("testadatok.nudge.done."))
    }

    @Test func tempoIsReadBackFromTheDraftRate() {
        func draft(_ t: String, _ r: Double?) -> EvadDraft {
            EvadDraft(title: "x", trajectory: t, ratePctPerWeek: r, startDate: "2026-12-07", weeks: 12, gymDays: [])
        }
        #expect(tdTempo(of: draft("cut", 0.5)) == .kozepes)
        #expect(tdTempo(of: draft("cut", 0.75)) == .gyors)
        #expect(tdTempo(of: draft("bulk", 0.1)) == .kimelet)
        #expect(tdTempo(of: draft("cut", 0.6)) == nil)
        #expect(tdTempo(of: draft("maintain", nil)) == nil)
    }
}
