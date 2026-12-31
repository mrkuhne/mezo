import SwiftUI
import BoopDesign

/// The eleven capabilities, each with its area's page, its symbol and what the 2026-12-30 audit found.
enum DemoScreen: String, CaseIterable, Hashable, Identifiable {
    case living, dashboard, blocks, twin, discovery, experiment, agent, safety, vision, review, interaction
    var id: String { rawValue }

    var title: String {
        switch self {
        case .living: "Élő felület"
        case .dashboard: "Alkalmazkodó Ma"
        case .blocks: "Válaszkártyák"
        case .twin: "Digitális iker"
        case .discovery: "Felfedezések"
        case .experiment: "Saját kísérletek"
        case .agent: "Tervek egy igennel"
        case .safety: "Egészségvédelem"
        case .vision: "Lelet és mozgás"
        case .review: "Visszatekintés"
        case .interaction: "Beszéljünk erről"
        }
    }

    /// One line on the hub: what it does for him.
    var line: String {
        switch self {
        case .living: "A felület hangulata a napodhoz igazodik."
        case .dashboard: "A Ma oldal maga választja, mi kerüljön előre, és megmondja, miért."
        case .blocks: "Atlas válaszában ellenőrzött számok, grafikonok, összehasonlítások."
        case .twin: "Mit tud és mit feltételez rólad Atlas, és te döntöd el, mi maradjon."
        case .discovery: "Összefüggések a napjaidban, őszinte bizonyossággal."
        case .experiment: "Egy ötletet kipróbálsz, és a saját napjaidból derül ki, működik-e."
        case .agent: "Több teendő egy igennel, lépésenként, visszavonhatóan."
        case .safety: "Minden javaslat és beírás átmegy egy egészségvédelmi ellenőrzésen."
        case .vision: "Lelet, mérlegkép, táblázat beolvasása előnézettel; mozdulatelemzés."
        case .review: "A hét, a hónap vagy az év jelenetekben, bizonyítékokkal."
        case .interaction: "Egy grafikonról, felfedezésről vagy edzésről indíthatsz beszélgetést."
        }
    }

    /// The main page whose hue and ground the capability wears.
    var tab: PCTab {
        switch self {
        case .living, .dashboard, .blocks, .discovery, .experiment, .agent, .interaction: .ma
        case .twin, .safety: .test
        case .vision: .etel
        case .review: .naplo
        }
    }
    var hue: PCHue {
        switch tab {
        case .ma: .recovery
        case .etel: .food
        case .naplo: .sky
        case .edzes: .load
        case .test: .lavender
        }
    }

    var symbol: String {
        switch self {
        case .living: "sun.horizon.fill"
        case .dashboard: "sun.max.fill"
        case .blocks: "chart.bar.fill"
        case .twin: "figure.stand"
        case .discovery: "sparkles"
        case .experiment: "flask"
        case .agent: "checklist"
        case .safety: "heart.fill"
        case .vision: "camera.fill"
        case .review: "book.closed.fill"
        case .interaction: "bubble.left.fill"
        }
    }

    /// The figure's scene where a page has one.
    var scene: String {
        switch self {
        case .living: "reggel"
        case .dashboard: "reggel"
        case .blocks, .interaction: "beszelget"
        case .twin: "tukor"
        case .discovery: "joslat"
        case .experiment: "kiserlet"
        case .agent: "tervez"
        case .safety: "meres"
        case .vision: "foto"
        case .review: "naptar"
        }
    }

    var verdict: DemoVerdict {
        switch self {
        case .living, .discovery, .safety: .valid
        case .dashboard, .twin: .superseded
        case .blocks, .experiment, .agent, .vision, .review, .interaction: .rework
        }
    }

