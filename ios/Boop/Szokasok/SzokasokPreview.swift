import Foundation
import BoopCore

#if DEBUG
/// The Szokások fixtures for a `-preview` launch: `-szokasokPreview empty|complete|resting` (default: a running morning;
/// `resting`: one habit rests in each chain, and the morning one is full).
enum SzokasokPreview {
    static func primeCache(_ directory: URL) async {
        let day = HabitStore.dayString(Date())
        let mode = UserDefaults.standard.string(forKey: "szokasokPreview") ?? "running"
        try? await ServerCache(directory: directory).put(snapshot(day: day, mode: mode), endpoint: "szokasok/day", date: day)
    }

    static func snapshot(day: String, mode: String) -> SzSnapshot {
        func def(_ key: String, _ chain: String, _ pos: Int, _ title: String, metric: String = "manual",
                 derived: Bool = false, anchor: String? = nil, cheer: String? = nil, active: Bool = true) -> SzDef {
            SzDef(id: "pv-\(key)", habitKey: key, chainKey: chain, position: pos, title: title, mode: derived ? "DERIVED" : "MANUAL",
                  metric: metric, anchorHabitKey: anchor, celebration: cheer, isActive: active)
        }
        let morning = [
            def("wake", "reggeli", 0, "Ébredés időben", metric: "sleep_wake_window", derived: true),
            def("water", "reggeli", 1, "Pohár víz", anchor: "wake", cheer: "„Igen!”"),
            def("weigh", "reggeli", 2, "Mérlegelés", metric: "weight_logged_today", derived: true, anchor: "water"),
            def("breakfast", "reggeli", 3, "Fehérjés reggeli", metric: "breakfast_protein", derived: true, anchor: "weigh"),
            def("light", "reggeli", 4, "5 perc fény", anchor: "breakfast"),
        ]
        let evening = [
            def("caffeine", "esti", 0, "Koffein-határ 14:00", metric: "no_stim_after", derived: true),
            def("screen", "esti", 1, "Képernyő le"),
            def("bed", "esti", 2, "Lefekvés időben", metric: "bedtime_next_day", derived: true, anchor: "screen"),
        ]
        let empty = mode == "empty", rests = mode == "resting"
        let morningRest = rests ? [def("stretch", "reggeli", 5, "Nyújtás 5 percig", active: false)] : []
        let eveningRest = rests ? [def("read", "esti", 3, "Tíz oldal könyv", active: false)] : []
        let catalog = SzCatalog(chains: [
            SzChainDef(id: "pv-c1", chainKey: "reggeli", title: "Reggeli lánc", daypart: "MORNING", position: 0, defs: empty ? [] : morning + morningRest),
            SzChainDef(id: "pv-c2", chainKey: "esti", title: "Esti lánc", daypart: "EVENING", position: 1, defs: empty ? [] : evening + eveningRest),
        ])
        let doneKeys: Set<String> = mode == "complete" ? Set(morning.map(\.habitKey)) : ["wake", "water", "weigh"]
        let rows = SzDay(date: day, habits: (morning + evening).map { d in
            SzHabit(id: d.id, key: d.habitKey, chain: d.chainKey, position: d.position, title: d.title, mode: d.mode,
                    status: doneKeys.contains(d.habitKey) ? .done : .pending, strengthPct: [82, 64, 71, 48, 22, 77, 18, 55][(morning + evening).firstIndex(of: d) ?? 0])
        })
        func week(_ s: [SzWeekState]) -> [SzStreakDay] { s.enumerated().map { SzStreakDay(date: "2026-12-0\($0.offset + 7)", state: $0.element) } }
        let streaks = empty ? [] : [
            SzStreak(chainKey: "reggeli", streakDays: 12, bestStreakDays: 19, forgivenThisWeek: true,
                     week: week([.done, .done, .forgiven, .done, .ahead, .ahead, .ahead])),
            SzStreak(chainKey: "esti", streakDays: 4, bestStreakDays: 9, week: week([.done, .missed, .done, .done, .ahead, .ahead, .ahead])),
        ]
        return SzSnapshot(day: day, catalog: catalog, rows: rows, streaks: streaks)
    }
}
#endif
