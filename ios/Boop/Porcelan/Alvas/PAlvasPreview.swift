#if DEBUG
import Foundation
import BoopCore

/// Invented nights for the sleep page's stills (`mezo-r36n9.595`). `-previewNight rewriting`: the written words stay
/// while newer ones are made (`mezo-r36n9.634`). `-previewNight empty|partial|writing|failed`: no
/// night this morning; three nights, last night written by hand; the long evaluation still on its way; no answer.
/// `-previewNight nap`: no night this morning, only a long sleep of the day. `-previewNight long`: 10 hours 48 minutes,
/// the widest the length on top gets. `-previewNight early`: to bed at 23:10, where an hour falls next to the bed time.
/// Without the switch: a full month with two missing nights and one written by hand.
enum PAlvasPreview {
    static var mode: String? { UserDefaults.standard.string(forKey: "previewNight") }

    /// The brief's own copy of last night: the same night the page draws.
    static var briefSleep: String {
        mode == "empty" || mode == "nap" ? "null" : #"{"bedtime":"00:35","wakeup":"07:10","totalMin":371,"deepMin":84,"remMin":87,"lightMin":200,"awakeMin":24,"sleepingHr":52,"hypnogram":[\#(steps(lastNight))]}"#
    }

    private static func steps(_ list: [(Int, Int)]) -> String { list.map { #"{"stage":\#($0.0),"minutes":\#($0.1)}"# }.joined(separator: ",") }

    static func night(date: String) -> String {
        let count = mode == "partial" ? 3 : 30
        let nights = (0..<count).reversed().compactMap { back -> String? in
            if mode == nil || mode == "writing", back == 9 || back == 20 { return nil }
            if mode == "empty" || mode == "nap", back == 0 { return nil }
            return row(day(date, back: back), back: back, byHand: mode == "partial" ? back == 0 : back == 5)
        }
        return #"{"date":"\#(date)","nights":[\#(nights.joined(separator: ","))],"reviewState":"\#(mode == "writing" || mode == "rewriting" ? "writing" : "ready")","review":\#(review),"before":\#(before),"daytime":[\#(naps(date))]}"#
    }

    private static func naps(_ date: String) -> String {
        func one(_ back: Int, _ start: String, _ end: String, _ minutes: Int) -> String {
            #"{"date":"\#(day(date, back: back))","start":"\#(start)","end":"\#(end)","totalMin":\#(minutes)}"#
        }
        switch mode {
        case "nap": return one(0, "11:20", "15:10", 214)
        case nil: return [one(10, "14:05", "14:50", 40), one(8, "15:30", "16:10", 35), one(3, "16:20", "17:05", 41), one(1, "13:10", "14:05", 50)].joined(separator: ",")
        default: return ""
        }
    }

    /// `-previewNight partial`: an evening with nothing in it but the bedtime.
    private static var before: String {
        switch mode {
        case "empty", "nap": "null"
        case "partial":
            #"{"says":"Keveset tudok a lefekvés előtti óráidról, ezért nem tudom megmondani, mi hatott az alvásodra.","items":[{"kind":"bedtime","time":"23:10","title":"Lefekvés","text":"Még nem tudom, mikor szoktál lefeküdni.","notable":false}],"notSeen":"Aznapra nem írtál be étkezést, folyadékot, koffeint és alkoholt, ezért erről nem tudok mondani semmit."}"#
        default:
            #"{"says":"A röplabda kemény volt és későn ért véget, ilyenkor a testednek órák kellenek, mire megnyugszik. Ezzel együtt járhat, hogy jó egy órával a szokásos után kerültél ágyba, és így a reggelből hiányzott az alvás. Az étkezésed nem volt túl késői.","items":[{"kind":"load","title":"Napi terhelés","text":"Keményebb napod volt.","notable":false},{"kind":"nap","time":"13:10","title":"Nappali alvás","text":"50 percet aludtál, és 14:05-kor ébredtél, 10 óra 30 perccel lefekvés előtt.","notable":false},{"kind":"meal","time":"19:10","title":"Utolsó beírt étkezés","text":"Csirkés rizs, 640 kcal, 5 óra 25 perccel lefekvés előtt.","notable":false},{"kind":"training","time":"22:05","title":"Röplabda","text":"Kemény volt, és 2 óra 30 perccel lefekvés előtt ért véget.","notable":true},{"kind":"pulse","title":"Esti pulzus","text":"A lefekvés előtti órákban 66 körül járt, 5 ütéssel a szokásos fölött.","notable":false},{"kind":"bedtime","time":"00:35","title":"Lefekvés","text":"1 óra 20 perccel később, mint a szokásos 23:15.","notable":true}],"notSeen":"Aznapra nem írtál be koffeint és alkoholt, ezért erről nem tudok mondani semmit."}"#
        }
    }

    private static var review: String {
        switch mode {
        case "empty", "nap": "null"
        case "writing":
            #"{"headline":"Rövid, de mély éjszaka","paragraphs":["6 óra 11 percet aludtál, ez a célodnál rövidebb."],"tonight":null,"aiWords":false}"#
        case "partial":
            #"{"headline":"Megvolt az alvásod","paragraphs":["7 óra 10 percet aludtál. Az éjszakát kézzel írtad be, ezért a szakaszait nem látom."],"tonight":"22:30 a lefekvési célod, ma ezt az egyet próbáld tartani.","aiWords":true}"#
        default:
            #"{"headline":"Rövid, de mély éjszaka","paragraphs":["6 óra 11 percet aludtál, ez majdnem két órával kevesebb a célodnál. Nem az éjszaka volt nyugtalan: későn, 00:35-kor feküdtél le, a szokásosnál jó egy órával később.","Amit aludtál, az viszont jó minőségű volt. A mély alvásod 1 óra 24 perc, az alvásod majdnem negyede, és a pulzusod az éjszaka közepére 45-ig lement. A REM lett rövidebb: ez főleg az éjszaka végén gyűlik össze, és onnan hiányzik most a legtöbb.","A héten ez a harmadik rövid éjszakád, ezért délután hamarabb elfáradhatsz. A mai edzést megcsinálhatod, de ne ma próbálj csúcsot."],"tonight":"22:30-kor tedd le a telefont, és 23 órára legyél ágyban. Egyetlen hosszabb éjszaka sokat visszahoz a REM-ből.","aiWords":true}"#
        }
    }

    /// Follows the owner's own picture: short, late, with four rounds of deep and REM.
    private static let lastNight = [(0, 6), (2, 14), (3, 38), (2, 22), (1, 9), (2, 31), (3, 27), (2, 24), (0, 4), (2, 18), (1, 21), (2, 36), (3, 19), (2, 27), (1, 26), (0, 8), (2, 23), (1, 31), (0, 6), (2, 5)]

    private static func row(_ date: String, back: Int, byHand: Bool) -> String {
        if byHand { return #"{"date":"\#(date)","bedtime":"23:10","wakeup":"06:45","totalMin":430,"hypnogram":[]}"# }
        let night = back == 0 ? lastNight + (mode == "long" ? [(2, 277)] : []) : wave(back)
        let sum = Dictionary(grouping: night, by: \.0).mapValues { $0.map(\.1).reduce(0, +) }
        let span = night.map(\.1).reduce(0, +), awake = sum[0] ?? 0
        let bed = back == 0 ? (mode == "early" ? 23 * 60 + 10 : 35) : (23 * 60 + 20 + Int(38 * sin(Double(back) * 1.7)) + (back % 7 < 2 ? 45 : 0)) % 1440
        let wake = (bed + span) % 1440
        func clock(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }
        let hr = 51 + Int((2.6 * sin(Double(back) * 0.9)).rounded())
        return #"{"date":"\#(date)","bedtime":"\#(clock(bed))","wakeup":"\#(clock(wake))","totalMin":\#(span - awake),"inBedMin":\#(span),"deepMin":\#(sum[3] ?? 0),"remMin":\#(sum[1] ?? 0),"lightMin":\#(sum[2] ?? 0),"awakeMin":\#(awake),"sleepingHr":\#(hr),"hypnogram":[\#(steps(night))]}"#
    }

    /// Four or five rounds of a night, a little different every day.
    private static func wave(_ back: Int) -> [(Int, Int)] {
        let w = sin(Double(back) * 2.1), rounds = back % 5 == 3 ? 4 : 5
        return (0..<rounds).flatMap { r -> [(Int, Int)] in
            [(2, 26 + Int(8 * w)), (3, max(8, 34 - r * 7 + Int(6 * w))), (2, 24), (1, 10 + r * 5 + Int(4 * w)), (0, 3 + (back + r) % 4)]
        }
    }

    static func pulse(from: Date, to: Date) -> [HeartRateBucket] {
        guard UserDefaults.standard.string(forKey: "previewVitals") != "none", mode != "partial" else { return [] }
        let n = max(Int(to.timeIntervalSince(from) / 300), 1)
        return (0..<n).map { i in
            let t = Double(i) / Double(n), s = from.addingTimeInterval(Double(i) * 300)
            let bpm = 58 - 10 * sin(.pi * min(t * 1.25, 1)) + 2.2 * sin(Double(i) * 0.8) + 1.4 * sin(Double(i) * 0.31)
            return HeartRateBucket(start: s, end: s.addingTimeInterval(300), avg: bpm, min: bpm - 1, max: bpm + 2)
        }
    }

    private static func day(_ ymd: String, back: Int) -> String {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: ymd) else { return ymd }
        return f.string(from: d.addingTimeInterval(-Double(back) * 86_400))
    }
}
#endif
