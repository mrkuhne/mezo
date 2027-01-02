#if DEBUG
import SwiftUI
import BoopDesign

/// Simulator review of the Edzés tab: `-vtab edzes -edzesFul active|none|running|rest|start|plan|custom|calendar|atlas|past`
/// (+ `-edzesFulScroll muscles|bottom`). Real-looking, invented values (never the owner's data). With `-porcelan YES`
/// the same model drives the Porcelán face (A5, `mezo-r36n9.421.3`).
enum EdzesFulFixture {
    static var asked: String? { UserDefaults.standard.string(forKey: "edzesFul") }

    static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    static func model(_ v: String, selected: Int = 3) -> EdzesFulModel {
        let hasMezo = v != "none" && v != "start"
        let gym: [EdzesFulDay.Mark] = hasMezo ? [.done, .rest, .done, .planned, .rest, .planned, .rest]
                                              : [.rest, .rest, .rest, .rest, .rest, .rest, .rest]
        let sport: [EdzesFulDay.Mark] = [.rest, .done, .rest, .planned, .rest, .rest, .rest]
        let week = (0..<7).map { i in
            EdzesFulDay(date: "2026-12-\(String(format: "%02d", 7 + i))", letter: letters[i], number: "\(7 + i)",
                        gym: gym[i], sport: sport[i], isToday: i == 3, isSelected: i == selected, accessibility: letters[i])
        }
        let today: EdzesFulToday
        switch v {
        case "none", "start":
            today = EdzesFulToday(kind: .none, label: "ma", title: "Ma nincs edzés", line: nil, primary: .none,
                                  canPickOtherDay: false, canTakeToday: false)
        case "rest":
            today = EdzesFulToday(kind: .rest, label: "ma", title: "Pihenőnap", line: "Holnap: Láb · 17:30",
                                  primary: .none, canPickOtherDay: true, canTakeToday: false)
        case "atlas":
            // the companion's own workout for today, built in the chat (mezo-r36n9.449)
            today = EdzesFulToday(kind: .workout, label: "boop · mára", title: "Gyors láb és törzs",
                                  line: "Boop rakta össze, a(z) Felsőtest A mellé", primary: .start,
                                  canPickOtherDay: false, canTakeToday: true, focus: "Comb, far, törzs",
                                  facts: [.init(icon: "timer", value: "35 perc", label: "kb. hossz"),
                                          .init(icon: "list.bullet", value: "5", label: "gyakorlat")],
                                  takeTodayLabel: "Inkább a tervezettet csinálom")
        case "past":
            today = EdzesFulToday(kind: .past, label: "kedd", title: "Láb", line: "Kimaradt", primary: .none,
                                  canPickOtherDay: false, canTakeToday: false)
        default:
            today = EdzesFulToday(kind: .workout, label: "mai edzés", title: "Felsőtest A", line: nil,
                                  primary: v == "running" ? .resume : .start, progress: v == "running" ? 0.38 : nil,
                                  canPickOtherDay: v != "running", canTakeToday: false,
                                  badge: "3. hét · 2. nap", focus: "Mell, hát, váll, kar",
                                  facts: [.init(icon: "clock", value: "17:30", label: "kezdés"),
                                          .init(icon: "timer", value: "62 perc", label: "kb. hossz"),
                                          .init(icon: "list.bullet", value: "6", label: "gyakorlat")])
        }
        let mezo = hasMezo ? fixtureMezo : nil
        let muscles: [(String, Double, Int, Int, [String])] = [
            ("Mell", 0.62, 100, 0, ["chest-upper", "chest-mid", "chest-lower"]),
            ("Hát", 0.48, 70, 30, ["back-wide", "back-mid"]),
            ("Váll", 0.81, 55, 45, ["shoulder-front", "shoulder-side"]),
            ("Bicepsz", 0.35, 85, 15, ["biceps-long", "biceps-short"]),
            ("Tricepsz", 0.22, 100, 0, ["triceps-long", "triceps-lateral"]),
            ("Comb", 0.15, 40, 60, ["quad"]),
            ("Far", 0.10, 30, 70, ["glute"]),
            ("Törzs", 0.40, 50, 50, ["core"])]
        let sportBlock = EdzesFulSport(rows: [
            .init(id: "a", name: "Röplabda", when: "kedd 19:00", done: true, detail: "90 perc · RPE 7", date: "2026-12-08", kind: "volleyball"),
            .init(id: "b", name: "Futás", when: "csütörtök 7:00", done: false, detail: "tervezett, 30 perc", date: "2026-12-10", kind: "running"),
        ], done: 1, planned: 2)
        return EdzesFulModel(
            dayTitle: "Ma", dateLine: "december 10., csütörtök", week: week,
            today: today, mezo: mezo,
            loads: [
                EdzesFulLoad(title: "Kardió", status: .optimal, value: 342, low: 280, high: 410, top: 600,
                             accessibility: "Kardió terhelés 342, optimális 280 és 410 között"),
                EdzesFulLoad(title: "Izom", status: hasMezo ? .high : .calibrating, value: hasMezo ? 518 : 0,
                             low: 300, high: 460, top: 640,
                             accessibility: "Izom terhelés 518, magas, optimális 300 és 460 között",
                             learnedWeeks: hasMezo ? nil : 1),
            ],
            muscles: muscles.map { m in
                EdzesFulMuscle(name: m.0, tokens: m.4, level: m.1, gymShare: m.2, sportShare: m.3,
                               accessibility: "\(m.0): \(Int(m.1 * 100)) százalékos terhelés")
            },
            musclesFromRecovery: true,
            sport: sportBlock, ageText: nil)
    }