    /// What the audit found, in plain words.
    var audit: String {
        switch self {
        case .living:
            "Még érvényes. A szerver ki tudja számolni, milyen pillanatban van a napod, de a telefonon semmi nem mutatja. A mai appban ezt semmi nem váltotta ki."
        case .dashboard:
            "Részben kiváltotta a Ma oldal decemberi újratervezése. Azóta a Ma oldal rögzített rendben áll: a vezető kártya Atlas üzenetével és a következő teendővel, a Szokások, a nap menete és a napi üzenetek. A decemberi automatikus átrendezés még a régi elemekkel számol, ezért a bemutató már a mai Ma oldalon mutatja: Atlas azt választja, mi álljon a vezető kártyán, és mit emeljen ki."
        case .blocks:
            "Még kell, semmi nem váltotta ki. Atlas válaszaiban ma csak teendő-, terv- és napiüzenet-kártyák vannak, grafikon és összehasonlítás nincs. A szerver részét viszont az azóta átírt beszélgetéshez kell igazítani, és Claude-dal még senki nem próbálta."
        case .twin:
            "Részben kiváltotta a „Mit tud rólam Atlas” oldal, ami azóta elkészült: portré, tények, felülvizsgálat, felejtés. A decemberi iker egy második, régebbi nézet lenne, és visszahozhatna elfelejtett dolgokat, mert nem az új memórián át olvas."
        case .discovery:
            "Érvényes és még mindig új: megmondja, mennyire lehet bízni egy felfedezett összefüggésben. A mai appban ilyen nincs. Az éjszakai keresés azóta hetente kétszer fut, ez nem zavarja."
        case .experiment:
            "Teljesebb kísérletmotor, de ma már van Kísérletek oldal a Szakértőknél, és a Rutinnak is van kísérlete. Ez egy harmadik fajta kísérlet lenne, és nem egyeztet a beszélgetés kísérlet-kártyájával."
        case .agent:
            "Még kell: „ezt az öt dolgot egy igennel” ma sincs az appban. Azóta két új kártyafajta jött (saját edzés, kérdések), ezeket még meg kell tanítani neki."
        case .safety:
            "Érvényes, és önmagában is ez a leghasznosabb: központi egészségvédelmi ellenőrzés minden javaslat előtt. Ilyen ma nincs az appban, csak egy-egy helyi szabály. Az új „saját edzés” kártyát még meg kell tanítania."
        case .vision:
            "Új képesség maradt, de valódi leleten vagy képen soha nem próbálták. Azóta Claude olvassa a képeket, ami az iPhone saját képformátumát nem fogadja."
        case .review:
            "A heti visszatekintés azóta megvan az appban (Heti tanulás). Ami ebből még új: a havi, az éves és a tetszőleges időszakos visszatekintés."
        case .interaction:
            "Még nincs az appban: ma csak általános „beszélgessünk” gombok vannak, egy konkrét dologról beszélgetést indítani nem lehet. Előbb biztosítani kell, hogy ami elfelejtett, az a beszélgetés indításakor se kerüljön elő."
        }
    }

    var auditTodo: [String] {
        switch self {
        case .living: ["A tervezett futást és az utólag rögzített mozgást is lássa", "Telefonos képernyő a mai Ma oldal stílusában"]
        case .dashboard: ["Új lista a mai Ma oldal részeiből", "Eldönteni, mi mozdulhat el egyáltalán a Ma oldalon"]
        case .blocks: ["Az új beszélgetés-előkészítéshez igazítani, különben a kártyák elmaradnak", "Kipróbálni Claude-dal", "A mentett válaszkártyák is felejthetők legyenek"]
        case .twin: ["A „Mit tud rólam Atlas” oldal bővítéseként újragondolni", "Az új memórián át olvasson, hogy ami elfelejtett, el is tűnjön", "A lejárt tények ne látszódjanak érvényesnek", "Az adathasználati kapcsolókat az app többi része is tartsa be"]
        case .discovery: ["A visszajelzés az azóta módosult felfedezés-kezelésen át menjen", "Érzékeny témánál ellenőrizzen, mielőtt szöveget ír"]
        case .experiment: ["A meglévő Kísérletek oldalba olvasztani, nem harmadik helyre", "Felejthetővé és érzékeny-téma-biztossá tenni"]
        case .agent: ["A két új kártyafajtát besorolni", "Újra bekötni az átírt beszélgetésbe"]
        case .safety: ["A saját edzés kártya hosszát is ellenőrizze", "Az új sportfajtáknál is figyelje a regeneráció alatti terhelést"]
        case .vision: ["Kipróbálni valódi leleten és képen", "Az iPhone-os képeket átalakítani vagy elutasítani", "A napi mozgáselemzési keretet tartósan tárolni"]
        case .review: ["A heti részt a meglévő Heti tanulásra bízni, a havi és éves részt hozzáadni", "A sétát ne számolja edzésnek", "A mentett szöveg is felejthető legyen"]
        case .interaction: ["A felejtés és a védőkeret alá vonni", "Újra bekötni az átírt beszélgetésbe"]
        }
    }

