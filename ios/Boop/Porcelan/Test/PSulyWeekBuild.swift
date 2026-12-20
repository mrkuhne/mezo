import Foundation
import Observation
import BoopCore

// „A hét" — the Súly page's week page (row 24, `mezo-r36n9.421.16`; owner 2026-12-19: one page with doors, the week
// page swipeable by week, a day showing the weight, what he ate and what he burned, the workout's part apart). The
// pure part: which weeks, which days, which numbers. Tested in `PSulyAlvasTests`.

/// One day's energy: eaten (the food log, via the intake days; today from the Kaja day), burned (the Health active
/// energy), the workouts' part of it (the movement day's blocks). Burned is never less than the workouts' part:
/// the workout is inside the day's burn, never added on top.
struct PSulyDayEnergy: Equatable, Sendable {
    var eaten: Int?
    var burned: Int?
    var workout: Int?
    var workouts: [String] = []
}

struct PSulyDay: Equatable, Identifiable, Sendable {
    let date: String
    let weekday: String      // „Szerda"
    let short: String        // „Sze"
    let logs: [SulyLog]      // newest first
    let energy: PSulyDayEnergy
    let isToday: Bool
    var id: String { date }
    var weight: Double? { logs.first?.kg }
}

struct PSulyWeek: Equatable, Identifiable, Sendable {
    let start: String
    let index: Int           // 0 = this week
    let title: String        // „Ez a hét" · „Múlt hét" · „dec. 1–7."
    let range: String        // „dec. 15–21."
    let days: [PSulyDay]     // Monday first, up to today
    var id: String { start }
}

struct PSulyWeekSummary: Equatable, Sendable {
    let averageKg: Double?
    let change: Double?          // against the week before's average
    let weighIns: Int
    let eatenAverage: Int?       // over the days with a logged intake
    let eatenDays: Int
    let burnedAverage: Int?
    let workouts: Int
    let workoutKcal: Int
}

