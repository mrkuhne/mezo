import SwiftUI
import BoopCore
import BoopDesign

/// **The Súly page in Atlas · Porcelán** (row 24, `mezo-r36n9.421.16`). Owner, 2026-12-19: one calm page with no
/// inner tabs, everything given room; the details behind doors. Top to bottom: the pace dial beside the scale with
/// the head's two lines and the one action; the trend card (the smoothed weight and its weekly pace against the plan);
/// the goal's road; the three doors (the week page, the 12 weeks' drawer, the body drawer); ask Atlas. The same store
/// (`SulyStore`), the same log action (`openPick(.quick(.weight))`), the same two explainers; no new logic. Opened by
/// the shell's room door (`.suly`) and by `SulyRoom` itself when the switch is on, so every entry lands here.
struct PTestWeightPage: View {
    let onBack: () -> Void

    @Environment(SulyStore.self) private var store: SulyStore?
    @Environment(\.openPick) private var openPick
    @Environment(\.openDestination) private var openDestination
    @State private var info: SulyInfo?
    @State private var weekOpen = false
    @State private var curveOpen = false
    @State private var bodyOpen = false

    init(onBack: @escaping () -> Void) {
        self.onBack = onBack
        #if DEBUG
        // Simulator review: `-sulyOpen het|gorbe|test` opens that door at once.
        switch UserDefaults.standard.string(forKey: "sulyOpen") {
        case "het": _weekOpen = State(initialValue: true)
        case "gorbe": _curveOpen = State(initialValue: true)
        case "test": _bodyOpen = State(initialValue: true)
        default: break
        }
        #endif
    }

    var body: some View {
        PCPage(tab: .test, lean: nil) {
            HStack(spacing: 8) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                Spacer(minLength: 8)
                PCWordmark(compact: true)
                Spacer(minLength: 8)
                PCRoundButton("info", label: PSulyText.rule.title, size: 40) { info = PSulyText.rule }
            }
            .frame(height: 48)
        } content: {
            hero
            if let store, let s = store.snapshot {
                VStack(spacing: PC.gap * 2) {
                    PSulyTrendCard(s: s, store: store, hue: Self.hue)
                    PSulyGoal(s: s, hue: Self.hue, openEvad: { openDestination(.room(RoomEntry(.evad, tab: "Terv"))) })
                    PSulyDoors(s: s, hue: Self.hue, openWeek: { weekOpen = true }, openCurve: { curveOpen = true },
                               openBody: { bodyOpen = true })
                    PSulyAsk(title: "Kérdezd Atlast a súlyodról", ask: ask)
                }
            } else {
                PSulyBlockState(store: store)
                PSulyAsk(title: "Kérdezd Atlast a súlyodról", ask: ask)
            }
        }
        .refreshable { await store?.load(force: true) }
        // Opening the page reads again: the scale's morning weigh-in reaches the server through the Health sync,
        // which bumps no tick (the same as the old room).
        .task { await store?.load(force: true) }
        .sheet(item: Binding(get: { [i = info] in i }, set: { info = $0 })) { i in
            PSulyInfoSheet(info: i, hue: Self.hue).pcSheetStyle()
        }
        .sheet(isPresented: $curveOpen) {
            if let s = store?.snapshot { PSulyCurveSheet(s: s, hue: Self.hue).pcSheetStyle([.large]) }
        }
        .sheet(isPresented: $bodyOpen) {
            if let store { PSulyBodySheet(store: store, hue: Self.hue, ask: ask).pcSheetStyle([.large]) }
        }
        .navigationDestination(isPresented: $weekOpen) {
            PSulyHetPage(store: store, hue: Self.hue, onBack: { weekOpen = false })
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func ask() { openDestination(.chat) }

    /// The page's hue. The prototype wore teal under the violet Test page (the weight card on the Test page is teal);
    /// the owner chooses in the look round. `-pSulyHue test` shows the Test page's violet for the comparison still.
    static var hue: PCHue {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "pSulyHue") == "test" { return .lavender }
        #endif
        return .recovery
    }

    // MARK: - Hero: the pace dial beside the scale

