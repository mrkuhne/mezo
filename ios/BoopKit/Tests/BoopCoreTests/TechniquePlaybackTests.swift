import Foundation
import Testing
@testable import BoopCore

/// The player's states and the sheet's rest line (spec 2026-11-30 §5.4, §5.5, §5.7).
struct TechniquePlaybackTests {
    @Test func nothingIsMountedBeforeATap() {
        let p = TechniquePlayback()
        #expect(p.state == .poster)
        #expect(!p.mountsPlayer)
    }

    @Test func playLoadsThenPlays() {
        var p = TechniquePlayback()
        p.play(online: true)
        #expect(p.state == .loading(slow: false) && p.mountsPlayer)
        p.handle(.ready, attempt: p.attempt)
        #expect(p.state == .playing)
    }

    @Test(arguments: [(100, TechniquePlayback.Problem.removed), (101, .onlyOnYouTube), (150, .onlyOnYouTube),
                      (2, .cannotPlay), (5, .cannotPlay), (153, .cannotPlay), (999, .cannotPlay)])
    func youTubeErrors(_ code: Int, _ problem: TechniquePlayback.Problem) {
        var p = TechniquePlayback()
        p.play(online: true)
        p.handle(.youTubeError(code), attempt: p.attempt)
        #expect(p.state == .problem(problem))
        #expect(!p.mountsPlayer)
    }

    @Test func offlineAtTapAndWhileLoading() {
        var p = TechniquePlayback()
        p.play(online: false)
        #expect(p.state == .problem(.offline) && !p.mountsPlayer)
        p.play(online: true)
        p.handle(.offline, attempt: p.attempt)
        #expect(p.state == .problem(.offline))
    }

    @Test func loginIsBlocked() {
        var p = TechniquePlayback()
        p.play(online: true)
        p.handle(.loginBlocked, attempt: p.attempt)
        #expect(p.state == .problem(.login))
    }

    @Test func slowThenReady() {
        var p = TechniquePlayback()
        p.play(online: true)
        p.slowTimer(attempt: p.attempt)
        #expect(p.state == .loading(slow: true) && p.mountsPlayer)
        p.handle(.ready, attempt: p.attempt)
        #expect(p.state == .playing)
        p.slowTimer(attempt: p.attempt)
        #expect(p.state == .playing)
    }

    @Test func aRetryIsANewAttemptAndOldNewsIsIgnored() {
        var p = TechniquePlayback()
        p.play(online: true)
        let first = p.attempt
        p.handle(.failed, attempt: first)
        p.play(online: true)
        #expect(p.attempt > first)
        p.handle(.youTubeError(100), attempt: first)
        p.slowTimer(attempt: first)
        #expect(p.state == .loading(slow: false))
    }

    @Test func stopAlwaysGoesBackToThePoster() {
        var p = TechniquePlayback()
        p.play(online: true); p.handle(.ready, attempt: p.attempt)
        let playing = p.attempt
        p.stop()
        #expect(p.state == .poster && !p.mountsPlayer)
        p.handle(.ready, attempt: playing)
        #expect(p.state == .poster, "a late event from the closed player changes nothing")
        p.play(online: true); p.handle(.youTubeError(150), attempt: p.attempt); p.stop()
        #expect(p.state == .poster)
    }

    @Test func heightAndOutsideChangeNoState() {
        var p = TechniquePlayback()
        p.play(online: true); p.handle(.ready, attempt: p.attempt)
        p.handle(.height(640), attempt: p.attempt)
        p.handle(.outside(URL(string: "https://www.instagram.com/edzo/")!), attempt: p.attempt)
        #expect(p.state == .playing)
    }

    // MARK: - The rest line

    let t0 = Date(timeIntervalSince1970: 1_796_000_000)

    @Test func runningCountsDown() {
        var r = TechniqueRestLine()
        r.observe(ends: t0.addingTimeInterval(84), now: t0)
        #expect(r.display(now: t0) == .running(84))
        #expect(r.display(now: t0.addingTimeInterval(0.5)) == .running(84))
    }

    @Test func zeroIsOverAndStaysOver() {
        var r = TechniqueRestLine()
        r.observe(ends: t0.addingTimeInterval(10), now: t0)
        #expect(r.display(now: t0.addingTimeInterval(10)) == .over)
        r.observe(ends: nil, now: t0.addingTimeInterval(12))
        #expect(r.display(now: t0.addingTimeInterval(60)) == .over)
    }

    @Test func skippedRestIsNotOver() {
        var r = TechniqueRestLine()
        r.observe(ends: t0.addingTimeInterval(90), now: t0)
        r.observe(ends: nil, now: t0.addingTimeInterval(20))
        #expect(r.display(now: t0.addingTimeInterval(20)) == .hidden)
        #expect(r.display(now: t0.addingTimeInterval(200)) == .hidden)
    }

    @Test func extendingMovesTheEnd() {
        var r = TechniqueRestLine()
        r.observe(ends: t0.addingTimeInterval(30), now: t0)
        r.observe(ends: t0.addingTimeInterval(45), now: t0.addingTimeInterval(10))
        #expect(r.display(now: t0.addingTimeInterval(10)) == .running(35))
    }

    @Test func aNewRestReplacesOver() {
        var r = TechniqueRestLine()
        r.observe(ends: t0.addingTimeInterval(5), now: t0)
        r.observe(ends: nil, now: t0.addingTimeInterval(6))
        #expect(r.display(now: t0.addingTimeInterval(6)) == .over)
        r.observe(ends: t0.addingTimeInterval(100), now: t0.addingTimeInterval(10))
        #expect(r.display(now: t0.addingTimeInterval(10)) == .running(90))
    }

    @Test func noRestIsHidden() {
        let r = TechniqueRestLine()
        #expect(r.display(now: t0) == .hidden)
    }
}
