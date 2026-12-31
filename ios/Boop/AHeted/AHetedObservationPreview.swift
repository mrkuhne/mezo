#if DEBUG
import Foundation
import BoopCore

/// Invented days behind the preview patterns of „A heted” (`-preview shell -previewAHeted page -pAHetedSheet p1…p6`):
/// p1 megbízható, p2 still collecting, p3 alakul, p4 read from his entries, p5 out of reach, p6 loading; `-pAHetedFlat YES` shows
/// enough days that are all alike. Never his own data.
@MainActor enum AHetedObservationPreview {
    /// `nil` outside a preview launch.
    static func phase(_ ask: AHetedAsk, monday: String) -> PAHetedObservationPage.Phase? {
        guard UserDefaults.standard.string(forKey: "previewAHeted") != nil else { return nil }
        if UserDefaults.standard.bool(forKey: "pAHetedFlat") { return .ready(alike(monday)) }
        switch ask.id {
        case "p1": return .ready(sleepAfterTraining(monday))
        case "p2": return .ready(lateDinner(monday))
        case "p3": return .ready(stepsAndDinner(monday))
        case "p4": return .ready(stressAndSnacks(monday))
        case "p6": return .loading
        default: return .failed
        }
    }

    // MARK: The samples

    private static func sleepAfterTraining(_ monday: String) -> AHetedObservation {
        let rows = ["bAbAbBb", "bAbaBbb", "BAbA.ab", "bAbAbAB", "..bAbab", "bABAbAb"]
        return AHetedObservation(
            strong: true, effectWord: "hosszabb alvás", causeLabel: "Edzésnap után", otherLabel: "Pihenőnap után",
            days: days(rows, monday),
            examples: [
                AHetedObsExample(date: key(monday, row: 5, of: rows, day: 1), lines: [
                    .init(symbol: "dumbbell.fill", text: "Kondi, 70 perc"), .init(symbol: "bed.double.fill", text: "7 óra 50 perc alvás")]),
                AHetedObsExample(date: key(monday, row: 4, of: rows, day: 5), lines: [
                    .init(symbol: "dumbbell.fill", text: "Kondi, 65 perc"), .init(symbol: "bed.double.fill", text: "6 óra 20 perc alvás")]),
                AHetedObsExample(date: key(monday, row: 3, of: rows, day: 3), lines: [
                    .init(symbol: "figure.run", text: "Futás, 6 km"), .init(symbol: "bed.double.fill", text: "8 óra 5 perc alvás")]),
            ],
            since: key(monday, row: 0, of: rows, day: 2), trend: [0.42, 0.48, 0.55, 0.61, 0.70, 0.76],
            reasoning: "Az edzésnapok éjszakáin átlagosan fél órával többet alszol. Pihenőnapok után ez sokkal ritkább.",
            alternative: "Lehet, hogy edzésnapokon egyszerűen korábban fekszel le, és ettől hosszabb az alvás.",
            method: ["Edzésnap: amikor rögzített edzésed vagy sportod volt.",
                     "Hosszabb alvás: amikor a szokásosnál többet aludtál aznap éjjel.",
                     "Ha edzés után hosszabb az alvás, vagy pihenőnap után nem, az erre utal. Ha fordítva, az ellenpélda.",
                     "Az utolsó hat hetet nézem, és csak azokat a napokat, amelyekről mindkét adat megvan."],
            missing: missing(rows, monday, what: "alvásadat"))
    }