    static let fixtureMezo: EdzesFulMezo = {
        guard let ab = UserDefaults.standard.string(forKey: "previewBlokkAB") else {
            return EdzesFulMezo(title: "Erő és tömeg", split: "Felső / alsó", week: 3, weeks: 6,
                                loads: [0.45, 0.6, 0.72, 0.85, 1.0, 0.3],
                                phases: ["Alap", "Alap", "Építés", "Építés", "Csúcs", "Pihenőhét"],
                                dateText: "nov. 23 – jan. 3")
        }
        // three full rounds and the light week (mezo-r36n9.593)
        return EdzesFulMezo(title: "Egész test és kar", split: "Teljes test", week: ab == "konnyu" ? 7 : 3, weeks: 7,
                            loads: [0.45, 0.45, 0.72, 0.72, 1.0, 1.0, 0.3],
                            phases: ["Alap", "Alap", "Építés", "Építés", "Csúcs", "Csúcs", "Pihenőhét"],
                            dateText: "dec. 14 – jan. 31", letter: ab == "konnyu" ? nil : "most az\u{00A0}A\u{00A0}hét")
    }()

    static let customs: [EdzesFulCustomWorkout] = [
        .init(id: "c1", name: "Gyors felsőtest", detail: "5 gyakorlat · kb. 40 perc", muscles: "Mell, hát, váll"),
        .init(id: "c2", name: "Szállodai edzés", detail: "6 gyakorlat · kb. 35 perc · eszköz nélkül", muscles: "Egész test"),
    ]
}

/// The spike's stand-in for the tab while `-edzesFul` is set: every page of round 2 reachable by tapping.
struct EdzesFulFixtureTab: View {
    let variant: String
    @State private var calendar = false
    @State private var selected = 3

    var body: some View {
        ZStack {
            let actions = EdzesFulActions(
                openMezo: {}, buildOrStart: {}, customWorkout: {},
                calendar: { calendar = true },
                // only the fixture's own week (7–13 Dec); the Porcelán page's pull of the real today is ignored
                pickDay: { d in if d.hasPrefix("2026-12-"), let n = Int(d.suffix(2)), (7...13).contains(n) { selected = n - 7 } })
            let model = EdzesFulFixture.model(variant, selected: variant == "past" ? 1 : selected)
            PEdzesView(model: model, actions: actions)
        }
        .sheet(isPresented: $calendar) {
            PCCalendarSheet(selected: Date(), hue: .load, marks: [], latest: nil) { _ in calendar = false }.pcSheetStyle()
        }
        .onAppear {
            if variant == "calendar" { calendar = true }
        }
    }

}
#endif
