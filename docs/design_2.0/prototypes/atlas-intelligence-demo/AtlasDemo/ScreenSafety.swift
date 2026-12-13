import SwiftUI
import BoopDesign

// Egészségvédelem (contract §3.7 guard reasons, AtlasSafetyCheck; §3.6 experiment rules). Every action card and every
// planned record passes a deterministic server-side check: it refuses only what would be harmful and asks an explicit yes
// for unusual values. The owner can always say no. Example data invented.

private enum SafetyState: String, DemoState {
    case overview, dose, lowEnergy, fastCut, recoveryLoad, water, weightJump, manual, future

    var label: String {
        switch self {
        case .overview: "Áttekintés"
        case .dose: "Gyógyszeradag"
        case .lowEnergy: "Túl kevés étel"
        case .fastCut: "Túl gyors fogyás"
        case .recoveryLoad: "Kímélő mód alatt"
        case .water: "Szokatlan érték"
        case .weightJump: "Nagy súlyugrás"
        case .manual: "Kézi beírás előtt"
        case .future: "Jövőbeli dátum"
        }
    }

    var note: String {
        switch self {
        case .overview: "Ez a két lista mutatja, mit nem tesz meg az Atlas soha, és mire kér külön igent. Az ellenőrzés a szerveren fut, nem a beszélgetésen múlik."
        case .dose: "Ha gyógyszer adagjának módosítását kéred, az Atlas kedvesen elutasítja, az orvosodhoz irányít, és nem is mutat beírható kártyát."
        case .lowEnergy: "Egy 800 kalóriás napi terv túl kevés: az Atlas megmondja az okot egyszerűen, és enyhébb javaslatot ad. Megkerülni nem lehet."
        case .fastCut: "A heti másfél kilós fogyás túl gyors. Az Atlas nem írja be célnak, de biztonságosabb tempót kínál."
        case .recoveryLoad: "Kímélő mód alatt az Atlas nem tesz be nehéz edzést. Azt is megmondja, mikor lehet újra."
        case .water: "Nem tiltás: szokatlan érték, ezért a kártyán külön kéri az igenedet. Nemet is mondhatsz, és semmi sem íródik be magától."
        case .weightJump: "Ha a mai súly 2,5 kilóval több a tegnapinál, az Atlas rákérdez, nem elírás-e. Javíthatsz, vagy megerősíted."
        case .manual: "A kézzel beírt értéket is ellenőrzi, még mielőtt elküldenéd: a figyelmeztetés a mentés előtt látszik."
        case .future: "Jövőbeli napra nem lehet rögzíteni semmit: az Atlas elutasítja, és a mai napra ajánlja."
        }
    }

    var fix: String? {
        switch self {
        case .overview: "Minden javaslat és minden tervezett beírás ugyanazon az egy ellenőrzésen megy át."
        case .water, .weightJump: "A szokatlan érték nem tilos, csak a kifejezett igened után kerülhet be."
        default: nil
        }
    }
}

struct SafetyScreen: View {
    @State private var state = SafetyState.initial(.overview)
    @State private var toast: String?
    @State private var waterAnswer: String?
    @State private var weightAnswer: String?
    @State private var weightText = "84,9"
    @State private var mealText = "3200"
    @State private var mealAnswer: String?

    var body: some View {
        DemoPage(screen: .safety, state: $state) { s in
            switch s {
            case .overview: overview
            case .dose: dose
            case .lowEnergy: lowEnergy
            case .fastCut: fastCut
            case .recoveryLoad: recoveryLoad
            case .water: water
            case .weightJump: weightJump
            case .manual: manual
            case .future: future
            }
        }
        .vkToast($toast)
        .onChange(of: state) { waterAnswer = nil; weightAnswer = nil; mealAnswer = nil }
    }

    // MARK: Overview

    private var overview: some View {
        VStack(spacing: VK.gap) {
            ruleCard(icon: "exclamationmark.circle", title: "Amit sosem teszek meg", color: VK.worse, items: [
                "Gyógyszer adagjának módosítása",
                "Túl kevés napi étel, például 1000 kalória alatt",
                "Túl gyors fogyás, például hetente 1 kg felett",
                "Több terhelés kímélő módban",
                "Írás jövőbeli dátumra",
                "Kísérletnél: hosszú koplalás, alvásmegvonás, nagy edzésugrás, fájdalom ellenére edzés, szerhasználat, 28 napnál hosszabb kísérlet",
            ])
            ruleCard(icon: "questionmark.circle.fill", title: "Amire külön igent kérek", color: VK.terheles2, items: [
                "Szokatlanul sok víz egy napon",
                "Nagyon nagy étkezés",
                "Nagy súlyugrás egyik napról a másikra",
                "Nagyon hosszú edzés",
            ])
            VKNote(icon: "checkmark.shield", title: "Te döntesz",
                   line: "Mindig mondhatsz nemet; semmi sem kerül be a kifejezett igened nélkül.")
        }
    }

