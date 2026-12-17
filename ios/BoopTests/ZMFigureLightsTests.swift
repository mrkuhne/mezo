import Testing
import SwiftUI
@testable import BoopCore
import BoopDesign
@testable import Boop

/// Round 3 (mezo-r36n9.439): the figure lights up only from real values.
@MainActor struct ZMFigureLightsTests {
    private func ring(_ k: ScoreKind, _ p: Int?) -> ScoreRing {
        ScoreRing(kind: k, percent: p, band: nil, caption: "", accessibility: "")
    }

    @Test func eachScoreLightsItsPlaceAsBrightAsItIs() {
        let l = ZMMaHeroLights.build([ring(.terheles, 34), ring(.regeneracio, 74), ring(.alvas, 78)])
        #expect(l.map(\.places) == [[.shoulderLeft, .shoulderRight], [.heart], [.head]])
        #expect(l.map(\.strength) == [0.34, 0.74, 0.78])
    }

    @Test func noScoreNoLight() {
        #expect(ZMMaHeroLights.build([ring(.terheles, nil), ring(.regeneracio, nil), ring(.alvas, 50)]).map(\.id) == ["alvas"])
    }

    private func metric(_ id: String, _ value: String?, _ status: TestStatus? = .normal, measured: Bool = true) -> TestState.Metric {
        .init(id: id, icon: "", title: "\(id) · 30 nap", value: value, unit: "", status: status, series: [], band: nil, hue: .blue,
              accessibility: id, measured: measured)
    }

    @Test func onlyMeasuredValuesBecomePoints() {
        let p = ZMBodyPoints.build([metric("restingHr", "54"), metric("hrv", nil), metric("respRate", "14", measured: false), metric("vo2max", "44")])
        #expect(p.map(\.id) == ["restingHr"])
        #expect(ZMBodyPoints.build([]).isEmpty)
        #expect(ZMBodyPoints.lights([]).isEmpty)
    }

    @Test func fourPointsAtMostAndAnOffValueTakesTheSeat() {
        let all = [metric("restingHr", "54"), metric("hrv", "55"), metric("respRate", "14"), metric("spo2", "97"), metric("wristTemp", "0")]
        #expect(ZMBodyPoints.build(all).map(\.id) == ["restingHr", "hrv", "respRate", "wristTemp"])
        let low = [metric("respRate", "14"), metric("spo2", "91", .worse())]
        let p = ZMBodyPoints.build(low)
        #expect(p.map(\.id) == ["spo2"] && p[0].off)
    }

    @Test func offValuesWithoutAPlaceAreNamed() {
        let state = TestState.preview("off")
        let points = ZMBodyPoints.build(state.groups.flatMap(\.metrics))
        #expect(points.filter(\.off).map(\.id) == ["rhr", "hrv"])
        #expect(ZMBodyPoints.unplaced(state.hero, points).isEmpty)
        #expect(ZMBodyPoints.unplaced(state.hero, []) == state.hero.off)
    }
}
