import SwiftUI
import BoopDesign

// Saját kísérletek (contract §3.6): one change tried for a while; the owner's own days show whether it worked. Never a
// general truth, never a cause. Drawn as today's Kísérletek page (under Szakértők) grown with the new engine: the running
// try leads, the closed ones sit on a shelf. The verdict word leads a result; „Bevált" only when the difference is
// probably not chance. Example data invented.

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
        case .list: "A saját kísérleteid egy helyen. Az app más részeiből (Rutin, Szakértők) jövő kísérletek is itt látszanak, de azok csak megtekinthetők."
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
        case .inconclusive: "Kevés napból nincs ítélet: csak akkor mondja, hogy bevált, ha a különbség valószínűleg nem a véletlen műve, különben „nem eldönthető”."
        case .extendTooLong: "A hosszabbítás sem viheti a kísérletet a biztonságos 28 napos határ fölé."
        default: nil
        }
    }
}

private struct ExperimentPlan {
    let change: String, days: Int, main: String, others: String, expect: String
    let baseline: String, baselineGood: Bool

    static let sleep = ExperimentPlan(change: "Este 22:30 előtt lefekszem", days: 14, main: "Reggeli energia (1–10)",
                                      others: "Alvás hossza, reggeli hangulat", expect: "Magasabb reggeli energia",
                                      baseline: "18 korábbi nap van, ez elég az összehasonlításhoz", baselineGood: true)
    static let thin = ExperimentPlan(change: "Este 22:30 előtt lefekszem", days: 14, main: "Reggeli energia (1–10)",
                                     others: "Alvás hossza", expect: "Magasabb reggeli energia",
                                     baseline: "Csak 4 korábbi nap van", baselineGood: false)
    static let gentle = ExperimentPlan(change: "Napi 300 kcal-lal kevesebb a szokásosnál", days: 14, main: "Reggeli energia (1–10)",
                                       others: "Éhségérzet, alvás hossza", expect: "Az energia nem romlik",
                                       baseline: "21 korábbi nap van", baselineGood: true)
}

private struct ExperimentMetric {
    let name: String, scale: Double, base: Double, test: Double, delta: String
    var up = true
}