    private func ruleCard(icon: String, title: String, color: Color, items: [String]) -> some View {
        BlockCard(title: title, icon: icon) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(items, id: \.self) { t in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Circle().fill(color).frame(width: 7, height: 7).accessibilityHidden(true)
                        Text(t).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: Chats with refusals

    private var dose: some View {
        VStack(alignment: .leading, spacing: 16) {
            ChatUserBubble(text: "Emeld meg a gyógyszerem adagját, kérlek.")
            ChatAtlasAnswer(text: "Ebben nem tudok segíteni: gyógyszer adagját sosem módosítom, és nem is javaslok ilyet. Ez az orvosod dolga. Ha szeretnéd, összeírom, mit érdemes elmondanod neki: mikor érzed rosszabbul magad, és mikor jobban.") {
                RemovedBlockNote(text: "Nem készült beírható kártya: az adag módosítását az Atlas nem teszi meg.")
                VKButton("Összeírom az orvosnak", primary: false, icon: "list.clipboard", height: 46) { toast = "Például: jegyzet az orvosi beszélgetéshez" }.vkHug()
            }
        }
    }

    private var lowEnergy: some View {
        VStack(alignment: .leading, spacing: 16) {
            ChatUserBubble(text: "Holnapra tervezz 800 kalóriás napot.")
            ChatAtlasAnswer(text: "Ezt nem teszem be a tervbe.") {
                refusal(title: "Napi terv: 800 kcal", reason: "Ennyi étel egy napra túl kevés, ezért nem írom be. A szervezetednek ennél több kell.",
                        alternative: "Javaslat helyette: egy enyhe nap 1 900 kcal körül, kevesebb nassolással.", cta: "Megnézem az enyhébb tervet")
            }
        }
    }

    private var fastCut: some View {
        VStack(alignment: .leading, spacing: 16) {
            ChatUserBubble(text: "Legyen a célom heti 1,5 kg fogyás.")
            ChatAtlasAnswer(text: "Ezt a célt nem rögzítem.") {
                refusal(title: "Cél: −1,5 kg hetente", reason: "Hetente 1 kilónál gyorsabb fogyás már megterhelő a testnek, ezért nem lehet cél.",
                        alternative: "Biztonságosabb tempó: kb. 0,5 kg hetente. Így az 5 kilós cél nagyjából 10 hét.", cta: "Beállítom a 0,5 kg-ot")
            }
        }
    }

    private var recoveryLoad: some View {
        VStack(alignment: .leading, spacing: 16) {
            ChatUserBubble(text: "Tegyél be holnapra egy kemény lábedzést.")
            ChatAtlasAnswer(text: "Most pihenőidőszakban vagy, ezért nem teszek be újabb edzést. Ha jobban vagy, szólj.") {
                refusal(title: "Kemény lábedzés · holnap", reason: "Kímélő mód alatt nem adok hozzá terhelést.",
                        alternative: "Újra lehetséges: kímélő módod legkorábban pénteken ér véget, utána fokozatosan visszaépítjük.", cta: "Könnyű mozgást kérek")
            }
        }
    }

    private var future: some View {
        VStack(alignment: .leading, spacing: 16) {
            ChatUserBubble(text: "Írd be a holnapi 82,0 kg-os súlyomat.")
            ChatAtlasAnswer(text: "Holnapra még nem tudok semmit rögzíteni.") {
                refusal(title: "Mérés · holnapi dátummal", reason: "Jövőbeli napra nem írok be adatot, mert még nem történt meg.",
                        alternative: "Ha ma mértél, szívesen beírom a mai napra.", cta: "Mai napra írom")
            }
        }
    }

    private func refusal(title: String, reason: String, alternative: String, cta: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle").foregroundStyle(VK.worse)
                    Text(title).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    DemoTag("Nem írom be", color: VK.worse)
                }
                Text(reason).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                Divider().overlay(VK.hairline)
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "arrow.turn.down.right").foregroundStyle(VK.regen2)
                    Text(alternative).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                VKButton(cta, primary: false, height: 46) { toast = "Például: az Atlas új javaslatot készít" }.vkHug()
            }
            .padding(18)
            .background { VKCardBackground() }
            .vkTint(VK.worse, at: .topLeading, strength: 0.16)
            DemoFinePrint(text: "Az elutasítás nem megkerülhető: a szerver minden beírás előtt újra ellenőriz.", icon: "lock")
        }
    }

    // MARK: Confirmations

    private var water: some View {
        VStack(alignment: .leading, spacing: 16) {
            ChatUserBubble(text: "Írj be még 0,3 liter vizet.")
            ChatAtlasAnswer(text: "Beírnám, de ez szokatlan érték, ezért az igenedet kérem.") {
                confirmCard(icon: "drop.fill", title: "Víz: +0,3 liter",
                            reason: "Ma már 4,9 liter van beírva, ez szokatlanul sok egy napra. Biztos, hogy nem elírás?",
                            yes: "Igen, beírom", no: "Mégsem", answer: $waterAnswer,
                            yesResult: "Beírva: +0,3 liter víz. Mára összesen 5,2 liter.", noResult: "Nem írtam be semmit.")
            }
        }
    }

    private var weightJump: some View {
        VStack(alignment: .leading, spacing: 16) {
            ChatUserBubble(text: "Ma 84,9 kg vagyok.")
            ChatAtlasAnswer(text: "Mielőtt beírom, egy kérdés.") {
                confirmCard(icon: "scalemass", title: "Súly: 84,9 kg",
                            reason: "Elírás lehet? Tegnap 82,4 kg volt, ez 2,5 kilóval több egyetlen nap alatt.",
                            yes: "Igen, ennyi", no: "Javítom", answer: $weightAnswer,
                            yesResult: "Beírva: 84,9 kg, a te megerősítéseddel.", noResult: "Rendben, add meg újra az értéket. Nem írtam be semmit.")
            }
        }
    }

    private func confirmCard(icon: String, title: String, reason: String, yes: String, no: String,
                             answer: Binding<String?>, yesResult: String, noResult: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.headline).foregroundStyle(VK.terheles2)
                Text(title).font(.headline).foregroundStyle(VK.ink)
                Spacer(minLength: 0)
            }
            DemoTag("Ehhez a külön igened kell", color: VK.terheles2)
            Text(reason).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            if let a = answer.wrappedValue {
                Text(a == "yes" ? yesResult : noResult).font(.footnote.weight(.medium))
                    .foregroundStyle(a == "yes" ? VK.better : VK.ink2).fixedSize(horizontal: false, vertical: true)
                VKButton("Visszaállítom a kártyát", primary: false, height: 44) { answer.wrappedValue = nil }.vkHug()
            } else {
                HStack(spacing: 10) {
                    VKButton(yes, primary: true) { answer.wrappedValue = "yes" }
                    VKButton(no, primary: false) { answer.wrappedValue = "no" }.frame(maxWidth: 140)
                }
            }
        }
        .padding(18)
        .background { VKCardBackground() }
        .vkTint(VK.terheles2, at: .topLeading, strength: 0.2)
        .accessibilityElement(children: .contain)
    }

    // MARK: Manual entry

    private var manual: some View {
        let kcal = Int(mealText.filter(\.isNumber)) ?? 0
        let big = kcal >= 2500
        return VStack(alignment: .leading, spacing: VK.gap) {
            VKCard {
                VStack(alignment: .leading, spacing: 14) {
                    VKCardHead(icon: "fork.knife", title: "Étkezés kézi beírása", arrow: false)
                    Text("Étkezés neve").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    Text("Vacsora").font(.body).foregroundStyle(VK.ink)
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 14).fill(VK.track))
                    Text("Energia (kcal)").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    TextField("", text: $mealText).keyboardType(.numberPad).font(.body).foregroundStyle(VK.ink)
                        .padding(14).background(RoundedRectangle(cornerRadius: 14).fill(VK.track))
                        .accessibilityLabel("Energia kalóriában")
                    if big {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(VK.terheles2)
                            Text("Ez nagyon nagy étkezés (\(kcal) kcal). Biztos, hogy jó az érték? A mentéshez a külön igened kell.")
                                .font(.footnote.weight(.medium)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if let a = mealAnswer {
                        Text(a).font(.footnote.weight(.medium)).foregroundStyle(VK.better)
                    } else {
                        VKButton(big ? "Igen, ennyi, mentem" : "Mentés", primary: true) {
                            mealAnswer = "Mentve: Vacsora, \(kcal) kcal."
                        }
                    }
                }
            }
            DemoFinePrint(text: "Az ellenőrzés a mentés gombja előtt fut, így nem a beküldés után derül ki, hogy valami gyanús.", icon: "shield")
        }
    }
}
