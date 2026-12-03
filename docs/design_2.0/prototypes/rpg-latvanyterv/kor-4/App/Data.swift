// The proposed cast and the invented example data (mezo-r36n9.247.1). Every name is open to the owner.
import SwiftUI

enum WhoID: String, CaseIterable, Identifiable { case boop, beni, vilma, mocor, szunya, deru, ambrus, szkept; var id: String { rawValue } }

struct QA: Identifiable { let q: String, a: String, from: String; var id: String { q } }

struct Quest: Identifiable {
    let id: String, title: String, why: String, gives: String, art: String, until: String
}

struct Who: Identifiable {
    let id: WhoID
    let name: String, role: String, place: String, job: String, sees: [String], voice: String
    let hello: String, qa: [QA], quest: Quest?, color: Color, scene: String, lift: CGFloat
    var portrait: String { id == .boop ? "boop_l" : "p_\(id.rawValue)" }

    static func of(_ id: WhoID) -> Who { all.first { $0.id == id }! }

    static let all: [Who] = [
        Who(id: .boop, name: "Boop", role: "Az útitársad", place: "Veled tart · Tábortűz",
            job: "Az egész napot látja egyben: megmondja, mi a fontos most, és kihez érdemes fordulnod.",
            sees: ["Minden terület rövid összefoglalója", "A mai terved", "A küldetéseid"],
            voice: "Meleg és rövid. Sosem oktat ki.",
            hello: "Itt vagyok. Mesélj, vagy kérdezz bármit a mai napról.",
            qa: [QA(q: "Mi a legfontosabb ma?", a: "Az edzés. A tested pihent, és este hatig szabad vagy. Vilma már kikészítette a súlyokat.",
                    from: "Mai terv · az éjszakád · a naptárad"),
                 QA(q: "Kihez forduljak, ha fáradt vagyok?", a: "Szunyához, ha rosszul aludtál. Ha a hét volt sűrű, Mocor megmutatja, hol lehet könnyíteni rajta.",
                    from: "Elmúlt 7 nap összefoglalója")],
            quest: nil, color: C.amber, scene: "s_tabor", lift: 90),
        Who(id: .beni, name: "Falat Béni", role: "Szakács", place: "Kantin · a Piacra jár vásárolni",
            job: "Az étkezés: a mai tányérod, a receptek, a heti menü és a bevásárlólista.",
            sees: ["Étkezések", "Kamra és receptek", "A napi kereted"],
            voice: "Kíváncsi ínyenc. A tányért sosem pontozza.",
            hello: "Gyere beljebb, épp fő a leves! Mit nézzünk meg?",
            qa: [QA(q: "Mi fér még bele ma?", a: "Nagyjából 780 kcal, és 52 g fehérje jó lenne még. A csirkés rizs pont kiadja, ha kicsivel több csirkét teszel bele.",
                    from: "Mai étkezések · napi keret"),
                 QA(q: "Mit főzzek a kamrából?", a: "Van rizs, csirke és olaj: ebből 25 perc alatt kész egy serpenyős csirke. A zabkását hagyd meg reggelre.",
                    from: "Kamra · receptjeid")],
            quest: Quest(id: "beni", title: "Egy új íz a hétre", why: "Két hete ugyanaz a három vacsora megy. Válassz egy új receptet, bármelyik estére.",
                         gives: "Új tábla kerül a kantin falára", art: "i_soup", until: "vasárnapig áll"),
            color: Color(0xE8843F), scene: "s_kantin", lift: 60),
        Who(id: .vilma, name: "Vas Vilma", role: "Kovács és edző", place: "Vaskohó",
            job: "Az edzőterem: a mai edzés, a szettek, a csúcsok és az edzésblokk.",
            sees: ["Szettek és súlyok", "Csúcsok", "Az edzésblokk terve"],
            voice: "Határozott és nyugodt. Nem hajszol.",
            hello: "Minden a helyén. Kezdhetjük, amikor te készen állsz.",
            qa: [QA(q: "Mehet ma a nehezebb súly?", a: "Fekvenyomásnál igen: legutóbb mindhárom szettben maradt két ismétlésed. 62,5 kg van a tervben, ezt javaslom.",
                    from: "Utolsó 3 mell edzés · tartalék"),
                 QA(q: "Mivel cseréljem le ezt?", a: "Ha a pad foglalt, a kézisúlyzós nyomás áll hozzá a legközelebb. A csere csak a mai napra szól, hacsak mást nem mondasz.",
                    from: "Mai edzés · a termed felszerelése")],
            quest: Quest(id: "vilma", title: "Három tiszta szett", why: "Fekvenyomásnál tartsd meg a 2 ismétlés tartalékot mind a három szettben. Könnyebb súllyal is ér.",
                         gives: "Új zászló kerül a Vaskohó falára", art: "i_banner", until: "szombatig áll"),
            color: Color(0xD65745), scene: "s_vaskoho", lift: 40),
        Who(id: .mocor, name: "Mocor", role: "A pálya gazdája", place: "Homokpálya",
            job: "A sport, és hogy a sport meg az edzőterem hogyan fér el egy hétben.",
            sees: ["Sportalkalmak", "Heti terhelés"],
            voice: "Eleven, és nem kelt bűntudatot.",
            hello: "Szia! Meleg még a homok. Mit nézzünk meg?",
            qa: [QA(q: "Belefér holnap a röpi?", a: "Bele. A mai edzés felsőtest, így a lábad pihent lesz. Szerdára viszont hagyj egy könnyebb napot.",
                    from: "Heti terv · sportalkalmak"),
                 QA(q: "Túl sok ez a hét?", a: "A szokásosnál kicsit sűrűbb, de nem kiugró. Ha lazítanál, a szerdai futást a legkönnyebb elhagyni.",
                    from: "Elmúlt 4 hét terhelése")],
            quest: Quest(id: "mocor", title: "Egy óra a homokban", why: "Egy röpi a héten, bárkivel. A pontokat nem számolja senki.",
                         gives: "Felkerül egy új szalag a hálóra", art: "i_vball", until: "vasárnapig áll"),
            color: Color(0x35B5A4), scene: "s_palya", lift: 95),
        Who(id: .szunya, name: "Szunya", role: "Az éjszaka őre", place: "Otthon",
            job: "Az alvás: mikor feküdj le, milyen volt az éjszaka, mi segít elcsendesedni.",
            sees: ["Alvás és lefekvés", "Nyugalmi pulzus"],
            voice: "Halk, kicsit titokzatos. Sosem szid meg.",
            hello: "Halkan gyere, alszik a cica. Mit szeretnél tudni az éjszakáidról?",
            qa: [QA(q: "Mitől aludtam jobban?", a: "Az utóbbi három jó éjszakád előtt fél tizenegy körül feküdtél le. Ez együtt jár vele, de nem biztos, hogy ez az oka.",
                    from: "14 éjszaka · lefekvések"),
                 QA(q: "Mikor feküdjek le?", a: "Háromnegyed tizenegy körül. Fél hétkor kelsz, így nagyjából hét és háromnegyed órád marad az ágyban.",
                    from: "Alvásigény · holnapi terv")],
            quest: Quest(id: "szunya", title: "Korai lámpaoltás", why: "Két este a héten feküdj le tizenegy előtt. Te választod, melyik kettő legyen.",
                         gives: "Kigyullad egy lámpás a házad előtt", art: "i_moon", until: "vasárnapig áll"),
            color: Color(0x6C78E0), scene: "s_otthon", lift: 25),
        Who(id: .deru, name: "Derű", role: "A kert gondozója", place: "Kert · ő vezeti a Naplót",
            job: "A közérzeted: a check-inek és a saját szavaid a naplóban.",
            sees: ["Check-inek", "Naplósorok"],
            voice: "Meleg. A te szavaidra kíváncsi.",
            hello: "Ülj le mellém egy kicsit. Hogy telik a napod?",
            qa: [QA(q: "Mi változott a kedvemben?", a: "A hét közepén lejjebb ment, szombatra visszajött. Te akkor azt írtad: sok volt a megbeszélés.",
                    from: "9 check-in · 4 naplósor"),
                 QA(q: "Miről írtam a héten?", a: "Kétszer a munkáról, egyszer a röpiről, egyszer pedig arról, hogy végre kialudtad magad.",
                    from: "4 naplósor")],
            quest: Quest(id: "deru", title: "Egy mondat a jóról", why: "Három este írj le egyetlen mondatot arról, ami jólesett.",
                         gives: "Új virág nyílik a kertben", art: "i_book", until: "vasárnapig áll"),
            color: Color(0xD673B4), scene: "s_kert", lift: 105),
        Who(id: .ambrus, name: "Ambrus", role: "Térképrajzoló", place: "Hajnaltorony · ő őrzi az Évadot",
            job: "Az évad: a célod, hol tartasz az úton, és mi jön ezután.",
            sees: ["Évad és hetek", "A célod"],
            voice: "Türelmes, távolra néz.",
            hello: "Épp az utadat rajzolom. Nézd csak, itt jársz.",
            qa: [QA(q: "Hol tartok az úton?", a: "A nyolcból a harmadik hétben jársz. A cél iránya jó, és ezen a héten nem kell változtatni semmin.",
                    from: "Évad · a hét eddig"),
                 QA(q: "Mi jön a könnyítő hét után?", a: "Újra három építő hét. A súlyok onnan mennek tovább, ahol most abbahagyod, nem kell elölről kezdeni.",
                    from: "Az évad terve")],
            quest: nil, color: Color(0xA87BD8), scene: "s_torony", lift: 25),
        Who(id: .szkept, name: "A Szkeptikus", role: "Csillagász", place: "Csillagvizsgáló",
            job: "Egyetlen állítást vizsgál meg: mi más magyarázhatja, mennyire biztos, hogyan lehetne kipróbálni.",
            sees: ["Csak a kérdezett állítás adatai"],
            voice: "Száraz. Magától sosem szól hozzád.",
            hello: "Melyik állítást vizsgáljuk meg?",
            qa: [QA(q: "Mi más magyarázhatja?", a: "A három jó éjszaka közül kettő hétvégére esett. Lehet, hogy nem a korai fekvés számított, hanem a szabadnap.",
                    from: "A korai fekvésről szóló állítás · 14 éjszaka"),
                 QA(q: "Mennyire biztos ez?", a: "Gyenge. Három éjszaka kevés hozzá. Két hét kellene, hétköznapokkal együtt, akkor többet tudnék mondani.",
                    from: "A korai fekvésről szóló állítás · 14 éjszaka")],
            quest: nil, color: Color(0x5C93B8), scene: "s_csillag", lift: 20),
    ]
}

