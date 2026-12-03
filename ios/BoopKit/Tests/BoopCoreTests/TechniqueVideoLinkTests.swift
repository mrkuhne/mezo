import Foundation
import Testing
@testable import BoopCore

/// Which pasted text becomes a saved technique video link (spec 2026-11-30 §5.2). All ids are invented.
struct TechniqueVideoLinkTests {
    static let yt = "AbCdEfGhIj1"          // 11 characters
    static let ig = "PROBA0000"

    func saved(_ raw: String) -> String? {
        if case .link(let l) = TechniqueVideoLink.parse(raw) { return l.url.absoluteString }
        return nil
    }

    @Test(arguments: [
        "https://youtube.com/watch?v=\(yt)", "https://m.youtube.com/watch?v=\(yt)", "https://www.youtube.com/watch?v=\(yt)",
        "https://www.youtube.com/watch?si=x&v=\(yt)", "https://youtu.be/\(yt)?si=x", "https://www.youtube.com/embed/\(yt)",
        "https://www.youtube.com/live/\(yt)", "https://www.youtube-nocookie.com/embed/\(yt)",
        "  https://www.youtube.com/watch?v=\(yt)\n", "http://www.youtube.com/watch?v=\(yt)",
    ])
    func youTubeFormsBecomeTheWatchLink(_ raw: String) {
        #expect(saved(raw) == "https://www.youtube.com/watch?v=\(Self.yt)")
    }

    @Test(arguments: ["t=90", "t=90s", "t=1m30s", "start=90"])
    func startTimeIsKeptInSeconds(_ q: String) {
        #expect(saved("https://www.youtube.com/watch?v=\(Self.yt)&\(q)") == "https://www.youtube.com/watch?v=\(Self.yt)&t=90")
    }

    @Test func shortsKeepTheirKindAndTime() {
        #expect(saved("https://www.youtube.com/shorts/\(Self.yt)?t=5") == "https://www.youtube.com/shorts/\(Self.yt)?t=5")
        #expect(saved("https://youtube.com/shorts/\(Self.yt)") == "https://www.youtube.com/shorts/\(Self.yt)")
    }

    @Test(arguments: ["t=abc", "t=0"])
    func badTimeIsDropped(_ q: String) {
        #expect(saved("https://youtu.be/\(Self.yt)?\(q)") == "https://www.youtube.com/watch?v=\(Self.yt)")
    }

    @Test func instagramForms() {
        #expect(saved("https://www.instagram.com/reel/\(Self.ig)/") == "https://www.instagram.com/reel/\(Self.ig)/")
        #expect(saved("https://instagram.com/reels/\(Self.ig)") == "https://www.instagram.com/reel/\(Self.ig)/")
        #expect(saved("https://www.instagram.com/p/\(Self.ig)/?igsh=abc") == "https://www.instagram.com/p/\(Self.ig)/")
        #expect(saved("https://www.instagram.com/tv/\(Self.ig)") == "https://www.instagram.com/tv/\(Self.ig)/")
        #expect(saved("https://www.instagram.com/some.one_1/reel/\(Self.ig)/?igsh=xyz") == "https://www.instagram.com/reel/\(Self.ig)/")
        #expect(saved("http://m.instagram.com/reel/\(Self.ig)") == "https://www.instagram.com/reel/\(Self.ig)/")
    }

    @Test func providerAndKind() throws {
        guard case .link(let l) = TechniqueVideoLink.parse("https://www.instagram.com/reel/\(Self.ig)/") else {
            Issue.record("not a link"); return
        }
        #expect(l.provider == .instagram && l.kind == .reel && l.id == Self.ig && l.start == nil)
        #expect(l.provider.displayName == "Instagram")
        #expect(TechniqueVideoLink.Provider.youtube.displayName == "YouTube")
    }

    @Test(arguments: [
        "https://www.instagram.com/share/reel/\(ig)", "https://www.instagram.com/share/p/\(ig)", "https://www.instagram.com/share/\(ig)",
    ])
    func shareLinksAreRefused(_ raw: String) {
        #expect(TechniqueVideoLink.parse(raw) == .share)
    }

    @Test(arguments: [
        "", "   ", "fekvenyomás technika", "https://www.tiktok.com/@edzo/video/7301234567890",
        "https://youtube.com.example.com/watch?v=\(yt)", "ftp://www.youtube.com/watch?v=\(yt)",
        "https://www.youtube.com/watch?v=AbCdEfGhIj", "https://www.instagram.com/reel/ABCD/",
        "https://www.youtube.com/@channel", "https://notinstagram.com/reel/\(ig)/",
    ])
    func unsupported(_ raw: String) {
        #expect(TechniqueVideoLink.parse(raw) == .unsupported)
    }

    /// Copied from `api/feature/train/train.yml`, schema `CatalogVideoRequest.videoUrl` (the same pattern is on the
    /// catalog row's `videoUrl`). Every link we save must pass it, or the server answers 400.
    static let serverPattern = #"^https?://((www\.|m\.)?(youtube(-nocookie)?\.com/(watch\?v=|shorts/|embed/|live/)|youtu\.be/)[A-Za-z0-9_-]{11}([&?/#].*)?|(www\.|m\.)?instagram\.com/([A-Za-z0-9_.]+/)?(reels?|p|tv)/[A-Za-z0-9_-]{5,}/?([?#].*)?)$"#

    @Test func everyAcceptedResultMatchesTheServerPattern() {
        let inputs = [
            "https://youtu.be/\(Self.yt)?t=1m30s", "https://www.youtube.com/shorts/\(Self.yt)?t=5",
            "https://www.youtube-nocookie.com/embed/\(Self.yt)", "https://www.youtube.com/watch?v=\(Self.yt)",
            "https://instagram.com/reels/\(Self.ig)", "https://www.instagram.com/p/\(Self.ig)/?igsh=abc",
            "https://www.instagram.com/tv/abcde", "https://www.instagram.com/a.b/reel/\(Self.ig)",
        ]
        for raw in inputs {
            let s = saved(raw)
            #expect(s != nil, "\(raw)")
            #expect(s?.range(of: Self.serverPattern, options: .regularExpression) != nil, "\(raw) → \(s ?? "-")")
        }
    }
}
