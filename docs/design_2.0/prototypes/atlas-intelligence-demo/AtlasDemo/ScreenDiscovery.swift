import SwiftUI
import BoopDesign

// Felfedezések (contract §3.5): associations in the owner's own days, with honest strength, certainty, other possible
// explanations and confounders; four verdicts; a safe experiment draft only when one exists. Example data invented.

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
        case .list: "Három felfedezés a saját napjaidból. Mindegyiknél ott van, mennyire erős, mennyire biztos, és hány nap áll mögötte."
        case .strong: "Egy erős összefüggés részletei: szavakkal és számokkal, más lehetséges magyarázatokkal. Az Atlas csak azt mondja, hogy együtt járnak, azt nem, hogy az egyik okozza a másikat."
        case .exploratory: "Ez a jelzés a korrekció után nem maradt meg, ezért csak feltárónak számít: érdekes ötlet, de nem megállapítás, és a bizonytalansága magas."
        case .confounded: "Az edzésterhelés gyengíti ezt az összefüggést, ezért az Atlas ezt nyíltan kimondja, és csak közepesen biztosnak tartja."
        case .feedback: "Egy megnyomott gomb azonnal számít: a „Most nem” elrejti a felfedezést, és a lista frissül. Próbáld ki."
        case .empty: "Még nincs elég naplózott nap, ezért nincs felfedezés. Ez nem hiba: minél több napot rögzítesz, annál több jelenik meg."
        case .noTemplate: "Ehhez az összefüggéshez nincs biztonságos kísérlet, vagy a kísérletek ki vannak kapcsolva. A gomb helyén egy egyszerű mondat áll, és semmi nem romlik el."
        case .loading: "A felfedezések töltődnek; közben helyőrzők látszanak."
        }
    }

    var fix: String? {
        switch self {
        case .exploratory: "A korrekció minden megvizsgált párra számol (itt 38-ra), nem csak a megmutatottakra — így kevesebb a véletlen „felfedezés”."
        case .noTemplate: "Ha a kísérletek ki vannak kapcsolva, a felfedezés ezt egyszerűen megmondja, és az app hiba nélkül működik tovább."
        default: nil
        }
    }
}

private struct Disc: Identifiable {
    let id: DiscState
    let statement: String
    let strength: String
    let cert: DemoUncertainty
    let days: Int
    let exploratory: Bool
    let effect: String
    let numbers: String
    let lag: String
    let correction: String
    let values: [Double?]
    let from: String
    let to: String
    let seriesNote: String
    let explanations: [String]
    let confounders: [(String, Bool, String)]
}

private let strong = Disc(
    id: .strong, statement: "Ha többet alszol, másnap jellemzően energikusabb vagy.", strength: "Elég erős", cert: .low, days: 34,
    exploratory: false, effect: "A hosszabb alvás után az energiaszinted másnap többnyire magasabb.",
    numbers: "r = 0,42 (0,21–0,59)", lag: "1 nap késéssel",
    correction: "A korrekció után is megmaradt: 12 párt vizsgáltam együtt.",
    values: [5, 6, 5, 7, 6, 4, 5, 7, 8, 6, 5, 7, 7, 8], from: "nov. 28.", to: "dec. 11.",
    seriesNote: "Az energiaszinted (1–10) az elmúlt két hétben.",
    explanations: ["Aznap jobb a hangulatod, ezért kipihentebbnek érzed magad.", "Az edzés és az alvás ugyanattól a nyugodt naptól függhet."],
    confounders: [("Edzésterhelés", false, "Nem gyengíti érdemben."), ("Hétvégék", false, "Kivéve őket is megmarad.")])

