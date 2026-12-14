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
}
