import Foundation
import Testing
@testable import BoopCore

func szDef(_ key: String, chain: String, pos: Int, metric: String = "manual", mode: String = "MANUAL",
           anchor: String? = nil, active: Bool = true) -> SzDef {
    SzDef(id: "id-\(key)", habitKey: key, chainKey: chain, position: pos, title: key, mode: mode, metric: metric,
          anchorHabitKey: anchor, isActive: active)
}

func szCatalog() -> SzCatalog {
    SzCatalog(chains: [
        SzChainDef(id: "c-day", chainKey: "napkozben", title: "Napközben", daypart: "DAY", position: 1,
                   defs: [szDef("viz", chain: "napkozben", pos: 0)]),
        SzChainDef(id: "c-eve", chainKey: "esti", title: "Esti lánc", daypart: "EVENING", position: 2, defs: [
            szDef("lefekves", chain: "esti", pos: 3, metric: "bedtime_next_day", mode: "DERIVED"),
            szDef("koffein", chain: "esti", pos: 0, metric: "no_stim_after", mode: "DERIVED"),
            szDef("kepernyo", chain: "esti", pos: 1),
            szDef("regi", chain: "esti", pos: 2, active: false),
        ]),
        SzChainDef(id: "c-mor", chainKey: "reggeli", title: "Reggeli lánc", daypart: "MORNING", position: 0, defs: [
            szDef("feny", chain: "reggeli", pos: 1),
            szDef("ebredes", chain: "reggeli", pos: 0, metric: "sleep_wake_window", mode: "DERIVED"),
            szDef("reggeli", chain: "reggeli", pos: 3),
            szDef("viztolt", chain: "reggeli", pos: 2, anchor: "reggeli"),
        ]),
    ])
}

struct HabitChainsTests {
    @Test func buildDropsDayChainAndOrdersByPosition() {
        let chains = HabitChains.build(catalog: szCatalog(), day: nil, streaks: [])
        #expect(chains.map(\.key) == ["reggeli", "esti"])
        #expect(chains[0].habits.map(\.key) == ["ebredes", "feny", "viztolt", "reggeli"])
        #expect(chains[1].habits.map(\.key) == ["koffein", "kepernyo", "lefekves"])  // the rested one is gone
        #expect(chains[0].hue == .morning && chains[1].hue == .evening)
    }

    @Test func nextSkipsEndOfDay() {
        let esti = HabitChains.build(catalog: szCatalog(), day: nil, streaks: [])[1]
        #expect(esti.habits.first { $0.key == "koffein" }?.timing == .endOfDay)
        #expect(esti.habits.first { $0.key == "lefekves" }?.timing == .nextMorning)
        #expect(HabitChains.next(in: esti)?.key == "kepernyo")
        // with the manual one done, nothing blocks: the chain says „este dől el" instead of a habit
        let day = SzDay(date: "2026-12-11", habits: [SzHabit(id: "x", key: "kepernyo", chain: "esti", position: 1,
                                                              title: "k", mode: "MANUAL", status: .done)])
        let after = HabitChains.build(catalog: szCatalog(), day: day, streaks: [])[1]
        #expect(HabitChains.next(in: after) == nil)
        #expect(after.done == 1 && after.total == 3 && !after.isComplete)
    }

    @Test func nextFollowsAnchorAfterTick() {
        let reggeli = HabitChains.build(catalog: szCatalog(), day: nil, streaks: [])[0]
        #expect(HabitChains.next(in: reggeli)?.key == "ebredes")
        #expect(HabitChains.next(in: reggeli, after: "reggeli")?.key == "viztolt")
    }

    @Test func overCapFlagsSixHabits() {
        let defs = (0..<6).map { szDef("h\($0)", chain: "reggeli", pos: $0) }
        let cat = SzCatalog(chains: [SzChainDef(id: "c", chainKey: "reggeli", title: "R", daypart: "MORNING",
                                                position: 0, defs: defs)])
        #expect(HabitChains.build(catalog: cat, day: nil, streaks: [])[0].overCap)
        #expect(!HabitChains.build(catalog: szCatalog(), day: nil, streaks: [])[0].overCap)
    }

    @Test func activeSwitchesToEveningAtReminderTime() {
        let chains = HabitChains.build(catalog: szCatalog(), day: nil, streaks: [])
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Budapest")!
        let morning = cal.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 9))!
        let evening = cal.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 22, minute: 31))!
        let from = DateComponents(hour: 22, minute: 30)
        #expect(HabitChains.active(chains, now: morning, eveningFrom: from, calendar: cal)?.key == "reggeli")
        #expect(HabitChains.active(chains, now: evening, eveningFrom: from, calendar: cal)?.key == "esti")
    }
}

struct HabitWireTests {
    @Test func wireDecodesLeniently() throws {
        let json = """
        {"date":"2026-12-11","habits":[
          {"id":"a","key":"feny","chain":"reggeli","position":1,"title":"Reggeli napfény","mode":"MANUAL","status":"weird"},
          {"key":"viz"},
          {"title":"no key — dropped"}
        ]}
        """
        let day = try JSONDecoder().decode(SzDay.self, from: Data(json.utf8))
        #expect(day.habits.map(\.key) == ["feny", "viz"])
        #expect(day.habits[0].status == .pending)
        #expect(day.habits[1].mode == "MANUAL" && day.habits[1].strengthPct == nil)

        let streaks = """
        {"chains":[{"chainKey":"reggeli","daypart":"MORNING","streakDays":4,"bestStreakDays":9,"forgivenThisWeek":true,
          "week":[{"date":"2026-12-07","state":"skipped"},{"date":"2026-12-08","state":"new-state"}]}]}
        """
        let s = try JSONDecoder().decode(SzStreaksResponse.self, from: Data(streaks.utf8))
        #expect(s.chains.first?.streakDays == 4 && s.chains.first?.forgivenThisWeek == true)
        #expect(s.chains.first?.week.map(\.state) == [.skipped, .skipped])
    }
}
