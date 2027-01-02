#if DEBUG
import Foundation
import BoopCore

/// Review launches for „A heted” (`-previewAHeted card|page|reward|empty|offline|naplo`, `-hetedAnswered N`,
/// `-hetedHetiDone YES`, `-hetedScroll numbers|month|story|lessons|patterns|facts|kept|watched|heti`,
/// `-hetedCard f1|m1|f2|e1|f4` = the „Jól tudom?” card in front). Invented content —
/// never his own data.
@MainActor enum AHetedPreview {
    static func store(flagsURL: URL?) -> AHetedStore {
        let s = AHetedStore(client: nil, tudas: nil, cache: nil, flagsURL: nil)
        let d = UserDefaults.standard
        let mode = d.string(forKey: "previewAHeted")
        let monday = s.reviewed
        if mode == "empty" { s.seed(AHetedWeek(monday: monday)); return s }
        let prev = aHetedAddWeeks(monday, -1), prev2 = aHetedAddWeeks(monday, -2), prev3 = aHetedAddWeeks(monday, -3)
        s.seed(week(monday), answered: Int(d.string(forKey: "hetedAnswered") ?? "") ?? (mode == "reward" ? 7 : 0),
               heti: d.bool(forKey: "hetedHetiDone") || mode == "reward", done: [prev, prev2, prev3],
               offline: mode == "offline", archive: [monday, prev, prev2])
        return s
    }

    static func week(_ monday: String) -> AHetedWeek {
        var w = baseWeek(monday)
        // p4 is read from his entries, p5 is out of reach, p6 keeps loading (`AHetedObservationPreview`)
        let extra = [AHetedAsk(id: "p4", kind: .pattern, eyebrow: "Hangulat · étel", title: "Feszült napokon többet nassolsz este",
                               detail: "Két olyan estén is nassoltál, amikor nehéz napot írtál.")] + (5...8).map { i in
            AHetedAsk(id: "p\(i)", kind: .pattern, eyebrow: "Alvás", title: "Példa minta \(i): a hétvégi alvás és a hétfői energia",
                      detail: "Kitalált példa a további várakozó mintákhoz.")
        }
        w.patternPool = w.patterns + extra
        w.watched = [
            AHetedPattern(id: "w1", title: "A későbbi lefekvés rövidebb alvással jár", status: "monitoring", hits: 30),
            AHetedPattern(id: "w2", title: "Nagy edzésvolumen után másnap kevesebb fehérje", status: "monitoring", hits: 16),
        ]
        return w
    }

    static func baseWeek(_ monday: String) -> AHetedWeek {
        AHetedWeek(
            monday: monday,
            memoir: AHetedMemoir(weekStart: monday, title: "A hét, ami szerdán fordult", paragraphs: [
                "A hét lassan indult: kedden rövid éjszaka után kihagytad a sétát, és este fáradtnak írtad magad. Szerdán viszont minden összeállt — reggel edzés, ebédre rendes fehérje, és a bejelentkezésben is felfelé mozdult a hangulatod.",
                "Csütörtökön visszajött a fáradtság, de pénteken újra edzettél, és a hétvége kipihent volt.",
                "A hét mintája ismerős: ahol megvan az alvás, ott megvan az edzés is.",
            ]),
            review: AHetedReview(weekStart: monday, wentWell: "Három edzés a héten, és mindhárom után jobb volt a másnapod.",
                                 watchOut: "A csütörtöki rövid éjszaka után kétszer is elmaradt az ebéd."),
            month: "Novemberben a hét közepi edzések lettek a gerinc: négy hétből háromban megvolt a szerdai alkalom.\n\nA hónap második felében rövidebbek lettek az éjszakák, főleg hétköznap.",
            numbers: [
                AHetedNumber(id: "workouts", value: "3×", label: "edzés a héten"),
                AHetedNumber(id: "sleep", value: "7 ó 2 p", label: "átlagos alvás"),
                AHetedNumber(id: "best", value: "Szombat", label: "a legjobb napod"),
                AHetedNumber(id: "hardest", value: "Csütörtök", label: "a legnehezebb napod"),
                AHetedNumber(id: "checkins", value: "20/28", label: "bejelentkezés"),
            ],
            patterns: [
                AHetedAsk(id: "p1", kind: .pattern, eyebrow: "Alvás · edzés", title: "Edzésnapok után jobban alszol",
                          detail: "Az edzéses napok éjszakáján átlagosan fél órával többet alszol, mint a pihenőnapokon, és ez a különbség az utolsó három hétben még nőtt is: a hétvégi edzések után a legnagyobb."),
                AHetedAsk(id: "p2", kind: .pattern, eyebrow: "Étel · energia", title: "A késői vacsora rontja a reggeli energiát",
                          detail: "Ha 21 óra után eszel, másnap reggel alacsonyabbra jelölöd az energiád."),
                AHetedAsk(id: "p3", kind: .pattern, eyebrow: "Mozgás · étel", title: "Sok lépés után többet eszel este",
                          detail: "Amikor sokat sétálsz, gyakrabban nagyobb a vacsorád."),
            ],
            candidates: [
                AHetedAsk(id: "f1", kind: .fact, eyebrow: "A heti átnézésből", title: "Hosszú munkanap után később fekszem le.",
                          detail: "Kedden és csütörtökön is este hétig dolgoztál, és mindkétszer éjfél után feküdtél le."),
                AHetedAsk(id: "m1", kind: .fact, eyebrow: "Összevonnám", title: "Este nyolc után már nem iszom kávét, mert nehezebben alszom el tőle.",
                          mergeSources: ["Este nyolc után nem iszom kávét.", "A késői kávétól nehezebben alszom el."]),
                AHetedAsk(id: "c1", kind: .fact, eyebrow: "Beszélgetésből", title: "Hetente ötször úszom.",
                          detail: "Ezt váltja: Hetente háromszor úszom.", canKeepBoth: true),
                AHetedAsk(id: "f2", kind: .fact, eyebrow: "Beszélgetésből", title: "Laktózérzékeny vagyok.",
                          detail: "Ezt írtad: „a tejtől mindig megfájdul a hasam, úgyhogy inkább zabitalt veszek”"),
                AHetedAsk(id: "e1", kind: .lifeEvent, eyebrow: "Életesemény", title: "Új munkahelyen kezdtem.",
                          detail: "Hétfőn azt írtad, hogy túl vagy az első napodon az új irodában."),
                AHetedAsk(id: "f4", kind: .fact, eyebrow: "Beszélgetésből", title: "A futás helyett most a kerékpárt szeretem."),
            ],
            kept: [
                AHetedPattern(id: "k1", title: "Rövid éjszaka után nehezebb az edzés", status: "confirmed", hits: 9),
                AHetedPattern(id: "k2", title: "A reggeli séta javítja a délutáni energiát", status: "confirmed", hits: 7),
                AHetedPattern(id: "k3", title: "Az esti képernyő későbbre tolja az elalvást", status: "confirmed", hits: 5),
            ])
    }
}
#endif
