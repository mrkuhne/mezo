import SwiftUI
import BoopDesign

// Digitális iker, shown as an extension of „Mit tud rólam Atlas": the same portrait, then what Atlas knows, what it only
// assumes, what was measured, what was withdrawn, and which data it may use. Example data invented.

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
        case .overview: "A „Mit tud rólam Atlas” oldal bővítve: a portré alatt külön látod a tényeket, a még nem bizonyított feltevéseket, a mért adatot és a visszavontakat. Egy sorra bökve megnyílnak a részletek."
        case .hypothesis: "A feltevés nincs bizonyítva: Atlas csak gyanítja. Itt látod, mire épül, mi használja, és te döntöd el, igaz-e."
        case .measured: "A mért adat a telefonodból vagy az órádról jön, ezért nem szerkeszthető és nem is törölhető innen: nem vélemény, hanem mérés."
        case .retired: "Amit visszavontál vagy elutasítottál, Atlas többé nem használja, de megőrzi az okát, hogy ne hozza elő újra."
        case .dataUse: "Itt kapcsolod ki, melyik adatot használhatja Atlas, és látod, mire használja. Az átállítás azonnal érvényes."
        case .withheld: "Az alvás ki van kapcsolva: az alvást tartalmazó sorok nem látszanak és meg sem nyithatók. Atlas ezt kimondja, nem hallgatja el."
        case .empty: "Új felhasználónál még semmi nincs: Atlas nem mutat kitalált példákat, hanem elmondja, miből tanul, és hívja a naplózásra."
        case .offline: "Nincs net: az utolsó mentett lista látszik, de a módosítás most nem érhető el, hogy ne vesszen el semmi."
        case .loading: "Amíg a lista töltődik, helyőrzők látszanak, nem üres képernyő."
        }
    }

    var fix: String? {
        self == .withheld
            ? "A kikapcsolt adat sehol nem szivárog át: sem az ikerben, sem a kísérletekben, felfedezésekben, a kezdőlapon vagy a visszatekintésben."
            : nil
    }
}

private enum TwinSection: CaseIterable {
    case facts, guesses, measured, retired

    var title: String {
        switch self {
        case .facts: "Amit tudok"
        case .guesses: "Feltevéseim"
        case .measured: "Mért adat"
        case .retired: "Visszavontak"
        }
    }
    var line: String {
        switch self {
        case .facts: "Tőled vagy a naplódból"
        case .guesses: "Nincs bizonyítva, csak gyanítom"
        case .measured: "Az órádról vagy a telefonodról, csak olvasható"
        case .retired: "Ezeket már nem használom"
        }
    }
    var counted: String {
        switch self {
        case .facts: "tény"
        case .guesses: "feltevés"
        case .measured: "mért"
        case .retired: "visszavont"
        }
    }
}

private enum TwinAction: String, CaseIterable {
    case confirm = "Megerősítem", fix = "Javítom", reject = "Elutasítom", forget = "Elfelejteni"

    var symbol: String {
        switch self {
        case .confirm: "checkmark"
        case .fix: "pencil"
        case .reject: "xmark"
        case .forget: "eye.slash"
        }
    }
    var done: String {
        switch self {
        case .confirm: "Megerősítetted. Innentől biztosabbnak veszem."
        case .fix: "Rendben, a javítást átvettem."
        case .reject: "Elutasítottad. Többé nem használom."
        case .forget: "Elfelejtettem."
        }
    }
}

private struct TwinNode: Identifiable {
    let id: String
    let label: String
    let section: TwinSection
    let kind: String
    let source: String
    let confirmation: String
    let cert: DemoCertainty
    let symbol: String
    let hue: PCHue
    var sleep = false
    var actions: [TwinAction] = []
    var evidence: [String] = []
    var usedBy: [String] = []
    var history: [String] = []
    var readOnlyNote: String? = nil
    var reason: String? = nil
    /// The evidence as dots: how many of the looked-at days (or sessions) carry it.
    var dots: (lit: Int, all: Int, text: String)? = nil
    var spark: (values: [Double?], text: String)? = nil
}

private let twinAll: [TwinAction] = [.confirm, .fix, .reject, .forget]

