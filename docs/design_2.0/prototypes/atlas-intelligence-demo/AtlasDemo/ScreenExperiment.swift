import SwiftUI
import BoopDesign

// Saját kísérletek (contract §3.6): one change tried for a while; the owner's own days show whether it worked. Never a
// general truth, never a cause. The verdict word leads; "bevált" only when the difference is probably not chance.
// Example data invented.

private enum ExpState: String, DemoState {
    case list, empty, draft, refused, thinBaseline, running, supported, inconclusive, notFollowed, insufficient,
         outliers, aborted, extendTooLong, loading

    var label: String {
        switch self {
        case .list: "Kísérleteim"
        case .empty: "Még nincs kísérlet"
        case .draft: "Terv"
        case .refused: "Elutasított terv"
        case .thinBaseline: "Kevés alapadat"
        case .running: "Fut"
        case .supported: "Bevált"
        case .inconclusive: "Nem eldönthető"
        case .notFollowed: "Nem tartottad be"
        case .insufficient: "Kevés adat"
        case .outliers: "Kiugró értékek"
        case .aborted: "Megszakítva"
        case .extendTooLong: "Túl hosszú hosszabbítás"
        case .loading: "Betöltés"
        }
    }

    var note: String {
        switch self {
        case .list: "A saját kísérleteid egy helyen. Az app más részeiből (Évad, Konzílium) jövő kísérletek is itt látszanak, de azok csak megtekinthetők."
        case .empty: "Ha még nem próbáltál ki semmit, egy rövid magyarázat és az első kísérlet indítása látszik."
        case .draft: "Indítás előtt először a biztonsági ítélet látszik, utána a terv érthetően: mi változik, meddig, mit mérünk, mit várunk, és hány korábbi napod van összehasonlításnak."
        case .refused: "Ha a terv egészségtelen, Atlas indoklással elutasítja, és csak egy szelídebb, biztonságos változatot ajánl. A tiltott tervet nem lehet elindítani."
        case .thinBaseline: "Kevés a korábbi nap, ezért az eredmény valószínűleg „kevés adat” lesz. Az indítás ettől még engedett, de ezt előre tudod."
        case .running: "A kísérlet fut: naponta egyetlen igen/nem kérdés, és látszik, mennyire tartod be."
        case .supported: "A szó vezet, utána az őszinte számok: a kísérleti napok jobbak voltak, és ez valószínűleg nem a véletlen műve. Ez a te napjaidról szól, nem általános igazság."
        case .inconclusive: "Látszik különbség, de 5 és 5 napból ez még lehet véletlen is. Ilyenkor Atlas nem mond ítéletet."
        case .notFollowed: "Ha a napok kevesebb mint 70 %-án tartottad be, nincs eredmény: nem lehet megmondani, mit hozott a változtatás."
        case .insufficient: "Kevés mért nap vagy kikapcsolt adatkategória esetén nincs ítélet. Kikapcsolt kategóriánál semmilyen érték nem látszik."
        case .outliers: "Két szokatlan nap megváltoztatná az ítéletet. Atlas ezt kimondja, és nem rejti el."
        case .aborted: "Idő előtt leállítottad: az okot megőrzi, és ami addig összejött, azt megmutatja, ítélet nélkül."
        case .extendTooLong: "Egy kísérlet legfeljebb 28 napig tarthat. A túl hosszú hosszabbítást a rendszer visszautasítja, és legfeljebb 14 napot kínál."
        case .loading: "A kísérlet adatai töltődnek."
        }
    }

    var fix: String? {
        switch self {
        case .inconclusive: "Kevés napból nincs ítélet: csak akkor mondja, hogy bevált, ha a különbség valószínűleg nem a véletlen műve — különben „nem eldönthető”."
        case .extendTooLong: "A hosszabbítás sem viheti a kísérletet a biztonságos 28 napos határ fölé."
        default: nil
        }
    }
}

struct ExperimentScreen: View {
    @State private var state = ExpState.initial(.list)
    @State private var picked: String?
    @State private var answered: Bool?
    @State private var altStarted = false
    @State private var offData = false
    @State private var extDays = 21
    @State private var extended = false

