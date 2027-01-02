import Testing
import SwiftUI
@testable import Boop
import BoopCore
import BoopDesign

/// Átépítés 28 (mezo-r36n9.421.44): the Porcelán Rutin wizard's chapters and words, and its moves.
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
        let tuesday = date(2026, 12, 22)
        #expect(PRVLines.approveTitle(d, today: tuesday) == "Jóváhagyom — hétfőn indul" && PRVLines.approveShort(d) == "Jóváhagyom")
        d.startToday = true
        #expect(PRVLines.approveTitle(d, today: tuesday) == "Jóváhagyom — ma indul")
        d.gymDays = [0: 1]
        #expect(PRVLines.approveTitle(d, today: tuesday) == "Edzésprogramot választok" && PRVLines.approveShort(d) == "Programot választok")
        d.seasonId = "s1"
        #expect(PRVLines.approveTitle(d, today: tuesday) == "Jóváhagyom a változást")
    }

    /// Two alternating weeks start on a Monday, whatever the chat's draft asked for (mezo-r36n9.593).
    @Test func anAlternatingBlockNeverSaysItStartsTodayOnATuesday() {
        var d = RutinDraft(); d.gymDays = [0: 1]; d.blockTemplateId = "t1"; d.blockKey = d.blockInputs; d.startToday = true
        d.setWeeks(7, alternates: true)
        let tuesday = date(2026, 12, 22), start = d.startDate(today: tuesday, calendar: cal)
        #expect(PRVLines.approveTitle(d, today: tuesday) == "Jóváhagyom — hétfőn indul")
        #expect(PRVLines.starts(d, start: start, calendar: cal, today: tuesday) == "Hétfőn indul, dec. 28.")
        #expect(PRVLines.finaleText(d, start: start, today: tuesday) == "Hétfőn indulunk, dec. 28. Addig minden marad a régiben.")
        #expect(PRVLines.finaleText(d, start: start, today: start) == "Ma indulunk.")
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

    /// The running Rutin gets a new block with two alternating weeks: that one waits for Monday, the running one goes on.
    @Test func aChangeThatBringsAnAlternatingBlockSaysItWaitsForMonday() {
        var d = RutinDraft(); d.seasonId = "s1"; d.gymDays = [0: 1]; d.blockTemplateId = "t1"; d.blockKey = d.blockInputs
        d.fixedStart = "2026-12-07"
        let tuesday = date(2026, 12, 22), monday = date(2026, 12, 28), start = date(2026, 12, 7)
        #expect(PRVLines.approveMeans(d, today: tuesday) == "Jóváhagyás után a változás azonnal él.")
        d.setWeeks(7, alternates: true)
        #expect(PRVLines.approveMeans(d, today: tuesday) == "Jóváhagyás után a változás azonnal él. Az új edzésblokkod hétfőn indul, addig a mostani tart.")
        #expect(PRVLines.finaleText(d, start: start, today: tuesday) == "A változás él. Az új edzésblokkod hétfőn indul, addig a mostani tart.")
        #expect(PRVLines.approveMeans(d, today: monday) == "Jóváhagyás után a változás azonnal él.", "on a Monday it starts at once")
        #expect(PRVLines.finaleText(d, start: start, today: monday) == "A változás él: a mai naptól ezzel számolok.")
        d.blockTemplateId = nil
        #expect(PRVLines.approveMeans(d, today: tuesday) == "Jóváhagyás után a változás azonnal él.", "the running block stays")
    }

    // MARK: the moves (`RutinWizardFlow.swift`)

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

    // MARK: two alternating weeks (mezo-r36n9.593)

    private var picked: RutinDraft {
        var d = RutinDraft(); d.gymDays = [0: 1, 1: 1, 2: 1, 3: 1, 4: 1]; d.blockTemplateId = "t1"; d.blockKey = d.blockInputs
        return d
    }

    @Test func theProgrammeStepKeepsAskingWithTheLengthFromBeforeTheSwitch() {
        let f = flow(picked, at: .mezo, lancaid: true)
        f.model.draft.setWeeks(7, alternates: true)
        let i = RutinStep.flow.firstIndex(of: .program)!
        f.index = i
        f.indexChanged(from: i + 1, to: i)
        #expect(f.intake?.weeks == 8)
        #expect(Int(f.model.weeks) == 7)
    }

    @Test func theLengthStepsByARoundAndDoesNotAskForAnotherProgramme() {
        let f = flow(picked, at: .cel, lancaid: true)
        f.model.draft.setWeeks(7, alternates: true)
        f.stepWeeks(1)
        #expect(Int(f.model.weeks) == 9)
        let mezo = RutinStep.flow.firstIndex(of: .mezo)!
        f.index = mezo
        f.indexChanged(from: mezo - 1, to: mezo)
        #expect(f.page == .mezo && f.problem == nil)
    }

    /// A flow whose template is really stored, on a server of its own.
    private func stored(_ draft: RutinDraft, at step: RutinStep) async throws -> RTWizardFlow {
        let plan = PlanClient(raw: RawJSONClient(transport: PlanPreviewTransport(), baseURL: URL(string: "https://preview.invalid")!, token: { "t" }))
        var d = draft
        let week = try JSONEncoder().encode(try #require(try await plan.runningBlock()))
        d.blockTemplateId = try await plan.createTemplate(WireTemplate(json: JSONDecoder().decode(WireJSON.self, from: week)))
        return RTWizardFlow(model: RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil), plan: plan,
                            startAt: RutinStep.flow.firstIndex(of: step)!, lancaidOn: true)
    }

    @Test func theBuilderOpensAsLongAsTheRutinAndKeepsTheRounds() async throws {
        let f = try await stored(picked, at: .mezo)
        await f.builder.load()
        #expect(f.builder.phase == .ready)
        var block = try #require(f.builder.draft)
        block.turnOnWeeks(length: 7)
        f.builder.draft = block
        f.setWeeks(7)
        #expect(f.model.draft.alternates && Int(f.model.weeks) == 7)
        f.stepWeeks(1)
        f.syncBuilder()
        #expect(f.builder.draft?.weeks == 9)
        #expect(f.builder.draft?.phaseCurve == ["MEV", "MEV", "MAV", "MAV", "MAV", "MAV", "MRV", "MRV", "Deload"])
    }

    /// He left before the block was saved: the stored one has one kind of week, and the wizard goes by that.
    @Test func theWizardForgetsASwitchThatWasNeverSaved() async throws {
        var d = picked
        d.setWeeks(7, alternates: true)
        let f = try await stored(d, at: .mezo)
        await f.builder.load()
        f.syncBuilder()
        #expect(!f.model.draft.alternates)
        #expect(f.builder.draft?.weeks == Int(f.model.weeks))
        #expect(f.model.draft.blockFresh)
    }

    /// He closed the wizard and came back: the programme step opens on his own programme, and „Tovább" keeps the block he
    /// has already shaped, with its B week.
    @Test func comingBackKeepsHisProgrammeAndItsBWeek() async throws {
        let f = try await resumed()
        let list = try await offered(f)
        let at = f.lead(list)
        #expect(list[at].template.title == f.model.draft.blockName && !list[at].recommended)
        f.picked = list[at]
        let id = f.model.draft.blockTemplateId
        f.makeTemplate()
        try await settled(f)
        #expect(f.page == .mezo)
        #expect(f.model.draft.blockTemplateId == id)
        #expect(f.model.draft.alternates && Int(f.model.weeks) == 7)
    }

    /// A muscle he weighs differently now asks for another programme, also when he had one.
    @Test func anotherWeightOnAMuscleMakesANewProgramme() async throws {
        let f = try await resumed()
        let list = try await offered(f)
        f.picked = list[f.lead(list)]
        let id = f.model.draft.blockTemplateId
        f.intake?.tiers = ["chest": "maintain"]
        f.makeTemplate()
        try await settled(f)
        #expect(f.model.draft.blockTemplateId != id)
        #expect(!f.model.draft.alternates && Int(f.model.weeks) == 8)
    }

    /// Another programme is another block.
    @Test func anotherProgrammeMakesANewBlock() async throws {
        let f = try await resumed()
        let list = try await offered(f)
        f.picked = try #require(list.first { $0.template.title != f.model.draft.blockName })
        let id = f.model.draft.blockTemplateId
        f.makeTemplate()
        try await settled(f)
        #expect(f.model.draft.blockTemplateId != id && f.model.draft.blockName == f.picked?.template.title)
    }

    /// A draft he left with two alternating weeks, opened again on the programme step; its programme is not the
    /// recommended one.
    private func resumed() async throws -> RTWizardFlow {
        let probe = flow(picked, at: .program, lancaid: true)
        probe.syncIntake()
        let other = try #require(try await offered(probe).first { !$0.recommended })
        var d = picked
        d.pick(templateId: "t1", name: other.template.title)
        d.setWeeks(7, alternates: true)
        let f = flow(d, at: .program, lancaid: true)
        f.syncIntake()
        return f
    }

    private func offered(_ f: RTWizardFlow) async throws -> [WireCandidate] {
        let intake = try #require(f.intake)
        await intake.refresh()
        guard case .candidates(let c) = intake.phase else { Issue.record("no programmes: \(intake.phase)"); return [] }
        return c.candidates
    }

    private func settled(_ f: RTWizardFlow) async throws {
        for _ in 0..<100 where f.working || f.page == .program { try await Task.sleep(for: .milliseconds(20)) }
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

    /// Approving an empty „Nem" would take every sport out of his week (mezo-r36n9.640).
    @Test func aNewRutinOpensWithTheSportsHeHas() async {
        let week = [SportSlot(dayOfWeek: 1, time: "18:00", durationMin: 120, kind: "match", location: "Csarnok")]
        func model(_ d: RutinDraft) -> RTModel {
            RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil, schedule: { week })
        }
        let new = model(RutinDraft())
        await new.takeSports()
        #expect(new.sportOn && new.draft.sportSlots.first?.location == "Csarnok" && new.draft.sportSlots.first?.kind == "match")
        var said = RutinDraft(); said.step = RutinStep.flow.firstIndex(of: .het)!
        let later = model(said)
        await later.takeSports()
        #expect(!later.sportOn, "he said no: it stays no")
    }

    @Test func yesWithoutASportHoldsTheStep() {
        var d = RutinDraft(); d.sportOn = true
        let m = RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil)
        #expect(m.blocked(on: .sport) != nil)
        m.draft.replaceSport(SportPlan(sport: "running", days: [SportPlanDay(dayOfWeek: 2, time: "06:30", durationMin: 45)]))
        #expect(m.blocked(on: .sport) == nil && m.sportName == "Futás")
        m.sportOn = false
        #expect(m.blocked(on: .sport) == nil)
    }

    @Test func aReviewLaunchApprovesWithoutSendingAndShowsTheLoader() async {
        let f = flow(at: .jovahagy, lancaid: false)
        f.next(szokasok: nil)
        #expect(f.page == .epitem)
        try? await Task.sleep(for: .milliseconds(50))
        f.loaderDone()
        #expect(f.page == .kesz && f.problem == nil)
    }

    // MARK: Étel, Alvás, Láncok (Átépítés 28b, mezo-r36n9.421.47)

    @Test func everyPageOfTheFlowIsRebuilt() {
        #expect(PRVChapter.etel.pages.count == 9 && PRVChapter.alvas.pages == [.alvasKoz, .alvas, .lancaid])
    }

    @Test func theSplitIsCarbsProteinFatAndAddsUpToOne() {
        let s = PRVLines.split(p: 160, c: 250, f: 70)
        #expect(abs(s.c + s.p + s.f - 1) < 0.0001 && s.c > s.p && abs(s.f - 630.0 / 2270) < 0.0001)
    }

    @Test func aStyleWarnsOnlyWhenItMatters() {
        #expect(PRVLines.styleWarning("balanced", picked: true, tight: false, intenseSport: true) == nil)
        #expect(PRVLines.styleWarning("balanced", picked: false, tight: true, intenseSport: false) == nil)
        #expect(PRVLines.styleWarning("keto", picked: false, tight: false, intenseSport: true)?.contains("üzemanyag") == true)
        #expect(PRVLines.styleWarning("keto", picked: true, tight: true, intenseSport: true)?.contains("szűkös a keto") == true)
    }

    @Test func theMenuDaySaysHowItStands() {
        #expect(PRVLines.menuWord(kcal: 0, target: 2400, open: 2).text == "2 hely még üres")
        #expect(PRVLines.menuWord(kcal: 2300, target: 2400, open: 0) == ("kijön a nap", true))
        #expect(PRVLines.menuWord(kcal: 1500, target: 2400, open: 0).text == "kevesebb a célnál")
        #expect(PRVLines.menuWord(kcal: 3000, target: 2400, open: 0).text == "több a célnál")
    }

    @Test func theFillNeverPromisesMoreThanItAsksFor() {
        #expect(PRVLines.fillCount([(1, 0), (2, 1), (3, 0), (4, 0)]) == 6)
        #expect(PRVLines.fillCount([(1, 1)]) == 1)
        #expect(PRVLines.fillCount([]) == 0)
    }

    @Test func theSleepLineSaysRegeneracio() {
        #expect(PRVLines.sleepWhy(diff: -30, sessions: 5).contains("Regeneráció") && !PRVLines.sleepWhy(diff: -30, sessions: 5).contains("Forma"))
        #expect(PRVLines.sleepWhy(diff: 0, sessions: 5).contains("heti 5 alkalom"))
        #expect(!PRVLines.sleepWhy(diff: 0, sessions: 0).contains("heti"))
        #expect(PRVLines.hours(468) == "7\u{00A0}ó 48\u{00A0}p" && PRVLines.hours(480) == "8\u{00A0}ó")
    }

    @Test func aStepOfTheClockGoesRoundMidnight() {
        #expect(PRVLines.clock(0, moved: -15) == 1425 && PRVLines.clock(1430, moved: 15) == 5 && PRVLines.clock(-90, moved: 0) == 1350)
    }

    @Test func aBigDoseIsSplitOverTheMeals() {
        let creatine = RutinSupplementKind.all.first { $0.key == "creatine" }!, caffeine = RutinSupplementKind.all.first { $0.key == "caffeine" }!
        let d = PRVLines.doses(creatine, amount: 10, meals: ["Reggeli", "Ebéd", "Vacsora"])
        #expect(d.map(\.amount) == ["5 g", "5 g"] && d.map(\.at) == ["reggelihez", "ebédhez"])
        #expect(PRVLines.doses(caffeine, amount: 200, meals: ["Reggeli"]).map(\.at) == ["edzés előtt"])
        #expect(PRVLines.doses(caffeine, amount: 400, meals: ["Reggeli", "Ebéd"]).map(\.at) == ["edzés előtt", "2. adag"])
        #expect(PRVLines.withMeal("Reggeli 2") == "2. reggelihez")
        #expect(PRVLines.shown("Reggeli 2") == "2. reggeli")
        #expect(PRVLines.shown("Ebéd") == "Ebéd")
    }

    @Test func aDayShowsOnlyHisOwnTimes() {
        let sport = (start: 1140, minutes: 90, name: "Röplabda")
        let gym = PRVLines.moments(.gym, wake: 390, bed: 15, meals: [420, 780, 1230], session: (1050, 1110), sport: sport)
        #expect(gym.map(\.name) == ["Ébredés", "Reggeli", "Ebéd", "Edzés", "Vacsora", "Lefekvés"])
        let rest = PRVLines.moments(.rest, wake: 390, bed: 1350, meals: [420, 780, 1230], session: (1050, 1110), sport: sport)
        #expect(!rest.contains { $0.kind == .training || $0.kind == .sport })
        #expect(PRVLines.moments(.sport, wake: 390, bed: 1350, meals: [420], session: nil, sport: sport).contains { $0.name == "Röplabda" && $0.at == 1140 })
    }

    @Test func hisDayFollowsTheWakingAndWhatTheDayHolds() {
        var draft = RutinDraft(); draft.gymDays = [0: 1]; draft.sportOn = true; draft.sportSlots = [EvadSportSlot(dayOfWeek: 2, time: "19:00", durationMin: 90, sport: "volleyball")]
        let m = RTModel(draft: draft, client: nil, body: nil, weights: nil, store: nil)
        m.meals = 4
        for _ in 0..<10 { m.stepWake(15) }
        for type in PRVDayType.allCases {
            let l = PRVLines.moments(type, wake: m.wake, bed: m.bed, meals: m.meals(on: type), session: m.session.first,
                                     sport: (m.draft.sportStart, m.draft.sportMinutes, "Röplabda"))
            #expect(l.first?.kind == .wake && l.last?.kind == .bed, "no meal before waking or after bed")
            #expect(l.filter { $0.kind == .meal }.count == 4)
        }
        let busy = m.draft.sportStart..<(m.draft.sportStart + m.draft.sportMinutes)
        #expect(!m.meals(on: .sport).contains { busy.contains($0) })
    }

    @Test func theLibraryIsLoadingUnreachedOrEmptyNeverMixedUp() async {
        let m = RTModel(draft: RutinDraft(), client: nil, body: nil, weights: nil, store: nil)
        #expect(m.recipesLoading && !m.recipesUnreached)
        await m.loadFood()
        #expect(!m.recipesLoading && !m.recipesUnreached)
    }

    @Test func aRecipeWithoutCaloriesIsNotSpokenAsZero() {
        #expect(PRVRecipeValues.spoken(Macros(kcal: 0, p: 0, c: 0, f: 0)) == "még nincs kalóriája")
    }

    @Test func aNewHabitLeftOutReallyStaysOutOfThePlan() {
        let p = LancaidProposal.make(goal: .cut, existing: [])
        let first = p.morning[0]
        let edited = RTModel.lancaidToggled(first, choice: nil, proposal: p)
        let plan = LancaidProposal.plan(choice: edited, goal: .cut, existing: [])
        #expect(plan?.morning.contains(first) == false && plan?.evening == p.evening)
        #expect(RTModel.lancaidToggled(first, choice: edited, proposal: p) == .accept)
        #expect(LancaidProposal.plan(choice: .accept, goal: .cut, existing: [])?.morning == p.morning)
    }

    @Test func thePantryOfAReviewLaunchIsNotEmpty() async throws {
        let model = RTModel(draft: RutinDraft(), client: nil, body: nil, weights: nil, store: nil)
        #expect(try await model.pantryNames().count == 8)
    }

    /// At the largest text the problem line pushed the step's own head off the small phone (mezo-r36n9.624): the foot may
    /// take two fifths of an iPhone SE at most.
    @Test func theFootLeavesRoomForTheStepAtTheLargestText() {
        let foot = PCStepFoot("Programot választok", problem: RTWizardFlow.programmeOutdated) {}
            .frame(width: 335).environment(\.dynamicTypeSize, .accessibility5)
        let height = UIHostingController(rootView: foot).sizeThatFits(in: CGSize(width: 335, height: 2000)).height
        #expect(height > 54 && height < 667 * 2 / 5, "\(height)")
    }
}
