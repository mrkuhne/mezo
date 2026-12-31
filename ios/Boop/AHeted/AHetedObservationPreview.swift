#if DEBUG
import Foundation
import BoopCore

/// Invented days behind the preview patterns of „A heted” (`-previewAHeted page` with `-pAHetedSheet p1|p2|p3`):
/// p1 megbízható, p3 alakul, p2 still a guess; any other pattern keeps the bare page (the empty state). Never his own
/// data.
@MainActor enum AHetedObservationPreview {
    static func sample(_ ask: AHetedAsk, monday: String) -> AHetedObservation? {
        guard UserDefaults.standard.string(forKey: "previewAHeted") != nil else { return nil }
        switch ask.id {
        case "p1": return sleepAfterTraining(ask, monday)
        case "p2": return lateDinner(ask, monday)
        case "p3": return mondayLunch(ask, monday)
        default: return nil
        }
    }

    // MARK: The three samples

    private static func sleepAfterTraining(_ ask: AHetedAsk, _ monday: String) -> AHetedObservation {
        let rows = ["bAbbbbb", "bbAbabB", "bAbbA.b", "bbbBAbb", "..bbabB", "bAbbbBb"]
        let d = days(rows, monday)
        return AHetedObservation(
            hits: ask.hits, misses: ask.misses, belief: 0.76, causeWord: "edzésnap", effectWord: "hosszabb alvás",
            days: d, compare: aHetedObsCompare(d, causeLabel: "Edzésnap után"),
            examples: [
                AHetedObsExample(date: key(monday, row: 5, of: rows, day: 1), supports: true, lines: [
                    .init(symbol: "dumbbell.fill", text: "Kondi, 17:10–18:20"), .init(symbol: "bed.double.fill", text: "7 óra 50 perc alvás")]),
                AHetedObsExample(date: key(monday, row: 3, of: rows, day: 4), supports: true, lines: [
                    .init(symbol: "figure.run", text: "Futás, 6 km"), .init(symbol: "bed.double.fill", text: "8 óra 5 perc alvás")]),
                AHetedObsExample(date: key(monday, row: 4, of: rows, day: 4), supports: false, lines: [
                    .init(symbol: "dumbbell.fill", text: "Kondi, 19:30–20:40"), .init(symbol: "bed.double.fill", text: "6 óra 20 perc alvás")]),
            ],
            since: key(monday, row: -2, of: rows, day: 2), trend: [0.42, 0.48, 0.55, 0.61, 0.70, 0.76],
            ifTrue: "Rövid éjszakák után edzést javaslok aznapra, és a heti tervedben számolok vele.",
            reasoning: "Az edzésnapok éjszakáin átlagosan fél órával többet alszol, és ez hat hét alatt nyolc alkalomból hatszor megismétlődött.",
            alternative: "Lehet, hogy edzésnapokon egyszerűen korábban fekszel le, és ettől hosszabb az alvás.",
            origin: "Az ötlet egy korábbi heti átnézésből jött.",
            method: ["Edzésnap: amikor rögzített edzésed vagy sportod volt.",
                     "Hosszabb alvás: amikor a saját átlagodnál többet aludtál aznap éjjel.",
                     "Az utolsó hat hetet nézem, és csak azokat a napokat, amelyekről mindkét adat megvan."],
            missing: missing(rows, monday, what: "alvásadat"))
    }

