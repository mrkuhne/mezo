#if DEBUG
import SwiftUI
import BoopCore
import BoopDesign

/// `-previewKozosHet <what>`: the shared week of gym and sport in every state, on invented data that lives in memory, so
/// a change in Heti rend shows on the week at once (`mezo-r36n9.640`).
///
/// `edzes` (`-pcWeekOpen YES` opens the week, `-hetNap 2026-12-08` picks a day) · `rend` (`-hetLap sport|uj|kondi|esemeny|
/// ujesemeny` opens a sheet) · `rend-ures|tolt|hiba|offline` · `alkalom-ma|megvolt|ora|kihagyva|jovo|kimaradt` · `terheles`,
/// `terheles-ures|tolt|hiba|offline` · `izmok`, `izmok-tolt|hiba` · `elozmenyek`, `elozmenyek-ures|tolt|hiba|offline`.
struct PKozosHetPreviewRoot: View {
    let what: String
    @State private var s = PKozosHetProba()
    @State private var path: [PKozosHetProba.Route] = []
    @State private var sheet: PKozosHetProba.Lap?
    @State private var toast: String?

    private var state: String { what.split(separator: "-").dropFirst().first.map(String.init) ?? "" }

    var body: some View {
        NavigationStack(path: $path) {
            edzes.toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: PKozosHetProba.Route.self) { page($0).vkPage() }
        }
        .sheet(item: $sheet) { lap($0).pcSheetStyle([.large]) }
        .vkToast($toast)
        .pcWidePage()
        .onAppear(perform: start)
    }

    private func start() {
        if let d = UserDefaults.standard.string(forKey: "hetNap") { s.selected = d }
        if state == "ures" { s.slots = []; s.events = [] }
        switch what.split(separator: "-").first.map(String.init) {
        case "rend": path = [.rend]
        case "terheles": path = [.terheles]
        case "izmok": path = [.izmok]
        case "elozmenyek": path = [.elozmenyek]
        case "alkalom":
            let all = s.week.flatMap(\.items).filter { !$0.gym }
            let i: HetAlkalom? = switch state {
            case "megvolt": all.first { $0.state == .done }
            case "ora": all.first { $0.state == .recorded }
            case "jovo": all.first { $0.date > s.today }
            case "kimaradt": all.first { $0.state == .missed }
            case "kihagyva": all.first { $0.date == s.today }
            default: all.first { $0.date == s.today }
            }
            guard let i else { return }
            if state == "kihagyva" { s.skipped[i.id] = .TIRED }
            path = [.alkalom(i.id)]
        default: break
        }
    }

    private var edzes: some View {
        var m = EdzesFulFixture.model("active", selected: s.index(s.selected))
        let day = s.week.first { $0.date == s.selected }
        if let day, day.date != s.today {
            m.dayTitle = day.name; m.dateLine = hetMonthDay(day.date)
            let gym = day.items.first(where: \.gym)
            m.today = EdzesFulToday(kind: gym == nil ? (day.items.isEmpty ? .rest : .sport) : day.date < s.today ? .past : .future,
                                    label: day.name.lowercased(), title: gym?.name ?? "Pihenőnap",
                                    line: gym.map { $0.state == .done ? "Megvolt" : hetClock($0.time ?? "") }, primary: .none,
                                    canPickOtherDay: false, canTakeToday: false)
        }
        return PEdzesView(model: m, actions: EdzesFulActions(customSport: { sheet = .log(nil) }, pickDay: { d in
            // the page's pull of the real today is not a day of this week
            if s.week.contains(where: { $0.date == d }) { s.selected = d }
        }), het: HetKozos(days: s.week, openSession: { path.append(.alkalom($0.id)) }, log: { sheet = .log($0) },
                          openPlan: { path.append(.rend) }, openLoad: { path.append(.terheles) },
                          openMuscles: { path.append(.izmok) }))
    }

    private func back() { if !path.isEmpty { path.removeLast() } }

    @ViewBuilder private func page(_ r: PKozosHetProba.Route) -> some View {
        switch r {
        case .rend:
            PHetiRendPage(slots: state == "tolt" || state == "hiba" ? nil : s.slots, gym: s.gym, events: s.events, today: s.today,
                          offline: state == "offline", failed: state == "hiba", removed: s.removed?.kind,
                          actions: HetiRendActions(back: back, save: { p in
                              try await s.pause(); s.slots = p.written(into: s.slots); s.removed = nil
                              toast = "Elmentve. Mostantól így számolok a heteddel."
                          }, delete: { p in
                              try await s.pause(); s.slots.removeAll { $0.sport == p.sport }; s.removed = p
                          }, undoDelete: {
                              try await s.pause()
                              if let p = s.removed { s.slots = p.written(into: s.slots); s.removed = nil }
                          }, saveGym: { g in try await s.pause(); s.gym = g; toast = "Elmentve" },
                          saveEvent: { e in
                              try await s.pause()
                              var e = e
                              if e.id.isEmpty { e = SportEvent(id: UUID().uuidString, date: e.date, time: e.time, durationMin: e.durationMin, kind: e.kind, sport: e.sport, location: e.location) }
                              s.events = (s.events.filter { $0.id != e.id } + [e]).sorted { $0.date < $1.date }
                              toast = "Elmentve"
                          }, deleteEvent: { e in try await s.pause(); s.events.removeAll { $0.id == e.id }; toast = "Törölve" }),
                          startSheet: UserDefaults.standard.string(forKey: "hetLap"))
        case .alkalom(let id):
            if let i = s.find(id) {
                PSportalkalomPage(item: i, today: s.today, offline: state == "offline", actions: SportalkalomActions(
                    back: back, log: { sheet = .log(i) }, edit: { sheet = .edit(i) }, skip: { sheet = .skip(i) },
                    unskip: { s.skipped[i.id] = nil; toast = "Visszavéve, újra a tervben van" }, openPlan: { path.append(.rend) },
                    why: i.atlas == nil ? nil : { toast = "Itt nyílik a magyarázat" }))
            } else {
                PSportalkalomGone(back: back)
            }
        case .terheles:
            PTerhelesPage(load: state == "tolt" || state == "hiba" ? nil : state == "ures" ? SportLoad(weeks: []) : s.load,
                          totals: SportWeekTotals(gymMinutes: 210, sportMinutes: 270, movementMinutes: 480, gymSessions: 3, sportSessions: 2),
                          sentence: "Ezen a héten a sport adja a terhelésed nagyobb felét. A hétvége pihenő, addig ez rendben van.",
                          why: { toast = "Itt nyílik a magyarázat" }, offline: state == "offline", failed: state == "hiba",
                          history: { path.append(.elozmenyek) }, back: back)
        case .izmok:
            let none = state == "tolt" || state == "hiba"
            PIzmokPage(bodyWeek: none ? nil : SportPreview.body(), shoulder: none ? nil : s.shoulder, gaps: none ? nil : SportPreview.gaps(),
                       week: none ? nil : SportPreview.week(), failed: state == "hiba", why: { sheet = .why($0) }, back: back)
        case .elozmenyek:
            PElozmenyekPage(weeks: state == "tolt" || state == "hiba" ? nil : state == "ures" ? [] : s.history, waiting: state == "offline" ? [s.waiting] : [],
                            hasOlder: !s.older, offline: state == "offline", failed: state == "hiba", today: s.today,
                            open: { a in if a.gym { toast = "Itt az Aznapi mozgás nyílik" } else { path.append(.alkalom(a.id)) } },
                            back: back, older: { try await s.pause(); s.older = true })
        }
    }

    @ViewBuilder private func lap(_ l: PKozosHetProba.Lap) -> some View {
        switch l {
        case .log(let i):
            SportLogSheet(tonight: i.map(s.tonight), lastRpe: 6, withWhen: i == nil, 
                          plannedFor: i.map { SportLogDay(date: $0.date, time: $0.time, minutes: $0.minutes, kind: $0.sport ?? .other) }) { p in
                if let i { s.logged[i.id] = p }
                sheet = nil; toast = "Elmentve"
            }
        case .edit(let i):
            SportLogSheet(editing: s.record(i), update: { e in
                s.logged[i.id] = SportSessionPayload(sport: e.sport, date: i.date, durationMinutes: e.duration, setsPlayed: e.setsPlayed, rpe: e.rpe,
                                                     shoulderStrain: e.shoulderStrain, notes: e.notes)
                sheet = nil; toast = "Javítva"
            }, remove: { s.logged[i.id] = nil; sheet = nil; toast = "Törölve" })
        case .skip(let i):
            SportSkipSheet(tonight: s.tonight(i), date: i.date == s.today ? nil : i.date) { r in s.skipped[i.id] = r; sheet = nil; toast = "Kihagyva" }
        case .why(let w): SportWhySheet(why: w)
        }
    }
}

