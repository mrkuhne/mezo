import SwiftUI
import BoopCore
import BoopDesign

/// The Rutin wizard's moves (mezo-r36n9.317, Átépítés 28 `mezo-r36n9.421.44`): where he is, what
/// „Tovább" and „Vissza" do on each page, the programme-template step, the stale-programme guard and the one approve.
/// `PRVWizard` only draws it.
@MainActor @Observable final class RTWizardFlow {
    let model: RTModel
    let plan: PlanClient
    var index: Int
    /// What went wrong on the approve, programme or muscle step; shown above that step's button.
    var problem: String?
    /// The split he picked on the programme step; „Tovább" makes the template from it.
    var picked: WireCandidate?
    private(set) var working = false
    private(set) var builder: BlockBuilderModel
    private(set) var intake: NewBlockModel?
    /// The muscles' weight his programme was made with; what the step opened with when he made it before he left.
    private var madeWith: [String: String] = [:]
    private(set) var approved = false
    private(set) var built = false
    /// The Szokások release switch, read when a move needs it (a test pins it).
    @ObservationIgnored var lancaidOn: () -> Bool = { SzokasokFeature.enabled }

    /// `lancaidOn` pins the Szokások switch for every move (tests); nil reads the live release switch.
    init(model: RTModel, plan: PlanClient, startAt: Int? = nil, lancaidOn: Bool? = nil) {
        self.model = model; self.plan = plan
        if let lancaidOn { self.lancaidOn = { lancaidOn } }
        index = startAt ?? RutinStep.resume(index: model.draft.step, lancaidOn: lancaidOn ?? SzokasokFeature.enabled)
        builder = BlockBuilderModel(client: plan, source: model.draft.blockTemplateId.map { .template(id: $0) } ?? .running)
    }

    static let programmeOutdated = "Változott a heted vagy az edzésidő, ezért a programot újra kell választani."

    var page: RTPage { rtFlow[min(index, rtFlow.count - 1)] }

    /// A recap row's way back to its step.
    func go(_ step: RutinStep) { if let i = rtFlow.firstIndex(of: step) { index = i } }

    /// Every move lands here (the views call it from `onChange(of: index, initial: true)`).
    func indexChanged(from old: Int, to new: Int) {
        model.draft.step = RutinStep.resume(index: new)
        if rtFlow[min(old, rtFlow.count - 1)] == .eletmod, old != new { Task { await model.saveLifestyle() } }
        if [.mezo, .napok, .izmok].contains(page), !model.draft.blockFresh {
            // days, minutes or weeks changed since the programme was made: it no longer fits, choose again
            problem = Self.programmeOutdated
            index = rtFlow.firstIndex(of: .hangsuly) ?? new
        }
        syncIntake()
    }

    /// The muscle tiers and the programme choices ride the real new-block model, fed with what the wizard already knows.
    func syncIntake() {
        guard page == .hangsuly || page == .program else { return }
        if model.gymDays.isEmpty { model.suggestWeek() }
        let days = model.gymDays.keys.sorted()
        if intake == nil || intake?.days.count != days.count { intake = NewBlockModel(client: plan, seasonGymDays: days); madeWith = [:] }
        intake?.minutes = [45, 60, 75, 90][model.minutes]
        intake?.weeks = model.draft.programmeWeeks
    }

    func next(szokasok: HabitStore?) {
        if page == .jovahagy, model.draft.needsProgramme {
            // a Rutin talked through with Atlas arrives without a programme
            index = rtFlow.firstIndex(of: .hangsuly) ?? index
            return
        }
        if page == .jovahagy { approve(szokasok: szokasok); return }
        if page == .program { makeTemplate(); return }
        if page == .arany { model.commitStyle() }
        problem = nil
        if index < rtFlow.count - 1 { index += 1 }
        if page == .lancaid, !lancaidOn(), index < rtFlow.count - 1 { index += 1 }
    }

    /// The goal step's minus and plus.
    func stepWeeks(_ by: Int) { model.draft.stepWeeks(by) }