private let twinNodes: [TwinNode] = [
    TwinNode(id: "said", label: "Hetente háromszor edzek.", section: .facts, kind: "Amit mondtál", source: "Te mondtad · 2026. nov. 3.",
             confirmation: "Megerősítetted", cert: .sure, symbol: "dumbbell.fill", hue: .load, actions: [.fix, .forget],
             evidence: ["A saját szavaid egy beszélgetésből"], usedBy: ["Felfedezések", "Visszatekintés", "Heti terv"],
             history: ["2026. nov. 3. · Te mondtad", "2026. nov. 3. · Megerősítetted"]),
    TwinNode(id: "taste", label: "Szereted a reggeli edzést.", section: .facts, kind: "Ízlés", source: "Megfigyelés a naplódból",
             confirmation: "Nincs megerősítve", cert: .medium, symbol: "sunrise.fill", hue: .load, actions: twinAll,
             evidence: ["9 edzés közül 7 reggel volt", "Reggeli edzés után jobb a kedved a naplód szerint"],
             usedBy: ["Heti terv", "Visszatekintés"], history: ["2026. nov. 18. · Először feljegyeztem"],
             dots: (7, 9, "7 reggeli edzés a 9-ből")),
    TwinNode(id: "calc", label: "Átlagos alvásod 7 óra 20 perc.", section: .facts, kind: "Számolt", source: "Számolt a naplódból",
             confirmation: "Számolt érték", cert: .sure, symbol: "moon.fill", hue: .lavender, sleep: true, actions: [.fix, .forget],
             evidence: ["Az elmúlt 30 nap éjszakái", "26 napról van adat"], usedBy: ["Visszatekintés", "Kezdőlap"],
             history: ["Hetente újraszámolom"],
             spark: ([7.1, 7.4, 6.8, 7.6, 7.3, nil, 7.0, 7.8, 7.2, 7.5, 6.9, 7.4, 7.6, 7.3], "Alvás hossza, az elmúlt két hét")),
    TwinNode(id: "obs", label: "Pihenőnapokon hamarabb fekszel le.", section: .facts, kind: "Megfigyelés", source: "Megfigyelés a naplódból",
             confirmation: "Nincs megerősítve", cert: .medium, symbol: "bed.double.fill", hue: .lavender, sleep: true, actions: twinAll,
             evidence: ["A pihenőnapokon átlag 35 perccel korábban", "21 nap alapján"],
             usedBy: ["Felfedezések"], history: ["2026. nov. 27. · Először feljegyeztem"]),
    TwinNode(id: "conf", label: "Ha többet alszol, másnap energikusabb vagy.", section: .facts, kind: "Megerősített", source: "Felfedezés, te megerősítetted",
             confirmation: "Megerősítetted", cert: .sure, symbol: "bolt.fill", hue: .lavender, sleep: true, actions: [.fix, .forget],
             evidence: ["A felfedezés 34 nap alapján", "Te hasznosnak jelölted · 2026. dec. 4."],
             usedBy: ["Felfedezések", "Visszatekintés", "Kísérletek"],
             history: ["2026. dec. 2. · Felfedezésként megjelent", "2026. dec. 4. · Hasznosnak jelölted"]),
    TwinNode(id: "hyp", label: "Az edzés utáni napokon jellemzően fáradtabb vagy.", section: .guesses, kind: "Feltevés", source: "Az én feltevésem",
             confirmation: "Nincs megerősítve", cert: .unsure, symbol: "brain", hue: .load, actions: twinAll,
             evidence: ["4 edzés utáni nap, amikor alacsonyabb energiát jelöltél", "Csak 11 napról van adat"],
             usedBy: ["Felfedezések", "Visszatekintés"],
             history: ["2026. dec. 1. · Felvetettem", "Még nem erősítetted meg és nem is utasítottad el"],
             dots: (4, 11, "4 fáradtabb nap a 11-ből")),
    TwinNode(id: "exp", label: "Kísérlet: esti képernyőmentes óra", section: .guesses, kind: "Feltevés", source: "Saját kísérleted",
             confirmation: "Folyamatban", cert: .medium, symbol: "target", hue: .recovery,
             evidence: ["A kísérlet 6. napja a 14-ből"], usedBy: ["Kísérletek"], history: ["2026. dec. 7. · Elindítottad"],
             readOnlyNote: "A kísérlet oldalán módosítható.", dots: (6, 14, "6. nap a 14-ből")),
    TwinNode(id: "m", label: "Nyugalmi pulzus: 54–58 ütés percenként", section: .measured, kind: "Mért adat", source: "Apple Health mérés",
             confirmation: "Csak olvasható", cert: .sure, symbol: "heart.fill", hue: .lavender,
             evidence: ["Az órád 38 napi mérése", "Az utolsó mérés: ma reggel"], usedBy: ["Felfedezések", "Kísérletek", "Kezdőlap"],
             history: ["Naponta frissül", "A sávot az utolsó 38 napból számoltam"],
             readOnlyNote: "Mért adat: csak olvasható. Ha nem akarod, hogy használjam, kapcsold ki a Test adatot az Adathasználatnál.",
             spark: ([55, 57, 56, 54, 58, 56, 55, 57, 56, 58, 55, 54, 56, 55], "Az elmúlt két hét")),
    TwinNode(id: "ret", label: "Kávé után rosszabbul alszol.", section: .retired, kind: "Visszavont", source: "Az én feltevésem volt",
             confirmation: "Nem használom", cert: .thin, symbol: "cup.and.saucer.fill", hue: .neutral, sleep: true,
             evidence: ["Csak 9 nap adat volt hozzá"], usedBy: ["Semmi: már nem használom"],
             history: ["2026. nov. 12. · Felvetettem", "2026. nov. 20. · Elutasítottad"], reason: "elutasítottad 2026. nov. 20-án"),
]

