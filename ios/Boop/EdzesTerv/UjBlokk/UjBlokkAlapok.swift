import SwiftUI
import BoopCore
import BoopDesign

// Alapok (spike screens 2 / 2b): how many weeks, how long a session may last, the season's training days, and the
// muscle tiers — each raise checked against the server's heti keret; a raise that does not fit says why, inline.

enum UjBlokkAlapok {

    /// The muscles he sets a tier for, in body order: the landmark groups the plan is built from (core has no band).
    static let muscles = ["back", "chest", "shoulder", "biceps", "triceps", "quad", "ham", "glute", "calf"]

}

#if DEBUG
#else
#endif
