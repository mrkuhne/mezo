import Foundation

/// The one clock of the ceremonial pages (mezo-r36n9.240): every moving part is a pure function of the seconds since
/// its pass began. Times are seconds; the meal's pass starts after the sheet has landed (`mealLanding`).
public enum CeremonyClock {
    public static let workoutTotal = 2.7, starsStart = 0.45, starsEnd = 1.7
    public static let verdict = 1.75, fiveStarBurst = 1.78, cards = 2.05, record = 2.35

    public static let mealLanding = 0.5, mealTotal = 1.0
    /// When the meal's verdict and buttons start to appear, over the rest of the pass.
    public static let mealTold = 0.8

    public static func ease(_ x: Double) -> Double { 1 - pow(1 - min(1, max(0, x)), 3) }

    public static func ramp(_ t: Double, from: Double, length: Double) -> Double { ease((t - from) / length) }

    /// When star `i` lights on the workout page: an even beat left to right, the last earned one on `starsEnd`.
    /// `nil` for a star he did not earn.
    public static func workoutLights(_ i: Int, stars: Double) -> Double? {
        let n = Int(stars.rounded(.up))
        guard i < n else { return nil }
        guard n > 1 else { return starsEnd - 0.4 }
        return starsStart + (starsEnd - starsStart) * pow(Double(i) / Double(n - 1), 1.08)
    }

    /// The same on the meal sheet.
    public static func mealLights(_ i: Int, stars: Int) -> Double? {
        guard i < stars else { return nil }
        return stars > 1 ? 0.15 + 0.65 * Double(i) / Double(stars - 1) : 0.5
    }
}