/// The spike's little world: a rhythm, a gym week, one watch run nobody planned.
@Observable @MainActor final class PKozosHetProba {
    enum Route: Hashable { case rend, alkalom(String), terheles, izmok, elozmenyek }
    enum Lap: Identifiable {
        case log(HetAlkalom?), edit(HetAlkalom), skip(HetAlkalom), why(SportWhy)
        var id: String {
            switch self {
            case .log(let i): "l\(i?.id ?? "")"
            case .edit(let i): "e\(i.id)"
            case .skip(let i): "s\(i.id)"
            case .why(let w): "w\(w.title)"
            }
        }
    }
    let today = "2026-12-10"
    var selected = "2026-12-10"
    var slots: [SportSlot] = [0, 1, 3, 4].map {
        SportSlot(id: "s\($0)", dayOfWeek: $0, time: "18:00", durationMin: 120, kind: "training", location: "Sportcsarnok", sport: "volleyball")
    }
    var gym: [HetKondiNap] = (0..<5).map { HetKondiNap(dayOfWeek: $0, time: "07:00", minutes: 70) }
    var events: [SportEvent] = [SportEvent(id: "ev", date: "2026-12-20", time: "09:00", durationMin: 360, kind: "match", sport: "volleyball", location: "Budaörs")]
    var removed: SportPlan?
    var skipped: [String: SportSkipReason] = [:]
    var logged: [String: SportSessionPayload] = [:]
    var older = false

