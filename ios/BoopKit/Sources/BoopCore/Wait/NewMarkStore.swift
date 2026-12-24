import Foundation

/// Remembers which waiting places the owner has seen waiting, so the first result that arrives there can carry the
/// small „új” mark once (mezo-r36n9.526). Per signed-in user, on the phone only (`UserDefaults` key
/// "boop.waitmark.<userKey>": place → "waiting" | "seen"). No counter, no streak, nothing to collect: the mark is on
/// the result itself and is gone after it was looked at.
@MainActor public final class NewMarkStore {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, userKey: String) {
        self.defaults = defaults
        self.key = "boop.waitmark.\(userKey)"
    }

    private var marks: [String: String] {
        get { defaults.dictionary(forKey: key) as? [String: String] ?? [:] }
        set { defaults.set(newValue, forKey: key) }
    }

    /// The place drew its waiting tile.
    public func sawWaiting(_ place: String) {
        guard marks[place] != "waiting" else { return }
        marks[place] = "waiting"
    }

    /// True from the first result after a seen wait until `seen`; never for a place that was ready from the start.
    public func isNew(_ place: String) -> Bool { marks[place] == "waiting" }

    /// The result was looked at (call when its page goes away).
    public func seen(_ place: String) {
        guard marks[place] == "waiting" else { return }
        marks[place] = "seen"
    }
}
