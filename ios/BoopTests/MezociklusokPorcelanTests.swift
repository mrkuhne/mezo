import SwiftUI
import Testing
import BoopDesign
@testable import BoopCore
@testable import Boop

/// The words and doors of the rebuilt block pages (mezo-r36n9.421.60).
@MainActor
struct MezociklusokPorcelanTests {
    private let phases = ["Alap", "Építés", "Építés", "Csúcs", "Pihenőhét"]

    private func card(_ kind: MezoCard.Kind, week: Int = 2, weeks: Int = 5, days: [MezoDayPeek] = [], start: String? = nil,
                      pausedWeek: Int? = nil, phases: [String]? = nil, title: String = "Minta") -> MezoCard {
        MezoCard(id: "c", kind: kind, title: title, dateText: "", split: nil, weeks: weeks, currentWeek: week,
                 loads: [0.5, 0.7, 0.7, 1, 0.3], phases: phases ?? self.phases, heat: [:], runCount: 0, hasReport: false,
                 adherence: nil, templateId: nil, blockId: nil, days: days, startDate: start, pausedWeek: pausedWeek)
    }

    private let day = { (n: String, c: Int) in MezoDayPeek(name: n, focus: "", exerciseCount: c) }

    private func date(_ iso: String) throws -> Date { try Date(iso + "T12:00:00Z", strategy: .iso8601) }