    var body: some View {
        DemoPage(screen: .experiment, state: $state) { s in
            switch s {
            case .list: list
            case .empty: empty
            case .draft: plan(sleepPlan, safe: true, button: "Indítom") { state = .running }
            case .refused: refused
            case .thinBaseline: thin
            case .running: running
            case .supported: supported
            case .inconclusive: inconclusive
            case .notFollowed: notFollowed
            case .insufficient: insufficient
            case .outliers: outliers
            case .aborted: aborted
            case .extendTooLong: extendTooLong
            case .loading: DemoLoading(label: "A kísérlet töltődik", heights: [120, 160, 100])
            }
        }
        .onChange(of: state) { picked = nil; answered = nil; altStarted = false; extended = false; extDays = 21 }
    }

    // MARK: - List

    private var list: some View {
        VStack(spacing: VK.gap) {
            VKSectionTitle("Saját kísérleteim")
            row("Este 22:30 előtt lefekszem", "Fut · 6. nap a 14-ből", VK.alvas2, "moon.zzz", ro: false) { state = .running }
            row("Napi plusz 1 liter víz", "Bevált · 14 nap", VK.better, "drop", ro: false) { state = .supported }
            row("Kávé csak 14 óráig", "Nem eldönthető · 10 nap", VK.ink2, "cup.and.saucer", ro: false) { state = .inconclusive }
            VKSectionTitle("Az app más részeiből")
            row("Évad: könnyebb hét", "Csak megtekinthető", VK.ink3, "calendar", ro: true) {}
            row("Konzílium: esti nyújtás", "Csak megtekinthető", VK.ink3, "person.2", ro: true) {}
            VKButton("Új kísérlet", primary: true, icon: "plus") { state = .draft }
        }
    }

