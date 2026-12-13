#if DEBUG
import SwiftUI

/// Simulator review of the Kavics Edzés page: the old `-edzesFul active|running|rest|none|start|plan|custom|calendar`
/// values (`EdzesFulFixture`) plus the states the old fixtures never had — `done` · `potlas` · `sport` ·
/// `unreachable` · `loading` · `past` · `future` · `fresh` (nothing yet) · `highload`. Invented values, never data.
enum KVEdzesFixture {
    static func model(_ v: String, selected: Int = 3) -> EdzesFulModel {
        let other = ["past": 1, "future": 5]
        var m = EdzesFulFixture.model(v, selected: other[v] ?? selected)
        switch v {
        case "done":
            m.today = EdzesFulToday(kind: .done, label: "megvolt", title: "Felsőtest A", line: nil, primary: .result,
                                    progress: nil, canPickOtherDay: false, canTakeToday: false, movement: true)
        case "potlas":
            m.today = EdzesFulToday(kind: .potlas, label: "pótlás", title: "Lábnap", line: "keddi nap, ma pótolod",
                                    primary: .start, canPickOtherDay: true, canTakeToday: true,
                                    badge: "3. hét · 1. nap", focus: "Comb, far, törzs",
                                    facts: [.init(icon: "timer", value: "58 perc", label: "kb. hossz"),
                                            .init(icon: "list.bullet", value: "5", label: "gyakorlat")])
        case "sport":
            m.today = EdzesFulToday(kind: .sport, label: "ma", title: "Ma sport van", line: "Röpi 18:00", primary: .none,
                                    progress: nil, canPickOtherDay: false, canTakeToday: false)
        case "unreachable":
            m.today = EdzesFulToday(kind: .unreachable, label: "ma", title: "Most nem érem el",
                                    line: "A mai edzéstervedet most nem érem el. Ha visszajön a net, itt lesz.",
                                    primary: .none, progress: nil, canPickOtherDay: false, canTakeToday: false)
        case "loading":
            m.today = EdzesFulToday(kind: .loading, label: "ma", title: "Betöltöm…", line: nil, primary: .none,
                                    progress: nil, canPickOtherDay: false, canTakeToday: false)
        case "past":
            m.dayTitle = "Kedd"
            m.today = EdzesFulToday(kind: .past, label: "kedd", title: "Felsőtest B", line: "17:30 · 60 perc", primary: .none,
                                    progress: nil, canPickOtherDay: false, canTakeToday: false, movement: true)
        case "future":
            m.dayTitle = "Szombat"
            m.today = EdzesFulToday(kind: .future, label: "szombat", title: "Pihenőnap",
                                    line: "Erre a napra nincs edzés tervezve.", primary: .none,
                                    progress: nil, canPickOtherDay: false, canTakeToday: false)
        case "fresh":
            m.muscles = []
            m.sport = EdzesFulSport(rows: [], done: 0, planned: 0)
            m.loads = m.loads.map { EdzesFulLoad(title: $0.title, status: .calibrating, value: 0, low: 0, high: 0, top: 10,
                                                 accessibility: "\($0.title) terhelés: még tanulom") }
        default: break
        }
        return m
    }
}
#endif
