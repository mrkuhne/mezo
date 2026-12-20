import SwiftUI
import BoopCore
import BoopDesign

/// **The Súly page in Atlas · Porcelán** (row 24, `mezo-r36n9.421.16`). Owner, 2026-12-19: one calm page with no
/// inner tabs, built after his reference picture: three small cards on the left (today's weight → the week page, the
/// weekly pace → the 12 weeks' drawer, body fat → the body drawer) with the scale figure large on the right; under them
/// one card with the verdict, Atlas's whole sentence and the weeks to the goal as a bar (→ the chat); the Rutin opens
/// from the 12 weeks' drawer. The head carries the bell and the settings. No pace dial and no log button
/// (the „+" logs weight). The same store (`SulyStore`), the same two explainers; no new logic. Opened by
/// the shell's room door (`.suly`) and by `SulyRoom` itself when the switch is on, so every entry lands here.
struct PTestWeightPage: View {
    let onBack: () -> Void

    @Environment(SulyStore.self) private var store: SulyStore?
    @Environment(\.openDestination) private var openDestination
    @Environment(\.openAccount) private var openAccount
    @Environment(\.openBell) private var openBell
    @Environment(CsengoModel.self) private var csengo: CsengoModel?
    @State private var info: SulyInfo?
    @State private var weekOpen = false
    @State private var curveOpen = false
    @State private var evadNext = false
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
                // back on the left; the explainer, the bell and the settings on the right, as on the main pages
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                Spacer(minLength: 8)
                PCRoundButton("info", label: PSulyText.rule.title, size: 40) { info = PSulyText.rule }
                PCBellButton(count: csengo?.count ?? 0) { openBell() }
                PCRoundButton("gearshape", label: "Beállítások", size: 40, weight: .regular) { openAccount() }
            }
            .frame(height: 48)
        } content: {
            PSulyTop(s: store?.snapshot, head: head, hue: Self.hue, openWeek: { weekOpen = true },
                     openCurve: { curveOpen = true }, openBody: { bodyOpen = true })
            if let store, let s = store.snapshot {
                VStack(spacing: PC.gap * 2) {
                    PSulyStatus(s: s, head: head, hue: Self.hue, store: store, ask: ask)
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
        .sheet(isPresented: $curveOpen, onDismiss: {
            // the drawer's Rutin door opens once the drawer is down
            if evadNext { evadNext = false; openDestination(.room(RoomEntry(.evad, tab: "Terv"))) }
        }) {
            if let s = store?.snapshot {
                PSulyCurveSheet(s: s, hue: Self.hue, openEvad: { evadNext = true; curveOpen = false }).pcSheetStyle([.large])
            }
        }
        .sheet(isPresented: $bodyOpen) {
            if let store { PSulyBodySheet(store: store, hue: Self.hue, ask: ask).pcSheetStyle([.large]) }
        }
        .navigationDestination(isPresented: $weekOpen) {
            PSulyHetPage(store: store, hue: Self.hue, onBack: { weekOpen = false }).vkPage()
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

    // MARK: - The head's words (shown while there is no data, spoken with it)

    private var head: SulyHead {
        if let store, store.snapshot != nil { return store.head }
        if let p = store?.problem {
            return SulyHead(headline: "A súlyodat most nem érem el",
                            sentence: p == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.")
        }
        return SulyHead(headline: "A súlyod", sentence: "Töltöm a trendedet…")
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

/// The Porcelán page's own words (pure, tested in `PSulyAlvasTests`). The two explainers say what the old room's say,
/// in today's names: Rutin instead of „évad", Atlas instead of „Boop"; the pace score left with the dial (owner 2026-12-19).
enum PSulyText {
    static let rule = SulyInfo(title: "Honnan tudom, hogy pályán vagy?", body: """
A mérleg napról napra ugrál, ezért nem egy mérést nézek, hanem a **trendedet**: a méréseid kisimított vonalát, amit a szerver minden mérés után újraszámol.

A **tempód** a trended elmúlt négy hetének heti változása. Ezt mérem a Rutin tervezett heti üteméhez: ha közel jársz hozzá, pályán vagy; ha lassabb vagy gyorsabb, azt is megmondom. Hogy nem túl gyors-e, azt a Rutin őrei nézik (az erőd és az izmod).

Tartó Rutinnál azt nézem, a trended a tartó sávon belül van-e.

Rutin nélkül nincs mit követni: a trended és a méréseid viszont itt vannak. A célt a Rutinban állítod.
""")

    static let body = SulyInfo(title: "Honnan jön a testzsír és az izom?", body: """
A Feelfit mérleg minden méréskor az Apple Egészségbe írja a testzsír százalékot és az izomtömeget; Atlas onnan olvassa, a telefonon.

Egy mérés sosem a te tested: a mérleg a lábadon átfolyó áram ellenállásából becsül, és ezt a hidratáltság is mozgatja. Ezért azt nézd, **mennyit változott 90 nap alatt**, ne egy mérést. Harminc napnál régebbi mérést már nem mondok „mostaninak”.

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
