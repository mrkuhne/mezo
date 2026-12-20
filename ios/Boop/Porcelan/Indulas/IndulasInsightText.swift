import Foundation
import BoopCore
import BoopDesign

// A finding (`indulasFindings`, BoopCore) in words and in a drawing, for the „Ezt már látom rólad" page. The words say
// that things go together („átlagosan"), never why and never what to do. Hungarian suffixes sit on the unit words, so
// no number ever carries a suffix of its own.

/// The finding as the page shows it.
func indulasInsight(_ f: IndulasFinding, id: Int) -> IndulasInsight {
    switch f {
    case let .weekdayWeekend(a, b, nights):
        let d = b - a
        return IndulasInsight(id: id, sentence: "Hétvégén átlagosan \(piSpan(abs(d), .by)) \(d >= 0 ? "többet" : "kevesebbet") alszol, mint hétköznap.",
                              chart: .columns([.init(0, name: "Hétköznap", value: Double(a), text: tdNeedText(a)),
                                               .init(1, name: "Hétvégén", value: Double(b), text: tdNeedText(b))],
                                              marked: d >= 0 ? 1 : 0, badge: "\(d >= 0 ? "+" : "−")\(abs(d)) perc"),
                              basis: "\(nights) éjszaka alapján")
    case let .shortSleepSteps(limit, s, o, shortNights, otherNights):
        let diff = piHundreds(o - s)
        return IndulasInsight(id: id, sentence: "A \(piLimit(limit)) rövidebb éjszakáid utáni napokon átlagosan \(piThousands(diff)) lépéssel kevesebbet mentél.",
                              chart: .columns([.init(0, name: "Rövid éjszaka után", value: Double(s), text: piThousands(piHundreds(s))),
                                               .init(1, name: "A többi napon", value: Double(o), text: piThousands(piHundreds(o)))],
                                              marked: 0, badge: "−\(piThousands(diff)) lépés"),
                              basis: "\(shortNights) rövid éjszaka és \(otherNights) másik alapján")
    case let .afterTraining(a, o, workouts):
        let d = a - o
        return IndulasInsight(id: id, sentence: "Edzésnapok után átlagosan \(piSpan(abs(d), .by)) \(d >= 0 ? "többet" : "kevesebbet") alszol.",
                              chart: .columns([.init(0, name: "Edzésnap után", value: Double(a), text: tdNeedText(a)),
                                               .init(1, name: "Máskor", value: Double(o), text: tdNeedText(o))],
                                              marked: 0, badge: "\(d >= 0 ? "+" : "−")\(abs(d)) perc"),
                              basis: "\(workouts) edzésnap alapján")
    case let .bedtimeSpread(spread, usual, nights):
        let half = spread / 2
        return IndulasInsight(id: id, sentence: "Legtöbbször \(piClock(usual)) körül fekszel le, és ez \(piSpan(spread, .within)) belül mozog.",
                              chart: .band(fromMinute: (usual - half + 1440) % 1440, toMinute: (usual + half) % 1440, usual: usual),
                              basis: "\(nights) éjszaka alapján")
    case let .restingPulse(from, to, series, days):
        return IndulasInsight(id: id, sentence: "A nyugalmi pulzusod két hónap alatt átlagosan \(abs(to - from)) ütéssel \(to < from ? "csökkent" : "nőtt"): \(from) helyett most \(to).",
                              chart: .line(series, from: "\(from)", to: "\(to)"),
                              basis: "\(days) nap alapján")
    case let .activeWeekday(weekday, steps, mean):
        let name = piWeekdays[max(0, min(6, weekday - 1))]
        return IndulasInsight(id: id, sentence: "A \(name.mine) a legmozgékonyabb: átlagosan \(piThousands(piHundreds(steps))) lépés.",
                              chart: .columns([.init(0, name: name.plain, value: Double(steps), text: piThousands(piHundreds(steps))),
                                               .init(1, name: "Átlagos nap", value: Double(mean), text: piThousands(piHundreds(mean)))],
                                              marked: 0, badge: "+\(Int((Double(steps - mean) / Double(max(mean, 1)) * 100).rounded())) %"),
                              basis: "a lépéseid alapján")
    case let .averages(sleep, steps, nights, days):
        return IndulasInsight(id: id, sentence: "Átlagosan \(piSpan(sleep, .whole)) alszol, és napi \(piThousands(piHundreds(steps))) lépést mész.",
                              chart: .numbers([.init(value: tdNeedText(sleep), label: "alvás egy éjjel"),
                                               .init(value: piThousands(piHundreds(steps)), label: "lépés egy nap")]),
                              basis: "\(nights) éjszaka és \(days) nap alapján")
    }
}

/// The case a span of time stands in: „52 perccel", „1 óra 50 percen", „6 óra 52 percet".
enum PISpanCase { case by, within, whole }

func piSpan(_ minutes: Int, _ c: PISpanCase) -> String {
    let h = minutes / 60, m = minutes % 60
    let hourWord = switch c { case .by: "órával"; case .within: "órán"; case .whole: "órát" }
    let minuteWord = switch c { case .by: "perccel"; case .within: "percen"; case .whole: "percet" }
    if h == 0 { return "\(m) \(minuteWord)" }
    if m == 0 { return "\(h) \(hourWord)" }
    return "\(h) óra \(m) \(minuteWord)"
}

func piHundreds(_ n: Int) -> Int { Int((Double(n) / 100).rounded()) * 100 }

func piClock(_ minute: Int) -> String { String(format: "%d:%02d", (minute / 60) % 24, minute % 60) }

private func piLimit(_ minutes: Int) -> String {
    minutes % 60 == 30 ? "\(minutes / 60) és fél óránál" : "\(minutes / 60) óránál"
}

/// Monday first: the plain name and „your …day".
private let piWeekdays: [(plain: String, mine: String)] = [
    ("Hétfő", "hétfőd"), ("Kedd", "keded"), ("Szerda", "szerdád"), ("Csütörtök", "csütörtököd"),
    ("Péntek", "pénteked"), ("Szombat", "szombatod"), ("Vasárnap", "vasárnapod"),
]

/// Invented, deterministic data for the replay, the stills and the sample driver: 60 days in which three kinds show,
/// short sleep and next-day steps first. Never anyone's real data.
enum IndulasSampleData {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c
    }()
    private static func day(_ i: Int) -> String {
        let d = calendar.date(byAdding: .day, value: i, to: calendar.date(from: DateComponents(year: 2026, month: 10, day: 5))!)!
        let c = calendar.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    private static func short(_ i: Int) -> Bool { i % 5 == 2 }
    private static func weekend(_ i: Int) -> Bool { i % 7 == 5 || i % 7 == 6 }

    static func nights() -> [IndulasNight] {
        (1..<60).map { i in
            IndulasNight(day: day(i), minutes: short(i) ? 330 : weekend(i) ? 470 : 418,
                         bedMinute: (23 * 60 + [0, 20, -15, 35, 10, -25, 50][i % 7] + 1440) % 1440)
        }
    }
    static func days() -> [IndulasDayRow] {
        (0..<60).map { i in
            IndulasDayRow(day: day(i), steps: short(i) ? 6_300 : 8_400, restingHr: 61 - i / 20, trained: i % 4 == 0)
        }
    }
}
