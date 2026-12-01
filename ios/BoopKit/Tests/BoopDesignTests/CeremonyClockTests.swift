import Testing
@testable import BoopDesign

/// When the stars light and how they are drawn and read out (`mezo-r36n9.240`, spec 2026-11-30 §4.4, §5.3, §12).
struct CeremonyClockTests {
    private func close(_ a: Double?, _ b: Double) -> Bool { a.map { abs($0 - b) < 0.000_001 } ?? false }

    @Test func lastStarLightsAtTheEnd() throws {
        let lights = try (0..<5).map { try #require(CeremonyClock.workoutLights($0, stars: 4.5)) }
        #expect(close(lights[0], 0.45))
        #expect(close(lights[4], 1.7))
        #expect(zip(lights, lights.dropFirst()).allSatisfy { $0 < $1 })
    }

    /// A moment before its beat the star is still dark, even if a page hands over a negative age.
    @MainActor @Test func aStarIsDarkBeforeItsBeat() {
        #expect(!IgnitingStar(target: .full, size: 48, age: -0.1).lit)
        #expect(!IgnitingStar(target: .full, size: 48, age: nil).lit)
        #expect(!IgnitingStar(target: .outline, size: 48, age: 1).lit)
        #expect(IgnitingStar(target: .full, size: 48, age: 0).lit)
        #expect(IgnitingStar(target: .half, size: 48, age: 0.2).lit)
    }

    @Test func unearnedStarsNeverLight() {
        #expect(CeremonyClock.workoutLights(2, stars: 3) != nil)
        #expect(CeremonyClock.workoutLights(3, stars: 3) == nil)
        #expect(CeremonyClock.workoutLights(4, stars: 3) == nil)
        #expect(CeremonyClock.mealLights(3, stars: 3) == nil)
    }

    @Test func oneStar() {
        #expect(close(CeremonyClock.workoutLights(0, stars: 0.5), 1.3))
        #expect(CeremonyClock.workoutLights(1, stars: 0.5) == nil)
    }

    @Test func mealLights() {
        #expect(close(CeremonyClock.mealLights(0, stars: 5), 0.15))
        #expect(close(CeremonyClock.mealLights(4, stars: 5), 0.8))
        #expect(close(CeremonyClock.mealLights(0, stars: 1), 0.5))
    }

    @Test func rampStaysBetweenZeroAndOne() {
        #expect(CeremonyClock.ramp(1, from: 2, length: 0.5) == 0)
        #expect(close(CeremonyClock.ramp(2.25, from: 2, length: 0.5), 0.875))
        #expect(CeremonyClock.ramp(9, from: 2, length: 0.5) == 1)
    }

    @Test func fills() {
        let drawn: [StarFill] = (0..<5).map { StarFill.of(3.5, at: $0) }
        #expect(drawn == [.full, .full, .full, .half, .outline])
    }

    @Test func spoken() {
        #expect(starsSpoken(4.5) == "4 és fél csillag az ötből")
        #expect(starsSpoken(0.5) == "Fél csillag az ötből")
        #expect(starsSpoken(4) == "4 csillag az ötből")
    }
}
