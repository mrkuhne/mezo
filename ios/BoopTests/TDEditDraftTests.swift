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
