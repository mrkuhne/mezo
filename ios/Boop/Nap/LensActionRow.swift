import SwiftUI
import BoopCore
import BoopDesign

/// The toast of an action that arrives in a later slice.
func soonToast(_ what: String) -> String { "\(what) · hamarosan" }

/// Fixed words of the Mai hero.
enum MaiText {
    static let speak = "Boop elmondja"
    static let mute = "Némítás"
    static let unmute = "Hang bekapcsolása"
    static let replay = "Mondd újra"
    static let breathDone = "Kész"
    static let inhale = "Belégzés"
    static let exhale = "Kilégzés"
    static let breathLine = "Kövesd a gömböt: négy másodperc be, négy másodperc ki."
    static let breathEnded = "Egy perc légzés · kész"
    static let learning = "nincs mai adat"
    static let problemCaps = "MEGAKADTAM"
    static let problemTitle = "Most nem jött meg a reggeled"
    static let problemSentence = "Az adataid megvannak, csak az összefoglalóm akadt el útközben. Próbáljuk újra."
    static let retry = "Újra próbálom"
}

// The hero action row (one white pill + Boop's glass orb + Fuel's quick chips) lived here until 2026-11-16: the
// owner saw the rebuilt day page and said it does not belong on it, and the read-aloud it carried went with it
// (`mezo-r36n9.56`). What is left in this file is what the rest of the page still uses: the page's own strings,
// the "hamarosan" toast and the pill-copy helpers. The row itself is in git history.
