import Testing
import Foundation
@testable import Boop
import BoopCore

/// Átépítés 28 (mezo-r36n9.421.44): the Porcelán Rutin wizard's chapters and words, and the moves both looks share.
@MainActor
struct PRVWizardTests {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = .current; return c }
    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d))! }

    // MARK: chapters and the chapter bar

    @Test func everyNumberedStepSitsInExactlyOneChapter() {
        for step in RutinStep.flow where step.step != nil {
            #expect(PRVChapter.allCases.filter { $0.pages.contains(step) }.count == 1, "\(step)")
        }
        #expect(PRVChapter.of(.intro) == nil && PRVChapter.of(.epitem) == nil && PRVChapter.of(.kesz) == nil)
    }

    @Test func theBarMarksTheChapterAndHowFarIntoItThePageIs() {
        let m = PRVLines.mark(.ismerlek, lancaidOn: true)
        #expect(m?.chapter == PRVChapter.rolad.rawValue && m?.chapters == 6 && m?.fraction == 1 && m?.name == "Rólad")
        #expect(PRVLines.mark(.edzes, lancaidOn: true)?.fraction == 1.0 / 8)
        #expect(PRVLines.mark(.intro, lancaidOn: true) == nil)
    }

    @Test func láncaidCountsInTheSleepChapterOnlyWhenOn() {
        #expect(PRVLines.mark(.alvas, lancaidOn: true)?.fraction == 2.0 / 3)
        #expect(PRVLines.mark(.alvas, lancaidOn: false)?.fraction == 1)
    }

    // MARK: words

    @Test func theRangeRunsFromTheFirstToTheLastDay() {
        #expect(PRVLines.range(start: date(2026, 12, 28), weeks: 8, calendar: cal) == "dec. 28. – febr. 21.")
    }

    @Test func theStartLineSaysTheWeekdayOrToday() {
        let d = RutinDraft()
        #expect(PRVLines.starts(d, start: date(2026, 12, 28), calendar: cal, today: date(2026, 12, 22)) == "Hétfőn indul, dec. 28.")
        #expect(PRVLines.starts(d, start: date(2026, 12, 22), calendar: cal, today: date(2026, 12, 22)) == "Ma indul")
        var running = RutinDraft(); running.seasonId = "s1"
        #expect(PRVLines.starts(running, start: date(2026, 12, 1), calendar: cal, today: date(2026, 12, 22)) == "Indult: dec. 1.")
    }

    @Test func theApproveButtonSaysWhatHappens() {
        var d = RutinDraft()
        #expect(PRVLines.approveTitle(d) == "Jóváhagyom — hétfőn indul" && PRVLines.approveShort(d) == "Jóváhagyom")
        d.startToday = true
        #expect(PRVLines.approveTitle(d) == "Jóváhagyom — ma indul")
        d.gymDays = [0: 1]
        #expect(PRVLines.approveTitle(d) == "Edzésprogramot választok" && PRVLines.approveShort(d) == "Programot választok")
        d.seasonId = "s1"
        #expect(PRVLines.approveTitle(d) == "Jóváhagyom a változást")
    }

    @Test func theWeekEnergyIsOneNumberOrTheRange() {
        #expect(PRVLines.kcalLine([2546.4, 2546.4]) == "\(piThousands(2546)) kcal naponta")
        #expect(PRVLines.kcalLine([2300, 2700]).hasSuffix("kcal naponta") && PRVLines.kcalLine([2300, 2700]).contains("–"))
        #expect(PRVLines.kcalLine([]) == "")
    }

    @Test func thePaceIsKilosWhenTheWeightIsKnown() {
        #expect(PRVLines.pace(0.5, weightKg: 84) == "0,42 kg")
        #expect(PRVLines.pace(0.5, weightKg: nil) == "0,5 %")
    }

    @Test func theLoaderSaysOnlyWhatIsReal() {
        let rows = PRVLines.building(blockName: nil, weeks: 6, recipes: 0)
        #expect(rows.first { $0.title == "Edzésblokk" }?.line == nil)
        #expect(rows.first { $0.title == "Heti menü" }?.line == nil)
        let full = PRVLines.building(blockName: "Felső / Alsó", weeks: 6, recipes: 4)
        #expect(full.first { $0.title == "Edzésblokk" }?.line == "Felső / Alsó, 6 hét")
        #expect(full.first { $0.title == "Heti menü" }?.line == "4 receptedből")
    }

    @Test func theFinaleListsOnlyWhatWasSet() {
        let l = PRVLines.finale(blockBuilt: false, startToday: false, recipes: false, sleep: "7 ó 30 p", supplements: false)
        #expect(l == ["Kalóriacél beállítva", "Alvásigény beállítva: 7 ó 30 p"])
    }

    // MARK: the shared moves (RTWizardFlow)

    private func flow(_ draft: RutinDraft = RutinDraft(), at step: RutinStep, lancaid: Bool) -> RTWizardFlow {
        let model = RTModel(draft: draft, client: nil, body: nil, weights: nil, store: nil)
        return RTWizardFlow(model: model, plan: PlanPreview.client, startAt: RutinStep.flow.firstIndex(of: step)!, lancaidOn: lancaid)
    }

    @Test func láncaidIsSkippedBothWaysWhenOff() {
        let f = flow(at: .alvas, lancaid: false)
        f.next(szokasok: nil)
        #expect(f.page == .jovahagy)
        f.back()
        #expect(f.page == .alvas)
    }

    @Test func láncaidIsAStepWhenOn() {
        let f = flow(at: .alvas, lancaid: true)
        f.next(szokasok: nil)
        #expect(f.page == .lancaid)
    }

    @Test func aReviewWithoutAProgrammeGoesToTheMuscles() {
        var d = RutinDraft(); d.gymDays = [0: 1, 2: 1, 4: 1]
        let f = flow(d, at: .jovahagy, lancaid: true)
        f.next(szokasok: nil)
        #expect(f.page == .hangsuly)
    }

    @Test func aReviewRowOpensItsStep() {
        let f = flow(at: .jovahagy, lancaid: true)
        f.go(.cel)
        #expect(f.page == .cel)
    }

    @Test func aStaleProgrammeBouncesBackToTheMusclesWithTheReason() {
        var d = RutinDraft(); d.gymDays = [0: 1, 2: 1, 4: 1]; d.blockTemplateId = "t1"; d.blockKey = "old"
        let f = flow(d, at: .program, lancaid: true)
        let mezo = RutinStep.flow.firstIndex(of: .mezo)!
        f.index = mezo
        f.indexChanged(from: mezo - 1, to: mezo)
        #expect(f.page == .hangsuly && f.problem?.contains("újra kell választani") == true)
    }

    @Test func backKeepsTheAnswers() {
        let f = flow(at: .cel, lancaid: true)
        f.model.draft.goal = .cut
        f.next(szokasok: nil)
        #expect(f.page == .eletmod)
        f.back()
        #expect(f.page == .cel && f.model.draft.goal == .cut)
    }

    @Test func aSavedDraftResumesWhereHeLeftIt() {
        var d = RutinDraft(); d.step = RutinStep.flow.firstIndex(of: .sport)!
        let f = RTWizardFlow(model: RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil), plan: PlanPreview.client, lancaidOn: true)
        #expect(f.page == .sport)
    }

    @Test func aReviewLaunchApprovesWithoutSendingAndShowsTheLoader() async {
        let f = flow(at: .jovahagy, lancaid: false)
        f.next(szokasok: nil)
        #expect(f.page == .epitem)
        try? await Task.sleep(for: .milliseconds(50))
        f.loaderDone()
        #expect(f.page == .kesz && f.problem == nil)
    }
}
