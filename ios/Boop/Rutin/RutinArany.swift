import SwiftUI
import BoopDesign

// The diet-style step „Milyen arányokat szeretnél megcélozni?” (mezo-r36n9.339, approved spike 2026-12-10;
// the ring moved over the button and the cards lost their grams on 2026-12-23, owner, mezo-r36n9.421.62).

/// Wire key · name · one-line description · icon, in the order the cards show.
let rtStyles: [(key: String, name: String, line: String, art: String)] = [
    ("balanced", "Kiegyensúlyozott", "A legtöbb embernek; könnyű tartani.", "ikon-weight"),
    ("high_protein", "Magas fehérje", "Fogyás és izomépítés: jobban telít, izmot véd.", "ikon-facts"),
    ("high_carb", "Sportolói", "Sok sport, hosszú vagy kemény edzések: több üzemanyag.", "ikon-load"),
    ("low_carb", "Kevesebb szénhidrát", "Ha a sok szénhidrát nem esik jól, vagy ülő a napod.", "ikon-trend"),
    ("keto", "Keto", "Nagyon kevés szénhidrát, a zsír adja az energiát.", "ikon-target"),
    ("custom", "Egyéni", "Te állítod be a fehérjét és az arányt.", "ikon-steps"),
]

/// The style's everyday name; an older `low_fat` setting shows as Egyéni.
func rtStyleName(_ key: String) -> String { rtStyles.first { $0.key == key }?.name ?? "Egyéni" }

extension RTModel {
    /// The card that shows as picked (`low_fat` → Egyéni).
    var styleCard: String { rtStyles.contains { $0.key == macroStyle } ? macroStyle : "custom" }
    /// Why Boop recommends what it does, from the server's reason codes (or the same rule locally).
    var whyLine: String {
        let reasons = preview?.after.macro?.reasons ?? []
        switch reasons.first ?? (recommendedStyle == "high_carb" ? "SPORT_LOAD" : recommendedStyle == "high_protein"
                                  ? (draft.goal == .cut ? "CUT_WITH_GYM" : "BUILD_FREQUENT") : "DEFAULT") {
        case "SPORT_LOAD": return "Sokat sportolsz, és a kemény alkalmakhoz üzemanyag kell: több szénhidrát, ugyanannyi fehérje."
        case "CUT_WITH_GYM": return "Fogysz, és közben edzel: a több fehérje megvédi az izmot és jobban telít."
        case "BUILD_FREQUENT": return "Heti négy edzéssel építesz: a több fehérje segíti az izomnövekedést."
        default: return "A heted vegyes: a kiegyensúlyozott arány a legkönnyebben tartható."
        }
    }
}

