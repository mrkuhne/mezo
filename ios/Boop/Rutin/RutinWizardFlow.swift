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

    var page: RTPage { rtFlow[min(index, rtFlow.count - 1)] }

    /// A recap row's way back to its step.
    func go(_ step: RutinStep) { if let i = rtFlow.firstIndex(of: step) { index = i } }

    /// Every move lands here (the views call it from `onChange(of: index, initial: true)`).
    func indexChanged(from old: Int, to new: Int) {
        model.draft.step = RutinStep.resume(index: new)
        if rtFlow[min(old, rtFlow.count - 1)] == .eletmod, old != new { Task { await model.saveLifestyle() } }
        if [.mezo, .napok, .izmok].contains(page), !model.draft.blockFresh {
            // days, minutes or weeks changed since the programme was made: it no longer fits, choose again
            problem = "Változott a heted vagy az edzésidő, ezért a programot újra kell választani."
            index = rtFlow.firstIndex(of: .hangsuly) ?? new
        }
        syncIntake()
    }

    /// The muscle tiers and the programme choices ride the real new-block model, fed with what the wizard already knows.
    func syncIntake() {
        guard page == .hangsuly || page == .program else { return }
        if model.gymDays.isEmpty { model.suggestWeek() }
        let days = model.gymDays.keys.sorted()
        if intake == nil || intake?.days.count != days.count { intake = NewBlockModel(client: plan, seasonGymDays: days) }
        intake?.minutes = [45, 60, 75, 90][model.minutes]
        // The A–B switch changes the length, not the programme: with the old length the same pick is still the same block
        // (another length would make a new one, without his B week).
        if !alternates { intake?.weeks = Int(model.weeks) }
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

    var alternates: Bool { model.draft.blockTemplateId != nil && builder.draft?.alternates == true }

    /// The Cél step's minus and plus: a block with alternating weeks grows by a round and stays the same block.
    func stepWeeks(_ by: Int) {
        let n = Int(model.weeks) + (alternates ? 2 * by : by)
        guard (alternates ? 5...9 : 4...8).contains(n) else { return }
        if alternates { setWeeks(n) } else { model.weeks = Double(n) }
    }

    /// The alternating weeks run in full rounds, so turning them on may change the length; the programme stays his.
    func setWeeks(_ n: Int) {
        let fresh = model.draft.blockKey == model.draft.blockInputs
        model.weeks = Double(n)
        if fresh { model.draft.blockKey = model.draft.blockInputs }
    }

    func back() {
        if index > 0 { index -= 1 }
        if page == .lancaid, !lancaidOn(), index > 0 { index -= 1 }
    }

    /// Step 8 → 9: the picked programme becomes a template (nothing starts) and the builder opens on it.
    func makeTemplate() {
        guard let intake, let picked, !working else { return }
        working = true; problem = nil
        Task {
            defer { working = false }
            guard let id = await intake.createTemplate(picked) else {
                problem = intake.createError.map(evadErrorText) ?? "Nem sikerült elkészíteni a programot. Próbáld újra."
                return
            }
            if model.draft.blockTemplateId != id, alternates { model.weeks = Double(intake.weeks) }   // the new one has one kind of week
            if model.draft.blockTemplateId != id { builder = BlockBuilderModel(client: plan, source: .template(id: id)) }
            model.draft.blockTemplateId = id
            model.draft.blockName = picked.template.title
            model.draft.blockKey = model.draft.blockInputs
            index += 1
            #if DEBUG
            let lap = UserDefaults.standard.integer(forKey: "rutinLap")   // review stills: on to a later step
            if lap > index { index = lap }
            #endif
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
