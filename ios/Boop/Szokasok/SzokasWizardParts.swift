import SwiftUI
import BoopCore
import BoopDesign

/// One picture choice of the wizard.
struct SzOption: Identifiable {
    var id: String { key }
    var key: String
    let title: String
    var line: String? = nil
    let art: String
    var why: String = ""
    var tag: String? = nil
}

/// The wizard's fixed choices: moments of the day, small-act ideas and celebrations, per chain.
enum SzChoices {
    static func moments(_ hue: SzHue) -> [SzOption] {
        hue == .morning ? [
            SzOption(key: "m-up", title: "Felkeltem", line: "minden reggel", art: "ikon-morning",
                     why: "Biztosan megtörténik, de nincs éles vége. Működik, csak kicsit lazább jel, mint egy konkrét mozdulat."),
            SzOption(key: "m-coffee", title: "Megittam a kávét", line: "minden reggel", art: "ikon-caffeine",
                     why: "Erős jel, mert pontosan érzed, mikor ér véget. Hétvégén is iszol kávét? Ha nem, válassz mást."),
            SzOption(key: "m-teeth", title: "Fogat mostam", line: "minden reggel", art: "water",
                     why: "Ugyanott, ugyanúgy, minden nap — ennél megbízhatóbb jel kevés van."),
        ] : [
            SzOption(key: "e-dinner", title: "Megvacsoráztam", line: "minden este", art: "meal-breakfast",
                     why: "A vacsora vége jól érezhető pont: innen indulhat a lassulás."),
            SzOption(key: "e-teeth", title: "Fogat mostam", line: "minden este", art: "water",
                     why: "Ugyanott, ugyanúgy, minden este — ennél megbízhatóbb jel kevés van."),
            SzOption(key: "e-bed", title: "Ágyba bújtam", line: "minden este", art: "ikon-bed",
                     why: "Az utolsó pont a napban. Ide pici, nyugodt tett illik."),
        ]
    }

    static let ownWhy = "Bármi jó, ami naponta egyszer, ugyanott és ugyanúgy történik — és tudod, mikor van vége."

    static func ideas(_ hue: SzHue) -> [SzOption] {
        hue == .morning ? [
            SzOption(key: "i1", title: "kiiszom egy pohár vizet", art: "water"),
            SzOption(key: "i2", title: "veszek egy mély levegőt", art: "ikon-yoga"),
            SzOption(key: "i3", title: "kimegyek 5 percre a fényre", art: "ikon-morning"),
            SzOption(key: "i4", title: "elolvasok egy oldalt", art: "ikon-journal"),
        ] : [
            SzOption(key: "i1", title: "leteszem a telefont a nappaliba", art: "ikon-journal"),
            SzOption(key: "i2", title: "veszek három mély levegőt", art: "ikon-yoga"),
            SzOption(key: "i3", title: "előkészítem a holnapi ruhát", art: "ikon-target"),
            SzOption(key: "i4", title: "elolvasok egy oldalt", art: "ikon-journal"),
        ]
    }

    static let cheers: [SzOption] = [
        SzOption(key: "Ökölrázás", title: "Ökölrázás", art: "ikon-react-good",
                 why: "Egy mozdulat a testeddel: ezt nem lehet csak fejben letudni, ezért működik a legjobban."),
        SzOption(key: "„Igen!”", title: "„Igen!”", art: "ikon-chat",
                 why: "Egy kimondott szó azonnal jó érzést ad — az agyad ezt a tetthez köti, és legközelebb könnyebb lesz."),
        SzOption(key: "Mosoly a tükörbe", title: "Mosoly a tükörbe", art: "ikon-react-neutral",
                 why: "Csendes, de igazi: a mosoly önmagában is jó érzést indít el. Reggel a fürdőben tökéletes."),
        SzOption(key: "Mély levegő", title: "Mély levegő", art: "ikon-yoga",
                 why: "Megnyugtat és lezár. Az esti láncban különösen jó, mert segít lelassulni."),
    ]
    static let cheerOwnWhy = "Bármi lehet, ami rögtön jó érzést ad. A lényeg: pár másodpercen belül jöjjön a tett után."

    static let effortQuestions: [(title: String, art: String, grades: [String])] = [
        ("Mennyi idő?", "ikon-sleep-time", ["2 perc alatt", "2–15 perc", "több"]),
        ("Mennyire fárasztó?", "ikon-load", ["alig", "érezhetően", "nagyon"]),
        ("Mennyi figyelem kell?", "ikon-memory", ["magától megy", "oda kell figyelni", "sok"]),
        ("Belefér a napodba?", "ikon-target", ["már belefér", "át kell rendezni", "teljesen új"]),
    ]
    static let effortWhy = [
        "Könnyű — pont ilyennel érdemes kezdeni. Az első hetekben a rendszeresség számít, nem a méret.",
        "Közepes. Megy, de a fáradt napokon ez fog először kimaradni. Kezdhetnénk a felével?",
        "Ez most nehéz. Javaslom, az első két hétben csak az első lépést csináld — utána én szólok, mikor jöhet több.",
    ]
}