    private static func mondayLunch(_ ask: AHetedAsk, _ monday: String) -> AHetedObservation {
        let rows = ["Abbbbbb", "AbbBbbb", "abbbbb.", "AbbbbbB", "abbbbbb", "AbBbbbb"]
        let d = days(rows, monday)
        return AHetedObservation(
            hits: ask.hits, misses: ask.misses, causeWord: "hétfő", effectWord: "kimaradt ebéd",
            days: d, compare: aHetedObsCompare(d, causeLabel: "Hétfőn"),
            examples: [
                AHetedObsExample(date: key(monday, row: 5, of: rows, day: 0), supports: true, lines: [
                    .init(symbol: "fork.knife", text: "Reggeli 8:10, utána vacsora 19:40"), .init(symbol: "calendar", text: "Öt megbeszélés délig")]),
                AHetedObsExample(date: key(monday, row: 4, of: rows, day: 0), supports: false, lines: [
                    .init(symbol: "fork.knife", text: "Ebéd 12:45")]),
            ],
            since: key(monday, row: 0, of: rows, day: 0), trend: [0.50, 0.52, 0.47, 0.55, 0.50, 0.56],
            ifTrue: "Hétfő reggel szólok, hogy tervezz ebédet, és adok hozzá egy gyors ötletet.",
            reasoning: "Az utolsó hat hétfőből négyen nincs ebéd a naplódban, a többi napon ez ritka.",
            alternative: "Lehet, hogy hétfőn eszel, csak nem rögzíted.",
            method: ["Kimaradt ebéd: 11 és 15 óra között nincs rögzített étkezés.",
                     "Az utolsó hat hetet nézem."],
            missing: missing(rows, monday, what: "ételnapló"))
    }

    private static func lateDinner(_ ask: AHetedAsk, _ monday: String) -> AHetedObservation {
        let rows = ["bbabbAb", "bAbb.bb", "bbAbBbA"]
        let d = days(rows, monday)
        return AHetedObservation(
            hits: ask.hits, misses: ask.misses, causeWord: "késői vacsora", effectWord: "alacsonyabb reggeli energia",
            days: d, compare: aHetedObsCompare(d, causeLabel: "Késői vacsora után"),
            examples: [
                AHetedObsExample(date: key(monday, row: 2, of: rows, day: 2), supports: true, lines: [
                    .init(symbol: "fork.knife", text: "Vacsora 21:40"), .init(symbol: "bolt.fill", text: "Másnap reggel: fáradt")]),
                AHetedObsExample(date: key(monday, row: 0, of: rows, day: 2), supports: false, lines: [
                    .init(symbol: "fork.knife", text: "Vacsora 21:15"), .init(symbol: "bolt.fill", text: "Másnap reggel: friss")]),
            ],
            since: key(monday, row: 0, of: rows, day: 2), trend: [0.35, 0.40, 0.46],
            ifTrue: "Este nyolc után szólok, ha még nem vacsoráztál, és könnyebb vacsorát ajánlok.",
            reasoning: "Ha este kilenc után eszel, másnap reggel alacsonyabbra jelölöd az energiádat.",
            method: ["Késői vacsora: az utolsó étkezés este kilenc után volt.",
                     "Reggeli energia: amit a reggeli bejelentkezésben jelölsz."],
            missing: missing(rows, monday, what: "reggeli bejelentkezés"))
    }

    // MARK: Building days

    /// One string a week, Monday first, the last one the reviewed week: `A` cause and effect, `a` cause alone,
    /// `B` effect on another day, `b` neither, `.` nothing recorded.
    private static func days(_ rows: [String], _ monday: String) -> [AHetedObsDay] {
        rows.enumerated().flatMap { r, row in
            row.enumerated().map { i, ch -> AHetedObsDay in
                let date = key(monday, row: r, of: rows, day: i)
                switch ch {
                case "A": return AHetedObsDay(date: date, cause: true, effect: true)
                case "a": return AHetedObsDay(date: date, cause: true, effect: false)
                case "B": return AHetedObsDay(date: date, cause: false, effect: true)
                case "b": return AHetedObsDay(date: date, cause: false, effect: false)
                default: return AHetedObsDay(date: date)
                }
            }
        }
    }

    private static func missing(_ rows: [String], _ monday: String, what: String) -> String? {
        let gaps = days(rows, monday).filter { !$0.counts }.map { aHetedObsDayLabel($0.date, weekday: true) }
        guard !gaps.isEmpty else { return nil }
        return "\(gaps.joined(separator: "; ")): ezekről a napokról nincs \(what), ezért kihagytam őket."
    }

    private static func key(_ monday: String, row: Int, of rows: [String], day: Int) -> String {
        let f = DateFormatter()
        f.calendar = Calendar.current; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let back = rows.count - 1 - row
        guard let start = f.date(from: monday),
              let moved = Calendar.current.date(byAdding: .day, value: day - 7 * back, to: start) else { return monday }
        return f.string(from: moved)
    }
}
#endif
