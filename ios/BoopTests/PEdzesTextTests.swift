import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Porcelán Edzés page's words (A5 sync, `mezo-r36n9.421.3`): parity with today's tab. Invented values only.
@Suite struct PEdzesTextTests {
    private func day(_ kind: EdzesFulToday.Kind, title: String = "Felsőtest A", line: String?,
                     primary: EdzesFulToday.Primary = .none, takeTodayLabel: String? = nil) -> EdzesFulToday {
        EdzesFulToday(kind: kind, label: "ma", title: title, line: line, primary: primary, canPickOtherDay: true,
                      canTakeToday: takeTodayLabel != nil, takeTodayLabel: takeTodayLabel)
    }

    @Test func atlasWorkoutKeepsItsLineInAtlasName() {
        let t = day(.workout, title: "Gyors láb", line: "Boop rakta össze, a(z) Felsőtest A helyett", primary: .start,
                    takeTodayLabel: "Inkább a tervezettet csinálom")
        #expect(PEdzesText.line(t) == "Atlas rakta össze, a(z) Felsőtest A helyett")
        #expect(PEdzesText.takeToday(t) == "Inkább a tervezettet csinálom")
        #expect(PEdzesText.atlas("boop · mára") == "Atlas · mára")
    }

    @Test func plannedCaughtUpAndDoneWorkoutsHaveNoLine() {
        #expect(PEdzesText.line(day(.workout, line: nil, primary: .start)) == nil)
        #expect(PEdzesText.line(day(.potlas, line: "Kedd helyett", primary: .start)) == nil)
        #expect(PEdzesText.line(day(.done, line: "Megvolt")) == nil)
        #expect(PEdzesText.line(day(.loading, line: "Betöltöm a mai edzésedet.")) == nil)
    }

    @Test func theCatchUpLinkKeepsItsUsualWords() {
        #expect(PEdzesText.takeToday(day(.potlas, line: nil, primary: .start)) == "Mégis a mai napot csinálom")
    }

    @Test func otherDaysSayWhatHappened() {
        #expect(PEdzesText.line(day(.past, title: "Láb", line: "Kimaradt")) == "Kimaradt")
        #expect(PEdzesText.line(day(.future, title: "Láb", line: "17:30 · 60 perc")) == "17:30 · 60 perc")
        #expect(PEdzesText.line(day(.sport, title: "Röplabda", line: "Megvolt")) == "Megvolt")
        #expect(PEdzesText.line(day(.rest, title: "Pihenőnap", line: "Holnap: Láb · 17:30")) == "Holnap: Láb · 17:30")
    }

    @Test func aPlannedWorkoutWithALineStaysQuiet() {
        // only Atlas's workout (it carries the back link's own words) shows its line
        #expect(PEdzesText.line(day(.workout, line: "17:30-kor a teremben", primary: .start)) == nil)
    }

    @Test func aRestDayLineThatRepeatsTheTitleGoes() {
        // the builder's own sentences, not the set itself: a reworded sentence fails here
        let past = EdzesFulBuild.otherDay("2026-12-08", today: "2026-12-10", overview: nil, gymDone: [])
        let week = SportOverview(weekStart: "2026-12-07", weekEnd: "2026-12-13", today: "2026-12-10", days: [])
        let pastRest = EdzesFulBuild.otherDay("2026-12-08", today: "2026-12-10", overview: week, gymDone: [])
        let futureRest = EdzesFulBuild.otherDay("2026-12-11", today: "2026-12-10", overview: week, gymDone: [])
        #expect(pastRest.title == "Pihenőnap" && futureRest.title == "Pihenőnap")
        #expect(PEdzesText.line(pastRest) == nil && PEdzesText.line(futureRest) == nil)
        // another week's day keeps its pointer line (its title is the date, not „Pihenőnap")
        #expect(PEdzesText.line(past) == "Ennek a napnak az edzéseit a Napló mutatja.")
        #expect(PEdzesText.line(day(.rest, title: "Pihenőnap", line: "A mezociklusod szerint ma nincs edzés.")) == nil)
        #expect(PEdzesText.line(day(.unreachable, title: "Most nem érem el",
                                    line: "A mai edzéstervedet most nem érem el. Ha visszajön a net, itt lesz."))
                == "A mai edzéstervedet most nem érem el. Ha visszajön a net, itt lesz.")
        #expect(PEdzesText.line(day(.none, title: "Ma nincs edzés", line: "Nincs futó mezociklusod, ami mára edzést tervezne."))
                == "Nincs futó mezociklusod, ami mára edzést tervezne.")
    }

    @Test func otherDayButtonSaysWhatItDoes() {
        #expect(PEdzesText.otherDay(day(.workout, line: nil, primary: .start)) == "Másik nap")
        #expect(PEdzesText.otherDay(day(.rest, title: "Pihenőnap", line: nil)) == "Másik napot csinálok ma")
    }

    @Test func weekRowNamesMarkToday() {
        let today = EdzesFulDay(date: "2026-12-10", letter: "Cs", number: "10", gym: .planned, sport: .rest,
                                isToday: true, isSelected: true, accessibility: "")
        let tuesday = EdzesFulDay(date: "2026-12-08", letter: "K", number: "8", gym: .done, sport: .done,
                                  isToday: false, isSelected: false, accessibility: "")
        #expect(PEdzesText.weekRowName(today) == "Ma · 10.")
        #expect(PEdzesText.weekRowName(tuesday) == "Kedd · 8.")
    }
}
