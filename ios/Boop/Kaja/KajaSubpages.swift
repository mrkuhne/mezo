import SwiftUI
import BoopCore
import BoopDesign

// The Kaja page's sub-pages (mezo-r36n9.288.8): the score, one contributor, the search page and the goals.

// MARK: - Contributor detail — a page of its own

/// What a contributor measures, why it matters, and what helps — the app's own words per key (spec §6).
struct KVFactorCopy {
    let what: String
    let why: String
    let tips: [String]

    static func of(_ key: String, isLimit: Bool) -> KVFactorCopy {
        switch key {
        case "fiber": return .init(what: "A napi rostot méri a célodhoz képest.", why: "A rost lassítja a vércukor emelkedését, tovább tart jól lakottan, és a bélflórát táplálja.", tips: ["Egy marék bogyós gyümölcs vagy egy alma.", "Fél bögre lencse vagy bab egy főételben.", "Teljes kiőrlésű kenyér a fehér helyett."])
        case "plants": return .init(what: "Hányféle növényt ettél ma (zöldség, gyümölcs, gabona, hüvelyes, mag, fűszernövény).", why: "A változatos növényi étrend sokszínűbb bélflórát és több védő anyagot ad.", tips: ["Szórj magkeveréket a reggelire.", "Tegyél két-három féle zöldséget egy tálba.", "Friss fűszernövény is számít."])
        case "legumes": return .init(what: "Ettél-e ma hüvelyest vagy olajos magot.", why: "Fehérjét, rostot és jó zsírokat adnak egyszerre.", tips: ["Egy marék dió vagy mandula.", "Csicseriborsó salátába.", "Lencsefőzelék vagy babos leves."])
        case "unprocessed": return .init(what: "Az elfogyasztott kalória mekkora része jött kevéssé feldolgozott ételből.", why: "A kevéssé feldolgozott étel jobban lakat, és több tápanyagot tart meg.", tips: ["Főzz alapanyagból, ha teheted.", "Nassolni gyümölcsöt vagy magot válassz."])
        case "protein": return .init(what: "A napi fehérjét a célodhoz képest.", why: "A fehérje az izom építőköve, és a legjobban lakató tápanyag.", tips: ["Minden étkezésbe tegyél egy fehérjeforrást.", "Túró, görög joghurt, tojás gyors megoldás."])
        case "protein-spread": return .init(what: "Hány étkezésben jutott legalább 20–25 g fehérje.", why: "Az izom jobban épül, ha a fehérje több étkezésre oszlik, nem egyszerre jön.", tips: ["A reggeli is kapjon fehérjét.", "Ossz el egy nagy adagot két kisebbre."])
        case "post-workout": return .init(what: "Ettél-e fehérjét az edzésed után két órán belül.", why: "Edzés után a test gyorsabban épít, ha van miből.", tips: ["Készíts elő egy fehérjedús uzsonnát az edzés napjára."])
        case "macro-balance": return .init(what: "Mennyire közelít a fehérje, szénhidrát és zsír aránya a célodhoz.", why: "A kiegyensúlyozott arány egyenletesebb energiát ad a nap során.", tips: ["Nézd meg a makrókártyát: ami elmarad, abból egyél többet a következő étkezésben."])
        case "water": return .init(what: "A napi vizet a célodhoz képest.", why: "Már enyhe kiszáradás is rontja a koncentrációt és az edzésteljesítményt.", tips: ["Tarts magadnál palackot.", "Minden étkezéshez igyál egy pohárral."])
        case "regularity": return .init(what: "Mennyire a szokásos idődben ettél.", why: "A rendszeres étkezés kiegyensúlyozza az étvágyat és az alvást.", tips: ["Próbálj a megszokott ablakaidban enni."])
        case "veg-fruit": return .init(what: "Hány adag zöldséget és gyümölcsöt ettél.", why: "Vitaminokat, rostot és védő anyagokat adnak kevés kalóriával.", tips: ["A tányér fele legyen zöldség.", "Gyümölcs nasi helyett."])
        case "wholegrain": return .init(what: "Teljes kiőrlésű gabona a napodban.", why: "Több rost és lassabb vércukor-emelkedés, mint a fehér liszté.", tips: ["Barna rizs, teljes kiőrlésű tészta, zabpehely."])
        case "omega3": return .init(what: "Ettél-e omega-3-ban gazdag ételt (hal, dió, len-, chiamag).", why: "Az omega-3 zsírsavak a szívnek és az agynak fontosak.", tips: ["Hetente kétszer hal.", "Lenmag vagy chiamag a reggelibe."])
        case "micros": return .init(what: "Hány vitamin- és ásványianyag-célod teljesült azok közül, amelyekről van adatunk. Az ételeidet egy nyilvános élelmiszer-adatbázissal párosítjuk; amit nem ismerünk fel, az nem számít bele.", why: "Kis mennyiségben kellenek, de sok folyamat múlik rajtuk.", tips: ["A változatos, színes tányér a legegyszerűbb út.", "Grammban rögzített ételnél pontosabb a becslés."])
        case "sugar": return .init(what: "A napi összes cukor a határodhoz képest.", why: "A sok cukor gyors vércukor-kiugrást és utána fáradtságot okoz.", tips: ["Édes ital helyett víz vagy ízesítetlen tea.", "Az édességet étkezés után edd, ne éhgyomorra."])
        case "salt": return .init(what: "A napi só a határodhoz (5 g) képest.", why: "A sok só emeli a vérnyomást.", tips: ["Kóstold meg, mielőtt sózol.", "Felvágott és kész étel helyett friss alapanyag."])
        case "satfat": return .init(what: "A telített zsír a napi határodhoz képest.", why: "A sok telített zsír a koleszterinszintet emeli.", tips: ["Olívaolaj vaj helyett.", "Soványabb húsok, kevesebb felvágott."])
        case "upf": return .init(what: "Az ultra-feldolgozott ételekből jött kalória aránya.", why: "Könnyen túleszed magad belőlük, és kevesebb tápanyagot adnak.", tips: ["Nézd meg a kamrádat: mi cserélhető egyszerűbbre?"])
        case "glucose-spike": return .init(what: "Hány étkezés okozhatott becsült vércukor-kiugrást.", why: "A kiugrások után jön a visszaesés: fáradtság, éhség.", tips: ["Egyél előbb zöldséget és fehérjét, a szénhidrátot a végén.", "Egy rövid séta étkezés után sokat segít."])
        case "late-eating": return .init(what: "Mennyit ettél a szokásos lefekvésed előtti három órában.", why: "A késői, nagy étkezés rontja az alvás minőségét.", tips: ["A vacsora legyen a nap korábbi részén.", "Ha késő van, egyél kisebbet és könnyebbet."])
        case "processed-meat": return .init(what: "Mennyi feldolgozott húst ettél (felvágott, kolbász, virsli, szalonna).", why: "A rendszeres feldolgozott hús a szív és a bél egészségének árt; napi 50 g már a teljes levonást jelenti.", tips: ["Felvágott helyett tojás, túró vagy sült csirkemell.", "Ha van, inkább ritkábban és kisebb adagban."])
        case "fried": return .init(what: "Hány olajban sült ételt ettél (rántott, sült krumpli, chips, fánk).", why: "A bő olajban sütés sok kalóriát és kedvezőtlen zsírokat ad.", tips: ["Sütőben vagy légsütőben készítsd.", "Rántott helyett natúr, grillezett."])
        case "alcohol": return .init(what: "Jelölted-e alkoholt a napra.", why: "Az alkohol rontja az alvást és a regenerációt.", tips: ["Igyál mellé vizet, és ne lefekvés előtt."])
        default: return .init(what: isLimit ? "Ez a tényező levon, ha túllépsz egy határt." : "Ez a tényező pontot ad, ha eléred a célt.", why: "", tips: ["A részletek hamarosan."])
        }
    }
}

// MARK: - Goals page

/// One goal's number: type your own, or go back to the computed one.
enum KVGoalEditor {

    static func fmt(_ v: Double) -> String {
        v != floor(v) ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : String(Int(v))
    }

}

