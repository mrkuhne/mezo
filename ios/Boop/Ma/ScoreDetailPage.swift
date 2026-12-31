import SwiftUI
import BoopCore
import BoopDesign

/// What each score means, in the owner's words (the ⓘ button). The shared door: it shows the Porcelán sheet, also
/// when the Alvás room opens it (`mezo-r36n9.421.12`).
enum ScoreInfoSheet {

    /// The explainer's words, shared with the Porcelán sheet (`PScoreInfoSheet`).
    static func text(_ kind: ScoreKind) -> String {
        switch kind {
        case .regeneracio:
            "Mennyire pihented ki magad, 0 és 100 között. 70-ről indul, ez egy átlagos jó nap. Ehhez adódik vagy ebből megy "
            + "le az, mennyit aludtál tegnap és az előző napokban, hogyan áll a nyugalmi pulzusod a saját szokásodhoz képest, "
            + "és mennyire volt kemény a tegnapi nap. A reggeli válaszaid legfeljebb 10 pontot mozdítanak rajta, a kímélő mód "
            + "pedig felülről korlátozza. Ami hiányzik, azt kihagyom, és kiírom; ha a tegnapi éjszaka és a mai pulzus sincs "
            + "meg, becslést mutatok. Tájékoztatás, nem orvosi vélemény."
        case .alvas:
            "Az éjszakád pontszáma: 70 %-ban az, hogy mennyit aludtál a célodhoz képest, 30 %-ban a minősége "
            + "(mélyalvás, ébredések). A gyűrűdről, az órádról vagy a kézzel rögzített alvásból jön. "
            + "Mély alvásban a tested pihen és épül. A REM az álmodós szakasz, ilyenkor az agyad rendezi a napodat, és "
            + "főleg az éjszaka vége felé jön. A kettő között könnyű alvásban vagy, ez mindenkinél a leghosszabb. "
            + "Éjszaka mindenki felébred néhányszor pár percre, a legtöbbre nem is emlékszel."
        case .terheles:
            "A mai terhelésed: az edzéseid, a sport és a lépéseid. Konditeremben az elvégzett sorozatok és a nehézségük "
            + "számít, a pihenő nem; sportnál az idő és az, mennyire érezted keménynek. A lépések magukban legfeljebb 25 %-ot adnak. "
            + "100 % a te kemény napod az elmúlt 4 hétből, de túl is mehetsz rajta; amíg kevés az edzésnapod, egy közös "
            + "skálát használok. Az elmúlt 7 nap összevetése tájékoztató, nem jelez sérülésveszélyt. "
            + "A számlap szélén világító sáv a mai célod, a Regenerációdból számolva: kipihenten több fér bele, fáradtan kevesebb."
        }
    }
}
