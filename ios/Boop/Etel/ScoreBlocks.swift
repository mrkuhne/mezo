import SwiftUI
import BoopCore
import BoopDesign

// The blocks of a score, shared by the recipe's page and the logged meal's page (mezo-r36n9.227): the hero with its
// rosette, the dimension tiles, and one row of an ingredient list. They draw `DimensionEntry` rows, so a dimension the
// score does not have still gets its tile. Étel colours (decision #140).

/// The short tile name and glyph of each dimension.
enum ScoreDimensionLook {
    static func short(_ e: DimensionEntry) -> String {
        ["macro": "Makró", "micro": "Rost", "who": "Só, cukor", "fat_quality": "Zsír", "nova": "Feldolgozás",
         "plant_diversity": "Növények", "energy_density": "Sűrűség", "portion": "Adag", "context": "Napi helyzet"][e.id] ?? e.name
    }
    static func glyph(_ id: String) -> String {
        ["macro": "bowl-cream", "micro": "leaf-sage", "who": "drop-sky", "fat_quality": "honey-sun", "nova": "spark-sage",
         "plant_diversity": "leaf-sage", "energy_density": "bolt-sun", "portion": "plate-deep", "context": "clock-ink"][id] ?? "spark-sage"
    }
    /// The Kaja hand-drawn 3D picture for a dimension (asset `kaja-<name>`), used where the room wears the Kaja glass.
    static func art(_ id: String) -> String? {
        ["macro": "kaja-macro-balance", "micro": "kaja-fiber", "who": "kaja-salt", "fat_quality": "kaja-satfat",
         "nova": "kaja-unprocessed", "plant_diversity": "kaja-plants", "energy_density": "kaja-meal-snack",
         "portion": "kaja-meal-main", "context": "kaja-regularity"][id]
    }
}

