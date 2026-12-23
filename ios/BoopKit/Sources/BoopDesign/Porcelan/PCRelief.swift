import SwiftUI

// ATLAS · Porcelán — SPIKE (mezo-r36n9.421.73): how strong the relief of cards and icon seats is.
// The owner, 2026-12-23: „picit visszább tudjuk-e venni a 3d hatást a kártyákon? … picit ilyen gyurma feelinget ad".
// 1 is today's look. `-pcRelief 0.75` / `-pcRelief 0.5` in a debug build shows the quieter ones.
public enum PCRelief {
    /// How much of the light and the shade stays (their strength).
    public static let k: Double = {
        #if DEBUG
        let v = UserDefaults.standard.double(forKey: "pcRelief")
        if v > 0 { return Swift.min(1, v) }
        #endif
        return 1
    }()
    /// How far they reach: a quieter relief also sits a little closer to the surface.
    public static var reach: Double { 0.5 + 0.5 * k }
}
