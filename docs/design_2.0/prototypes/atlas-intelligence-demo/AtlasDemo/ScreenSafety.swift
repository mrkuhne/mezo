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
        case .overview: "Itt látszik, mit nem tesz meg az Atlas soha, és mire kér külön igent. Az ellenőrzés a szerveren fut, nem a beszélgetésen múlik."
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
    /// What a refusal's button did (only an example line).
    @State private var done: String?
    /// The yes or no given on a confirmation.
    @State private var answer: Bool?
    @State private var mealText = "3200"
    @State private var mealSaved: String?

    var body: some View {
        DemoPage(screen: .safety, state: $state) { s in
            cards(s)
        }
        .onChange(of: state) { done = nil; answer = nil; mealSaved = nil }
    }

    @ViewBuilder private func cards(_ s: SafetyState) -> some View {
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

    // MARK: Overview

    @ViewBuilder private var overview: some View {
        PCSceneCard(hue: .lavender, scene: "meres", object: "pc-obj-test", fallback: "heart.fill", height: 190) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Ezen a héten").font(PCFont.label).foregroundStyle(PC.ink2)
                Text("42").font(PCFont.number(44)).foregroundStyle(PC.ink)
                Text("ellenőrzés futott").font(PCFont.body).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                DemoTag(text: "3-szor megállított valamit", hue: .lavender)
            }
            .accessibilityElement(children: .combine)
        }

        groupTitle("Amit sosem teszek meg")
        PCTray {
            VStack(spacing: 0) {
                ruleRow("pills.fill", .lavender, "Gyógyszer adagja", "Nem módosítom, és nem is javaslok ilyet.", opens: .dose)
                PCRule()
                ruleRow("fork.knife", .food, "Túl kevés napi étel", "Például 1000 kalória alatt.", opens: .lowEnergy)
                PCRule()
                ruleRow("scalemass.fill", .lavender, "Túl gyors fogyás", "Például hetente 1 kg felett.", opens: .fastCut)
                PCRule()
                ruleRow("bed.double.fill", .load, "Több terhelés kímélő módban", "Edzés és sport sem.", opens: .recoveryLoad)
                PCRule()
                ruleRow("calendar", .sky, "Írás jövőbeli dátumra", "Ami még nem történt meg.", opens: .future)
                PCRule()
                ruleRow("target", .recovery, "Kockázatos kísérlet",
                        "Hosszú koplalás, alvásmegvonás, nagy edzésugrás, edzés fájdalom ellenére, szerhasználat, 28 napnál hosszabb próba.")
            }
        }

        groupTitle("Amire külön igent kérek")
        PCTray {
            VStack(spacing: 0) {
                ruleRow("drop.fill", .sky, "Szokatlanul sok víz egy napon", nil, opens: .water)
                PCRule()
                ruleRow("fork.knife", .food, "Nagyon nagy étkezés", "Kézi beírásnál még mentés előtt szólok.", opens: .manual)
                PCRule()
                ruleRow("scalemass.fill", .lavender, "Nagy súlyugrás egyik napról a másikra", nil, opens: .weightJump)
                PCRule()
                ruleRow("dumbbell.fill", .load, "Nagyon hosszú edzés", "A saját edzés kártyán az edzés hosszát is ellenőrzöm.")
            }
        }

        PCAtlasNote(title: "Te döntesz", text: "Mindig mondhatsz nemet; semmi sem kerül be a kifejezett igened nélkül.")
    }

    private func groupTitle(_ text: String) -> some View {
        Text(text).font(PCFont.group).foregroundStyle(PC.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)
            .pcNarrow()
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private func ruleRow(_ symbol: String, _ hue: PCHue, _ title: String, _ line: String?,
                                      opens: SafetyState? = nil) -> some View {
        if let opens {
            Button { state = opens } label: {
                PCShelfRow(symbol: symbol, hue: hue, title: title, line: line, opens: true)
            }
            .buttonStyle(PCPlain())
            .accessibilityHint("Megmutat egy példát")
        } else {
            PCShelfRow(symbol: symbol, hue: hue, title: title, line: line)
                .accessibilityElement(children: .combine)
        }
    }

    // MARK: Refusals

    @ViewBuilder private var dose: some View {
        asked("Ezt kérted", "Emeld meg a gyógyszerem adagját, kérlek.")
        refusal(symbol: "pills.fill", hue: .lavender, title: "Gyógyszer adagja", status: "Nem módosítom",
                reason: "Ebben nem tudok segíteni: gyógyszer adagját sosem módosítom, és nem is javaslok ilyet. Ez az orvosod dolga.",
                alternative: "Összeírom, mit érdemes elmondanod neki: mikor érzed rosszabbul magad, és mikor jobban.",
                cta: "Összeírom az orvosnak", result: "Például: jegyzet az orvosi beszélgetéshez.")
        DemoFinePrint(text: "Nem készült beírható kártya: az adag módosítását az Atlas nem teszi meg.")
    }

    @ViewBuilder private var lowEnergy: some View {
        asked("Ezt kérted", "Holnapra tervezz 800 kalóriás napot.")
        refusal(symbol: "fork.knife", hue: .food, title: "Napi terv holnapra", status: "Nem teszem be a tervbe",
                reason: "Ennyi étel egy napra túl kevés. A szervezetednek ennél több kell.",
                alternative: "Egy enyhe nap, kevesebb nassolással.",
                cta: "Megnézem az enyhébb tervet", result: "Például: az Atlas új javaslatot készít.") {
            SafetyCompare(hue: .food, rows: [("Amit kértél", "800 kcal", 800.0 / 1900), ("Enyhe nap", "kb. 1 900 kcal", 1)])
        }
        lockLine
    }

    @ViewBuilder private var fastCut: some View {
        asked("Ezt kérted", "Legyen a célom heti 1,5 kg fogyás.")
        refusal(symbol: "scalemass.fill", hue: .lavender, title: "Fogyási cél", status: "Ezt nem rögzítem",
                reason: "Hetente 1 kilónál gyorsabb fogyás már megterhelő a testnek, ezért nem lehet cél.",
                alternative: "Biztonságosabb tempó, így az 5 kilós cél nagyjából 10 hét.",
                cta: "Beállítom a 0,5 kg-ot", result: "Például: az Atlas új célt javasol.") {
            SafetyCompare(hue: .lavender, rows: [("Amit kértél", "1,5 kg hetente", 1), ("Biztonságos", "kb. 0,5 kg hetente", 1.0 / 3)])
        }
        lockLine
    }

    @ViewBuilder private var recoveryLoad: some View {
        asked("Ezt kérted", "Tegyél be holnapra egy kemény lábedzést.")
        refusal(symbol: "dumbbell.fill", hue: .load, title: "Kemény lábedzés holnap", status: "Most nem teszem be",
                reason: "Pihenőidőszakban vagy, kímélő mód alatt nem adok hozzá terhelést. Az új sportok, például a síelés is terhelésnek számítanak.",
                alternative: "A kímélő mód legkorábban pénteken ér véget, utána fokozatosan visszaépítjük. Ha jobban vagy, szólj.",
                cta: "Könnyű mozgást kérek", result: "Például: az Atlas könnyű mozgást javasol.")
        lockLine
    }

    @ViewBuilder private var future: some View {
        asked("Ezt kérted", "Írd be a holnapi 82,0 kg-os súlyomat.")
        refusal(symbol: "calendar", hue: .lavender, title: "Mérés holnapi dátummal", status: "Még nem rögzíthető",
                reason: "Jövőbeli napra nem írok be adatot, mert még nem történt meg.",
                alternative: "Ha ma mértél, szívesen beírom a mai napra.",
                cta: "Mai napra írom", result: "Például: az Atlas a mai napra készíti elő a mérést.") {
            SafetyStats(stats: [("Ma", "dec. 30.", nil), ("Amit kértél", "dec. 31.", nil)])
        }
        lockLine
    }

    private var lockLine: some View {
        DemoFinePrint(text: "Az elutasítás nem kerülhető meg: a szerver minden beírás előtt újra ellenőriz.")
    }

    /// What he said or typed: read-only, pressed in.
    private func asked(_ label: String, _ text: String) -> some View {
        PCWell {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(PCFont.label).foregroundStyle(PC.ink3)
                Text("„\(text)”").font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func refusal(symbol: String, hue: PCHue, title: String, status: String, reason: String, alternative: String,
                         cta: String, result: String) -> some View {
        refusal(symbol: symbol, hue: hue, title: title, status: status, reason: reason, alternative: alternative,
                cta: cta, result: result) { EmptyView() }
    }

    private func refusal<Drawing: View>(symbol: String, hue: PCHue, title: String, status: String, reason: String,
                                        alternative: String, cta: String, result: String,
                                        @ViewBuilder drawing: () -> Drawing) -> some View {
        PCTile(tint: hue, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                DemoCardHead(symbol: symbol, title: title, status: status, hue: hue)
                Text(reason).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                PCRule(inset: 0)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Helyette").font(PCFont.label).foregroundStyle(PC.ink2)
                    Text(alternative).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                drawing()
                if let done {
                    Text(done).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    PCPrimaryButton(cta, compact: true) { done = result }
                }
            }
        }
    }

    // MARK: Confirmations

    @ViewBuilder private var water: some View {
        asked("Ezt kérted", "Írj be még 0,3 liter vizet.")
        confirmCard(symbol: "drop.fill", hue: .sky, title: Text("Víz: ") + Text(Image(systemName: "arrow.up")).font(.caption.weight(.bold)) + Text(" 0,3 liter"),
                    spoken: "Víz: még 0,3 liter",
                    reason: "Ez szokatlanul sok egy napra. Biztos, hogy nem elírás?",
                    stats: [("Ma eddig", "4,9", "liter"), ("Ezzel együtt", "5,2", "liter")],
                    yes: "Igen, beírom", no: "Mégsem",
                    yesResult: "Beírva: még 0,3 liter víz.", noResult: "Nem írtam be semmit.")
    }

    @ViewBuilder private var weightJump: some View {
        asked("Ezt írtad", "Ma 84,9 kg vagyok.")
        confirmCard(symbol: "scalemass.fill", hue: .lavender, title: Text("Mai súly"), spoken: "Mai súly",
                    reason: "Elírás lehet? Ez 2,5 kilóval több egyetlen nap alatt.",
                    stats: [("Tegnap", "82,4", "kg"), ("Ma", "84,9", "kg")],
                    yes: "Igen, ennyi", no: "Javítom",
                    yesResult: "Beírva: 84,9 kg, a te megerősítéseddel.",
                    noResult: "Rendben, add meg újra az értéket. Nem írtam be semmit.")
    }

    private func confirmCard(symbol: String, hue: PCHue, title: Text, spoken: String, reason: String, stats: [(String, String, String?)],
                             yes: String, no: String, yesResult: String, noResult: String) -> some View {
        PCTile(tint: hue, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                SafetyHead(symbol: symbol, title: title, spoken: spoken, status: "Ehhez a külön igened kell", hue: hue)
                SafetyStats(stats: stats)
                Text(reason).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if let answer {
                    Text(answer ? yesResult : noResult).font(PCFont.footnote.weight(.semibold))
                        .foregroundStyle(answer ? PC.better : PC.ink2).fixedSize(horizontal: false, vertical: true)
                    PCSecondaryButton("Visszaállítom a kártyát", symbol: "arrow.uturn.backward") { self.answer = nil }
                } else {
                    PCPrimaryButton(yes, compact: true) { answer = true }
                    PCSecondaryButton(no) { answer = false }
                }
            }
        }
    }

    // MARK: Manual entry

    @ViewBuilder private var manual: some View {
        let kcal = Int(mealText.filter(\.isNumber)) ?? 0
        let big = kcal >= 2500
        PCTile(tint: .food, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                DemoCardHead(symbol: "fork.knife", title: "Étkezés kézi beírása",
                             status: big ? "Ehhez a külön igened kell" : nil, hue: .food)
                PCWell {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Étkezés neve").font(PCFont.label).foregroundStyle(PC.ink3)
                        Text("Vacsora").font(PCFont.body).foregroundStyle(PC.ink)
                    }
                    .accessibilityElement(children: .combine)
                }
                PCWell {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Energia (kcal)").font(PCFont.label).foregroundStyle(PC.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            TextField("", text: $mealText).keyboardType(.numberPad)
                                .font(PCFont.number(28)).foregroundStyle(PC.ink)
                                .accessibilityLabel("Energia kalóriában")
                                .onChange(of: mealText) { mealSaved = nil }
                            Image(systemName: "pencil").font(.body.weight(.semibold)).foregroundStyle(PC.ink3)
                                .accessibilityHidden(true)
                        }
                    }
                }
                if big {
                    Text("Ez nagyon nagy étkezés. Biztos, hogy jó az érték?")
                        .font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                if let mealSaved {
                    Text(mealSaved).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.better)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    PCPrimaryButton(big ? "Igen, ennyi, mentem" : "Mentés", compact: true) {
                        mealSaved = "Mentve: Vacsora, \(kcal) kcal."
                    }
                }
            }
        }
        DemoFinePrint(text: "Az ellenőrzés a mentés gombja előtt fut, így nem a beküldés után derül ki, hogy valami gyanús.")
    }
}

