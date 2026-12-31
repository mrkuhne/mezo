import SwiftUI
import BoopDesign

// Felfedezések: associations in the owner's own days, with honest strength, certainty, other possible explanations and
// confounders; four verdicts; a safe experiment draft only when one exists. Example data invented.

private enum DiscState: String, DemoState {
    case list, strong, exploratory, confounded, feedback, empty, noTemplate, loading

    var label: String {
        switch self {
        case .list: "Lista"
        case .strong: "Erős összefüggés"
        case .exploratory: "Feltáró jelzés"
        case .confounded: "Zavaró tényező"
        case .feedback: "Visszajelzés"
        case .empty: "Üres"
        case .noTemplate: "Nincs kísérlet"
        case .loading: "Betöltés"
        }
    }

    var note: String {
        switch self {
        case .list: "Három felfedezés a saját napjaidból. Elöl a legerősebb; mindegyiknél látod, mennyire erős és hány nap áll mögötte."
        case .strong: "Egy erős összefüggés részletei: rajzon és szavakkal, más lehetséges magyarázatokkal. Atlas csak azt mondja, hogy együtt járnak, azt nem, hogy az egyik okozza a másikat."
        case .exploratory: "Ez a jelzés a szigorúbb próbán nem maradt meg, ezért csak feltárónak számít: érdekes ötlet, de nem megállapítás, és a bizonytalansága magas."
        case .confounded: "Az edzésterhelés gyengíti ezt az összefüggést, ezért Atlas ezt nyíltan kimondja, és csak közepes erősségűnek tartja."
        case .feedback: "Egy megnyomott gomb azonnal számít: a „Most nem” elrejti a felfedezést, és a lista frissül. Próbáld ki."
        case .empty: "Még nincs elég naplózott nap, ezért nincs felfedezés. Ez nem hiba: minél több napot rögzítesz, annál több jelenik meg."
        case .noTemplate: "Ehhez az összefüggéshez nincs biztonságos kísérlet, vagy a kísérletek ki vannak kapcsolva. A gomb helyén egy egyszerű mondat áll, és semmi nem romlik el."
        case .loading: "A felfedezések töltődnek; közben helyőrzők látszanak."
        }
    }

    var fix: String? {
        switch self {
        case .exploratory: "A szigorúbb próba minden megvizsgált párral számol (itt 38-cal), nem csak a megmutatottakkal, így kevesebb a véletlen „felfedezés”."
        case .noTemplate: "Ha a kísérletek ki vannak kapcsolva, a felfedezés ezt egyszerűen megmondja, és az app hiba nélkül működik tovább."
        default: nil
        }
    }
}

private struct DiscConfounder: Identifiable {
    let name: String
    let weakens: Bool
    let text: String
    var id: String { name }
}

private struct Disc: Identifiable {
    let id: DiscState
    let statement: String
    let symbol: String
    let hue: PCHue
    let strength: String
    let strengthShare: Double
    /// The likely range on the same 0…1 scale as `strengthShare`.
    let range: ClosedRange<Double>
    let days: Int
    var exploratory = false
    let effect: String
    let lag: String
    let numbers: String
    let trust: String
    let causeName: String
    let cause: [Double?]
    let resultName: String
    let result: [Double?]
    let period: String
    let explanations: [String]
    let confounders: [DiscConfounder]
}

private let discStrong = Disc(
    id: .strong, statement: "Ha többet alszol, másnap jellemzően energikusabb vagy.", symbol: "moon.fill", hue: .lavender,
    strength: "Erős", strengthShare: 0.72, range: 0.52...0.86, days: 34,
    effect: "A hosszabb alvás után az energiaszinted másnap többnyire magasabb.", lag: "Egy nappal később",
    numbers: "Az együttjárás mértéke 0,42 (0: semmi, 1: teljes), valószínűleg 0,21 és 0,59 között.",
    trust: "A szigorúbb próbán is megmaradt: 12 párt vizsgáltam együtt.",
    causeName: "Alvás hossza", cause: [6.4, 7.2, 6.6, 7.6, 7.0, 6.1, 6.5, 7.5, 8.0, 7.1, 6.7, 7.4, 7.6, 8.1],
    resultName: "Energia másnap", result: [5, 6, 5, 7, 6, 4, 5, 7, 8, 6, 5, 7, 7, 8], period: "nov. 28. és dec. 11. között",
    explanations: ["Aznap jobb a hangulatod, ezért kipihentebbnek érzed magad.", "Az edzés és az alvás ugyanattól a nyugodt naptól függhet."],
    confounders: [DiscConfounder(name: "Edzésterhelés", weakens: false, text: "Nem gyengíti érdemben."),
                  DiscConfounder(name: "Hétvégék", weakens: false, text: "Kivéve őket is megmarad.")])

