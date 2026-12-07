#if DEBUG
import SwiftUI

/// Simulator review of the Edzés tab: `-vtab edzes -edzesFul active|none|start|running|rest`.
/// Real-looking, invented values (never the owner's data).
enum EdzesFulFixture {
    static var asked: String? { UserDefaults.standard.string(forKey: "edzesFul") }

    static func model(_ v: String) -> EdzesFulModel {
        let hasMezo = v != "none" && v != "start"
        let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
        let gym: [EdzesFulDay.Mark] = hasMezo ? [.done, .rest, .done, .planned, .rest, .planned, .rest]
                                              : [.rest, .rest, .rest, .rest, .rest, .rest, .rest]
        let sport: [EdzesFulDay.Mark] = [.rest, .done, .rest, .planned, .rest, .rest, .rest]
        let week = (0..<7).map { i in
            EdzesFulDay(date: "2026-12-\(String(format: "%02d", 7 + i))", letter: letters[i], number: "\(7 + i)",
                        gym: gym[i], sport: sport[i], isToday: i == 3, accessibility: letters[i])
        }
        let preview = [
            EdzesFulExercise(id: "1", name: "Fekvenyomás", detail: "4 × 6–8 · 82,5 kg", done: v == "running"),
            EdzesFulExercise(id: "2", name: "Húzódzkodás", detail: "4 × 6–10 · testsúly", done: v == "running"),
            EdzesFulExercise(id: "3", name: "Döntött padon nyomás", detail: "3 × 8–10 · 26 kg", done: false),
            EdzesFulExercise(id: "4", name: "Evezés kábelen", detail: "3 × 10–12 · 55 kg", done: false),
        ]
        let today: EdzesFulToday
        switch v {
        case "none", "start":
            today = EdzesFulToday(kind: .none, label: "ma", title: "Ma nincs edzés",
                                  line: "Nincs futó mezociklusod, ami mára edzést tervezne.", primary: .none,
                                  preview: [], canPickOtherDay: false, canTakeToday: false)
        case "rest":
            today = EdzesFulToday(kind: .rest, label: "ma", title: "Pihenőnap", line: "Holnap: Láb · 17:30",
                                  primary: .none, preview: [], canPickOtherDay: true, canTakeToday: false)
        default:
            today = EdzesFulToday(kind: .workout, label: "ma", title: "Felsőtest A", line: "17:30 · 3. hét, Építés",
                                  minutes: 62, exercises: 6, workingSets: 19,
                                  primary: v == "running" ? .resume : .start, progress: v == "running" ? 0.38 : nil,
                                  preview: preview, canPickOtherDay: v != "running", canTakeToday: false)
        }
        let mezo = hasMezo ? EdzesFulMezo(title: "Erő és tömeg", split: "Felső / alsó", week: 3, weeks: 6,
                                          loads: [0.45, 0.6, 0.72, 0.85, 1.0, 0.3],
                                          phases: ["Alap", "Alap", "Építés", "Építés", "Csúcs", "Pihenőhét"],
                                          dateText: "nov. 23 – jan. 3") : nil
        let sportBlock = EdzesFulSport(rows: [
            .init(id: "a", name: "Röplabda", when: "kedd 19:00", done: true, detail: "90 perc · RPE 7"),
            .init(id: "b", name: "Futás", when: "csütörtök 7:00", done: false, detail: "tervezett, 30 perc"),
        ], done: 1, planned: 2)
        let labels = ["nov. 2", "nov. 9", "nov. 16", "nov. 23", "nov. 30", "dec. 7"]
        let g = hasMezo ? [1450, 1620, 980, 1700, 1880, 760] : [1450, 1620, 980, 0, 0, 0]
        let s = [630, 630, 0, 540, 700, 630]
        let load = EdzesFulLoad(weeks: (0..<6).map { i in
            .init(weekStart: labels[i], label: labels[i], gym: g[i], sport: s[i], isCurrent: i == 5)
        }, note: hasMezo ? "Ezen a héten eddig 1 390 — az előző négy hét átlaga 2 130, a hét második fele még hátravan."
                         : "Ezen a héten eddig 630 — csak sport, mert nincs futó mezociklus.")
        return EdzesFulModel(week: week, today: today, mezo: mezo, sport: sportBlock, load: load, ageText: nil)
    }

    static let startOptions: [EdzesFulStartOption] = [
        .init(id: "t1", kind: .template, title: "Erő és tömeg", detail: "Felső / alsó · 6 hét · 4 nap", loads: [0.45, 0.6, 0.72, 0.85, 1.0, 0.3]),
        .init(id: "t2", kind: .template, title: "Váll és hát", detail: "Push / pull / láb · 5 hét · 3 nap", loads: [0.5, 0.7, 0.85, 1.0, 0.3]),
        .init(id: "c1", kind: .closed, title: "Nyári hipertrófia", detail: "Lezárva szept. 28 · 8 hét", loads: [0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 0.3]),
    ]
}

/// The spike's stand-in for the tab while `-edzesFul` is set.
struct EdzesFulFixtureTab: View {
    let variant: String
    @State private var startOpen = false

    var body: some View {
        ZStack {
            EdzesFulView(model: EdzesFulFixture.model(variant), actions: EdzesFulActions(buildOrStart: { startOpen = true }))
            if startOpen {
                EdzesFulStartPage(options: EdzesFulFixture.startOptions, loading: false,
                                  onBack: { startOpen = false }, onBuild: {}, onStart: { _ in })
                    .transition(.move(edge: .trailing))
            }
        }
        .onAppear { startOpen = variant == "start" }
    }
}
#endif
