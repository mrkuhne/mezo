import SwiftUI
import BoopCore
import BoopDesign

/// „Miből jött össze" (`mezo-r36n9.288.21`): every signal's points, read as a sum from 70 to the score. A missing signal
/// is a pale row that says what is missing.
enum RegeneracioSumCard {

    /// The drawn icon of a row; a signal this app does not know yet gets the score's own.
    static func art(_ key: String) -> String {
        switch key {
        case "alvas": "ikon-sleep-time"
        case "pulzus": "ikon-heart-rate"
        case "terheles": "ikon-load"
        case "checkin": "ikon-checkin"
        case "kimelo": "ikon-bed"
        default: "ikon-recovery"
        }
    }

    static func pointsText(_ points: Int?) -> String {
        guard let points else { return "–" }
        return points > 0 ? "+\(points)" : points < 0 ? "−\(-points)" : "0"
    }

}