    private static func stepsAndDinner(_ monday: String) -> AHetedObservation {
        let rows = ["AbaBAbb", "bBAbaBb", "Ab.aBAb", "aBbAb.a", "BAbaAbB", "bA..aBA"]
        return AHetedObservation(
            effectWord: "nagyobb vacsora", causeLabel: "Sok lépés után", otherLabel: "Kevés lépés után",
            days: days(rows, monday),
            examples: [
                AHetedObsExample(date: key(monday, row: 5, of: rows, day: 6), lines: [
                    .init(symbol: "shoeprints.fill", text: "12 400 lépés"), .init(symbol: "fork.knife", text: "Vacsora: 920 kcal")]),
                AHetedObsExample(date: key(monday, row: 5, of: rows, day: 4), lines: [
                    .init(symbol: "shoeprints.fill", text: "11 100 lépés"), .init(symbol: "fork.knife", text: "Vacsora: 480 kcal")]),
            ],
            since: key(monday, row: 0, of: rows, day: 0), trend: [0.50, 0.52, 0.47, 0.55, 0.50, 0.56],
            reasoning: "Azokon a napokon, amikor sokat sétálsz, este gyakrabban eszel a szokásosnál többet.",
            alternative: "Lehet, hogy ezeken a napokon későn ebédelsz, és a vacsora pótolja, ami napközben kimaradt.",
            method: ["Sok lépés: amikor a szokásosnál többet léptél.",
                     "Nagyobb vacsora: amikor este a szokásosnál többet ettél.",
                     "Az utolsó hat hetet nézem, és csak azokat a napokat, amelyekről mindkét adat megvan."],
            missing: missing(rows, monday, what: "lépésszám vagy vacsora"))
    }

    private static func lateDinner(_ monday: String) -> AHetedObservation {
        let rows = ["..A.a..", "b...A.b"]
        func day(_ row: Int, _ i: Int, _ dinner: String, _ energy: String) -> AHetedObsExample {
            AHetedObsExample(date: key(monday, row: row, of: rows, day: i), lines: [
                .init(symbol: "fork.knife", text: "Vacsora \(dinner)"), .init(symbol: "bolt.fill", text: "Másnap reggel: \(energy)")])
        }
        return AHetedObservation(
            effectWord: "alacsonyabb reggeli energia", days: days(rows, monday),
            examples: [day(1, 6, "18:50", "friss"), day(1, 4, "21:40", "fáradt"), day(1, 0, "19:10", "friss"),
                       day(0, 4, "21:15", "friss"), day(0, 2, "21:30", "fáradt")],
            since: key(monday, row: 0, of: rows, day: 2),
            reasoning: "Ha este kilenc után eszel, másnap reggel alacsonyabbra jelölöd az energiádat.",
            method: ["Késői vacsora: az utolsó étkezés este kilenc után volt.",
                     "Reggeli energia: amit a reggeli bejelentkezésben jelölsz."],
            missing: "Az utolsó két hétből kilenc napról hiányzik a vacsora vagy a másnap reggeli bejelentkezés, ezért ezeket nem számolom.")
    }

    private static func alike(_ monday: String) -> AHetedObservation {
        let rows = [".......", "......."]
        return AHetedObservation(
            paired: 9, effectWord: "rövidebb alvás", causeLabel: "Feszültebb nap után", otherLabel: "Nyugodtabb nap után",
            examples: (0..<5).map { i in
                AHetedObsExample(date: key(monday, row: 1, of: rows, day: 5 - i), lines: [
                    .init(symbol: "brain", text: "Stressz: 4/10"), .init(symbol: "bed.double.fill", text: "Alvás másnap: \(6 + i % 3) óra")])
            },
            since: key(monday, row: 0, of: rows, day: 0),
            method: ["A másodikat mindig a következő napon nézem."],
            missing: "Stressz: a számolható napokon eddig mindig ugyanaz volt, ezért még nincs mit összevetnem.")
    }

    private static func stressAndSnacks(_ monday: String) -> AHetedObservation {
        let rows = [".......", "......."]
        return AHetedObservation(
            basis: .notes,
            examples: [
                AHetedObsExample(date: key(monday, row: 1, of: rows, day: 3), lines: [
                    .init(symbol: "book.closed.fill", text: "„Egész nap rohantam, este csokiztam.”"), .init(symbol: "fork.knife", text: "Nasi 21:50")]),
                AHetedObsExample(date: key(monday, row: 0, of: rows, day: 1), lines: [
                    .init(symbol: "checklist", text: "Bejelentkezés: feszült"), .init(symbol: "fork.knife", text: "Nasi 22:10")]),
            ],
            since: key(monday, row: 1, of: rows, day: 4),
            reasoning: "Két olyan napon is nassoltál este, amikor feszültnek írtad magad.",
            alternative: "Lehet, hogy ezeken a napokon egyszerűen keveset ettél napközben.")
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
        let gaps = days(rows, monday).filter { $0.supports == nil }.map { aHetedObsDayLabel($0.date, weekday: true) }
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