private let discExploratory = Disc(
    id: .exploratory, statement: "Edzésnapokon hamarabb alszol el.", symbol: "dumbbell.fill", hue: .load,
    strength: "Gyenge", strengthShare: 0.3, range: 0.02...0.72, days: 21, exploratory: true,
    effect: "Úgy tűnik, edzés után kicsit hamarabb elalszol, de ez véletlen is lehet.", lag: "Ugyanazon az estén",
    numbers: "Az együttjárás mértéke 0,31 (0: semmi, 1: teljes), valószínűleg mínusz 0,12 és 0,62 között: a nulla is benne van.",
    trust: "A szigorúbb próbán nem maradt meg: 38 párt vizsgáltam együtt.",
    causeName: "Edzés perce", cause: [0, 55, nil, 0, 60, 0, 50, 0, nil, 45, 60, 0, 55, 65],
    resultName: "Gyors elalvás", result: [4, 6, nil, 5, 7, 4, 6, 5, nil, 6, 7, 5, 6, 7], period: "nov. 28. és dec. 11. között",
    explanations: ["Az edzésnapokon korábban is fekszel le.", "A kevés adat miatt a véletlen is megmagyarázhatja."],
    confounders: [DiscConfounder(name: "Lefekvés ideje", weakens: true, text: "A korábbi lefekvés is megmagyarázza.")])

private let discConfounded = Disc(
    id: .confounded, statement: "Több kávé mellett magasabb a nyugalmi pulzusod.", symbol: "cup.and.saucer.fill", hue: .food,
    strength: "Közepes", strengthShare: 0.52, range: 0.24...0.74, days: 28,
    effect: "A több kávés napokon a pulzusod hajlamos kicsit magasabb lenni.", lag: "Ugyanazon a napon",
    numbers: "Az együttjárás mértéke 0,36 (0: semmi, 1: teljes), valószínűleg 0,05 és 0,61 között.",
    trust: "A szigorúbb próbán megmaradt: 12 párt vizsgáltam együtt.",
    causeName: "Kávé adag", cause: [1, 2, 1, 3, 2, 3, 1, 2, 4, 2, 3, 3, 2, 4],
    resultName: "Nyugalmi pulzus", result: [56, 57, 55, 59, 58, 60, 56, 58, 61, 57, 59, 60, 58, 62], period: "nov. 28. és dec. 11. között",
    explanations: ["A nehezebb napokon többet is kávézol, és a pulzusod is magasabb."],
    confounders: [DiscConfounder(name: "Edzésterhelés", weakens: true, text: "A nehéz edzésnapokon mindkettő magasabb."),
                  DiscConfounder(name: "Alvás hossza", weakens: false, text: "Nem érinti.")])

private let discAll = [discStrong, discConfounded, discExploratory]

struct DiscoveryScreen: View {
    @State private var state = DiscState.initial(.list)
    @State private var verdict: String?
    @State private var draftOpen = false
    @State private var toast: String?
    @State private var whyOpen = false

    var body: some View {
        DemoPage(screen: .discovery, state: $state) { s in
            content(s)
        }
        .modifier(PCToast(text: $toast))
        .onChange(of: state) { verdict = nil; whyOpen = false }
        .sheet(isPresented: $draftOpen) { draftSheet }
    }

