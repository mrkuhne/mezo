import SwiftUI
import BoopDesign

// Digitális iker (contract §3.4): what Atlas knows and assumes about the owner, from where, and the owner decides.
// Not a simulation, not a forecast. Example data invented.

private enum TwinState: String, DemoState {
    case overview, hypothesis, measured, retired, dataUse, withheld, empty, offline, loading

    var label: String {
        switch self {
        case .overview: "Áttekintés"
        case .hypothesis: "Feltevés részletei"
        case .measured: "Mért adat"
        case .retired: "Visszavont"
        case .dataUse: "Adathasználat"
        case .withheld: "Kikapcsolt terület"
        case .empty: "Új felhasználó"
        case .offline: "Nincs net"
        case .loading: "Betöltés"
        }
    }

    var note: String {
        switch self {
        case .overview: "Nyolc csoportban látod, mit tud az Atlas rólad. Minden sornál ott van, honnan tudja, mennyire biztos, és rányomva a részletek is megnyílnak."
        case .hypothesis: "A feltevés nincs bizonyítva: az Atlas csak gyanítja. Itt látod, mire épül, mi használja, és te döntöd el, igaz-e."
        case .measured: "A mért adat a telefonodból vagy az órádról jön, ezért nem szerkeszthető és nem is törölhető innen: nem vélemény, hanem mérés."
        case .retired: "Amit visszavontál vagy elutasítottál, az Atlas többé nem használja, de megőrzi az okát, hogy ne hozza elő újra."
        case .dataUse: "Itt kapcsolod ki, melyik adatot használhatja az Atlas, és látod, mire használja. Az átállítás azonnal érvényes."
        case .withheld: "Az alvás ki van kapcsolva: az alvást tartalmazó sorok nem látszanak és meg sem nyithatók. Az Atlas ezt kimondja, nem hallgatja el."
        case .empty: "Új felhasználónál még semmi nincs: az Atlas nem mutat kitalált példákat, hanem elmondja, miből tanul, és hívja a naplózásra."
        case .offline: "Nincs net: az utolsó mentett lista látszik, de a módosítás most nem érhető el, hogy ne vesszen el semmi."
        case .loading: "Amíg a lista töltődik, helyőrzők látszanak, nem üres képernyő."
        }
    }

    var fix: String? {
        self == .withheld
            ? "A kikapcsolt adat sehol nem szivárog át — sem az ikerben, sem a kísérletekben, felfedezésekben, a kezdőlapon vagy a visszatekintésben."
            : nil
    }
}

private enum TwinCat: String, CaseIterable {
    case said, measured, taste, computed, assumption, observation, confirmed, retired
    var label: String {
        switch self {
        case .said: "Amit mondtál"
        case .measured: "Mért"
        case .taste: "Ízlés"
        case .computed: "Számolt"
        case .assumption: "Feltevés"
        case .observation: "Megfigyelés"
        case .confirmed: "Megerősített"
        case .retired: "Visszavont"
        }
    }
}

private struct TNode: Identifiable {
    let id: String
    let label: String
    let cat: TwinCat
    let source: String
    let confirmation: String
    let cert: DemoUncertainty
    var sleep = false
    var actions: [String] = []
    var evidence: [String] = []
    var usedBy: [String] = []
    var history: [String] = []
    var readOnlyNote: String? = nil
    var reason: String? = nil
}

private let allActions = ["Megerősítem", "Javítom", "Elutasítom", "Törlöm"]

