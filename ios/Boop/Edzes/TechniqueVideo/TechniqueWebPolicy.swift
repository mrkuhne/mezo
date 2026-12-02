import Foundation

/// Which navigations the embedded technique player may make (spec 2026-11-30 §5.4). The player page itself loads; the
/// frames inside it load as the provider wants (the rule the phone check passed with, §7.1); a login page never loads,
/// in any frame or window; a link that leaves the player opens outside, and only after a tap.
enum TechniqueWebPolicy {
    enum Decision: Equatable { case allow, cancel, login, outside(URL) }

    static func decide(url: URL, mainFrame: Bool, newWindow: Bool, firstLoad: Bool, tapped: Bool) -> Decision {
        if isLogin(url) { return .login }
        if firstLoad && mainFrame && !newWindow { return .allow }
        if !mainFrame && !newWindow && !tapped { return .allow }
        if tapped, url.scheme?.lowercased() == "https" { return .outside(url) }
        return .cancel
    }

    private static let providers = ["youtube.com", "youtube-nocookie.com", "ytimg.com", "googlevideo.com",
                                    "instagram.com", "cdninstagram.com", "facebook.com", "fbcdn.net"]

    static func isProvider(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else { return false }
        return providers.contains { within(host, $0) }
    }

    static func isLogin(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        if host == "accounts.google.com" { return true }
        guard within(host, "instagram.com") || within(host, "facebook.com") else { return false }
        let path = url.path.lowercased()
        return ["/accounts", "/login", "/challenge"].contains { path.hasPrefix($0) }
    }

    /// `host` is `domain` or one of its subdomains — never a look-alike such as `notinstagram.com`.
    private static func within(_ host: String, _ domain: String) -> Bool {
        host == domain || host.hasSuffix("." + domain)
    }
}