private let twinSwitches: [(name: String, uses: String)] = [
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
    @State private var opened: String?
    @State private var toast: String?
    @State private var forgotten: [String] = []
    @State private var sleepAllowed: Bool?
    @State private var off: Set<String> = []

    /// Sleep is off when he switched it off, or in the state that shows exactly that.
    private var sleepOff: Bool { !(sleepAllowed ?? (state != .withheld)) }
    private var visible: [TwinNode] { twinNodes.filter { !(sleepOff && $0.sleep) && !forgotten.contains($0.id) } }

    var body: some View {
        DemoPage(screen: .twin, state: $state) { s in
            content(s)
        }
        .modifier(PCToast(text: $toast, action: forgotten.isEmpty ? nil : "Visszavonom") { forgotten = [] })
        .onChange(of: state) { _, new in
            opened = nil
            if new != .dataUse { sleepAllowed = nil }
        }
        .sheet(isPresented: Binding(get: { opened != nil }, set: { if !$0 { opened = nil } })) { sheet }
    }

    @ViewBuilder private func content(_ s: TwinState) -> some View {
        switch s {
        case .loading:
            DemoLoading(count: 4)
        case .empty:
            emptyCards
        case .dataUse:
            usageHero
            switches(disabled: false)
        case .hypothesis: single("hyp")
        case .measured: single("m")
        case .retired: single("ret")
        case .overview:
            portrait
            sections(offline: false)
            dataUseDoor
            footnote
        case .withheld:
            portrait
            if sleepOff { withheldCard }
            sections(offline: false)
            dataUseDoor
        case .offline:
            DemoOfflineLine(text: "Nincs net · az utolsó mentett lista látszik")
            portrait
            sections(offline: true)
            PCGroupHead("Adathasználat", line: "Nincs net, ezért a kapcsolók most nem állíthatók.")
            switches(disabled: true, limit: 3)
        }
    }

    // MARK: portrait (the hero, as on „Mit tud rólam Atlas")

    @ViewBuilder private var portrait: some View {
        PCAtlasNote(title: "Így ismerlek", text: sleepOff
            ? "Hetente háromszor edzel, leginkább reggel. Ez az, amit most biztosan látok rólad."
            : "Hetente háromszor edzel, leginkább reggel. Úgy látom, ha többet alszol, másnap energikusabb vagy.")
        DemoFlow {
            ForEach(TwinSection.allCases, id: \.self) { sec in
                HStack(spacing: 5) {
                    Text("\(visible.filter { $0.section == sec }.count)").font(PCFont.number(15, .bold, relativeTo: .footnote)).foregroundStyle(PC.ink)
                    Text(sec.counted).font(PCFont.footnote).foregroundStyle(PC.ink2)
                }
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background { PCPressed(radius: 16) }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: sections

    @ViewBuilder private func sections(offline: Bool) -> some View {
        ForEach(TwinSection.allCases, id: \.self) { sec in
            let rows = visible.filter { $0.section == sec }
            if !rows.isEmpty {
                PCGroupHead(sec.title, line: sec.line)
                PCTray {
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { i, n in
                            if i > 0 { PCRule(inset: 66) }
                            factRow(n, offline: offline)
                        }
                    }
                }
            }
        }
    }

    private func factRow(_ n: TwinNode, offline: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { opened = n.id } label: {
                HStack(alignment: .top, spacing: 12) {
                    PCGlyphSeat(n.symbol, hue: n.hue, size: 38)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(n.label).font(PCFont.bodyStrong).foregroundStyle(n.section == .retired ? PC.ink2 : PC.ink)
                            .strikethrough(n.section == .retired).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(n.source).font(PCFont.footnote).foregroundStyle(PC.ink3).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).padding(.top, 4)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a részleteket")

            if n.section != .retired {
                DemoFlow {
                    if n.section != .measured { DemoCertaintyPill(level: n.cert) }
                    if n.actions.contains(.forget) {
                        Button { forget(n) } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "eye.slash").font(.caption.weight(.semibold))
                                Text("Elfelejteni").font(PCFont.label)
                            }
                            .foregroundStyle(PC.ink2)
                            .padding(.horizontal, 12).frame(minHeight: 32)
                            .background { PCPressed(radius: 16) }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PCPress())
                        .disabled(offline)
                        .opacity(offline ? 0.45 : 1)
                        .accessibilityLabel("Elfelejteni: \(n.label)")
                    }
                }
                .padding(.leading, 50).padding(.top, 4)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func forget(_ n: TwinNode) {
        opened = nil
        forgotten.append(n.id)
        toast = "Elfelejtettem." + (forgotten.count.isMultiple(of: 2) ? "\u{200B}" : "")
    }

    // MARK: detail

    @ViewBuilder private func single(_ id: String) -> some View {
        if let n = visible.first(where: { $0.id == id }) {
            detail(n)
        } else {
            PCTile {
                VStack(alignment: .leading, spacing: 12) {
                    DemoCardHead(symbol: "eye.slash", title: "Ezt elfelejtettem", hue: .neutral)
                    PCSecondaryButton("Vissza az áttekintéshez") { state = .overview }
                }
            }
        }
    }

    @ViewBuilder private var sheet: some View {
        if let n = twinNodes.first(where: { $0.id == opened }) {
            PCSheetPage("Részletek", onClose: { opened = nil }) {
                VStack(alignment: .leading, spacing: PC.gap) { detail(n) }
            }
            .modifier(PCToast(text: $toast))
            .pcSheetStyle([.large])
        }
    }

    @ViewBuilder private func detail(_ n: TwinNode) -> some View {
        PCTile(lead: true) {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: n.symbol, title: n.kind, status: n.confirmation, hue: n.hue)
                Text(n.label).font(PCFont.group).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if let d = n.dots {
                    TwinDots(lit: d.lit, all: d.all, hue: n.hue)
                    Text(d.text).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if let s = n.spark {
                    PCSpark(values: s.values, hue: n.hue).frame(height: 64)
                    Text(s.text).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if let reason = n.reason {
                    Text("Visszavonás oka: \(reason)").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                DemoFlow {
                    if n.section == .facts || n.section == .guesses { DemoCertaintyPill(level: n.cert) }
                    DemoTag(text: n.source)
                }
            }
        }
        PCWell {
            VStack(alignment: .leading, spacing: 14) {
                list("Erre épül", n.evidence)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ezek használják").font(PCFont.label).foregroundStyle(PC.ink3)
                    DemoFlow(spacing: 6) { ForEach(n.usedBy, id: \.self) { DemoTag(text: $0, hue: n.hue) } }
                }
                list("Előzmények", n.history)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        if let note = n.readOnlyNote {
            DemoFinePrint(text: note)
        } else if n.actions.isEmpty {
            DemoFinePrint(text: "Visszavont elem: már nem használom, ezért nincs rajta teendő.")
        } else {
            DemoFlow(spacing: 10) {
                ForEach(n.actions, id: \.self) { a in
                    PCSecondaryButton(a.rawValue, symbol: a.symbol, destructive: a == .forget) {
                        if a == .forget { forget(n) } else { toast = a.done }
                    }
                }
            }
        }
    }

    private func list(_ title: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(PCFont.label).foregroundStyle(PC.ink3)
            ForEach(items, id: \.self) { t in
                Text(t).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: data use, withheld, empty

    private var withheldCard: some View {
        let hidden = Set(twinNodes.filter(\.sleep).map(\.kind)).sorted().joined(separator: ", ")
        return PCTile {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "lock.fill", title: "Kikapcsolva: alvás", status: "Ebből semmit nem használok", hue: .neutral)
                Text("Az alvást tartalmazó sorokat nem mutatom. Érintett fajták: \(hidden.lowercased()).")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                PCSecondaryButton("Adathasználat beállítása", symbol: "gearshape") { sleepAllowed = false; state = .dataUse }
            }
        }
    }

    private var dataUseDoor: some View {
        Button { state = .dataUse } label: {
            PCShelfRow(symbol: "lock.fill", hue: .neutral, title: "Adathasználat",
                       line: "Melyik adatomat használhatja Atlas", opens: true)
                .padding(.vertical, 4)
                .pcCard(padding: 16) { PCRaised() }
        }
        .buttonStyle(PCPress())
    }

    private var footnote: some View {
        DemoFinePrint(text: "Ez nem szimuláció és nem előrejelzés: azt látod, amit eddig tudok vagy feltételezek rólad.")
    }

    private var onCount: Int { twinSwitches.count - off.count - (sleepOff ? 1 : 0) }

    private var usageHero: some View {
        PCTile(lead: true) {
            VStack(spacing: 10) {
                PCDial(value: Double(onCount), max: Double(twinSwitches.count), hue: .recovery, size: 132,
                       valueText: "\(onCount)", unit: "/ \(twinSwitches.count)", accessibilityName: "Bekapcsolt adatterületek")
                Text("terület van bekapcsolva").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if sleepOff {
                    Text("Az alvás ki van kapcsolva: sehol nem használom, itt sem mutatom.")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func isOn(_ name: String) -> Binding<Bool> {
        Binding(
            get: { name == "Alvás" ? !sleepOff : !off.contains(name) },
            set: { v in
                if name == "Alvás" { sleepAllowed = v } else if v { off.remove(name) } else { off.insert(name) }
            })
    }

    private func switches(disabled: Bool, limit: Int = 11) -> some View {
        PCTray {
            VStack(spacing: 0) {
                ForEach(Array(twinSwitches.prefix(limit).enumerated()), id: \.element.name) { i, row in
                    if i > 0 { PCRule(inset: 16) }
                    Toggle(isOn: isOn(row.name)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("Ezt használja: \(row.uses)").font(PCFont.footnote).foregroundStyle(PC.ink3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .tint(PC.action)
                    .disabled(disabled)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                }
            }
        }
    }

    @ViewBuilder private var emptyCards: some View {
        PCAtlasNote(title: "Még keveset tudok rólad", text: "Amit megtanulok, itt jelenik meg, és te döntesz róla.")
        PCGroupHead("Ebből tanulok")
        PCTray {
            VStack(spacing: 0) {
                PCShelfRow(symbol: "bubble.left.fill", hue: .recovery, title: "Amit magad mondasz")
                PCRule(inset: 66)
                PCShelfRow(symbol: "book.closed.fill", hue: .sky, title: "Naplóid és kitöltéseid")
                PCRule(inset: 66)
                PCShelfRow(symbol: "heart.fill", hue: .lavender, title: "Az órád és a telefonod mérései")
            }
        }
        PCPrimaryButton("Naplózok valamit", symbol: "pencil") { toast = "Itt nyílna meg a napló." }
    }
}

/// The evidence as small dots: the lit ones carry the claim.
private struct TwinDots: View {
    let lit: Int
    let all: Int
    let hue: PCHue
    var body: some View {
        DemoFlow(spacing: 6) {
            ForEach(0..<all, id: \.self) { i in
                Circle().fill(i < lit ? hue.strong : PC.ink3.opacity(0.28)).frame(width: 14, height: 14)
            }
        }
        .accessibilityHidden(true)
    }
}
