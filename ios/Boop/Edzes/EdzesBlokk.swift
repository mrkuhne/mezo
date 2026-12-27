import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The block's load (B5, round 3)

// The owner's verdict on the first attempt: *„az hogy a blokkban mi mekkora terhelést kap
// nagyon béna, muscle map kép hiányzik, nem mond nekem túl sokat, hogy a kockák épen mit
// mutatnak és mennyi sorozat van mikor"* — and he pointed at the web app's own week page
// (`/train/mesocycles/:id/week`), which is far richer.
//
// What made that page good, and what is rebuilt here:
//   • it **says the meaning first** — „Még 3 szett fér bele", not a square;
//   • a **body** where every muscle is filled to where it stands against its own ceiling;
//   • the week's total as **one big number**, with last week's as a sentence;
//   • the muscles **ranked by the room they still have**, because those are the ones worth
//     looking at;
//   • a bar whose rim is **this plan's ceiling**, with the lowest useful level marked in it;
//   • and a muscle opens **its own page**, where the weeks are finally labelled — which was
//     his other complaint: the squares never said which week or how many sets.
//
// The maths is `muscleBands` / `blockWeekSummary` (BoopCore), the same rules as the web
// page's. The words are not: „Hamstring", „Core" and „MV-n tart · nem rámpázik" are exactly
// the badly-translated vocabulary he asked us to drop.

// MARK: - One muscle, week by week

extension String {
    /// „hát" → „Hát", without touching the rest of the word.
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}

/// A muscle's page is pushed (mezo-r36n9.358); a band is identified by its id.
extension MuscleBand: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
