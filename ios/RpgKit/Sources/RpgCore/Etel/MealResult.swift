import Foundation

/// The result of a logged meal (mezo-r36n9.240, spec 2026-11-30 §5.2). The stars follow the rounded points the ring
/// shows, so the two can never disagree.
public struct MealResult: Equatable, Sendable {
    /// 0…100, as in the score ring.
    public let points: Int
    /// 1…5, whole.
    public let stars: Int
    public let verdict: String

    /// `score` is the server's 0…1 meal score.
    public init(score: Double) {
        points = Int((score * 100).rounded())
        stars = min(5, max(1, Int((Double(points) / 20).rounded(.up))))
        verdict = switch stars {
        case 5: "Hibátlan választás."
        case 4: "Erős tányér."
        case 3: "Rendben van."
        case 2: "Ez is számít."
        default: "Rögzítve — minden adat segít."
        }
    }
}