private let nodes: [TNode] = [
    TNode(id: "said", label: "Hetente háromszor edzek.", cat: .said, source: "Te mondtad · 2026. nov. 3.",
          confirmation: "Megerősítetted", cert: .low, actions: ["Javítom", "Törlöm"],
          evidence: ["A saját szavaid egy beszélgetésből"], usedBy: ["Felfedezések", "Visszatekintés", "Heti terv"],
          history: ["2026. nov. 3. · Te mondtad", "2026. nov. 3. · Megerősítetted"]),
    TNode(id: "m", label: "Nyugalmi pulzus: 54–58 /perc sáv", cat: .measured, source: "Apple Health mérés",
          confirmation: "Mért adat", cert: .low,
          evidence: ["Az órád 38 napi mérése", "Az utolsó mérés: ma reggel"], usedBy: ["Felfedezések", "Kísérletek", "Kezdőlap"],
          history: ["Naponta frissül", "A sávot az utolsó 38 napból számoltuk"],
          readOnlyNote: "Mért adat: csak olvasható. Ha nem akarod, hogy az Atlas használja, kapcsold ki a Test adatot az Adathasználatnál."),
    TNode(id: "taste", label: "Szereted a reggeli edzést.", cat: .taste, source: "Megfigyelés a naplódból",
          confirmation: "Nincs megerősítve", cert: .moderate, actions: allActions,
          evidence: ["9 edzés közül 7 reggel volt", "Reggeli edzés után jobb a kedved a naplód szerint"],
          usedBy: ["Heti terv", "Visszatekintés"], history: ["2026. nov. 18. · Először feljegyezte az Atlas"]),
    TNode(id: "calc", label: "Átlagos alvásod 7 óra 20 perc.", cat: .computed, source: "Számolt a naplódból",
          confirmation: "Számolt érték", cert: .low, sleep: true, actions: ["Javítom", "Törlöm"],
          evidence: ["Az elmúlt 30 nap éjszakái", "26 napról van adat"], usedBy: ["Visszatekintés", "Kezdőlap"],
          history: ["Hetente újraszámolja az Atlas"]),
    TNode(id: "hyp", label: "Az edzés utáni napokon jellemzően fáradtabb vagy.", cat: .assumption, source: "Az Atlas feltevése",
          confirmation: "Nincs megerősítve", cert: .high, actions: allActions,
          evidence: ["4 edzés utáni nap, amikor alacsonyabb energiát jelöltél", "Csak 11 napról van adat"],
          usedBy: ["Felfedezések", "Visszatekintés"],
          history: ["2026. dec. 1. · Az Atlas felvetette", "Még nem erősítetted meg és nem is utasítottad el"]),
    TNode(id: "obs", label: "Pihenőnapokon hamarabb fekszel le.", cat: .observation, source: "Megfigyelés a naplódból",
          confirmation: "Nincs megerősítve", cert: .moderate, sleep: true, actions: allActions,
          evidence: ["A pihenőnapokon átlag 35 perccel korábban", "21 nap alapján"],
          usedBy: ["Felfedezések"], history: ["2026. nov. 27. · Először feljegyezte az Atlas"]),
    TNode(id: "conf", label: "Ha többet alszol, másnap energikusabb vagy.", cat: .confirmed, source: "Felfedezés, te megerősítetted",
          confirmation: "Megerősítetted", cert: .low, sleep: true, actions: ["Javítom", "Törlöm"],
          evidence: ["A felfedezés 34 nap alapján", "Te hasznosnak jelölted · 2026. dec. 4."],
          usedBy: ["Felfedezések", "Visszatekintés", "Kísérletek"],
          history: ["2026. dec. 2. · Felfedezésként megjelent", "2026. dec. 4. · Hasznosnak jelölted"]),
    TNode(id: "ret", label: "Kávé után rosszabbul alszol.", cat: .retired, source: "Az Atlas feltevése volt",
          confirmation: "Visszavonva", cert: .insufficient, sleep: true,
          evidence: ["Csak 9 nap adat volt hozzá"], usedBy: ["Semmi: az Atlas már nem használja"],
          history: ["2026. nov. 12. · Az Atlas felvetette", "2026. nov. 20. · Elutasítottad"], reason: "Elutasítottad · 2026. nov. 20."),
    TNode(id: "exp", label: "Kísérlet: esti képernyőmentes óra", cat: .assumption, source: "Saját kísérleted",
          confirmation: "Folyamatban", cert: .moderate,
          evidence: ["A kísérlet 6. napja a 14-ből"], usedBy: ["Kísérletek"], history: ["2026. dec. 7. · Elindítottad"],
          readOnlyNote: "A kísérlet oldalán módosítható."),
]

private let switchRows: [(String, String)] = [
    ("Alvás", "Visszatekintés, Felfedezések, Kezdőlap"),
    ("Regeneráció", "Kezdőlap, Heti terv"),
    ("Edzés", "Heti terv, Visszatekintés, Kísérletek"),
    ("Étkezés", "Napi áttekintés, Felfedezések"),
    ("Test", "Felfedezések, Kísérletek"),
    ("Hangulat", "Felfedezések, Visszatekintés"),
    ("Szokások", "Rutinok, Visszatekintés"),
    ("Napló", "Beszélgetések, Visszatekintés"),
    ("Emlékek", "Beszélgetések, Felfedezések"),
    ("Emberek", "Beszélgetések"),
    ("Dokumentumok", "Beszélgetések, Kísérletek"),
]