enum PSulyWeekBuild {
    static let weekdays = ["Hétfő", "Kedd", "Szerda", "Csütörtök", "Péntek", "Szombat", "Vasárnap"]
    static let shortDays = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    static let months = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]

    /// „yyyy-MM-dd" → the day's start in `calendar`, without a DateFormatter (these run many times per render).
    static func date(_ ymd: String, calendar: Calendar) -> Date? {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    static func ymd(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func add(_ days: Int, to ymd: String, calendar: Calendar) -> String {
        guard let d = date(ymd, calendar: calendar), let n = calendar.date(byAdding: .day, value: days, to: d) else { return ymd }
        return Self.ymd(n, calendar: calendar)
    }

    /// The Mondays of the last `count` weeks, this week first.
    static func weekStarts(today: String, calendar: Calendar, count: Int = 12) -> [String] {
        guard let t = date(today, calendar: calendar), let monday = calendar.dateInterval(of: .weekOfYear, for: t)?.start else { return [] }
        return (0..<count).compactMap { calendar.date(byAdding: .day, value: -7 * $0, to: monday).map { ymd($0, calendar: calendar) } }
    }

    /// „dec. 15–21." · „dec. 29–jan. 4."
    static func range(start: String, calendar: Calendar) -> String {
        let end = add(6, to: start, calendar: calendar)
        let s = start.split(separator: "-").compactMap { Int($0) }, e = end.split(separator: "-").compactMap { Int($0) }
        guard s.count == 3, e.count == 3, (1...12).contains(s[1]), (1...12).contains(e[1]) else { return start }
        return s[1] == e[1] ? "\(months[s[1] - 1]) \(s[2])–\(e[2])." : "\(months[s[1] - 1]) \(s[2])–\(months[e[1] - 1]) \(e[2])."
    }

    static func title(index: Int, start: String, calendar: Calendar) -> String {
        index == 0 ? "Ez a hét" : (index == 1 ? "Múlt hét" : range(start: start, calendar: calendar))
    }

    /// The week's days up to today (a future day has nothing to show), each with its weigh-ins and energy.
    static func week(start: String, index: Int, today: String, logs: [SulyLog], energy: [String: PSulyDayEnergy],
                     calendar: Calendar) -> PSulyWeek {
        let days: [PSulyDay] = (0..<7).compactMap { k in
            let date = add(k, to: start, calendar: calendar)
            guard date <= today else { return nil }
            let mine = logs.filter { $0.date == date }.reversed()
            return PSulyDay(date: date, weekday: weekdays[k], short: shortDays[k], logs: Array(mine),
                            energy: energy[date] ?? PSulyDayEnergy(), isToday: date == today)
        }
        return PSulyWeek(start: start, index: index, title: title(index: index, start: start, calendar: calendar),
                         range: range(start: start, calendar: calendar), days: days)
    }

    static func summary(_ w: PSulyWeek, previous: PSulyWeek?) -> PSulyWeekSummary {
        func avg(_ xs: [Double]) -> Double? { xs.isEmpty ? nil : (xs.reduce(0, +) / Double(xs.count) * 100).rounded() / 100 }
        let kgs = w.days.flatMap { $0.logs.map(\.kg) }
        let a = avg(kgs)
        let prev = previous.flatMap { p in avg(p.days.flatMap { $0.logs.map(\.kg) }) }
        let eaten = w.days.compactMap(\.energy.eaten).filter { $0 > 0 }
        let burned = w.days.compactMap(\.energy.burned).filter { $0 > 0 }
        return PSulyWeekSummary(
            averageKg: a,
            change: a.flatMap { x in prev.map { ((x - $0) * 10).rounded() / 10 } },
            weighIns: kgs.count,
            eatenAverage: eaten.isEmpty ? nil : Int((Double(eaten.reduce(0, +)) / Double(eaten.count)).rounded()),
            eatenDays: eaten.count,
            burnedAverage: burned.isEmpty ? nil : Int((Double(burned.reduce(0, +)) / Double(burned.count)).rounded()),
            workouts: w.days.reduce(0) { $0 + $1.energy.workouts.count },
            workoutKcal: w.days.compactMap(\.energy.workout).reduce(0, +))
    }

    /// One day's energy from its three sources. The workouts' kcal are inside the burn (Health's active energy
    /// counts the workout too), so burned = max(active, workouts); a day with no active energy falls back to the
    /// movement day's own burn.
    static func energy(eaten: Int?, active: Int?, movement: DayMovement?) -> PSulyDayEnergy {
        let blocks = movement?.blocks ?? []
        let kcal = blocks.compactMap { $0.energy?.kcal }.reduce(0, +)
        let workout = kcal > 0 ? kcal : nil
        let base = active.flatMap { $0 > 0 ? $0 : nil } ?? movement?.burned?.kcal
        let burned: Int? = base.map { max($0, workout ?? 0) } ?? workout
        let names = blocks.map { b in b.title ?? (b.kind == .gym ? "Edzés" : MovementCopy.activityName(b.activity)) }
        return PSulyDayEnergy(eaten: eaten.flatMap { $0 > 0 ? $0 : nil }, burned: burned, workout: workout, workouts: names)
    }

    /// „2 140" — thousands with a thin space, as the canon writes numbers.
    static func kcal(_ v: Int) -> String {
        v >= 1000 ? "\(v / 1000)\u{202F}\(String(format: "%03d", v % 1000))" : "\(v)"
    }

    /// The change against the week before, spoken: „0,4 kg-mal kevesebb, mint a múlt héten".
    static func changeText(_ change: Double?) -> String? {
        guard let change else { return nil }
        if abs(change) < 0.05 { return "ugyanannyi, mint előtte" }
        return "\(sulyKg(abs(change))) kg-mal \(change < 0 ? "kevesebb" : "több"), mint előtte"
    }

    /// The day's VoiceOver line.
    static func spoken(_ d: PSulyDay) -> String {
        var parts = ["\(d.weekday)\(d.isToday ? ", ma" : ""), \(sulyShortDate(d.date))"]
        parts.append(d.weight.map { "\(sulyKg($0)) kilogramm" + (d.logs.count > 1 ? ", \(d.logs.count) mérés" : "") } ?? "nem mértél")
        if let n = d.logs.first?.note { parts.append("jegyzet: \(n)") }
        if let e = d.energy.eaten { parts.append("bevitt \(e) kilokalória") }
        if let b = d.energy.burned { parts.append("elégetett \(b)") }
        if let w = d.energy.workout { parts.append("ebből edzés \(w)" + (d.energy.workouts.isEmpty ? "" : ": " + d.energy.workouts.joined(separator: ", "))) }
        return parts.joined(separator: ", ")
    }
}

/// Reads the energy of one week at a time, lazily, when its page is shown; keeps what it read. Every source is
/// optional: a missing one leaves its numbers out, never a zero.
@MainActor @Observable
final class PSulyEnergyLoader {
    private(set) var byDate: [String: PSulyDayEnergy] = [:]
    private(set) var done: Set<String> = []
    private(set) var busy: Set<String> = []

    func load(start: String, today: String, calendar: Calendar, testadatok: TestadatokStore?, vitals: VitalsStore?,
              food: FoodClient?, train: TrainClient?) async {
        guard !done.contains(start), !busy.contains(start) else { return }
        busy.insert(start); defer { busy.remove(start) }
        let dates = (0..<7).map { PSulyWeekBuild.add($0, to: start, calendar: calendar) }.filter { $0 <= today }
        async let intakeRead = testadatok?.days(weekStart: start) ?? []
        // the today read: nil = nothing to read; .some(nil) = failed
        async let todayRead: Int?? = {
            guard dates.contains(today), let food else { return nil }
            do { return .some(try await food.kajaDay(today, week: false).energy.eatenKcal) } catch { return .some(nil) }
        }()
        async let movementRead: [String: DayMovement]? = Self.movement(dates: dates, calendar: calendar, train: train)
        await vitals?.load()
        let intake = await intakeRead, todayOutcome = await todayRead, movementOutcome = await movementRead
        // a page left before the reads finished keeps nothing, so it reads again when shown
        guard !Task.isCancelled else { return }
        let todayEaten = todayOutcome ?? nil, movement = movementOutcome ?? [:]
        let active = Dictionary((vitals?.days ?? []).map { ($0.date, $0.activeKcal) }, uniquingKeysWith: { a, _ in a })
        for d in dates {
            let eaten = d == today ? todayEaten : intake.first(where: { $0.date == d })?.kcal
            byDate[d] = PSulyWeekBuild.energy(eaten: eaten, active: active[d] ?? nil, movement: movement[d])
        }
        // a failed source (no net) is read again the next time the week is shown
        let todayFailed = todayOutcome.map { $0 == nil } ?? false
        if !todayFailed, movementOutcome != nil { done.insert(start) }
    }

    /// The week's workouts; nil when the read failed (an empty map when there is nothing to read).
    private static func movement(dates: [String], calendar: Calendar, train: TrainClient?) async -> [String: DayMovement]? {
        guard let train, let first = dates.first, let last = dates.last else { return [:] }
        guard let from = PSulyWeekBuild.date(first, calendar: calendar),
              let to = PSulyWeekBuild.date(last, calendar: calendar).flatMap({ calendar.date(byAdding: .day, value: 1, to: $0) })
        else { return [:] }
        guard let days = try? await train.movementDays(from: from, to: to) else { return nil }
        return await withTaskGroup(of: (String, DayMovement?).self) { g in
            for d in dates where days.contains(d) { g.addTask { (d, try? await train.dayMovement(date: d)) } }
            var out: [String: DayMovement] = [:]
            for await (d, m) in g { if let m { out[d] = m } }
            return out
        }
    }
}
