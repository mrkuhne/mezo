import Testing
@testable import BoopDesign

struct PCToastTests {
    @Test func aToastWithAnActionStaysLongEnoughToReachIt() {
        #expect(PCToast.seconds(action: nil) == 2.2)
        #expect(PCToast.seconds(action: "Visszavonom") == 6)
    }

    @Test(arguments: ["Mentve", "Elmentve — a futás bekerült a napodba", "Törölve — Visszavonás a listában", "Elfelejtettem.",
                      "Rendben, erre nem kérdezek rá újra", "Kihagyva — az összegzés nem büntet érte", "Elindítottam az átnézést"])
    func whatWorkedFeelsLikeSuccess(_ text: String) {
        #expect(PCToast.haptic(for: text) == .success)
    }

    @Test(arguments: ["Nem sikerült törölni", "Most nem tudom felvenni", "Nincs net — ehhez kell", "Ezt a képet nem tudtam megnyitni",
                      "Most nem sikerült elmenteni — próbáld újra.", "A mai edzéstervet nem érem el, így nem tudom elindítani.",
                      "Már fut egy edzés — előbb fejezd be, utána indíthatod ezt.", "Lejárt a bejelentkezésed. Lépj be újra.",
                      "Ez közben megváltozott, ezért nem történt semmi.", "A szerver ezt így nem fogadta el.",
                      "Most fut egy edzésed — fejezd be előbb.", "Ezt a mezociklust már nem találom.",
                      "Mezociklust csak futó Rutinban indíthatsz. A Ma oldalon építhetsz egyet.",
                      "Ez a mezociklus már fut, nincs mit folytatni.", "Így belecsúszna a következő tervezett mezociklusodba.",
                      "A már elkezdett heteket nem lehet levágni, a könnyített hét pedig csak előtted álló hét lehet.",
                      "A nap neve 1 és 40 karakter között legyen.", "Valami elakadt a szerveren. Próbáld újra kicsit később.",
                      "Képet csak nettel tudok elküldeni", "Egy kérdéshez legfeljebb négy kép mehet",
                      "Ez a fájl túl nagy — legfeljebb 20 MB mehet", "Net nélkül most csak beírni tudod.",
                      "A mikrofon nincs engedélyezve — a Beállításokban kapcsolhatod be, vagy írd be.",
                      "Nem értettem — írd be inkább.", "A szerver most nem adta oda annak a napnak a tervét.",
                      "Ma nincs edzés, amit áttehetnék", "Ehhez a felismeréshez kevés a kredited."])
    func whatDidNotWorkFeelsLikeAnError(_ text: String) {
        #expect(PCToast.haptic(for: text) == .error)
    }
}
