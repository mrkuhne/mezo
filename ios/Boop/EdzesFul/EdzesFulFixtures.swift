#if DEBUG
import SwiftUI
import BoopDesign

/// Simulator review of the Edzés tab: `-vtab edzes -edzesFul active|none|running|rest|start|plan|custom|calendar`
/// (+ `-edzesFulScroll muscles|bottom`). Real-looking, invented values (never the owner's data).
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
            .init(id: "a", name: "Röplabda", when: "kedd 19:00", done: true, detail: "90 perc · RPE 7"),
            .init(id: "b", name: "Futás", when: "csütörtök 7:00", done: false, detail: "tervezett, 30 perc"),
        ], done: 1, planned: 2)
        return EdzesFulModel(
            dayTitle: "Ma", dateLine: "december 10., csütörtök", week: week,
            today: today, mezo: mezo,
            loads: [
                EdzesFulLoad(title: "Kardió", status: .optimal, value: 342, low: 280, high: 410, top: 600,
                             accessibility: "Kardió terhelés 342, optimális 280 és 410 között"),
                EdzesFulLoad(title: "Izom", status: hasMezo ? .high : .calibrating, value: hasMezo ? 518 : 0,
                             low: 300, high: 460, top: 640,
                             accessibility: "Izom terhelés 518, magas, optimális 300 és 460 között"),
            ],
            muscles: muscles.map { m in
                EdzesFulMuscle(name: m.0, tokens: m.4, level: m.1, gymShare: m.2, sportShare: m.3,
                               accessibility: "\(m.0): \(Int(m.1 * 100)) százalékos terhelés")
            },
            sport: sportBlock, ageText: nil)
    }

    static let fixtureMezo = EdzesFulMezo(title: "Erő és tömeg", split: "Felső / alsó", week: 3, weeks: 6,
                                          loads: [0.45, 0.6, 0.72, 0.85, 1.0, 0.3],
                                          phases: ["Alap", "Alap", "Építés", "Építés", "Csúcs", "Pihenőhét"],
                                          dateText: "nov. 23 – jan. 3")

    static let startOptions: [EdzesFulStartOption] = [
        .init(id: "t1", kind: .template, title: "Erő és tömeg", detail: "Felső / alsó · 6 hét · 4 nap", loads: [0.45, 0.6, 0.72, 0.85, 1.0, 0.3]),
        .init(id: "t2", kind: .template, title: "Váll és hát", detail: "Push / pull / láb · 5 hét · 3 nap", loads: [0.5, 0.7, 0.85, 1.0, 0.3]),
        .init(id: "c1", kind: .closed, title: "Nyári hipertrófia", detail: "Lezárva szept. 28 · 8 hét", loads: [0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 0.3]),
    ]

    static let plan: EdzesFulWeekPlanModel = {
        let names = ["Hétfő", "Kedd", "Szerda", "Csütörtök", "Péntek", "Szombat", "Vasárnap"]
        let items: [[EdzesFulPlanItem]] = [
            [.init(id: "g1", kind: .gym, title: "Felsőtest A", detail: "17:30 · kb. 60 perc", source: "mezociklus", done: true)],
            [.init(id: "s1", kind: .sport, title: "Röplabda", detail: "19:00 · 90 perc", source: "minden héten", done: true)],
            [.init(id: "g2", kind: .gym, title: "Alsótest A", detail: "17:30 · kb. 55 perc", source: "mezociklus", done: true)],
            [.init(id: "g3", kind: .gym, title: "Felsőtest B", detail: "17:30 · kb. 62 perc", source: "mezociklus", done: false),
             .init(id: "s2", kind: .sport, title: "Futás", detail: "7:00 · 30 perc", source: "csak ezen a héten", done: false)],
            [],
            [.init(id: "g4", kind: .gym, title: "Alsótest B", detail: "10:00 · kb. 58 perc", source: "mezociklus", done: false)],
            [],
        ]
        return EdzesFulWeekPlanModel(
            weekTitle: "Ez a hét", weekRange: "dec. 7 – 13", mezo: fixtureMezo, gymTimes: "H, Sze, Cs 17:30 · Szo 10:00",
            days: (0..<7).map { i in
                EdzesFulPlanDay(date: "2026-12-\(7 + i)", title: "\(names[i]), dec. \(7 + i).", isToday: i == 3,
                                isPast: i < 3, items: items[i])
            },
            summary: "4 edzőterem és 2 sport a héten — ebből 3 már megvan.")
    }()

    static let customs: [EdzesFulCustomWorkout] = [
        .init(id: "c1", name: "Gyors felsőtest", detail: "5 gyakorlat · kb. 40 perc", muscles: "Mell, hát, váll"),
        .init(id: "c2", name: "Szállodai edzés", detail: "6 gyakorlat · kb. 35 perc · eszköz nélkül", muscles: "Egész test"),
    ]
}

/// The spike's stand-in for the tab while `-edzesFul` is set: every page of round 2 reachable by tapping.
struct EdzesFulFixtureTab: View {
    let variant: String
    @State private var layer: String?
    @State private var calendar = false
    @State private var selected = 3

    var body: some View {
        ZStack {
            EdzesFulView(model: EdzesFulFixture.model(variant, selected: selected), actions: EdzesFulActions(
                openMezo: {}, buildOrStart: { show("start") }, customWorkout: { show("custom") },
                weekPlan: { show("plan") }, calendar: { calendar = true },
                pickDay: { d in selected = (Int(d.suffix(2)) ?? 10) - 7 }))
            if let layer {
                Group {
                    switch layer {
                    case "start":
                        EdzesFulStartPage(options: EdzesFulFixture.startOptions, loading: false,
                                          onBack: { show(nil) }, onBuild: {}, onStart: { _ in })
                    case "plan":
                        EdzesFulWeekPlanPage(model: EdzesFulFixture.plan, onBack: { show(nil) })
                    default:
                        EdzesFulCustomPage(workouts: EdzesFulFixture.customs, onBack: { show(nil) })
                    }
                }
                .transition(.move(edge: .trailing))
                .zIndex(2)
            }
        }
        .sheet(isPresented: $calendar) {
            VKCalendarSheet(selected: Date(), hue: .terheles, marks: [], latest: nil) { _ in }
                .presentationDetents([.medium, .large])
                .presentationBackground(VK.ground)
        }
        .onAppear {
            if ["start", "plan", "custom"].contains(variant) { layer = variant }
            if variant == "calendar" { calendar = true }
        }
    }

    private func show(_ l: String?) { withAnimation(.smooth(duration: 0.3)) { layer = l } }
}
#endif