    @ViewBuilder private func content(_ s: DiscState) -> some View {
        switch s {
        case .loading:
            DemoLoading()
        case .empty:
            PCSceneCard(hue: .recovery, scene: "joslat", object: "pc-obj-naplo", fallback: "sparkles", height: 200) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Még nincs felfedezés").font(PCFont.group).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Ha elég napot naplóztál, itt megjelenik, mi jár együtt. Ez nem hiba.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        case .list:
            Button { state = .strong } label: { hero(discStrong, title: "Legerősebb felfedezés", opens: true) }
                .buttonStyle(PCPress())
                .accessibilityHint("Megnyitja a részleteket")
            PCGroupHead("A többi")
            rows(Array(discAll.dropFirst()))
        case .feedback:
            hero(discStrong)
            verdictCard
            PCGroupHead("A lista ezután",
                        line: verdict == "Most nem" ? "Az elsőt egy ideig nem mutatom újra." : nil)
            rows(verdict == "Most nem" ? Array(discAll.dropFirst()) : discAll)
            facts(discStrong)
            action(discStrong, s)
        case .strong: detail(discStrong, s)
        case .exploratory: detail(discExploratory, s)
        case .confounded: detail(discConfounded, s)
        case .noTemplate: detail(discStrong, s)
        }
    }

    // MARK: hero

    private func hero(_ d: Disc, title: String? = nil, opens: Bool = false) -> some View {
        PCTile(lead: true) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    DemoCardHead(symbol: d.symbol, title: title ?? (d.exploratory ? "Feltáró jelzés" : "Felfedezés"),
                                 status: d.exploratory ? "Nem megállapítás, véletlen is lehet"
                                     : state == .list ? "\(d.strength) összefüggés" : nil, hue: d.hue)
                    if opens {
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                    }
                }
                Text(d.statement).font(PCFont.group).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                DiscPair(d: d)
                Text("\(d.days) nap alapján, \(d.period)").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: list