// MARK: - Places

enum Place: String, CaseIterable, Identifiable {
    case csillag, torony, kantin, vaskoho, otthon, piac, kert, palya, tabor
    var id: String { rawValue }
    var name: String {
        switch self {
        case .csillag: "Csillagvizsgáló"; case .torony: "Hajnaltorony"; case .kantin: "Kantin"; case .vaskoho: "Vaskohó"
        case .otthon: "Otthon"; case .piac: "Piac"; case .kert: "Kert"; case .palya: "Homokpálya"; case .tabor: "Tábortűz"
        }
    }
    var who: WhoID {
        switch self {
        case .csillag: .szkept; case .torony: .ambrus; case .kantin, .piac: .beni; case .vaskoho: .vilma
        case .otthon: .szunya; case .kert: .deru; case .palya: .mocor; case .tabor: .boop
        }
    }
    /// Where its sign stands on the living valley, in art pixels from the top of the screen.
    var sign: CGPoint? {
        switch self {
        case .torony: .init(x: 152, y: 30); case .kantin: .init(x: 47, y: 144)
        case .vaskoho: .init(x: 168, y: 142); case .otthon: .init(x: 45, y: 262); case .piac: .init(x: 147, y: 262)
        case .kert: .init(x: 40, y: 338); case .palya: .init(x: 156, y: 352); case .csillag, .tabor: nil
        }
    }
    var body: CGRect {
        switch self {
        case .torony: .init(x: 92, y: 0, width: 32, height: 38)
        case .kantin: .init(x: 14, y: 82, width: 66, height: 58); case .vaskoho: .init(x: 122, y: 88, width: 56, height: 52)
        case .otthon: .init(x: 12, y: 200, width: 66, height: 58); case .piac: .init(x: 114, y: 218, width: 66, height: 40)
        case .kert: .init(x: 8, y: 278, width: 66, height: 58); case .palya: .init(x: 120, y: 300, width: 70, height: 48)
        case .csillag, .tabor: .zero
        }
    }
}