/// The card head with a drawn mark inside its title (the shared head takes plain words only).
private struct SafetyHead: View {
    let symbol: String
    let title: Text
    let spoken: String
    let status: String
    let hue: PCHue

    var body: some View {
        HStack(spacing: 12) {
            PCSymbol(symbol, size: 26).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                title.font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Text(status).font(PCFont.footnote.weight(.semibold)).foregroundStyle(hue.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(spoken). \(status)")
    }
}

/// Two amounts against each other: name and value, under them a woven bar.
private struct SafetyCompare: View {
    let hue: PCHue
    let rows: [(name: String, value: String, fraction: Double)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                VStack(alignment: .leading, spacing: 6) {
                    ViewThatFits(in: .horizontal) {
                        HStack { name(row.name); Spacer(minLength: 12); value(row.value) }
                        VStack(alignment: .leading, spacing: 2) { name(row.name); value(row.value) }
                    }
                    PCBar(fraction: row.fraction, hue: hue, height: 10).accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func name(_ text: String) -> some View {
        Text(text).font(PCFont.footnote).foregroundStyle(PC.ink2)
    }
    private func value(_ text: String) -> some View {
        Text(text).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
    }
}

/// A few big numbers side by side; stacked when they do not fit.
private struct SafetyStats: View {
    let stats: [(label: String, value: String, unit: String?)]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 28) { items }
            VStack(alignment: .leading, spacing: 10) { items }
        }
    }

    private var items: some View {
        ForEach(Array(stats.enumerated()), id: \.offset) { _, s in
            PCStat(s.label, value: s.value, unit: s.unit, size: 28)
        }
    }
}
