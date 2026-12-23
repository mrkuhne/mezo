import SwiftUI

// ATLAS · Porcelán — how strong the relief of cards and icon seats is (owner, 2026-12-23, #DECISION: „Legyen 50%").
// The first relief read as modelling clay to him („picit ilyen gyurma feelinget ad … mondjuk csak 50%-al visszavenni,
// hogy ne tűnjön el teljese"), so the light and the shade around a raised surface (`PCRaised`), inside a pressed-in
// one (`PCPressed`) and on a round icon seat (`PCSeatDisc`) keep half of their first strength. Shapes, colours and
// the drawn objects are not part of it.
public enum PCRelief {
    /// The owner's choice: half of the first relief.
    public static let chosen: Double = 0.5
    /// How much of the light and the shade stays. A debug build can look at another strength with `-pcRelief 1`
    /// (the first relief) or any value up to 1, to compare.
    public static let k: Double = {
        #if DEBUG
        let v = UserDefaults.standard.double(forKey: "pcRelief")
        if v > 0 { return Swift.min(1, v) }
        #endif
        return chosen
    }()
    /// How far they reach: a quieter relief also sits a little closer to the surface.
    public static var reach: Double { reach(k) }
    static func reach(_ k: Double) -> Double { 0.5 + 0.5 * k }
}
