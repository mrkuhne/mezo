import Foundation
import Testing
@testable import Boop

/// The embedded player's navigation rules (spec 2026-11-30 §5.4).
struct TechniqueWebPolicyTests {
    func decide(_ s: String, main: Bool = true, window: Bool = false, first: Bool = false, tapped: Bool = false) -> TechniqueWebPolicy.Decision {
        TechniqueWebPolicy.decide(url: URL(string: s)!, mainFrame: main, newWindow: window, firstLoad: first, tapped: tapped)
    }

    @Test func thePlayerPageLoads() {
        #expect(decide("https://io.mrkuhne.boop/", first: true) == .allow)
    }

    @Test func providerFramesLoad() {
        #expect(decide("https://www.youtube.com/embed/AbCdEfGhIj1?enablejsapi=1", main: false) == .allow)
        #expect(decide("https://www.instagram.com/reel/PROBA0000/embed/", main: false) == .allow)
        #expect(decide("https://scontent.cdninstagram.com/v/x.jpg", main: false) == .allow)
        #expect(decide("https://www.youtube.com/s/player/x.html", main: false) == .allow)
        #expect(decide("https://www.instagram.com/edzo/", main: false, tapped: true) == .outside(URL(string: "https://www.instagram.com/edzo/")!))
    }

    @Test(arguments: ["https://accounts.google.com/ServiceLogin", "https://www.instagram.com/accounts/login/",
                      "https://instagram.com/login", "https://www.instagram.com/challenge/123",
                      "https://m.facebook.com/login.php"])
    func loginPagesAreBlockedEverywhere(_ s: String) {
        #expect(decide(s) == .login)
        #expect(decide(s, main: false) == .login)
        #expect(decide(s, window: true, tapped: true) == .login)
        #expect(decide(s, first: true) == .login)
    }

    @Test func aLookAlikeIsNotALoginPage() {
        #expect(decide("https://notinstagram.com/login", main: false) == .allow)
        #expect(decide("https://notinstagram.com/login", tapped: true) == .outside(URL(string: "https://notinstagram.com/login")!))
    }

    @Test func aTappedLinkOpensOutside() {
        let u = "https://www.instagram.com/edzo/"
        #expect(decide(u, tapped: true) == .outside(URL(string: u)!))
        #expect(decide(u, window: true, tapped: true) == .outside(URL(string: u)!))
    }

    @Test func untappedOrPlainLinksGoNowhere() {
        #expect(decide("https://www.youtube.com/watch?v=AbCdEfGhIj1") == .cancel)
        #expect(decide("http://www.instagram.com/edzo/", tapped: true) == .cancel)
        #expect(decide("https://www.youtube.com/", window: true) == .cancel)
    }
}