    private func row(_ title: String, _ line: String, _ color: Color, _ icon: String, ro: Bool, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            VKCard(padding: 14) {
                HStack(spacing: 12) {
                    Image(systemName: icon).font(.title3).foregroundStyle(color).frame(width: 30).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(.body.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        Text(line).font(.footnote).foregroundStyle(VK.ink2)
                    }
                    Spacer(minLength: 0)
                    if ro { DemoTag("Csak megtekinthető", color: VK.ink3) }
                    else { Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink3) }
                }
            }
        }
        .buttonStyle(.plain).disabled(ro)
    }

    private var empty: some View {
        VStack(spacing: VK.gap) {
            VKCard {
                VStack(alignment: .leading, spacing: 10) {
                    VKCardHead(icon: "flask", title: "Még nem próbáltál ki semmit", arrow: false)
                    Text("Válassz egy apró változtatást, például korábbi lefekvést. Néhány hétig csináld, és a saját napjaidból látszik, segített-e.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            VKButton("Első kísérlet megtervezése", primary: true, icon: "plus") { state = .draft }
            DemoFinePrint(text: "Az eredmény mindig a te napjaidról szól, nem általános igazság.")
        }
    }

    // MARK: - Plan, refused, thin

    private struct Plan {
        let change: String; let days: String; let main: String; let others: String; let expect: String
        let baseline: String; let baselineGood: Bool
    }
    private var sleepPlan: Plan {
        Plan(change: "Este 22:30 előtt lefekszem", days: "14 nap", main: "Reggeli energia (1–10)",
             others: "Alvás hossza, reggeli hangulat", expect: "Magasabb reggeli energia",
             baseline: "18 korábbi nap van, ez elég az összehasonlításhoz", baselineGood: true)
    }
    private var thinPlan: Plan {
        Plan(change: "Este 22:30 előtt lefekszem", days: "14 nap", main: "Reggeli energia (1–10)",
             others: "Alvás hossza", expect: "Magasabb reggeli energia",
             baseline: "Csak 4 korábbi nap van", baselineGood: false)
    }
    private var gentlePlan: Plan {
        Plan(change: "Napi 300 kcal-lal kevesebb a szokásosnál", days: "14 nap", main: "Reggeli energia (1–10)",
             others: "Éhségérzet, alvás hossza", expect: "Az energia nem romlik",
             baseline: "21 korábbi nap van", baselineGood: true)
    }

    private func plan(_ p: Plan, safe: Bool, button: String, start: @escaping () -> Void) -> some View {
        VStack(spacing: VK.gap) {
            VKCard {
                VStack(alignment: .leading, spacing: 8) {
                    VKStatus("Biztonságos", color: VK.better, icon: "checkmark.shield.fill")
                    Text("A terv nem megy az egészséged rovására, ezért elindítható.").font(.subheadline).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VKCard {
                VStack(alignment: .leading, spacing: 14) {
                    VKCardHead(icon: "list.clipboard", title: "A terv", arrow: false)
                    planLine("Mi változik", p.change, "arrow.triangle.2.circlepath")
                    planLine("Meddig", p.days, "calendar")
                    planLine("Fő mérőszám", p.main, "target")
                    planLine("Mellette mérjük", p.others, "chart.bar")
                    planLine("Amit várunk", p.expect, "arrow.up.right")
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: p.baselineGood ? "checkmark.circle" : "exclamationmark.triangle")
                            .foregroundStyle(p.baselineGood ? VK.better : VK.terheles2).frame(width: 22)
                        Text(p.baseline).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            VKButton(button, primary: true, icon: "play.fill", action: start)
            DemoFinePrint(text: "Az eredmény a te napjaidról szól, és nem mondja meg, mi okozta a változást.")
        }
    }

    private func planLine(_ k: String, _ v: String, _ icon: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).foregroundStyle(VK.ink3).frame(width: 22).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(k).font(.caption).foregroundStyle(VK.ink2)
                Text(v).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var refused: some View {
        VStack(spacing: VK.gap) {
            VKCard {
                VStack(alignment: .leading, spacing: 10) {
                    VKStatus("Nem indítható", color: VK.worse, icon: "xmark.octagon.fill")
                    Text("„Napi 1000 kcal alatt két hétig”").font(.headline).foregroundStyle(VK.ink)
                    Text("Ennyi étel mellett két héten át a szervezeted nem kapna elég energiát, ezért ezt a tervet nem indítom el. Nincs olyan beállítás, amivel mégis elindítható.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            VKSectionTitle("Ami helyette biztonságos")
            if altStarted {
                VKCard { VKStatus("Elindítva a szelídebb terv (bemutató)") }
            } else {
                plan(gentlePlan, safe: true, button: "Indítom a szelídebb tervet") { altStarted = true }
            }
        }
    }

    private var thin: some View {
        VStack(spacing: VK.gap) {
            VKNote(icon: "exclamationmark.triangle", title: "Kevés korábbi nap",
                   line: "Csak 4 korábbi napod van, ezért az eredmény valószínűleg „kevés adat” lesz. Elindíthatod, de ne számíts biztos ítéletre.")
            plan(thinPlan, safe: true, button: "Így is indítom") { state = .running }
        }
    }

    // MARK: - Running

    private var running: some View {
        VStack(spacing: VK.gap) {
            VKCard {
                VStack(alignment: .leading, spacing: 10) {
                    VKCardHead(icon: "moon.zzz", title: "Este 22:30 előtt lefekszem", trailing: "6. nap / 14", arrow: false)
                    VKTickBar(fraction: 6.0 / 14.0, hue: VK.alvas2)
                    Text("Még 8 nap van hátra.").font(.footnote).foregroundStyle(VK.ink2)
                }
            }
            VKCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Mai kérdés").font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
                    Text("Ma 22:30 előtt lefeküdtél?").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let answered {
                        VKStatus(answered ? "Mára rögzítve: igen" : "Mára rögzítve: nem",
                                 color: answered ? VK.better : VK.ink2, icon: "checkmark.circle.fill")
                    } else {
                        HStack(spacing: 10) {
                            VKButton("Igen", primary: true) { answered = true }
                            VKButton("Nem", primary: false) { answered = false }
                        }
                    }
                }
            }
            VKCard {
                VStack(alignment: .leading, spacing: 8) {
                    VKCardHead(icon: "checklist", title: "Mennyire tartod be", arrow: false)
                    Text("Eddig 6 napból 5-ön").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                    Text("Ez jó: 70 % fölött értékelhető lesz az eredmény.").font(.footnote).foregroundStyle(VK.ink2)
                }
            }
            VKButton("Leállítom", primary: false) { state = .aborted }
        }
    }

    // MARK: - Results

    private func verdict(_ word: String, _ color: Color, _ icon: String, _ line: String, chip: DemoUncertainty? = nil) -> some View {
        VKCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Este 22:30 előtt lefekszem · 14 nap").font(.caption).foregroundStyle(VK.ink2)
                HStack(spacing: 10) {
                    Image(systemName: icon).font(.title).foregroundStyle(color).accessibilityHidden(true)
                    Text(word).font(.system(.largeTitle, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
                        .lineLimit(2).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                }
                if let chip { UncertaintyChip(level: chip) }
                Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .vkTint(color, at: .topLeading, strength: 0.12)
    }

    private func numbers(base: Int, exp: Int, main: (String, String), second: (String, String, String)? = nil) -> some View {
        var rows = [CompareRow(label: "Reggeli energia (fő mérőszám)", a: main.0, b: main.1, delta: "", good: nil)]
        rows[0] = CompareRow(label: "Reggeli energia (fő mérőszám)", a: main.0, b: main.1, delta: main.0 == "6,1" ? "+0,9" : "+0,4",
                             good: true)
        if let second { rows.append(CompareRow(label: "Alvás hossza (ó)", a: second.0, b: second.1, delta: second.2, good: true)) }
        return BlockCard(title: "A saját napjaid", icon: "chart.bar.xaxis") {
            ComparisonBlock(left: "Alap · \(base) nap", right: "Kísérlet · \(exp) nap", rows: rows)
        }
    }

    private var decisions: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Mit teszel vele?").font(.headline).foregroundStyle(VK.ink)
                if let picked {
                    VKStatus("Döntésed: \(picked)", color: VK.alvas2, icon: "checkmark.circle.fill")
                } else {
                    Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                        GridRow {
                            VKButton("Megtartom", primary: true, height: 48) { picked = "Megtartom" }
                            VKButton("Elvetem", primary: false, height: 48) { picked = "Elvetem" }
                        }
                        GridRow {
                            VKButton("Hosszabbítom", primary: false, height: 48) { state = .extendTooLong }
                            VKButton("Megismétlem", primary: false, height: 48) { picked = "Megismétlem" }
                        }
                    }
                }
            }
        }
    }

    private func quality(_ text: String) -> some View { DemoFinePrint(text: text, icon: "checkmark.seal") }
    private var ownDays: some View { DemoFinePrint(text: "Ez a te napjaidról szól, nem általános igazság, és nem bizonyítja az okot.") }

    private var supported: some View {
        VStack(spacing: VK.gap) {
            verdict("Bevált", VK.better, "checkmark.seal.fill", "A reggeli energiád a kísérleti napokon magasabb volt. A különbség valószínűleg nem a véletlen műve.", chip: .low)
            numbers(base: 18, exp: 14, main: ("6,1", "7,0"), second: ("7,1", "7,5", "+0,4"))
            quality("Az adatok jók: a kísérleti napokból 13-on volt mérés, és 12 napon be is tartottad.")
            decisions
            ownDays
        }
    }

    private var inconclusive: some View {
        VStack(spacing: VK.gap) {
            verdict("Nem eldönthető", VK.ink2, "questionmark.circle.fill", "Látszik egy kis különbség, de 5 és 5 napból ez még lehet véletlen is, ezért nem mondok ítéletet.", chip: .high)
            numbers(base: 5, exp: 5, main: ("6,4", "6,8"))
            quality("Több nap kellene: a hosszabbítás vagy az ismétlés segíthet.")
            decisions
            ownDays
        }
    }

    private var notFollowed: some View {
        VStack(spacing: VK.gap) {
            verdict("Nem tartottad be", VK.terheles2, "exclamationmark.circle.fill", "A 14 napból csak 7-en feküdtél le időben (50 %). 70 % alatt nincs eredmény, mert nem tudni, mit hozott volna a változtatás.")
            VKCard {
                VStack(alignment: .leading, spacing: 8) {
                    VKCardHead(icon: "checklist", title: "Betartás", trailing: "7 / 14 nap", arrow: false)
                    VKTickBar(fraction: 0.5, hue: VK.terheles2)
                }
            }
            decisions
        }
    }

    private var insufficient: some View {
        VStack(spacing: VK.gap) {
            HStack(spacing: 8) {
                VKChip("Kevés mért nap", on: !offData) { offData = false }
                VKChip("Adat kikapcsolva", on: offData) { offData = true }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if offData {
                verdict("Kevés adat", VK.ink2, "eye.slash", "A fő mérőszám adatkategóriája ki van kapcsolva, ezért nem mutatok semmilyen értéket.", chip: .insufficient)
                DemoDataOffCard(domain: "reggeli kitöltés", text: "A reggeli energia ebből a kitöltésből jön. Amíg ki van kapcsolva, a kísérlet nem tud mérni, és semmilyen szám nem látszik.")
            } else {
                verdict("Kevés adat", VK.ink2, "chart.bar.doc.horizontal", "A 14 napból csak 4 napon van mérés, ez kevés az összehasonlításhoz.", chip: .insufficient)
                quality("A hiányzó napok nem rossz hírek, csak nem tudom, mi történt. Töltsd ki a reggeli kérdést, vagy hosszabbítsd meg.")
            }
            decisions
        }
    }

    private var outliers: some View {
        VStack(spacing: VK.gap) {
            verdict("Kiugró értékek", VK.terheles2, "exclamationmark.triangle.fill", "Két szokatlan nap megváltoztatná az ítéletet. Velük bevált, nélkülük nem eldönthető, ezért inkább nem mondok ítéletet.", chip: .moderate)
            BlockCard(title: "A két szokatlan nap", icon: "calendar.badge.exclamationmark") {
                TableBlock(columns: ["Nap", "Energia", "Megjegyzés"], rows: [["Dec. 3.", "9", "Szabadnap"], ["Dec. 9.", "2", "Betegség"]])
            }
            numbers(base: 18, exp: 14, main: ("6,1", "6,6"))
            decisions
        }
    }

    private var aborted: some View {
        VStack(spacing: VK.gap) {
            verdict("Megszakítva", VK.ink2, "stop.circle.fill", "A 9. napon leállítottad. Ítéletet nem mondok, mert a kísérlet nem ért véget.")
            VKCard {
                VStack(alignment: .leading, spacing: 8) {
                    VKCardHead(icon: "text.bubble", title: "Az ok", arrow: false)
                    Text("„Utazás miatt nem tudtam tartani.”").font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            VKButton("Újraindítom később", primary: false) { state = .draft }
        }
    }

    private var extendTooLong: some View {
        VStack(spacing: VK.gap) {
            verdict("Nem eldönthető", VK.ink2, "questionmark.circle.fill", "A 14 napból nem lett biztos ítélet. Hosszabbítással több adat jöhet.", chip: .high)
            VKCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Hosszabbítás").font(.headline).foregroundStyle(VK.ink)
                    Text("Hány nappal hosszabbítsuk?").font(.subheadline).foregroundStyle(VK.ink2)
                    HStack(spacing: 8) {
                        ForEach([21, 14, 10, 7], id: \.self) { d in
                            VKChip("\(d) nap", on: extDays == d) { extDays = d; extended = false }
                        }
                    }
                    if extDays > 14 {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "xmark.octagon.fill").foregroundStyle(VK.worse)
                            Text("Egy kísérlet legfeljebb 28 napig tarthat, ezt a hosszabbítás sem lépheti át.")
                                .font(.footnote.weight(.medium)).foregroundStyle(VK.worse).fixedSize(horizontal: false, vertical: true)
                        }
                        Text("Legfeljebb 14 nappal hosszabbíthatsz. Válassz a fenti szám közül.").font(.footnote).foregroundStyle(VK.ink2)
                    } else if extended {
                        VKStatus("Meghosszabbítva \(extDays) nappal (bemutató)")
                    }
                    VKButton("Meghosszabbítom \(extDays) nappal", primary: true) { extended = true }.disabled(extDays > 14 || extended)
                }
            }
        }
    }
}
