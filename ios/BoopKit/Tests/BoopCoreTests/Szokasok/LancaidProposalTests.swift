import Foundation
import Testing
@testable import BoopCore

private func hv(_ key: String, metric: String, derived: Bool = true) -> SzHabitView {
    SzHabitView(key: key, defId: "d-\(key)", title: key, position: 1, derived: derived, metric: metric, status: .pending,
                hint: nil, anchorKey: nil, anchorCopy: nil, celebration: nil, strengthPct: nil, timing: .now)
}
private func chain(_ daypart: String, _ habits: [SzHabitView]) -> SzChainView {
    SzChainView(key: daypart, chainId: "c", daypart: daypart, title: daypart, hue: daypart == "EVENING" ? .evening : .morning,
                isActive: true, habits: habits, streak: nil)
}

@Suite struct LancaidProposalTests {
    @Test func fogyasGetsBothCores() {
        let p = LancaidProposal.make(goal: .cut, existing: [])
        #expect(p.morning.map(\.metric) == ["weight_logged_today", "breakfast_protein"])
        #expect(p.evening.map(\.metric) == ["no_stim_after", "last_meal_before"])
        #expect(p.morning.allSatisfy(\.isNew) && p.evening.allSatisfy(\.isNew))
    }

    @Test func bulkDropsKitchenClosed() {
        #expect(!LancaidProposal.make(goal: .leanBulk, existing: []).evening.contains { $0.metric == "last_meal_before" })
        #expect(!LancaidProposal.make(goal: .bulk, existing: []).evening.contains { $0.metric == "last_meal_before" })
    }

    @Test func keepsExistingAddsMissing() {
        let morning = chain("MORNING", [hv("viz", metric: "manual", derived: false), hv("w", metric: "weight_logged_today")])
        let p = LancaidProposal.make(goal: .maintain, existing: [morning])
        #expect(p.morning.map(\.title) == ["viz", "w", "Fehérjés reggeli"])
        #expect(p.morning.map(\.isNew) == [false, false, true])
    }

    @Test func restingHabitsCountAsPresent() {
        let p = LancaidProposal.make(goal: .cut, existing: [], resting: ["no_stim_after"])
        #expect(!p.evening.contains { $0.metric == "no_stim_after" })
    }

    @Test func neverProposesWakeOrBedtime() {
        // owner 2026-12-11: waking and going to bed are not chain habits
        for goal in [RutinGoal.cut, .maintain, .leanBulk, .bulk] {
            let p = LancaidProposal.make(goal: goal, existing: [])
            #expect(!(p.morning + p.evening).contains { $0.metric == "sleep_wake_window" || $0.metric == "bedtime_next_day" })
        }
    }

    @Test func neverOverFive() {
        let full = chain("MORNING", (1...4).map { hv("m\($0)", metric: "manual", derived: false) })
        let p = LancaidProposal.make(goal: .cut, existing: [full])
        #expect(p.morning.count == 5)
        #expect(p.morning.filter(\.isNew).count == 1)
    }
}

@Suite struct KeptExperimentDraftTests {
    let chains = [chain("MORNING", [hv("ebred", metric: "sleep_wake_window"), hv("viz", metric: "manual", derived: false)]),
                  chain("EVENING", [hv("koff", metric: "no_stim_after")])]

    @Test func eveningKeywordsPickTheEveningChainAfterItsLastHabit() {
        let d = HabitDraft.kept(title: "Képernyő le 22:00 után", hints: ["Alvás minősége"], chains: chains)
        #expect(d.chainKey == "EVENING" && d.anchor == .habit("koff") && d.act == "Képernyő le 22:00 után" && d.step == 7)
        #expect(HabitDraft.kept(title: "Nincs koffein délután", hints: [], chains: chains).chainKey == "EVENING")
        #expect(HabitDraft.kept(title: "Korábbi vacsora", hints: [], chains: chains).chainKey == "EVENING")
    }

    @Test func otherwiseTheMorningChain() {
        let d = HabitDraft.kept(title: "10 perc séta reggeli után", hints: ["energia"], chains: chains)
        #expect(d.chainKey == "MORNING" && d.anchor == .habit("viz") && d.tick == .manual)
    }

    @Test func aKeptHabitComesWithACelebration() {
        // the kept wizard opens at step 7 and never shows the celebration step
        #expect(HabitDraft.kept(title: "Képernyő le", hints: [], chains: chains).celebration == HabitDraft.defaultCelebration)
        #expect(!HabitDraft.defaultCelebration.isEmpty)
    }

    @Test func noChainsStillGivesADraft() {
        let d = HabitDraft.kept(title: "Lefekvés előtt olvasás", hints: [], chains: [])
        #expect(d.chainKey == "EVENING")
        #expect(d.anchor == .moment("Fogat mostam"))              // opens on the vow, so it needs what it comes after
        #expect(HabitDraft.kept(title: "Reggeli séta", hints: [], chains: []).anchor == .moment("Felkeltem"))
    }
}