struct TwinScreen: View {
    @State private var state = TwinState.initial(.overview)
    @State private var selected: String?
    @State private var toast: String?
    @State private var on: [String: Bool] = Dictionary(uniqueKeysWithValues: switchRows.map { ($0.0, true) })

    private var sleepOff: Bool { on["Alvás"] == false }

    var body: some View {
        DemoPage(screen: .twin, state: $state) { s in
            DemoFinePrint(text: "Ez nem szimuláció és nem előrejelzés: azt látod, amit az Atlas eddig tud vagy feltételez rólad.")
            content(s)
        }
        .vkToast($toast)
        .onChange(of: state) { old, new in
            selected = nil
            if new == .withheld { on["Alvás"] = false }
            else if old == .withheld && new != .dataUse { on["Alvás"] = true }
        }
    }

    @ViewBuilder private func content(_ s: TwinState) -> some View {
        switch s {
        case .loading:
            DemoLoading(label: "Az iker töltődik", heights: [120, 90, 90, 90])
        case .empty:
            summaryCard(counts: Dictionary(uniqueKeysWithValues: TwinCat.allCases.map { ($0, 0) }), hidden: [])
            emptyCard
        case .dataUse:
            switchesCard(disabled: false)
        case .offline:
            DemoOfflineLine(text: "Nincs internet · az utolsó mentett lista látszik")
            listBlock(s)
            switchesCard(disabled: true, limit: 3)
        default:
            listBlock(s)
        }
    }

    // MARK: list and summary

    private var visible: [TNode] { nodes.filter { !(sleepOff && $0.sleep) } }

    private func hiddenCats() -> Set<TwinCat> {
        guard sleepOff else { return [] }
        return Set(nodes.filter(\.sleep).map(\.cat))
    }

