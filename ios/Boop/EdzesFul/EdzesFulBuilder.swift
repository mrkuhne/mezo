import Foundation
import BoopCore

/// The pure pieces of the Edzés tab's picture (`mezo-r36n9.288.6`): the week strip, the two load dials, the muscle
/// groups, a picked day that is not today, the today card's head and facts, the dates. The room fills the rest from
/// its own state; nothing here reads a store or the clock.
enum EdzesFulBuild {
    static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    static let dayNames = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]
    static let months = ["január", "február", "március", "április", "május", "június", "július", "augusztus",
                                 "szeptember", "október", "november", "december"]

    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
        return c
    }()

    static func date(_ ymd: String) -> Date? {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }

    static func ymd(_ d: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// 0 = Monday … 6 = Sunday.
    static func weekdayIndex(_ ymd: String) -> Int? {
        guard let d = date(ymd) else { return nil }
        return (calendar.component(.weekday, from: d) + 5) % 7
    }

    /// The Monday–Sunday dates of the week holding `ymd`.
    static func weekDates(of ymd: String) -> [String] {
        guard let d = date(ymd), let i = weekdayIndex(ymd),
              let monday = calendar.date(byAdding: .day, value: -i, to: d) else { return [] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: monday) }.map { Self.ymd($0) }
    }

    static func shifted(_ ymd: String, days: Int) -> String {
        guard let d = date(ymd), let n = calendar.date(byAdding: .day, value: days, to: d) else { return ymd }
        return Self.ymd(n)
    }

    // MARK: - Head

    /// „Ma" / „Tegnap" / „Holnap" / „Kedd".
    static func dayTitle(_ selected: String, today: String) -> String {
        if selected == today { return "Ma" }
        if selected == shifted(today, days: -1) { return "Tegnap" }
        if selected == shifted(today, days: 1) { return "Holnap" }
        return weekdayIndex(selected).map { dayNames[$0].prefix(1).uppercased() + dayNames[$0].dropFirst() } ?? selected
    }

    /// „december 10., csütörtök".
    static func dateLine(_ ymd: String) -> String {
        guard let d = date(ymd), let i = weekdayIndex(ymd) else { return ymd }
        let c = calendar.dateComponents([.month, .day], from: d)
        return "\(months[(c.month ?? 1) - 1]) \(c.day ?? 1)., \(dayNames[i])"
    }

    // MARK: - Week strip

    /// The week of `selected`, both lanes from the sport overview (when it is that week), gym done days also from the
    /// workout's own week list. A planned day before today counts as missed.
    static func week(selected: String, today: String, overview: SportOverview?, gymDone: Set<String>) -> [EdzesFulDay] {
        let dates = weekDates(of: selected)
        let byDate = Dictionary((overview?.days ?? []).map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        return dates.enumerated().map { i, date in
            let day = byDate[date]
            var gym = mark(day?.gym ?? [], date: date, today: today)
            if gymDone.contains(date) { gym = .done }
            let sport = mark(day?.sport ?? [], date: date, today: today)
            let number = date.split(separator: "-").last.map { String(Int($0) ?? 0) } ?? ""
            return EdzesFulDay(date: date, letter: letters[i], number: number, gym: gym, sport: sport,
                               isToday: date == today, isSelected: date == selected,
                               accessibility: dayAccessibility(date, gym: gym, sport: sport, today: today))
        }
    }

    static func mark(_ lane: [SportLaneItem], date: String, today: String) -> EdzesFulDay.Mark {
        let live = lane.filter { $0.state != "SKIPPED" }
        if live.contains(where: \.done) { return .done }
        if live.isEmpty { return .rest }
        return date < today ? .missed : .planned
    }

    private static func dayAccessibility(_ date: String, gym: EdzesFulDay.Mark, sport: EdzesFulDay.Mark,
                                         today: String) -> String {
        var parts = [dateLine(date)]
        if date == today { parts.insert("ma", at: 0) }
        switch gym {
        case .done: parts.append("edzés megvolt")
        case .planned: parts.append("edzés tervezve")
        case .missed: parts.append("edzés kimaradt")
        case .rest: break
        }
        switch sport {
        case .done: parts.append("sport megvolt")
        case .planned: parts.append("sport tervezve")
        case .missed: parts.append("sport kimaradt")
        case .rest: break
        }
        return parts.joined(separator: ", ")
    }

    // MARK: - A picked day that is not today

    /// What the today card says about another day of the week (owner: past = what happened, future = what is planned).
    static func otherDay(_ date: String, today: String, overview: SportOverview?, gymDone: Set<String>,
                         movementDays: Set<String>) -> EdzesFulToday {
        var card = otherDay(date, today: today, overview: overview, gymDone: gymDone)
        guard date < today, movementDays.contains(date) else { return card }
        card.movement = true
        if card.line == "Ennek a napnak az edzéseit a Napló mutatja." { card.line = "Ezen a napon mozogtál." }
        return card
    }

    static func otherDay(_ date: String, today: String, overview: SportOverview?, gymDone: Set<String>) -> EdzesFulToday {
        let day = overview?.days.first { $0.date == date }
        let gym = (day?.gym ?? []).filter { $0.state != "SKIPPED" }
        let item = gym.first(where: \.done) ?? gym.first
        let label = dayTitle(date, today: today).lowercased()
        let past = date < today
        let known = overview.map { date >= $0.weekStart && date <= $0.weekEnd } ?? false
        if !known && !gymDone.contains(date) {
            // Only this week's lanes are known here: never call another week's day a rest day.
            return EdzesFulToday(kind: past ? .past : .future, label: label, title: dateLine(date),
                                 line: past ? "Ennek a napnak az edzéseit a Napló mutatja."
                                            : "Ezt a napot a naptárban nézheted meg.",
                                 primary: .none, canPickOtherDay: false, canTakeToday: false)
        }
        if gymDone.contains(date) || item?.done == true {
            return EdzesFulToday(kind: .past, label: label, title: item?.label ?? "Edzés megvolt",
                                 line: item.flatMap(lineOf) ?? "Ezen a napon megvolt az edzés.",
                                 primary: .none, canPickOtherDay: false, canTakeToday: false)
        }
        if let item {
            return EdzesFulToday(kind: past ? .past : .future, label: label, title: item.label ?? "Edzés",
                                 line: past ? "Kimaradt" : (lineOf(item) ?? "Tervezve"),
                                 primary: .none, canPickOtherDay: false, canTakeToday: false)
        }
        let sport = (day?.sport ?? []).first { $0.state != "SKIPPED" }
        if let sport {
            return EdzesFulToday(kind: .sport, label: label, title: sport.label ?? sport.kind.name,
                                 line: sport.done ? "Megvolt" : past ? "Kimaradt" : (lineOf(sport) ?? "Tervezve"),
                                 primary: .none, canPickOtherDay: false, canTakeToday: false)
        }
        return EdzesFulToday(kind: past ? .past : .future, label: label, title: "Pihenőnap",
                             line: past ? "Ezen a napon nem volt edzés." : "Erre a napra nincs edzés tervezve.",
                             primary: .none, canPickOtherDay: false, canTakeToday: false)
    }

    private static func lineOf(_ item: SportLaneItem) -> String? {
        let parts = [item.time, item.durationMin.map { "\($0) perc" }].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    // MARK: - Today card head and facts

    /// „3. hét · 2. nap": the mezociklus week and the session's place in it (1-based), nil without a block.
    static func badge(currentWeek: Int?, dayNumber: Int?) -> String? {
        guard let w = currentWeek, w > 0 else { return nil }
        guard let d = dayNumber, d > 0 else { return "\(w). hét" }
        return "\(w). hét · \(d). nap"
    }

    static func facts(time: String?, minutes: Int?, exercises: Int) -> [EdzesFulFact] {
        var out: [EdzesFulFact] = []
        if let time, !time.isEmpty { out.append(.init(icon: "clock", value: time, label: "kezdés")) }
        if let minutes, minutes > 0 { out.append(.init(icon: "timer", value: "\(minutes) perc", label: "kb. hossz")) }
        if exercises > 0 { out.append(.init(icon: "list.bullet", value: "\(exercises)", label: "gyakorlat")) }
        return out
    }

    /// „Mell, hát, váll, kar" from the exercises' muscles, in order of first appearance, at most four.
    static func focus(_ muscles: [String]) -> String? {
        var seen: [String] = []
        for m in muscles {
            guard let g = group(of: m) else { continue }
            let word = g.focusWord
            if !seen.contains(word) { seen.append(word) }
        }
        guard !seen.isEmpty else { return nil }
        let text = seen.prefix(4).joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    // MARK: - Load dials

    /// Kardió = the week's sport load, Izom = its gym load, each against 0.8×–1.3× the average of the previous four
    /// weeks that had any; fewer than three such weeks → learning.
    static func loads(_ weeks: [SportLoadWeek], weekStart: String?) -> [EdzesFulLoad] {
        let sorted = weeks.sorted { $0.weekStart < $1.weekStart }
        let current = sorted.first { $0.weekStart == weekStart } ?? sorted.last
        let earlier = sorted.filter { $0.weekStart < (current?.weekStart ?? "") }
        return [
            dial("Kardió", value: current?.sportLoad ?? 0, history: earlier.map(\.sportLoad)),
            dial("Izom", value: current?.gymLoad ?? 0, history: earlier.map(\.gymLoad)),
        ]
    }

    static func dial(_ title: String, value: Int, history: [Int]) -> EdzesFulLoad {
        let past = Array(history.filter { $0 > 0 }.suffix(4))
        guard past.count >= EdzesFulLoad.weeksNeeded else {
            return EdzesFulLoad(title: title, status: .calibrating, value: value, low: 0, high: 0,
                                top: max(10, roundUp(Double(value) * 1.35)),
                                accessibility: "\(title) terhelés \(value), még tanulom a szokásod: "
                                    + "\(past.count) megvan a \(EdzesFulLoad.weeksNeeded) hét közül",
                                learnedWeeks: past.count)
        }
        let mean = Double(past.reduce(0, +)) / Double(past.count)
        let low = Int((mean * 0.8).rounded()), high = Int((mean * 1.3).rounded())
        let status: EdzesFulLoad.Status = value < low ? .low : value > high ? .high : .optimal
        let word = status == .low ? "alacsony" : status == .high ? "magas" : "optimális"
        return EdzesFulLoad(title: title, status: status, value: value, low: low, high: high,
                            top: roundUp(Double(max(value, high)) * 1.35),
                            accessibility: "\(title) terhelés \(value), \(word), optimális \(low) és \(high) között")
    }

    private static func roundUp(_ v: Double) -> Int { max(10, Int((v / 10).rounded(.up)) * 10) }

    // MARK: - Muscle groups

    enum Group: CaseIterable {
        case mell, hat, vall, bicepsz, tricepsz, comb, far, torzs

        var name: String {
            switch self {
            case .mell: "Mell"
            case .hat: "Hát"
            case .vall: "Váll"
            case .bicepsz: "Bicepsz"
            case .tricepsz: "Tricepsz"
            case .comb: "Comb"
            case .far: "Far"
            case .torzs: "Törzs"
            }
        }
        var focusWord: String {
            switch self {
            case .bicepsz, .tricepsz: "kar"
            case .comb, .far: "láb"
            default: name.lowercased()
            }
        }
        /// The body-map tokens drawn on the small body.
        var tokens: [String] {
            switch self {
            case .mell: ["chest-upper", "chest-mid", "chest-lower"]
            case .hat: ["back-wide", "back-mid"]
            case .vall: ["shoulder-front", "shoulder-side"]
            case .bicepsz: ["biceps-long", "biceps-short"]
            case .tricepsz: ["triceps-long", "triceps-lateral"]
            case .comb: ["quad"]
            case .far: ["glute"]
            case .torzs: ["core"]
            }
        }
    }

    /// Which group a server muscle key belongs to (body-map tokens and the older keys alike); nil = not drawn.
    static func group(of muscle: String) -> Group? {
        let m = muscle.lowercased()
        if m.contains("chest") || m.contains("pec") || m.contains("mell") { return .mell }
        if m.contains("tricep") { return .tricepsz }
        if m.contains("bicep") || m.contains("forearm") || m.contains("brach") { return .bicepsz }
        if m.contains("shoulder") || m.contains("delt") || m.contains("vall") || m.contains("váll") { return .vall }
        if m.contains("back") || m.contains("lat") || m.contains("trap") || m.contains("row") || m.contains("hát") { return .hat }
        if m.contains("glute") || m.contains("far") { return .far }
        if m.contains("quad") || m.contains("ham") || m.contains("calf") || m.contains("calv") || m.contains("leg")
            || m.contains("adduct") || m.contains("comb") { return .comb }
        if m.contains("core") || m.contains("ab") || m.contains("oblique") || m.contains("törzs") { return .torzs }
        return nil
    }

    /// The eight groups from the week's body heat: level = the group's strongest muscle against the week's top,
    /// the split = gym load against sport load. Nothing at all this week → empty (the card says so).
    static func muscles(_ body: SportBodyWeek?) -> [EdzesFulMuscle] {
        guard let body, body.muscles.contains(where: { $0.gymLoad + $0.sportLoad > 0 }) else { return [] }
        return Group.allCases.map { g in
            let rows = body.muscles.filter { group(of: $0.muscle) == g }
            let level = rows.map(\.together).max() ?? 0
            return muscle(g, level: level, gym: rows.map(\.gymLoad).reduce(0, +), sport: rows.map(\.sportLoad).reduce(0, +))
        }
    }

    /// The eight groups from the server's fatigue right now: level = the group's most tired muscle, the split = that
    /// muscle's gym and sport parts. An empty answer (nothing in the last week) → eight rested groups.
    static func muscles(recovery: WireSportRecovery) -> [EdzesFulMuscle] {
        Group.allCases.map { g in
            let top = recovery.muscles.filter { group(of: $0.muscle) == g }.max { $0.fatigue < $1.fatigue }
            return muscle(g, level: top?.fatigue ?? 0, gym: Int(((top?.gymPart ?? 0) * 1000).rounded()),
                          sport: Int(((top?.sportPart ?? 0) * 1000).rounded()))
        }
    }

    static func muscle(_ g: Group, level: Double, gym: Int, sport: Int) -> EdzesFulMuscle {
        let total = max(1, gym + sport)
        let gymShare = gym + sport == 0 ? 0 : Int((Double(gym) * 100 / Double(total)).rounded())
        let pct = Int((min(1, max(0, level)) * 100).rounded())
        return EdzesFulMuscle(name: g.name, tokens: g.tokens, level: min(1, max(0, level)),
                              gymShare: gymShare, sportShare: gym + sport == 0 ? 0 : 100 - gymShare,
                              accessibility: "\(g.name): \(pct) százalékos terhelés")
    }
}