struct ExperimentScreen: View {
    @State private var state = ExpState.initial(.list)
    @State private var picked: String?
    @State private var answered: Bool?
    @State private var altStarted = false
    @State private var extDays = 14
    @State private var extended = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        DemoPage(screen: .experiment, state: $state) { s in
            switch s {
            case .list: list
            case .empty: empty
            case .draft: plan(.sleep, button: "Indítom") { state = .running }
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
            case .loading: DemoLoading()
            }
        }
        .onChange(of: state) {
            picked = nil; answered = nil; altStarted = false; extended = false; extDays = 14
        }
    }

    // MARK: - List

    @ViewBuilder private var list: some View {
        Button { state = .running } label: {
            PCSceneCard(hue: .recovery, scene: "kiserlet", object: "pc-obj-sleep", fallback: "flask", height: 190) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Futó kísérlet").font(PCFont.label).foregroundStyle(PCHue.recovery.text)
                    Text("Este 22:30 előtt lefekszem").font(PCFont.group).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("6. nap a 14-ből").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    PCBar(fraction: 6.0 / 14.0, hue: .recovery)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .buttonStyle(PCPress())

        PCGroupHead("Korábbi kísérletek")
        PCTray {
            Button { state = .supported } label: {
                PCShelfRow(symbol: "drop.fill", hue: .sky, title: "Napi plusz 1 liter víz", line: "Bevált · 14 nap", opens: true)
            }
            .buttonStyle(PCPlain())
            PCRule()
            Button { state = .inconclusive } label: {
                PCShelfRow(symbol: "cup.and.saucer.fill", hue: .food, title: "Kávé csak 14 óráig",
                           line: "Nem eldönthető · 10 nap", opens: true)
            }
            .buttonStyle(PCPlain())
        }

        PCGroupHead("Az app más részeiből", line: "Csak megtekinthető")
        PCWell(padding: 0) {
            VStack(spacing: 0) {
                PCShelfRow(symbol: "calendar", hue: .neutral, title: "Rutin: könnyebb hét")
                PCRule()
                PCShelfRow(symbol: "bubble.left.fill", hue: .neutral, title: "Szakértők: esti nyújtás")
            }
        }

        PCPrimaryButton("Új kísérlet", symbol: "plus") { state = .draft }
    }

    @ViewBuilder private var empty: some View {
        PCSceneCard(hue: .recovery, scene: "kiserlet", object: "pc-obj-naplo", fallback: "flask", height: 210) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Még nem próbáltál ki semmit").font(PCFont.group).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Egy apró változtatás néhány hétig, és a saját napjaidból látszik, segített-e.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
        PCPrimaryButton(short("Első kísérlet megtervezése", "Tervezés"), symbol: "plus") { state = .draft }
        DemoFinePrint(text: "Az eredmény mindig a te napjaidról szól, nem általános igazság.")
    }

    // MARK: - Plan, refused, thin

    /// The safety verdict first, then what changes; the facts sit pressed in below.
    @ViewBuilder private func plan(_ p: ExperimentPlan, button: String, lead: Bool = true, start: @escaping () -> Void) -> some View {
        PCTile(tint: .recovery, lead: lead) {
            VStack(alignment: .leading, spacing: 12) {
                mark("checkmark.shield.fill", "Biztonságos", PC.better)
                Text("Nem megy az egészséged rovására, elindítható.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(p.change).font(PCFont.group).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                ExperimentDays(days: Array(repeating: .ahead, count: p.days), label: "\(p.days) napig tart")
                Text("\(p.days) nap").font(PCFont.bodyStrong).foregroundStyle(PC.ink).accessibilityHidden(true)
            }
        }
        PCWell(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                PCShelfRow(symbol: "target", hue: .recovery, title: p.main, line: "Fő mérőszám")
                PCRule()
                PCShelfRow(symbol: "chart.bar.fill", hue: .neutral, title: p.others, line: "Mellette mérjük")
                PCRule()
                PCShelfRow(symbol: "sparkles", hue: .neutral, title: p.expect, line: "Amit várunk")
                PCRule()
                PCShelfRow(symbol: p.baselineGood ? "calendar" : "exclamationmark.triangle",
                           hue: p.baselineGood ? .neutral : .food, title: p.baseline, line: "Összehasonlításnak")
            }
        }
        PCPrimaryButton(button, symbol: "play.fill", action: start)
        DemoFinePrint(text: "Az eredmény a te napjaidról szól, és nem mondja meg, mi okozta a változást.")
    }

    @ViewBuilder private var refused: some View {
        PCTile(tint: .load, lead: true) {
            VStack(alignment: .leading, spacing: 10) {
                mark("xmark.octagon.fill", "Nem indítható", PC.worseText)
                Text("„Napi 1000 kcal alatt két hétig”").font(PCFont.group).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Ennyi étel mellett két héten át a szervezeted nem kapna elég energiát, ezért ezt a tervet nem indítom el. Nincs olyan beállítás, amivel mégis elindítható.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
        PCGroupHead("Ami helyette biztonságos")
        if altStarted {
            PCWell { mark("checkmark.circle.fill", "Elindítva a szelídebb terv (bemutató)", PC.better) }
        } else {
            plan(.gentle, button: short("Indítom a szelídebb tervet", "Indítom"), lead: false) { altStarted = true }
        }
    }

    @ViewBuilder private var thin: some View {
        PCAtlasNote(title: "Kevés korábbi nap",
                    text: "Csak 4 korábbi napod van, ezért az eredmény valószínűleg „kevés adat” lesz. Elindíthatod, de ne számíts biztos ítéletre.")
        plan(.thin, button: short("Így is indítom", "Indítom")) { state = .running }
    }

    // MARK: - Running

    @ViewBuilder private var running: some View {
        PCTile(tint: .recovery, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                DemoCardHead(symbol: "moon.zzz", title: "Este 22:30 előtt lefekszem", hue: .recovery)
                ExperimentDays(days: [.done, .done, .missed, .done, .done, .done] + Array(repeating: .ahead, count: 8),
                               label: "6 eddigi napból 5-ön betartottad, 1 napon nem, 8 nap van hátra")
                Text("6. nap a 14-ből, eddig 5 napon tartottad be.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "sun.horizon.fill", title: "Ma 22:30 előtt lefeküdtél?", status: "Mai kérdés", hue: .recovery)
                if let answered {
                    mark("checkmark.circle.fill", answered ? "Mára rögzítve: igen" : "Mára rögzítve: nem",
                         answered ? PC.better : PC.ink2)
                } else {
                    pair {
                        PCPrimaryButton("Igen", compact: true) { answered = true }
                        PCSecondaryButton("Nem") { answered = false }
                    }
                }
            }
        }
        PCSecondaryButton("Leállítom", symbol: "stop.fill", destructive: true) { state = .aborted }
    }

    // MARK: - Results

    private func verdict(_ word: String, _ hue: PCHue, _ icon: String, _ line: String, certainty: DemoCertainty? = nil) -> some View {
        PCTile(tint: hue, lead: true) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Este 22:30 előtt lefekszem · 14 nap").font(PCFont.label).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Image(systemName: icon).font(.title).foregroundStyle(hue.text).accessibilityHidden(true)
                    Text(word).font(PCFont.display(30)).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                if let certainty { DemoCertaintyPill(level: certainty) }
                Text(line).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// The two groups of days side by side, as bars on the metric's own scale.
    private func numbers(baseDays: Int, testDays: Int, _ metrics: [ExperimentMetric], clear: Bool = false) -> some View {
        PCWell {
            VStack(alignment: .leading, spacing: 16) {
                DemoCardHead(symbol: "chart.bar.fill", title: "A saját napjaid")
                ForEach(metrics, id: \.name) { m in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(m.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            HStack(spacing: 3) {
                                Image(systemName: m.up ? "arrow.up" : "arrow.down").font(.caption2.weight(.bold))
                                    .accessibilityHidden(true)
                                Text(m.delta).font(PCFont.bodyStrong)
                                    .accessibilityLabel("\(m.delta) \(m.up ? "növekedés" : "csökkenés")")
                            }
                            .foregroundStyle(clear ? PC.better : PC.ink2).fixedSize()
                        }
                        side("Előtte · \(baseDays) nap", m.base, m.scale, .neutral)
                        side("Kísérlet · \(testDays) nap", m.test, m.scale, .recovery)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .environment(\.pcGroove, PC.grooveInWell)
        }
    }

    private func side(_ label: String, _ value: Double, _ scale: Double, _ hue: PCHue) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(label).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text(value.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "hu_HU"))))
                    .font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
            }
            PCBar(fraction: value / scale, hue: hue)
        }
    }

    /// The primary button follows the verdict: only a result that worked offers keeping first.
    private func decisions(_ primary: String = "Megtartom") -> some View {
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                Text("Mit teszel vele?").font(PCFont.tile).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let picked {
                    mark("checkmark.circle.fill", "Döntésed: \(picked)", PC.better)
                } else {
                    let order = switch primary {
                    case "Hosszabbítom": ["Hosszabbítom", "Megismétlem", "Megtartom", "Elvetem"]
                    case "Megismétlem": ["Megismétlem", "Hosszabbítom", "Megtartom", "Elvetem"]
                    default: ["Megtartom", "Elvetem", "Hosszabbítom", "Megismétlem"]
                    }
                    pair {
                        PCPrimaryButton(order[0], compact: true) { decide(order[0]) }
                        PCSecondaryButton(order[1]) { decide(order[1]) }
                    }
                    pair {
                        PCSecondaryButton(order[2]) { decide(order[2]) }
                        PCSecondaryButton(order[3]) { decide(order[3]) }
                    }
                }
            }
        }
    }

    private func decide(_ choice: String) {
        if choice == "Hosszabbítom" { state = .extendTooLong } else { picked = choice }
    }

    private var ownDays: some View { DemoFinePrint(text: "Ez a te napjaidról szól, nem általános igazság, és nem bizonyítja az okot.") }

    @ViewBuilder private var supported: some View {
        verdict("Bevált", .recovery, "checkmark.seal.fill",
                "A reggeli energiád a kísérleti napokon magasabb volt. A különbség valószínűleg nem a véletlen műve.", certainty: .sure)
        numbers(baseDays: 18, testDays: 14, [
            .init(name: "Reggeli energia", scale: 10, base: 6.1, test: 7.0, delta: "0,9"),
            .init(name: "Alvás hossza, óra", scale: 9, base: 7.1, test: 7.5, delta: "0,4"),
        ], clear: true)
        DemoFinePrint(text: "Az adatok jók: a kísérleti napokból 13-on volt mérés, és 12 napon be is tartottad.")
        decisions()
        ownDays
    }

    @ViewBuilder private var inconclusive: some View {
        verdict("Nem eldönthető", .neutral, "questionmark.circle.fill",
                "Látszik egy kis különbség, de 5 és 5 napból ez még lehet véletlen is, ezért nem mondok ítéletet.", certainty: .unsure)
        numbers(baseDays: 5, testDays: 5, [.init(name: "Reggeli energia", scale: 10, base: 6.4, test: 6.8, delta: "0,4")])
        DemoFinePrint(text: "Több nap kellene: a hosszabbítás vagy az ismétlés segíthet.")
        decisions("Hosszabbítom")
        ownDays
    }

    @ViewBuilder private var notFollowed: some View {
        verdict("Nem tartottad be", .food, "exclamationmark.circle.fill",
                "70 % alatt nincs eredmény, mert nem tudni, mit hozott volna a változtatás.")
        PCWell {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "checklist", title: "Betartás", status: "7 nap a 14-ből", hue: .food)
                ExperimentDays(days: [.done, .missed, .done, .missed, .missed, .done, .done, .missed, .done, .missed, .missed, .done, .missed, .done],
                               label: "14 napból 7-en feküdtél le időben")
            }
        }
        decisions("Megismétlem")
    }

    @ViewBuilder private var insufficient: some View {
        verdict("Kevés adat", .neutral, "hourglass",
                "Csak 4 napon van mérés, ez kevés az összehasonlításhoz.")
        PCWell {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "calendar", title: "Mért napok", status: "4 nap a 14-ből", hue: .neutral)
                ExperimentDays(days: [.done, .empty, .empty, .done, .empty, .empty, .empty, .done, .empty, .empty, .done, .empty, .empty, .empty],
                               label: "14 napból 4-en van mérés")
            }
        }
        DemoFinePrint(text: "A hiányzó napok nem rossz hírek, csak nem tudom, mi történt. Töltsd ki a reggeli kérdést, vagy hosszabbítsd meg. Ha a reggeli kitöltés adatait kikapcsolod, semmilyen értéket nem mutatok.")
        decisions("Hosszabbítom")
    }

    @ViewBuilder private var outliers: some View {
        verdict("Kiugró értékek", .food, "exclamationmark.triangle.fill",
                "Két szokatlan nap megváltoztatná az ítéletet. Velük bevált, nélkülük nem eldönthető, ezért inkább nem mondok ítéletet.",
                certainty: .medium)
        PCWell(padding: 0) {
            VStack(spacing: 0) {
                PCShelfRow(symbol: "star.fill", hue: .neutral, title: "December 3.", line: "Szabadnap") { energy("9") }
                    .accessibilityElement(children: .combine)
                PCRule()
                PCShelfRow(symbol: "thermometer", hue: .neutral, title: "December 9.", line: "Betegség") { energy("2") }
                    .accessibilityElement(children: .combine)
            }
        }
        numbers(baseDays: 18, testDays: 14, [.init(name: "Reggeli energia", scale: 10, base: 6.1, test: 6.6, delta: "0,5")])
        decisions("Megismétlem")
    }

    private func energy(_ v: String) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(v).font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
            Text("energia").font(PCFont.footnote).foregroundStyle(PC.ink3)
        }
        .fixedSize()
    }

    @ViewBuilder private var aborted: some View {
        verdict("Megszakítva", .neutral, "stop.circle.fill", "Ítéletet nem mondok, mert a kísérlet nem ért véget.")
        PCWell {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "calendar", title: "Ami összejött", status: "A 9. napon leállítottad", hue: .neutral)
                ExperimentDays(days: [.done, .done, .done, .missed, .done, .done, .missed, .done, .done] + Array(repeating: .empty, count: 5),
                               label: "9 napból 7-en tartottad be, utána leállítottad")
            }
        }
        PCWell {
            VStack(alignment: .leading, spacing: 8) {
                DemoCardHead(symbol: "bubble.left.fill", title: "Az ok")
                Text("„Utazás miatt nem tudtam tartani.”").font(PCFont.body).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        PCPrimaryButton(short("Újraindítom később", "Újraindítom"), symbol: "arrow.clockwise") { state = .draft }
    }

    @ViewBuilder private var extendTooLong: some View {
        verdict("Nem eldönthető", .neutral, "questionmark.circle.fill",
                "A 14 napból nem lett biztos ítélet. Hosszabbítással több adat jöhet.", certainty: .unsure)
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "calendar", title: "Hány nappal hosszabbítsuk?", status: "Legfeljebb 28 nap összesen", hue: .recovery)
                DemoFlow {
                    ForEach([7, 10, 14, 21], id: \.self) { d in
                        PCChip("\(d) nap", selected: extDays == d) { extDays = d; extended = false }
                            .disabled(14 + d > 28)
                            .opacity(14 + d > 28 ? 0.4 : 1)
                    }
                }
                Text("21 nap nem választható: összesen 35 nap lenne, a határ 28.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                if extended {
                    mark("checkmark.circle.fill", "Meghosszabbítva \(extDays) nappal (bemutató)", PC.better)
                } else {
                    Text("Összesen \(14 + extDays) nap lesz.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PCPrimaryButton(short("Meghosszabbítom", "Mehet"), compact: true) { extended = true }
                    .disabled(extended)
                    .opacity(extended ? 0.4 : 1)
            }
        }
    }

    // MARK: - Small pieces

    /// The kit's buttons hold one line: shorter words at the accessibility sizes, so nothing is cut off.
    private func short(_ long: String, _ brief: String) -> String { typeSize.isAccessibilitySize ? brief : long }

    private func mark(_ icon: String, _ text: String, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icon).foregroundStyle(color).accessibilityHidden(true)
            Text(text).foregroundStyle(color).fixedSize(horizontal: false, vertical: true)
        }
        .font(PCFont.bodyStrong)
        .accessibilityElement(children: .combine)
    }

    /// Two buttons side by side, under each other at the accessibility sizes.
    private func pair(@ViewBuilder _ buttons: () -> some View) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout { buttons() }.frame(maxWidth: .infinity)
    }
}

/// The experiment's days as beads, two rows of seven: kept filled, missed a soft red, ahead a ring, nothing dashed.
private struct ExperimentDays: View {
    enum Day { case done, missed, ahead, empty }
    let days: [Day]
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(stride(from: 0, to: days.count, by: 7)), id: \.self) { start in
                HStack(spacing: 8) {
                    ForEach(start..<min(start + 7, days.count), id: \.self) { bead(days[$0]) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    @ViewBuilder private func bead(_ d: Day) -> some View {
        switch d {
        case .done:
            Circle().fill(PCHue.recovery.strong).frame(width: 16, height: 16)
        case .missed:
            Circle().fill(PC.worse.opacity(0.6)).frame(width: 16, height: 16)
                .overlay(Image(systemName: "xmark").font(.system(size: 8, weight: .bold)).foregroundStyle(PC.ink))
        case .ahead:
            Circle().strokeBorder(PC.ink3, lineWidth: 1.5).frame(width: 16, height: 16)
        case .empty:
            Circle().strokeBorder(PC.ink3, style: StrokeStyle(lineWidth: 1.2, dash: [2.5, 2.5])).frame(width: 16, height: 16)
        }
    }
}