private let exploratoryD = Disc(
    id: .exploratory, statement: "Edzésnapokon hamarabb alszol el.", strength: "Gyenge", cert: .high, days: 21,
    exploratory: true, effect: "Úgy tűnik, edzés után kicsit hamarabb elalszol, de ez véletlen is lehet.",
    numbers: "r = 0,31 (−0,12–0,62)", lag: "Ugyanazon az estén",
    correction: "A korrekció után nem maradt meg: 38 párt vizsgáltam együtt.",
    values: [4, 6, nil, 5, 7, 4, 6, 5, nil, 6, 7, 5, 6, 7], from: "nov. 28.", to: "dec. 11.",
    seriesNote: "Az elalvásig eltelt idő (perc, fordítva) az elmúlt két hétben.",
    explanations: ["Az edzésnapokon korábban is fekszel le.", "A kevés adat miatt a véletlen is megmagyarázhatja."],
    confounders: [("Lefekvés ideje", true, "Gyengíti: a korábbi lefekvés is megmagyarázza.")])

private let confoundedD = Disc(
    id: .confounded, statement: "Több kávé mellett magasabb a nyugalmi pulzusod.", strength: "Közepes", cert: .moderate, days: 28,
    exploratory: false, effect: "A több kávés napokon a pulzusod hajlamos kicsit magasabb lenni.",
    numbers: "r = 0,36 (0,05–0,61)", lag: "Ugyanazon a napon",
    correction: "A korrekció után megmaradt: 12 párt vizsgáltam együtt.",
    values: [56, 57, 55, 59, 58, 60, 56, 58, 61, 57, 59, 60, 58, 62], from: "nov. 28.", to: "dec. 11.",
    seriesNote: "A nyugalmi pulzusod (ütés/perc) az elmúlt két hétben.",
    explanations: ["A nehezebb napokon többet is kávézol, és a pulzusod is magasabb."],
    confounders: [("Edzésterhelés", true, "Gyengíti: a nehéz edzésnapokon mindkettő magasabb."), ("Alvás hossza", false, "Nem érinti.")])

private let all = [strong, exploratoryD, confoundedD]

struct DiscoveryScreen: View {
    @State private var state = DiscState.initial(.list)
    @State private var verdict: String?
    @State private var draftOpen = false
    @State private var toast: String?

    var body: some View {
        DemoPage(screen: .discovery, state: $state) { s in
            content(s)
        }
        .vkToast($toast)
        .onChange(of: state) { verdict = nil }
        .sheet(isPresented: $draftOpen) { draftSheet.vkSheetStyle() }
    }

    @ViewBuilder private func content(_ s: DiscState) -> some View {
        switch s {
        case .loading:
            DemoLoading(label: "A felfedezések töltődnek", heights: [130, 130, 130])
        case .empty:
            VKNote(icon: "sparkle.magnifyingglass", title: "Még nincs felfedezés",
                   line: "Az Atlas akkor talál összefüggést, ha elég napot naplóztál. Minél több napot rögzítesz, annál több jelenik meg itt. Ez nem hiba.")
        case .list:
            listCards(all)
        case .feedback:
            detail(strong, s)
            VKSectionTitle("A lista a visszajelzésed után")
            if verdict == "Most nem" {
                DemoFinePrint(text: "Elrejtve: az első felfedezést egy ideig nem mutatom újra.", icon: "eye.slash")
                listCards(Array(all.dropFirst()))
            } else {
                listCards(all)
            }
        case .strong: detail(strong, s)
        case .exploratory: detail(exploratoryD, s)
        case .confounded: detail(confoundedD, s)
        case .noTemplate: detail(strong, s)
        }
    }

    // MARK: list