    private let names = ["Felsőtest A", "Láb", "Felsőtest B", "Felsőtest A", "Láb"]

    func index(_ d: String) -> Int { sportLegacyWeekday(d) ?? 3 }
    func pause() async throws {
        try await Task.sleep(for: .milliseconds(450))
        if UserDefaults.standard.bool(forKey: "hetMentesHiba") { throw URLError(.notConnectedToInternet) }
    }

    var week: [HetNap] {
        (0..<7).map { d in
            let date = sportAddDays("2026-12-07", d)
            var items = gym.filter { $0.dayOfWeek == d }.map { g in
                HetAlkalom(id: "g\(date)", date: date, name: names[d % 5], time: g.time, minutes: g.minutes, state: date < today ? .done : .planned)
            }
            items += slots.filter { $0.dayOfWeek == d }.sorted { $0.time < $1.time }.enumerated().map { n, sl in
                // by its place among the day's sessions, not by its start: a new start time leaves it the same session
                var i = HetAlkalom(id: "\(sl.sport)\(date)#\(n)", date: date, sport: sl.sportKind, name: sl.sportKind.name, time: sl.time,
                                   minutes: sl.durationMin, state: date < today ? .done : .planned, match: sl.isMatch, place: sl.location)
                if d == 0 { fill(&i, rpe: 7, shoulder: 5, note: nil, watch: true) }
                if d == 1 { i.state = .missed }
                if date == today { i.atlas = "Holnap reggel láb nap jön. Ma este ne az utolsó szettben ugorj a legnagyobbakat." }
                if let p = logged[i.id] {
                    i.state = .done; i.atlas = nil; i.minutes = p.durationMinutes; fill(&i, rpe: Int(p.rpe ?? 6), shoulder: p.shoulderStrain, note: p.notes, watch: false)
                }
                if let r = skipped[i.id] { i.state = .skipped; i.skipReason = r.pastLabel; i.skipSerious = [.ILLNESS, .STOMACH, .INJURY].contains(r); i.skipFree = !i.skipSerious; i.canUnskip = true; i.atlas = nil }
                return i
            }
            if d == 2 {
                var run = HetAlkalom(id: "run\(date)", date: date, sport: .running, name: "Futás", time: "17:20", minutes: 42, state: .recorded, extra: true,
                                     kcal: 398, pulse: 148, fromWatch: true)
                if let p = logged[run.id] { run.state = .done; run.minutes = p.durationMinutes; run.rpe = Int(p.rpe ?? 5); run.load = (run.rpe ?? 5) * (run.minutes ?? 42) }
                items.append(run)
            }
            return HetNap(date: date, items: items.sorted { ($0.time ?? "") < ($1.time ?? "") }, isToday: date == today, isSelected: date == selected)
        }
    }

