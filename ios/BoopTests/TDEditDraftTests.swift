import Foundation
import Testing
import BoopCore
@testable import Boop

/// The body-value editors' shared start and save (`mezo-r36n9.421.31`): both looks' sheets go through `TDEditDraft`.
struct TDEditDraftTests {
    @Test func startsFromTheSavedProfile() {
        let p = TDProfile(sex: "F", heightCm: 168.4, birthDate: "1988-05-17", bodyFatPct: 24.3, activityLevel: "PHYSICAL")
        let d = TDEditDraft(profile: p, healthFat: 30, editor: .height)
        #expect(d.male == false)
        #expect(d.height == 168)
        #expect(d.fat == 24.3)
        #expect(d.fatOn)
        #expect(d.activity == .physical)
        #expect(tdDayString(d.birth) == "1988-05-17")
    }

    @Test func emptyProfileUsesTheDefaultsAndAHealthBodyFat() {
        let d = TDEditDraft(profile: nil, healthFat: 21.7, editor: .bodyFat)
        #expect(d.male)
        #expect(d.height == 175)
        #expect(d.fat == 21.7)
        #expect(d.fatOn)            // the body-fat editor always opens switched on
        #expect(d.activity == .mixed)
        #expect(tdDayString(d.birth) == "1990-01-01")
        #expect(TDEditDraft(profile: TDProfile(), healthFat: nil, editor: .sex).fatOn == false)
    }

    @Test func eachEditorSavesOnlyItsOwnValue() {
        var d = TDEditDraft()
        d.male = false; d.height = 181; d.fat = 17.46; d.activity = .desk
        d.birth = tdDate("1979-11-03")!
        #expect(d.edit(for: .sex) == TDProfileEdit(sex: "F"))
        #expect(d.edit(for: .height) == TDProfileEdit(heightCm: 181))
        #expect(d.edit(for: .birth) == TDProfileEdit(birthDate: "1979-11-03"))
        #expect(d.edit(for: .bodyFat) == TDProfileEdit(bodyFatPct: 17.5))   // one decimal, as before
        #expect(d.edit(for: .activity) == TDProfileEdit(activityLevel: "DESK"))
        #expect(d.edit(for: .anchor) == TDProfileEdit())
        d.fatOn = false
        #expect(d.edit(for: .bodyFat) == TDProfileEdit(clearBodyFat: true))
    }
}

/// The empty Testadatok hero says what is missing in one sentence (#292 check 6).
struct PTDMissingSentenceTests {
    @Test func oneMissingValue() {
        #expect(ptdMissingSentence([.height]) == "A számoláshoz még kell a magasságod.")
    }

    @Test func severalMissingValuesEndWithAnd() {
        #expect(ptdMissingSentence([.sex, .height, .birthDate, .activity, .goal])
                == "A számoláshoz még kell a nemed, a magasságod, a születési dátumod, az életmódod és a célod.")
    }
}

/// The goal card's one sentence (owner, 2026-12-21: „mi a saját, mi a 0,4 mi a febr 1.").
struct PTDGoalSentenceTests {
    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    @Test func saysWhereHeIsThePaceAndTheDate() {
        #expect(ptdGoalSentence(now: 84.1, target: 82, losing: true, kgPerWeek: -0.4, targetDate: day(2027, 2, 1), today: day(2026, 12, 21))
                == "Most 84,1 kg, még 2,1 kg fogyás van hátra. Heti 0,4 kg-mal február 1. körül éred el.")
    }

    @Test func aFinerPaceKeepsTwoDigitsAndAFarDateItsYear() {
        #expect(ptdGoalSentence(now: 70, target: 75, losing: false, kgPerWeek: 0.25, targetDate: day(2027, 12, 1), today: day(2026, 12, 21))
                == "Most 70,0 kg, még 5,0 kg gyarapodás van hátra. Heti 0,25 kg-mal 2027. december 1. körül éred el.")
    }

    @Test func withoutDateOrWeight() {
        #expect(ptdGoalSentence(now: nil, target: 82, losing: true, kgPerWeek: -0.5, targetDate: nil) == "Heti 0,5 kg-mal haladsz.")
        #expect(ptdGoalSentence(now: 82.02, target: 82, losing: true, kgPerWeek: -0.5, targetDate: nil) == "Elérted a célsúlyodat.")
    }

    @Test func pastTheTargetInItsDirectionIsReached() {
        #expect(ptdGoalSentence(now: 81, target: 82, losing: true, kgPerWeek: -0.4, targetDate: nil) == "Elérted a célsúlyodat.")
        #expect(ptdGoalSentence(now: 76, target: 75, losing: false, kgPerWeek: 0.25, targetDate: nil) == "Elérted a célsúlyodat.")
    }
}
