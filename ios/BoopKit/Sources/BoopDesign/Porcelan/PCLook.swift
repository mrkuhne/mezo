import Foundation

/// **The switch of the Atlas · Porcelán look** (owner, 2026-12-18, #264: „Kapcsolóval"). A stored setting: on shows
/// the Porcelán shell, its rebuilt pages, the clay icons and the character wherever they were placed; off is the old
/// look. **On by default since the Zárás** (owner, 2026-12-27: „mehet az alap az új egyből"): `adoptDefault` stores
/// on once at the first launch, and the row in Settings still flips it back until the old look is removed.
/// `-porcelan YES|NO` as a launch argument wins over the stored value, for a still or a test.
///
/// Everything that belongs to the new look asks here, the kit's own pieces included (`PCIconSet`, `PCFigure`, the
/// `scene:` of the old frames), so a screen that is not rebuilt yet needs no branch of its own.
public enum PCLook {
    public static let key = "porcelan"
    /// Read on every body pass of every icon, so it is cached; `set` and `adoptDefault` (at launch) are its writers.
    nonisolated(unsafe) public private(set) static var on = read(.standard)

    /// The stored choice; nothing stored = off (`adoptDefault` stores on before anything reads it).
    public static func read(_ defaults: UserDefaults) -> Bool { defaults.bool(forKey: key) }

    /// Marks that the new look was made the default on this install.
    public static let adoptedKey = "porcelanDefaultOn"

    /// Zárás Z6 (`mezo-r36n9.421.76`): the new look becomes the default, once per install. Whatever was stored
    /// before (nothing, or an old „off"), the next launch shows the new look; a switch-off after that sticks,
    /// because the marker is already there. Call it before anything reads `on`.
    public static func adoptDefault(_ defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: adoptedKey) else { return }
        defaults.set(true, forKey: adoptedKey)
        defaults.set(true, forKey: key)
        if defaults === UserDefaults.standard { on = read(.standard) }
    }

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