// MARK: - State

enum Route: Hashable { case place(Place), profile(WhoID), chat(WhoID, String?), sleep, stats, season }
enum SheetKind: String, Identifiable { case quick, food; var id: String { rawValue } }
enum CoverKind: String, Identifiable { case workout, checkin; var id: String { rawValue } }

@MainActor @Observable final class Nav {
    var tab = 0
    var paths: [[Route]] = [[], [], [], []]
    var sheet: SheetKind?
    var cover: CoverKind?
    var areaTabs: [String] = []          // inside an area its own bar replaces the spine's (NKAreaBar)
    var areaBadges: [Int] = []
    var areaTab = 0
    var areaAsk: WhoID = .boop
    var covering = false              // a sheet is up: the world goes out of focus
    var toast: String?
    var accepted: Set<String> = ["szunya"]
    var declined: Set<String> = []
    var water = 1.25
    let world = LivingState()          // one time of day and weather for every place

    func go(_ r: Route) { paths[tab].append(r) }
    func back() { if !paths[tab].isEmpty { paths[tab].removeLast() } }
    func say(_ text: String) {
        toast = text
        Task { try? await Task.sleep(for: .seconds(2.6)); if toast == text { toast = nil } }
    }
}

/// „62,5" — the Hungarian decimal comma, no needless zero.
func num(_ v: Double) -> String {
    v == v.rounded() ? "\(Int(v))" : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
}
