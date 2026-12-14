import Foundation

/// mezo-r36n9.458: Keretem's words for each credit feature (spike copy). An unknown key has no label, and its row is
/// hidden — a code never reaches the screen.
public enum KeretemLabels {
    public static func label(for feature: String) -> String? {
        switch feature {
        case "DEEP_ANSWER": "Mély válasz"
        case "COUNCIL": "Szakértők estéje"
        case "NIGHT_SEARCH": "Éjszakai felismerés"
        case "MA_REFRESH": "Ma-értékelés frissítése"
        case "WEEKLY_REVIEW": "Heti áttekintés"
        case "QUICK_ANSWER": "Gyors válasz"
        case "BASE_AI": "Alap AI-funkció"
        case "MAIL_ITEM": "Levelek osztályozása"
        default: nil
        }
    }

    /// The period a meter counts in, as he reads it under the meter.
    public static func unit(for feature: String) -> String {
        switch feature {
        case "DEEP_ANSWER", "QUICK_ANSWER", "BASE_AI": "e hónapban"
        case "COUNCIL", "NIGHT_SEARCH": "e héten"
        case "WEEKLY_REVIEW": "e héten"
        default: "ma"
        }
    }

    /// The order Keretem lists the meters in (most felt first).
    public static let order = ["DEEP_ANSWER", "COUNCIL", "NIGHT_SEARCH", "MA_REFRESH", "WEEKLY_REVIEW", "MAIL_ITEM",
                               "QUICK_ANSWER", "BASE_AI"]

    /// What a tier gives, in the tier chooser's words (spike `FSzintek`), built from the server's numbers so a price
    /// change needs no app update.
    public static func tierLines(_ row: CreditTierRow) -> [String] {
        let a = row.allowance
        func n(_ k: String) -> Int { a[k] ?? 0 }
        if row.tier == "FREE" {
            var out = ["Minden naplózás, terv és grafikon", "AI kreditből, darabonként"]
            if n("MA_REFRESH") > 0 { out.append("Hetente \(n("MA_REFRESH")) Ma-értékelés") }
            out += ["Rövid heti áttekintés", "A naplózás kreditet hoz"]
            return out
        }
        var out: [String] = []
        if n("BASE_AI") == -1 { out.append("Minden alap AI korlátlanul") }
        if n("QUICK_ANSWER") == -1 { out.append("Korlátlan gyors válasz") }
        if n("DEEP_ANSWER") > 0 { out.append("\(n("DEEP_ANSWER")) mély válasz havonta") }
        if n("MA_REFRESH") > 0 { out.append("Naponta \(n("MA_REFRESH")) Ma-értékelés") }
        if let c = row.councilDaysPerWeek, c > 0 {
            out.append(c >= 7 ? "Szakértők estéje minden este" : "Szakértők estéje hetente \(times(c))")
        }
        if let s = row.nightSearchDaysPerWeek, s > 0 {
            out.append(s >= 7 ? "Éjszakai felismerés minden éjjel" : "Éjszakai felismerés hetente \(times(s))")
        }
        if n("WEEKLY_REVIEW") == -1 { out.append("Teljes heti áttekintés") }
        if row.grantTenths > 0 {
            out.append("+\(row.grantTenths / 10) kredit havonta (legfeljebb \(row.ceilingTenths / 10))")
        }
        return out
    }

    /// „egyszer”, „kétszer” … — how many times a week, in words.
    static func times(_ n: Int) -> String {
        ["", "egyszer", "kétszer", "háromszor", "négyszer", "ötször", "hatszor"].indices.contains(n)
            ? ["", "egyszer", "kétszer", "háromszor", "négyszer", "ötször", "hatszor"][n] : "\(n) alkalommal"
    }
}