    private func fill(_ i: inout HetAlkalom, rpe: Int, shoulder: Int?, note: String?, watch: Bool) {
        i.rpe = rpe; i.load = rpe * (i.minutes ?? 120); i.kcal = 812; i.sets = i.sport == .volleyball ? 5 : nil
        i.shoulder = shoulder; i.note = note; i.fromWatch = watch; i.kcalIsEstimate = !watch
    }

    var history: [HetElozmeny] {
        let titles = ["Ez a hét", "Múlt hét", "November 23.–29.", "November 16.–22.", "November 9.–15.", "November 2.–8."]
        let doneNow = week.flatMap(\.items).filter { $0.state == .done }.sorted { ($0.date, $0.time ?? "") > ($1.date, $1.time ?? "") }
        return (0..<(older ? 6 : 4)).map { w in
            let start = sportAddDays("2026-12-07", -7 * w)
            guard w > 0 else { return HetElozmeny(weekStart: start, title: titles[0], items: doneNow) }
            let items = (0..<5).reversed().flatMap { d -> [HetAlkalom] in
                let date = sportAddDays(start, d)
                var out: [HetAlkalom] = []
                if [0, 1, 4].contains(d) {
                    var v = HetAlkalom(id: "h\(date)", date: date, sport: .volleyball, name: "Röplabda", time: "18:00", minutes: 117, state: .done, place: "Sportcsarnok")
                    fill(&v, rpe: 6 + (d + w) % 3, shoulder: 5, note: d == 1 && w == 1 ? "Sok ütés a hálónál, a vállam érezte" : nil, watch: true)
                    out.append(v)
                }
                out.append(HetAlkalom(id: "k\(date)", date: date, name: names[d], time: "07:00", minutes: 66 + d, state: .done))
                return out
            }
            return HetElozmeny(weekStart: start, title: titles[w], items: items)
        }
    }

    /// The sport fixtures count from the real today; here the week is December 7's.
    private func start(_ i: Int) -> String { sportAddDays("2026-12-07", (i - 5) * 7) }
    var load: SportLoad {
        SportLoad(weeks: SportPreview.load().weeks.enumerated().map { i, w in
            SportLoadWeek(weekStart: start(i), sportLoad: w.sportLoad, gymLoad: w.gymLoad, sportSessions: w.sportSessions,
                          gymSessions: w.gymSessions, sportUnknown: w.sportUnknown)
        })
    }
    var shoulder: SportShoulder {
        SportShoulder(weeks: SportPreview.shoulder().weeks.enumerated().map { i, w in
            SportShoulderWeek(weekStart: start(i), average: w.average, sessions: w.sessions)
        })
    }

    var waiting: HetAlkalom { HetAlkalom(id: "w", date: "2026-12-10", sport: .volleyball, name: "Röplabda", time: "18:00", minutes: 110, state: .done, rpe: 7) }

    func find(_ id: String) -> HetAlkalom? { week.flatMap(\.items).first { $0.id == id } ?? history.flatMap(\.items).first { $0.id == id } }

    func tonight(_ i: HetAlkalom) -> SportTonight {
        SportTonight(sport: i.sport?.rawValue ?? "other", time: i.time, durationMin: i.minutes, kind: i.match ? "match" : "training", location: i.place,
                     moment: i.state == .recorded ? "RECORDED" : "BEFORE",
                     health: i.state == .recorded ? SportHealthWorkout(activityType: "running", start: "\(i.date)T16:20:00Z", minutes: i.minutes ?? 0, kcal: i.kcal, avgHr: i.pulse) : nil)
    }
    func record(_ i: HetAlkalom) -> SportSessionRecord {
        SportSessionRecord(id: i.id, sport: i.sport?.rawValue ?? "other", date: i.date, time: i.time, duration: i.minutes ?? 60, setsPlayed: i.sets,
                           rpe: Double(i.rpe ?? 6), shoulderStrain: i.shoulder, notes: i.note, kcal: i.kcal ?? 0, kcalIsEstimate: !i.fromWatch)
    }
}
#endif