    @Test func standingSaysWhereTheBlockIs() throws {
        let today = try date("2026-12-23")
        #expect(PMcWords.standing(.running(card(.running)), today: today) == "A 2. hétben jársz az 5-ből.")
        #expect(PMcWords.standing(.running(card(.running, week: 1)), today: today) == "Az 1. hétben jársz az 5-ből.")
        #expect(PMcWords.standing(.paused(card(.paused, pausedWeek: 3), days: 0), today: today)
                == "Ma állítottad meg, a 3. hétnél. Ott folytatod, ahol abbahagytad.")
        #expect(PMcWords.standing(.paused(card(.paused, pausedWeek: 3), days: 16), today: today).contains("a 3. hétnél"))
        #expect(PMcWords.standing(.plannedOnly(card(.planned, start: "2026-12-23")), today: today) == "Ma indul.")
        #expect(PMcWords.standing(.plannedOnly(card(.planned, start: "2027-01-05")), today: today).hasPrefix("13 nap múlva indul: "))
    }

    @Test func weekTitleKnowsPastNowAndLight() {
        let run = card(.running)
        #expect(PMcWords.weekTitle(run, 1, now: 2) == "1. hét, kész")
        #expect(PMcWords.weekTitle(run, 2, now: 2) == "2. hét, most")
        #expect(PMcWords.weekTitle(run, 3, now: 2) == "3. hét")
        #expect(PMcWords.weekTitle(run, 5, now: 2) == "5. hét, könnyítő")
        #expect(PMcWords.weekTitle(run, 5, now: 5) == "5. hét, most, könnyítő")
        #expect(PMcWords.weekTitle(card(.paused), 3, now: 3) == "3. hét, itt állt meg")
        #expect(PMcWords.weekTitle(card(.planned), 1, now: 0) == "1. hét")
    }

    @Test func weekLineCountsOnlyTrainingDays() {
        let c = card(.running, days: [day("Hét", 6), day("Kedd", 4), day("Sze", 0), day("Csü", 2)])
        #expect(PMcWords.weekLine(c, 1) == "Alapozó hét. 3 edzés, 12 gyakorlat: hétfő, kedd és csütörtök.")
        #expect(PMcWords.weekLine(c, 5).hasPrefix("Harminc százalékkal kevesebb terhelés"))
        // no phase curve and no days: nothing is made up
        #expect(PMcWords.weekLine(card(.running, phases: []), 1) == "")
    }

    /// Two alternating weeks begin on a Monday: he reads which one, and that his running block goes on until then.
    @Test func aStartThatWaitsNamesItsMonday() {
        let run = card(.running)
        #expect(PMcWords.startTitle(card(.template), .today) == "Indítás")
        #expect(PMcWords.startTitle(card(.planned), .today) == "Indítás ma")
        #expect(PMcWords.startTitle(card(.template), .monday("2027-01-04")) == "Indítás hétfőtől")
        #expect(PMcWords.startMessage(.today, running: nil) == "Ma indul, az 1. héttől.")
        #expect(PMcWords.startMessage(.today, running: run) == "A most futó „Minta” lezárul, és megmarad a lezártak között.")
        #expect(PMcWords.startMessage(.monday("2027-01-04"), running: nil) == "Jan. 4-én, hétfőn indul, mert a váltott hetek hétfőn kezdődnek.")
        #expect(PMcWords.startMessage(.monday("2027-01-04"), running: run)
                == "Jan. 4-én, hétfőn indul, mert a váltott hetek hétfőn kezdődnek. A most futó „Minta” addig tart.")
        #expect(PMcWords.startMessage(.monday("2027-01-04"), running: card(.paused))
                == "Jan. 4-én, hétfőn indul, mert a váltott hetek hétfőn kezdődnek. Amíg a „Minta” szünetel, nem indul el magától.")
        #expect(PMcWords.waits(card(.planned), .monday("2027-01-11")) == "Jan. 11-én, hétfőn indul magától.")
        #expect(PMcWords.waits(card(.planned), .today) == nil)
        #expect(PMcWords.waits(card(.template), .monday("2027-01-11")) == nil)
    }

    /// A paused block holds a waiting one back (the server starts it only when nothing is running or paused): no promise.
    @Test func aBlockWaitingBehindAPausedOneDoesNotPromiseToStart() {
        #expect(PMcWords.waits(card(.planned), .monday("2027-01-11"), running: card(.paused))
                == "Jan. 11-én, hétfőn indulna, de amíg a „Minta” szünetel, nem indul el magától.")
        #expect(PMcWords.waits(card(.planned), .monday("2027-01-11"), running: card(.running)) == "Jan. 11-én, hétfőn indul magától.")
    }

    /// The line stays on the page while the block scrolls under it: at the largest text it may take a third of an iPhone SE.
    @Test func theWaitingLineLeavesRoomForTheBlockAtTheLargestText() {
        let line = PMcWords.waits(card(.planned), .monday("2027-01-11"), running: card(.paused, title: "Egész test és kar")) ?? ""
        let note = PMcFootNote(text: line).frame(width: 335).environment(\.dynamicTypeSize, .accessibility5)
        let height = UIHostingController(rootView: note).sizeThatFits(in: CGSize(width: 335, height: 2000)).height
        #expect(height > 44 && height < 667 / 3, "\(height)")
    }

    /// What the head shows on the smallest iPhone at the largest text, beside the back button and `buttons` more: the
    /// whole title, or its short form; nil = cut with „…".
    private func shown(_ title: String, _ short: String?, buttons: Int) -> String? {
        let room = 375 - 2 * (PC.margin - 4) - CGFloat(buttons + 1) * 44 - CGFloat(buttons + 2) * 10
        func width(_ text: String, _ font: Font) -> CGFloat {
            UIHostingController(rootView: Text(text).font(font).lineLimit(1).fixedSize().environment(\.dynamicTypeSize, .accessibility2))
                .sizeThatFits(in: CGSize(width: 2000, height: 2000)).width
        }
        guard let short else { return width(title, PCFont.group) * 0.7 <= room ? title : nil }
        if min(width(title, PCFont.group), width(title, PCFont.bodyStrong)) <= room { return title }
        return width(short, PCFont.group) <= room ? short : nil
    }

    @Test(arguments: [MezoCard.Kind.running, .paused, .planned, .closed, .template])
    func aBlocksPageNamesItselfWithoutACutWordAtTheLargestText(_ kind: MezoCard.Kind) {
        #expect(shown(PMc.name(kind), PMc.shortName(kind), buttons: 1) != nil, "\(PMc.name(kind))")
    }

    @Test(arguments: [("Mezociklusaim", nil, 1), ("Zárójelentés", nil, 0), ("A hét javaslata", nil, 0),
                      ("Egyedi edzés", nil, 0), ("Aznapi mozgás", "Mozgás", 2)] as [(String, String?, Int)])
    func theOtherPagesUnderTheSameHeadHaveNoCutTitle(_ title: String, _ short: String?, _ buttons: Int) {
        #expect(shown(title, short, buttons: buttons) != nil)
    }

    @Test func aPlanOfTwoWeeksSaysBothCounts() {
        #expect(PMcWords.size(card(.template, days: [day("Hét", 5), day("Kedd", 6), day("Sze", 0)])) == "5\u{00A0}hét, hetente 2\u{00A0}edzés, alkalmanként 6\u{00A0}gyakorlat.")
        var two = card(.template, weeks: 7, days: [day("Hét", 5), day("Kedd", 5)])
        two.weekDays = [.a: two.days, .b: [day("Hét", 7), day("Kedd", 7)]]
        #expect(PMcWords.size(two) == "7\u{00A0}hét, váltott hetekkel, hetente 2\u{00A0}edzés, alkalmanként 6\u{00A0}gyakorlat.", "both weeks' days count")
        two.weekDays[.b] = [day("Hét", 8), day("Kedd", 0)]
        #expect(PMcWords.size(two) == "7\u{00A0}hét, váltott hetekkel, az\u{00A0}A\u{00A0}héten 2, a\u{00A0}B\u{00A0}héten 1\u{00A0}edzés, alkalmanként 6\u{00A0}gyakorlat.")
    }

    @Test func changesReadAsWholeValues() {
        #expect(PMcChange(.sets(from: 2, to: 3)).to == "3 sorozat")
        #expect(PMcChange(.weight(from: 62.5, to: 65)).from == "62,5 kg")
        #expect(PMcChange(.reps(from: 11, to: 12)).to == "12 ismétlés")
        // a kind this build does not know still says that it is a change
        #expect(PMcChange(.other(from: 2, to: 3)).to == "3 (változás)")
    }

    @Test func everyMuscleHasAScene() {
        let known: Set = ["hat", "vall", "mell", "kar", "lab", "far"]
        for muscle in WeekReview.bodyOrder { #expect(known.contains(PMc.scene(muscle)), "\(muscle)") }
        #expect(PMc.scene("back") == "hat")
        #expect(PMc.scene("something-new") == "torzs")
    }

    /// A paused block and the same block running again share an id: the resume must still ask for the week's proposal.
    @Test func aResumeReadsTheWeeksProposalAgain() {
        #expect(PMcWords.reviewKey(.running(card(.running))) == "c")
        #expect(PMcWords.reviewKey(.paused(card(.paused), days: 3)) == nil)
        #expect(PMcWords.reviewKey(.plannedOnly(card(.planned))) == nil)
        #expect(PMcWords.reviewKey(.empty) == nil)
    }

    private func report(_ adherence: String) throws -> WireReport {
        try JSONDecoder().decode(WireReport.self, from: Data(#"{"mesocycleId":"c","adherence":\#(adherence)}"#.utf8))
    }

    /// A six week block closed in its second week did not finish all six; without a report the bars claim nothing.
    @Test func aClosedRunCountsOnlyTheWeeksItFinished() throws {
        #expect(PMcWords.now(card(.closed), report: try report(#"{"completedWeeks":2,"plannedWeeks":5}"#)) == 3)
        #expect(PMcWords.now(card(.closed), report: try report(#"{"completedWeeks":9}"#)) == 6)
        #expect(PMcWords.now(card(.closed), report: nil) == 0)
        #expect(PMcWords.now(card(.paused, pausedWeek: 3), report: nil) == 3)
    }

    @Test func theResultSaysOnlyWhatIsKnown() throws {
        let whole = try #require(try report(#"{"plannedSessions":17,"completedSessions":15,"plannedWeeks":6,"completedWeeks":6}"#).adherence)
        #expect(PMcWords.result(whole) == ["15 edzés kész a 17-ből", "6 hét a 6-ból"])
        let half = try #require(try report(#"{"completedSessions":15}"#).adherence)
        #expect(PMcWords.result(half).isEmpty)
        #expect(PMcWords.runs(0) == "még nem futott")
        #expect(PMcWords.runs(3) == "3 alkalommal futott")
    }
}
