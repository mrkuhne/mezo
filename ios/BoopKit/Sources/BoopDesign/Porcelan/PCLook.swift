import Foundation

/// **The switch of the Atlas · Porcelán look** (owner, 2026-12-18, #264: „Kapcsolóval"). A stored setting, off by
/// default: off is the shipping app exactly, on shows the Porcelán shell, its rebuilt pages, the clay icons and the
/// character wherever they were placed. One row in Settings flips it (`UjKinezetCard`); `-porcelan YES` as a launch
/// argument does the same for a still or a test.
///
/// Everything that belongs to the new look asks here, the kit's own pieces included (`PCIconSet`, `PCFigure`, the
/// `scene:` of the old frames), so a screen that is not rebuilt yet needs no branch of its own.
public enum PCLook {
    public static let key = "porcelan"
    /// Read on every body pass of every icon, so it is cached; `set` is the only writer and runs on the main actor.
    nonisolated(unsafe) public private(set) static var on = read(.standard)

    /// The stored choice; nothing stored = off (the shipping look).
    public static func read(_ defaults: UserDefaults) -> Bool { defaults.bool(forKey: key) }

    /// Stores the choice and applies it at once. The shell rebuilds itself from the stored value (`ShellFace`).
    /// The cached value is read back, never assumed: under a `-porcelan` launch argument (which wins over the stored
    /// value) the row then simply does not move, and the cache and the shell cannot disagree.
    @MainActor public static func set(_ value: Bool) {
        UserDefaults.standard.set(value, forKey: key)
        on = read(.standard)
    }

    /// A scene's key when the new look is on, nil otherwise: the old frames then lay out as they always did.
    public static func scene(_ scene: String?, look: Bool = on) -> String? { look ? scene : nil }
}