    private var head: SulyHead {
        if let store, store.snapshot != nil { return store.head }
        if let p = store?.problem {
            return SulyHead(headline: "A súlyodat most nem érem el",
                            sentence: p == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.")
        }
        return SulyHead(headline: "A súlyod", sentence: "Töltöm a trendedet…")
    }

    private var hero: some View {
        let h = head
        let score = store?.score
        return VStack(spacing: 12) {
            PCBeside("merleg", height: 196, maxWidth: 150) {
                ZStack(alignment: .bottom) {
                    Ellipse().fill(PC.shade(0.10)).frame(width: 210, height: 26).blur(radius: 8).offset(y: 14)
                        .accessibilityHidden(true)
                    PCDial(value: score.map(Double.init), hue: Self.hue, size: 200, valueText: score.map { "\($0)" } ?? "–",
                           accessibilityName: "Ütem")
                }
            }
            // the dial speaks as on the old page; the figure stays silent
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(score.map { "Ütem: \($0) a százból — mennyire tartod a Rutin tervét" } ?? "Ütem: nincs Rutin vagy kevés a mérés")
            VStack(spacing: 4) {
                Text(h.headline).font(PCFont.group).foregroundStyle(PC.ink).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    // with data the sentence repeats the trend card and the goal's road: it is spoken, not shown
                    .accessibilityHint(store?.snapshot != nil ? h.sentence : "")
                if !h.sentence.isEmpty, store?.snapshot == nil {
                    Text(h.sentence).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            PCPrimaryButton("Súly rögzítése", symbol: "plus") { openPick(.quick(.weight)) }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

// MARK: - The explainer sheet

/// One of the page's two explainers („Honnan tudom, hogy pályán vagy?", „Honnan jön a testzsír és az izom?") on the
/// approved sheet ground, built like the score's explainer (`PScoreInfoSheet`): the glyph in the page's hue, the
/// title, the words as flat text (bold kept), a close button. No scene: the page behind it has one.
struct PSulyInfoSheet: View {
    let info: SulyInfo
    let hue: PCHue
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 12) {
                    PCGlyphSeat("scalemass.fill", hue: hue, size: 44)
                    Text(info.title).font(PCFont.display(25, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }
                }
                ForEach(Array(PSulyText.blocks(info.body).enumerated()), id: \.offset) { _, block in
                    ((try? AttributedString(markdown: block, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
                        .map(Text.init) ?? Text(block))
                        .font(.body).foregroundStyle(PC.ink).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, PC.margin).padding(.top, 26).padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .background { PCGround().ignoresSafeArea() }
        .environment(\.pcSkin, .test)
    }
}

/// The Porcelán page's own words (pure, tested in `PSulyTextTests`). The two explainers say what the old room's say,
/// in today's names: Rutin instead of „évad", Atlas instead of „Boop", the dial instead of „az orb".
enum PSulyText {
    static let rule = SulyInfo(title: "Honnan tudom, hogy pályán vagy?", body: """
A mérleg napról napra ugrál, ezért nem egy mérést nézek, hanem a **trendedet**: a méréseid kisimított vonalát, amit a szerver minden mérés után újraszámol.

A számlap azt mutatja, **mennyire tartod a Rutin tervezett ütemét**. A trended elmúlt négy hetének heti változását hasonlítom a terv heti üteméhez:

- pont a terv ütemén → **100**
- fele olyan gyorsan → **50**
- ha áll a súlyod, vagy rossz irányba megy → **0**
- ha gyorsabb a tervnél, az feleannyit von le, mint ha lassabb lenne — hogy nem túl gyors-e, azt a Rutin őrei nézik (az erőd és az izmod).

Tartó Rutinnál a sáv közepétől mért távolság adja a számot: a sávban 80–100, kívül egyre kevesebb.

Rutin nélkül nincs mit követni: akkor „–” áll a számlapon, a trended és a méréseid viszont itt vannak. A célt a Rutinban állítod.
""")

    static let body = SulyInfo(title: "Honnan jön a testzsír és az izom?", body: """
A Feelfit mérleg minden méréskor az Apple Egészségbe írja a testzsír százalékot és az izomtömeget; Atlas onnan olvassa, a telefonon.

Egy mérés sosem a te tested: a mérleg a lábadon átfolyó áram ellenállásából becsül, és ezt a hidratáltság is mozgatja. Ezért a **90 napos vonalat** nézd, nem egy pontot. Harminc napnál régebbi mérést már nem mondok „mostaninak”.

A BMI a trended súlyából és a profilod magasságából számolt szám — tájékoztató, izmos testnél félrevezet.
""")

    /// The text's paragraphs (blank-line separated), the words unchanged.
    static func blocks(_ text: String) -> [String] {
        text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    /// „Ma mérve" · „Tegnap mérve" · „3 napja mérve".
    static func when(_ daysAgo: Int) -> String {
        daysAgo <= 0 ? "Ma mérve" : (daysAgo == 1 ? "Tegnap mérve" : "\(daysAgo) napja mérve")
    }

    /// The weekly rate's spoken direction, the same thresholds as the old room's head.
    static func direction(_ rate: Double?) -> String {
        guard let rate else { return "a trendhez még kevés a mérés" }
        return rate < -0.05 ? "a trend tovább csúszik lefelé" : (rate > 0.05 ? "a trend felfelé megy" : "a trend áll")
    }

    /// The planned weekly rate beside the actual one („terv 0,4", with the plan's way when the trend runs the other way).
    static func planned(rate: Double?, plan: Double?) -> String? {
        guard let plan else { return nil }
        let wrongWay = rate.map { ($0 > 0) != (plan > 0) } ?? false
        return "terv \(sulyKg(abs(plan)))" + (wrongWay ? (plan > 0 ? " felfelé" : " lefelé") : "")
    }

    /// Weeks left on this pace to the goal; nil when the trend does not move towards it.
    static func weeksLeft(left: Double, rate: Double) -> Int? {
        abs(rate) > 0.01 && (left * rate) < 0 ? Int((abs(left) / abs(rate)).rounded(.up)) : nil
    }
}