    @MainActor @ViewBuilder var page: some View {
        switch self {
        case .living: LivingScreen()
        case .dashboard: DashboardScreen()
        case .blocks: BlocksScreen()
        case .twin: TwinScreen()
        case .discovery: DiscoveryScreen()
        case .experiment: ExperimentScreen()
        case .agent: AgentScreen()
        case .safety: SafetyScreen()
        case .vision: VisionScreen()
        case .review: ReviewScreen()
        case .interaction: InteractionScreen()
        }
    }
}

/// A final-review fix, linked to the screen and state that shows it.
private struct DemoFix: Identifiable {
    let id = UUID()
    let title: String
    let line: String
    let screen: DemoScreen
    let state: String
}

private let fixes: [DemoFix] = [
    DemoFix(title: "Terv újrapróbálása csak újra-ellenőrzéssel",
            line: "A sikertelen lépés újra átmegy a biztonsági ellenőrzésen.", screen: .agent, state: "retryRefused"),
    DemoFix(title: "Ha egy lépés most már megerősítést kérne",
            line: "Nem próbálja újra csendben, új tervet ajánl.", screen: .agent, state: "retryNeedsYes"),
    DemoFix(title: "Újrapróbálás csak a visszavonási időn belül",
            line: "24 óra után a terv lezárul.", screen: .agent, state: "retryExpired"),
    DemoFix(title: "Kevés napból nincs ítélet",
            line: "Csak akkor „bevált”, ha valószínűleg nem a véletlen műve.", screen: .experiment, state: "inconclusive"),
    DemoFix(title: "Kísérlet legfeljebb 28 napig",
            line: "A hosszabbítás sem viheti túl a határon.", screen: .experiment, state: "extendTooLong"),
    DemoFix(title: "Szigorúbb felfedezés-statisztika",
            line: "Minden megvizsgált párral számol, nem csak a megmutatottakkal.", screen: .discovery, state: "exploratory"),
    DemoFix(title: "Kikapcsolt adat nem szivárog át",
            line: "Öt helyen került át mégis, mostantól sehol.", screen: .twin, state: "withheld"),
    DemoFix(title: "„Most ne tanulj” napjai kimaradnak",
            line: "A visszatekintésbe sem kerül be, amit a szünetben írtál.", screen: .review, state: "dataOff"),
    DemoFix(title: "Indul kikapcsolt kísérletekkel is",
            line: "A felfedezés ezt kimondja, és nem omlik össze semmi.", screen: .discovery, state: "noTemplate"),
]

struct HubView: View {
    let open: (DemoScreen, String?) -> Void
    @State private var verdictsOpen = false