    private func rows(_ items: [Disc]) -> some View {
        PCTray {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, d in
                    if i > 0 { PCRule(inset: 66) }
                    Button { state = d.id } label: {
                        PCShelfRow(symbol: d.symbol, hue: d.hue, title: d.statement,
                                   line: (d.exploratory ? "Csak feltáró" : d.strength) + " · \(d.days) nap"
                                       + (state == .feedback && d.id == .strong ? verdict.map { " · jelölted: \($0.lowercased())" } ?? "" : ""),
                                   opens: true)
                    }
                    .buttonStyle(PCPress())
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("Megnyitja a részleteket")
                }
            }
        }
    }

    // MARK: detail

    @ViewBuilder private func detail(_ d: Disc, _ s: DiscState) -> some View {
        hero(d)
        facts(d)
        PCGroupHead("Más ok is lehet")
        PCTray {
            VStack(spacing: 0) {
                ForEach(Array(d.explanations.enumerated()), id: \.element) { i, e in
                    if i > 0 { PCRule(inset: 16) }
                    PCShelfRow(title: e)
                }
            }
        }
        PCGroupHead("Zavaró tényezők")
        PCTray {
            VStack(spacing: 0) {
                ForEach(Array(d.confounders.enumerated()), id: \.element.id) { i, c in
                    if i > 0 { PCRule(inset: 16) }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(c.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Text(c.weakens ? "Gyengíti az összefüggést" : "Nem gyengíti").font(PCFont.footnote.weight(.semibold))
                            .foregroundStyle(c.weakens ? PC.worseText : PC.ink2)
                        Text(c.text).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        verdictCard
        action(d, s)
    }

    private func facts(_ d: Disc) -> some View {
        PCWell {
            VStack(alignment: .leading, spacing: 10) {
                Text("Mennyire erős?").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                DiscStrength(share: d.strengthShare, range: d.range, word: d.strength, hue: d.hue)
                Text(d.effect).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Text("Mikor látszik: \(d.lag.lowercased()).").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Együtt jár, de ez nem bizonyítja, hogy az egyik okozza a másikat.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                PCRule()
                Button { withAnimation(.smooth) { whyOpen.toggle() } } label: {
                    HStack(spacing: 8) {
                        Text("Honnan tudom?").font(PCFont.bodyStrong).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: whyOpen ? "chevron.up" : "chevron.down").font(.footnote.weight(.bold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(PC.ink2)
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPlain())
                .accessibilityValue(whyOpen ? "Nyitva" : "Csukva")
                if whyOpen {
                    Group {
                        Text(d.trust).foregroundStyle(d.exploratory ? PC.worseText : PC.ink2)
                        Text(d.numbers).foregroundStyle(PC.ink3)
                        Text("A rajzon a halvány sáv a valószínű tartomány, a pont a legvalószínűbb érték.")
                            .foregroundStyle(PC.ink3)
                    }
                    .font(PCFont.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var verdictCard: some View {
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "bubble.left.fill", title: "Mit gondolsz erről?",
                             status: verdict.map { "Jelölted: \($0.lowercased())" })
                DemoFlow {
                    ForEach(["Hasznos", "Nyilvánvaló", "Téves", "Most nem"], id: \.self) { v in
                        PCChip(v, selected: verdict == v) {
                            verdict = v
                            toast = v == "Most nem" ? "Rendben, egy ideig nem mutatom." : "Köszönöm, megjegyeztem: \(v.lowercased())."
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func action(_ d: Disc, _ s: DiscState) -> some View {
        if s == .noTemplate {
            DemoFinePrint(text: "Ehhez az összefüggéshez most nem tudok biztonságos kísérletet javasolni.")
        } else if d.exploratory {
            DemoFinePrint(text: "Feltáró jelzésből nem javaslok kísérletet.")
        } else {
            PCPrimaryButton("Próbáljuk ki kísérletként", symbol: "target") { draftOpen = true }
        }
    }

    private var draftSheet: some View {
        let parts: [(String, String)] = [
            ("Mit nézünk", "Ha korábban fekszel le, másnap magasabb lesz az energiaszinted."),
            ("Mit csinálsz", "Este 30 perccel korábban fekszel le, és legalább 8 órát alszol."),
            ("Mennyi ideig", "14 nap, előtte 7 nap alapmérés."),
            ("Mit mérünk", "Az energiaszinted a reggeli kitöltésből."),
        ]
        return PCSheetPage("Korai lefekvés", onClose: { draftOpen = false }) {
            VStack(alignment: .leading, spacing: PC.gap) {
                PCWell {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(parts, id: \.0) { title, text in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(title).font(PCFont.label).foregroundStyle(PC.ink3)
                                Text(text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DemoFinePrint(text: "Ez csak tervezet: semmi nem indul el, amíg te nem erősíted meg a Kísérletek oldalon.")
                PCPrimaryButton("Rendben, értem") { draftOpen = false }
            }
        }
        .pcSheetStyle([.large])
    }
}

/// How strong, in words only: a track, the likely range as a lighter band, the point as a marker.
private struct DiscStrength: View {
    let share: Double
    let range: ClosedRange<Double>
    let word: String
    let hue: PCHue
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let words = ["Gyenge", "Közepes", "Erős"]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { g in
                let w = g.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(PC.ink3.opacity(0.22)).frame(height: 10)
                    Capsule().fill(hue.strong.opacity(0.4))
                        .frame(width: w * (range.upperBound - range.lowerBound), height: 10)
                        .offset(x: w * range.lowerBound)
                    Circle().fill(hue.strong).overlay(Circle().strokeBorder(PC.ink, lineWidth: 2))
                        .frame(width: 18, height: 18)
                        .offset(x: w * share - 9)
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 18)
            // three words do not fit side by side at the accessibility sizes: only the true one stays
            if typeSize.isAccessibilitySize {
                Text(word).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink)
            } else {
                HStack(spacing: 0) {
                    ForEach(Self.words, id: \.self) { w in
                        Text(w.lowercased()).font(PCFont.footnote.weight(w == word ? .bold : .regular))
                            .foregroundStyle(w == word ? PC.ink : PC.ink3)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Erősség: \(word.lowercased())")
    }
}

/// The two things that move together, side by side: a spark for each (stacked at the large text sizes).
private struct DiscPair: View {
    let d: Disc
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        layout {
            side(d.causeName, d.cause, d.hue)
            side(d.resultName, d.result, .recovery)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rajz: \(d.causeName) és \(d.resultName) napról napra")
    }

    private func side(_ name: String, _ values: [Double?], _ hue: PCHue) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(name).font(PCFont.label).foregroundStyle(hue.text).fixedSize(horizontal: false, vertical: true)
            PCSpark(values: values, hue: hue).frame(height: 56).padding(.trailing, 5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