    /// The builder's „Váltott hetek" changed the block: the Rutin is as long as its block.
    func setWeeks(_ n: Int) { model.draft.setWeeks(n, alternates: builder.draft?.alternates == true) }

    /// A builder step opened: the block on the server says whether its weeks alternate, the Rutin how long it is.
    func syncBuilder() {
        guard builder.phase == .ready, let block = builder.draft else { return }
        builder.minutesTarget = RTModel.minuteSet[model.minutes]
        if block.alternates != model.draft.alternates { model.draft.setWeeks(block.weeks, alternates: block.alternates) }
        let n = model.draft.weeks
        if block.weeks != n { builder.draft?.setWeeks(n, lightWeek: n, started: block.alternates ? block.startedWeek : 0) }
    }

    /// The programme the step opens on: the one he picked, now or before he left the wizard, else the recommended one.
    func lead(_ candidates: [WireCandidate]) -> Int {
        candidates.firstIndex { $0.splitKey == picked?.splitKey } ?? candidates.firstIndex(where: isHis)
            ?? candidates.firstIndex { $0.recommended } ?? 0
    }

    private func isHis(_ candidate: WireCandidate) -> Bool {
        model.draft.blockTemplateId != nil && candidate.template.title == model.draft.blockName
    }

    /// The same programme for the same week and the same muscles is the block he already has: making it again would
    /// lose what he has shaped on it, his B week too.
    private func keeps(_ candidate: WireCandidate) -> Bool {
        let tiers = intake?.tiers.filter { $0.value != "grow" } ?? [:]
        return model.draft.blockFresh && isHis(candidate) && tiers == madeWith
    }

    func back() {
        if index > 0 { index -= 1 }
        if page == .lancaid, !lancaidOn(), index > 0 { index -= 1 }
    }

    /// Step 8 → 9: the picked programme becomes a template (nothing starts) and the builder opens on it.
    func makeTemplate() {
        guard let intake, let picked, !working else { return }
        problem = nil
        if keeps(picked) { index += 1; return }
        working = true
        let tiers = intake.tiers.filter { $0.value != "grow" }
        Task {
            defer { working = false }
            guard let id = await intake.createTemplate(picked) else {
                problem = intake.createError.map(evadErrorText) ?? "Nem sikerült elkészíteni a programot. Próbáld újra."
                return
            }
            if model.draft.blockTemplateId != id { builder = BlockBuilderModel(client: plan, source: .template(id: id)) }
            model.draft.pick(templateId: id, name: picked.template.title); madeWith = tiers
            index += 1
        }
    }

    /// „Jóváhagyom": the loader plays while the one server call runs; the finale only after both are done.
    func approve(szokasok: HabitStore?) {
        problem = nil; approved = false; built = false
        index = rtFlow.firstIndex(of: .epitem) ?? index
        let lancaid = lancaidOn()
            ? LancaidProposal.plan(choice: model.draft.lancaid, goal: model.draft.goal, existing: szokasok?.chains ?? [],
                                   resting: szokasok?.restingMetrics ?? []) : nil
        Task {
            if model.client == nil {          // a review launch: nothing to send
                approved = true
                #if DEBUG
                PlanPreviewTransport.walkStarted = true
                #endif
            }
            else {
                do throws(PlanFetchError) {
                    _ = try await model.approve(); approved = true
                    // the chains follow the Rutin, best effort: a failure leaves „Fejezd be a láncaid" on Ma
                    if let lancaid, let szokasok {
                        Task {
                            if await szokasok.applyLancaid(lancaid) { await SzokasReminders.refresh(szokasok, askPermission: true) }
                        }
                    }
                }
                catch {
                    problem = evadErrorText(error)
                    index = rtFlow.firstIndex(of: .jovahagy) ?? index
                    return
                }
            }
            finishIfReady()
        }
    }

    /// The loader has played its run.
    func loaderDone() { built = true; finishIfReady() }

    private func finishIfReady() {
        if approved, built, page == .epitem { index = rtFlow.firstIndex(of: .kesz) ?? index }
    }
}