    var body: some View {
        PCPage(tab: .ma) {
            HStack {
                PCWordmark()
                Text("bemutató").font(PCFont.label).foregroundStyle(PC.ink3).padding(.top, 3)
                Spacer()
            }
            .frame(height: 48)
        } content: {
            lead
            DemoExplain(note: "Ez egy bemutató app a decemberi Atlas Intelligencia fejlesztésről, a mai app kinézetében. Minden szám és szöveg kitalált példa; nem kapcsolódik a szerverhez, és semmit nem ment el. Minden képességnél fent az állapotok között válthatsz; a szaggatott doboz jobb felső jele megmutatja, mit talált az átvizsgálás.")
            audit
            VStack(alignment: .leading, spacing: PC.gap) {
                PCGroupHead("Képességek")
                PCTray {
                    VStack(spacing: 0) {
                        ForEach(Array(DemoScreen.allCases.enumerated()), id: \.element) { i, s in
                            Button { open(s, nil) } label: {
                                PCShelfRow(symbol: s.symbol, hue: s.hue, title: s.title, line: s.line, opens: true) {
                                    DemoVerdictDot(verdict: s.verdict)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PCPlain())
                            .accessibilityHint("\(s.verdict.label). Megnyitja a bemutatót")
                            if i < DemoScreen.allCases.count - 1 { PCRule() }
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: PC.gap) {
                PCGroupHead("Javítva a független átnézés után")
                PCTray {
                    VStack(spacing: 0) {
                        ForEach(Array(fixes.enumerated()), id: \.element.id) { i, f in
                            Button { open(f.screen, f.state) } label: {
                                PCShelfRow(symbol: f.screen.symbol, hue: f.screen.hue, title: f.title, line: f.line, opens: true)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PCPlain())
                            .accessibilityHint("Megnyitja: \(f.screen.title)")
                            if i < fixes.count - 1 { PCRule() }
                        }
                    }
                }
            }
            DemoFinePrint(text: "Átvizsgálva: 2026. december 30. A decemberi fejlesztés egy külön ágon vár, az appba nem került be.")
        }
        .sheet(isPresented: $verdictsOpen) { DemoVerdictsSheet(open: { s in verdictsOpen = false; open(s, nil) }).pcSheetStyle([.large]) }
    }

    private var lead: some View {
        PCSceneCard(hue: .recovery, scene: "beszelget", object: "pc-obj-reggel", fallback: "sparkles", height: 190) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Atlas Intelligencia").font(PCFont.display(28)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Tizenegy képesség, mindegyik több állapotban.").font(PCFont.body).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var counts: [(DemoVerdict, Int)] {
        [DemoVerdict.valid, .rework, .superseded].map { v in (v, DemoScreen.allCases.filter { $0.verdict == v }.count) }
    }

    private var audit: some View {
        Button { verdictsOpen = true } label: {
            PCTile {
                VStack(alignment: .leading, spacing: 16) {
                    DemoCardHead(symbol: "checklist", title: "Érvényesek még?", status: "Átvizsgálva a mai appal", hue: .recovery)
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(counts, id: \.0.label) { v, n in
                            VStack(alignment: .leading, spacing: 6) {
                                Text("\(n)").font(PCFont.number(34)).foregroundStyle(v.hue.text)
                                Text(v.label).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    Text("Egyik sem került be az appba. Azóta Claude-ra állt át az AI, megújult a memória és a kinézet, ezért a legtöbbet igazítani kell.")
                        .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityHint("Megnyitja az átvizsgálás részleteit")
    }
}

/// A coloured dot for a verdict on a shelf row (the word is in the row's spoken hint and on the page).
struct DemoVerdictDot: View {
    let verdict: DemoVerdict
    var body: some View {
        Text(verdict.label).font(PCFont.label).foregroundStyle(verdict.hue.text)
            .lineLimit(1).fixedSize()
            .accessibilityHidden(true)
    }
}

/// The audit, all eleven at once: grouped by verdict.
struct DemoVerdictsSheet: View {
    let open: (DemoScreen) -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        PCSheetPage("Érvényesek még?", onClose: { dismiss() }) {
            VStack(alignment: .leading, spacing: PC.groupGap) {
                Text("A decemberi fejlesztés soha nem került be az appba, azóta pedig az app sokat változott: Claude lett az AI, megújult a memória és a felejtés, új lett a kinézet és a Ma oldal. Ez a lista képességenként mondja meg, mi a helyzet ma.")
                    .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                ForEach([DemoVerdict.valid, .superseded, .rework], id: \.label) { v in
                    VStack(alignment: .leading, spacing: PC.gap) {
                        DemoVerdictPill(verdict: v)
                        PCTray {
                            VStack(spacing: 0) {
                                let list = DemoScreen.allCases.filter { $0.verdict == v }
                                ForEach(Array(list.enumerated()), id: \.element) { i, s in
                                    Button { open(s) } label: {
                                        PCShelfRow(symbol: s.symbol, hue: s.hue, title: s.title, line: s.audit, opens: true)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(PCPlain())
                                    if i < list.count - 1 { PCRule() }
                                }
                            }
                        }
                    }
                }
                DemoFinePrint(text: "Javasolt sorrend, ha folytatjuk: egészségvédelem és felfedezések, aztán a többlépéses tervek és a havi-éves visszatekintés, majd a válaszkártyák és az élő felület. A kísérletek a meglévő Kísérletek oldalba, az iker a „Mit tud rólam Atlas” oldalba olvadna.")
            }
        }
    }
}
