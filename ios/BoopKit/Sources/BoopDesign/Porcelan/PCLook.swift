import Foundation

/// **Atlas · Porcelán is the app's only look** (owner, 2026-12-27, #328: „régit töröljük most"). This was the
/// „Új kinézet" switch (2026-12-18, #264); since the Zárás lock (Z8, `mezo-r36n9.421.76`) it is the constant `true`,
/// and the old halves that still ask it are removed area by area. The name goes with the last of them (Z22).
public enum PCLook {
    public static let on = true

    /// A scene's key for the old frames that still draw one; with the look locked on it is the scene itself.
    public static func scene(_ scene: String?, look: Bool = on) -> String? { look ? scene : nil }
}