    @ViewBuilder private func listBlock(_ s: TwinState) -> some View {
        let hidden = hiddenCats()
        let counts = Dictionary(uniqueKeysWithValues: TwinCat.allCases.map { c in (c, visible.filter { $0.cat == c }.count) })
        summaryCard(counts: counts, hidden: hidden)
        if !hidden.isEmpty {
            VKCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: "eye.slash").font(.headline).foregroundStyle(VK.ink2)
                        Text("Kikapcsolva: alvás").font(.headline).foregroundStyle(VK.ink)
                    }
                    Text("Az alvás ki van kapcsolva, ezért ezeket nem mutatom: \(hidden.map(\.label).sorted().joined(separator: ", ")).")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    VKButton("Az adathasználati kapcsolókhoz", primary: false, icon: "slider.horizontal.3", height: 44) { state = .dataUse }.vkHug()
                }
            }
        }
        VKCard(padding: 6) {
            VStack(spacing: 0) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { i, n in
                    if i > 0 { Divider().overlay(VK.hairline).padding(.horizontal, 12) }
                    nodeRow(n, s)
                }
            }
        }
        if let n = current(s) { detail(n, s) }
    }

    private func current(_ s: TwinState) -> TNode? {
        let id: String? = selected ?? [TwinState.hypothesis: "hyp", .measured: "m", .retired: "ret", .offline: "said"][s]
        return visible.first { $0.id == id }
    }

    private func summaryCard(counts: [TwinCat: Int], hidden: Set<TwinCat>) -> some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                VKCardHead(icon: "person.crop.circle.badge.questionmark", title: "Amit az Atlas tud", arrow: false)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(TwinCat.allCases, id: \.self) { c in
                        HStack(spacing: 8) {
                            Text(hidden.contains(c) ? "–" : "\(counts[c] ?? 0)")
                                .font(.system(.title3, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                            Text(c.label).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background { RoundedRectangle(cornerRadius: 14).fill(VK.track) }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private func nodeRow(_ n: TNode, _ s: TwinState) -> some View {
        Button { selected = n.id } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(n.cat.label).font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
                Text(n.label).font(.subheadline.weight(.semibold)).foregroundStyle(n.cat == .retired ? VK.ink2 : VK.ink)
                    .strikethrough(n.cat == .retired).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(n.source).font(.footnote).foregroundStyle(VK.ink2)
                HStack(spacing: 8) {
                    DemoTag(n.confirmation, color: n.confirmation == "Nincs megerősítve" ? VK.ink2 : VK.regen2)
                    UncertaintyChip(level: n.cert)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background {
                if current(s)?.id == n.id { RoundedRectangle(cornerRadius: 16).fill(VK.track) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja a részleteket")
    }

    // MARK: detail

    private func detail(_ n: TNode, _ s: TwinState) -> some View {
        let offline = s == .offline
        return VKCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    Text(n.label).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Button { selected = nil; if s != .overview { state = .overview } } label: {
                        Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(VK.ink3).frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain).accessibilityLabel("Részletek bezárása").padding(.trailing, -10).padding(.top, -10)
                }
                HStack(spacing: 8) {
                    DemoTag(n.cat.label, color: VK.ink2)
                    DemoTag(n.confirmation, color: n.confirmation == "Nincs megerősítve" ? VK.ink2 : VK.regen2)
                    UncertaintyChip(level: n.cert)
                }
                Text(n.source).font(.subheadline).foregroundStyle(VK.ink2)
                if let reason = n.reason {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.uturn.backward.circle").foregroundStyle(VK.ink2)
                        Text("Visszavonás oka: \(reason)").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                    }
                }
                listSection("Ezekre épül", n.evidence)
                listSection("Ezek használják:", n.usedBy)
                listSection("Előzmények", n.history)
                if let note = n.readOnlyNote {
                    DemoFinePrint(text: note, icon: "lock")
                } else if n.actions.isEmpty {
                    DemoFinePrint(text: "Visszavont elem: az Atlas már nem használja, ezért nincs rajta teendő.", icon: "lock")
                } else {
                    if offline { DemoFinePrint(text: "Nincs net, ezért a módosítás most nem érhető el.", icon: "wifi.slash") }
                    actionButtons(n, disabled: offline)
                }
            }
        }
    }

    private func listSection(_ title: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
            ForEach(items, id: \.self) { t in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Circle().fill(VK.ink3).frame(width: 5, height: 5)
                    Text(t).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func actionButtons(_ n: TNode, disabled: Bool) -> some View {
        let done: [String: String] = [
            "Megerősítem": "Megerősítetted. Az Atlas innentől biztosabbnak veszi.",
            "Javítom": "Rendben, a javítást átvettem.",
            "Elutasítom": "Elutasítottad. Az Atlas többé nem használja.",
            "Törlöm": "Törölve. Az Atlas elfelejtette.",
        ]
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            ForEach(n.actions, id: \.self) { a in
                VKButton(a, style: a == "Törlöm" ? .destructive : .secondary, height: 46) { toast = done[a] }
            }
        }
        .disabled(disabled)
    }

    // MARK: switches and empty

    private func switchesCard(disabled: Bool, limit: Int = 11) -> some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                VKCardHead(icon: "slider.horizontal.3", title: "Adathasználat", arrow: false)
                if disabled { DemoFinePrint(text: "Nincs net, ezért a kapcsolók most nem állíthatók.", icon: "wifi.slash") }
                ForEach(Array(switchRows.prefix(limit)), id: \.0) { name, uses in
                    Toggle(isOn: Binding(get: { on[name] ?? true }, set: { on[name] = $0 })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                            Text("Ezt használja: \(uses)").font(.caption).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .disabled(disabled)
                }
                if !disabled, sleepOff {
                    DemoFinePrint(text: "Az alvás ki van kapcsolva: az Atlas sehol nem használja, az iker sem mutatja.", icon: "eye.slash")
                }
            }
        }
    }

    private var emptyCard: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                VKCardHead(icon: "sparkles", title: "Még nem tudok rólad semmit", arrow: false)
                Text("Az Atlas ezekből tanul rólad:").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                listSection("", ["amit magad mondasz neki", "a naplóidból és kitöltéseidből", "az órád és a telefonod méréseiből"])
                Text("Amit megtanul, az itt jelenik meg, és te döntesz róla. Kezdd egy napi bejegyzéssel.")
                    .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                VKButton("Naplózok valamit", primary: true, icon: "square.and.pencil", height: 46) {
                    toast = "Itt nyílna meg a napló."
                }.vkHug()
            }
        }
    }
}