    private func listCards(_ items: [Disc]) -> some View {
        VStack(spacing: VK.gap) {
            ForEach(items) { d in
                Button { state = d.id } label: {
                    VKCard {
                        VStack(alignment: .leading, spacing: 10) {
                            if d.exploratory { DemoTag("Csak feltáró", color: VK.terheles2) }
                            Text(d.statement).font(.body.weight(.medium)).foregroundStyle(VK.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 8) {
                                DemoTag(d.strength, color: VK.alvas2)
                                UncertaintyChip(level: d.cert)
                                Text("\(d.days) nap alapján").font(.caption).foregroundStyle(VK.ink2)
                            }
                            if let v = verdict, d.id == .strong, state == .feedback {
                                DemoTag("Jelölted: \(v)", color: VK.regen2)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityHint("Megnyitja a részleteket")
            }
        }
    }

    // MARK: detail

    @ViewBuilder private func detail(_ d: Disc, _ s: DiscState) -> some View {
        BlockCard(title: d.exploratory ? "Feltáró jelzés" : "Felfedezés", icon: "sparkle.magnifyingglass", uncertainty: d.cert) {
            VStack(alignment: .leading, spacing: 12) {
                if d.exploratory {
                    DemoTag("Csak feltáró: nem megállapítás", color: VK.terheles2)
                }
                Text(d.statement).font(.title3.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                Text(d.effect).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    DemoTag(d.strength, color: VK.alvas2)
                    DemoTag("\(d.days) nap alapján", color: VK.ink2)
                    DemoTag(d.lag, color: VK.ink2)
                }
                Text(d.numbers).font(.footnote.monospacedDigit()).foregroundStyle(VK.ink3)
                Text(d.correction).font(.footnote.weight(.medium))
                    .foregroundStyle(d.exploratory ? VK.worse : VK.better).fixedSize(horizontal: false, vertical: true)
                DemoFinePrint(text: "Együtt jár, de ez nem bizonyítja, hogy az egyik okozza a másikat.", icon: "arrow.left.arrow.right")
            }
        }
        BlockCard(title: "A napjaid", icon: "chart.xyaxis.line") {
            SeriesBlock(values: d.values, hue: VK.alvas2, from: d.from, to: d.to, caption: d.seriesNote)
        }
        BlockCard(title: "Más lehetséges magyarázatok", icon: "questionmark.bubble") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(d.explanations, id: \.self) { e in TextBlock(kind: .question, text: e) }
            }
        }
        BlockCard(title: "Zavaró tényezők", icon: "exclamationmark.triangle") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(d.confounders, id: \.0) { c in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        DemoTag(c.1 ? "Gyengíti" : "Nem gyengíti", color: c.1 ? VK.worse : VK.better)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.0).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                            Text(c.2).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        verdictCard
        if s == .noTemplate {
            DemoFinePrint(text: "Ehhez az összefüggéshez most nem tudok biztonságos kísérletet javasolni.", icon: "flask")
        } else if d.exploratory {
            DemoFinePrint(text: "Feltáró jelzésből nem javaslok kísérletet.", icon: "flask")
        } else {
            VKButton("Próbáljuk ki kísérletként", primary: true, icon: "flask", height: 50) { draftOpen = true }
        }
    }

    private var verdictCard: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                VKCardHead(icon: "hand.thumbsup", title: "Mit gondolsz erről?", arrow: false)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(["Hasznos", "Nyilvánvaló", "Téves", "Most nem"], id: \.self) { v in
                        VKChip(v, on: verdict == v) {
                            verdict = v
                            toast = v == "Most nem" ? "Rendben, egy ideig nem mutatom." : "Köszönöm, megjegyeztem: \(v.lowercased())."
                        }
                    }
                }
            }
        }
    }

    private var draftSheet: some View {
        VKSheetFrame(tone: .regeneracio, eyebrow: "Kísérlet tervezete", title: "Korai lefekvés") {
            VKCard {
                VStack(alignment: .leading, spacing: 12) {
                    row("Mit nézünk", "Ha korábban fekszel le, másnap magasabb lesz az energiaszinted.")
                    row("Mit csinálsz", "Este 30 perccel korábban fekszel le, és legalább 8 órát alszol.")
                    row("Mennyi ideig", "14 nap, előtte 7 nap alapmérés.")
                    row("Mit mérünk", "Az energiaszinted a reggeli kitöltésből.")
                }
            }
            DemoFinePrint(text: "Ez csak tervezet: semmi nem indul el, amíg te nem erősíted meg a Kísérletek oldalon.", icon: "hand.raised")
            VKButton("Rendben, értem", primary: false, height: 50) { draftOpen = false }
        }
    }

    private func row(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
            Text(text).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
        }
    }
}
