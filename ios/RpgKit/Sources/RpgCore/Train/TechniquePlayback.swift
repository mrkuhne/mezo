import Foundation

/// What the embedded player reported. The web view turns its messages and navigations into these.
public enum TechniquePlayerEvent: Equatable, Sendable {
    case ready
    case youTubeError(Int)
    /// Instagram's embed asked for this height.
    case height(Double)
    case offline
    case loginBlocked
    case outside(URL)
    case failed
}

/// The Technika sheet's player, as plain state (spec 2026-11-30 §5.4, §5.7). Each play is a new `attempt`, and the
/// view builds a new web view for it; anything that arrives from an older attempt is ignored. A problem never touches
/// the saved link.
public struct TechniquePlayback: Equatable, Sendable {
    public enum Problem: Equatable, Sendable { case offline, removed, onlyOnYouTube, cannotPlay, login }
    public enum State: Equatable, Sendable { case poster, loading(slow: Bool), playing, problem(Problem) }

    public private(set) var state: State = .poster
    /// A new value means a new web view.
    public private(set) var attempt = 0

    public init() {}

    /// Whether a web view exists now. Nothing from YouTube or Instagram loads before a tap.
    public var mountsPlayer: Bool {
        switch state {
        case .loading, .playing: return true
        case .poster, .problem: return false
        }
    }

    public mutating func play(online: Bool) {
        attempt += 1
        state = online ? .loading(slow: false) : .problem(.offline)
    }

    /// Closing, replacing or removing: back to our own card, and the player is released.
    public mutating func stop() {
        attempt += 1
        state = .poster
    }

    /// Ten seconds after `play`: still loading is „Lassan töltődik", and loading goes on.
    public mutating func slowTimer(attempt: Int) {
        guard attempt == self.attempt, state == .loading(slow: false) else { return }
        state = .loading(slow: true)
    }

    public mutating func handle(_ event: TechniquePlayerEvent, attempt: Int) {
        guard attempt == self.attempt, mountsPlayer else { return }
        switch event {
        case .ready: state = .playing
        case .youTubeError(let code):
            switch code {
            case 100: state = .problem(.removed)
            case 101, 150: state = .problem(.onlyOnYouTube)
            default: state = .problem(.cannotPlay)      // 2, 5, 153 (our own bug) and anything new
            }
        case .offline: state = .problem(.offline)
        case .loginBlocked: state = .problem(.login)
        case .failed: state = .problem(.cannotPlay)
        case .height, .outside: break
        }
    }
}

/// „Pihenő 1:24" on the sheet, from the session's rest end time (spec §5.5). At zero it says „Lejárt a pihenő" until a
/// new rest starts; a rest skipped before its end simply disappears.
public struct TechniqueRestLine: Equatable, Sendable {
    public enum Display: Equatable, Sendable { case hidden, running(Int), over }

    private var ends: Date?
    private var over = false

    public init() {}

    /// Feed it the session's current rest end whenever it may have changed.
    public mutating func observe(ends new: Date?, now: Date) {
        guard new != ends else { return }
        if let new {
            ends = new; over = false                      // a new rest, or +15 s on the Lock Screen
        } else {
            over = over || (ends.map { $0 <= now } ?? false)  // ended on its own stays over; skipped early is gone
            ends = nil
        }
    }

    public func display(now: Date) -> Display {
        if let ends {
            let left = Int(ends.timeIntervalSince(now).rounded(.up))
            return left > 0 ? .running(left) : .over
        }
        return over ? .over : .hidden
    }
}
