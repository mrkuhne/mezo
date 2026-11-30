import Testing
@testable import BoopCore

/// The points, stars and verdict of a logged meal (`mezo-r36n9.240`, spec 2026-11-30 §5.2).
struct MealResultTests {
    @Test(arguments: [(0.0, 0, 1, "Rögzítve — minden adat segít."), (0.20, 20, 1, "Rögzítve — minden adat segít."),
                      (0.21, 21, 2, "Ez is számít."), (0.52, 52, 3, "Rendben van."), (0.74, 74, 4, "Erős tányér."),
                      (0.83, 83, 5, "Hibátlan választás."), (1.0, 100, 5, "Hibátlan választás.")])
    func starsAndVerdicts(score: Double, points: Int, stars: Int, verdict: String) {
        let r = MealResult(score: score)
        #expect(r.points == points)
        #expect(r.stars == stars)
        #expect(r.verdict == verdict)
    }

    /// The stars follow the number shown in the ring, not the hidden decimals.
    @Test func roundsFirst() {
        #expect(MealResult(score: 0.204).points == 20)
        #expect(MealResult(score: 0.204).stars == 1)
        #expect(MealResult(score: 0.206).points == 21)
        #expect(MealResult(score: 0.206).stars == 2)
    }
}
