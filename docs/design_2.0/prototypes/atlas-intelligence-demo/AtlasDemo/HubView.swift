import SwiftUI
import BoopDesign

/// Every screen of the showcase.
enum DemoScreen: String, CaseIterable, Identifiable, Hashable {
    case living, dashboard, blocks, twin, discovery, experiment, agent, safety, vision, review, interaction

    var id: String { rawValue }

    var title: String {
        switch self {
        case .living: "Élő felület"
        case .dashboard: "Alkalmazkodó kezdőlap"
        case .blocks: "Válaszok kártyákkal"
        case .twin: "Digitális iker"
        case .discovery: "Felfedezések"
        case .experiment: "Saját kísérletek"
        case .agent: "Többlépéses tervek"
        case .safety: "Egészségvédelem"
        case .vision: "Dokumentum és mozgás"
        case .review: "Visszatekintés"
        case .interaction: "Beszéljünk erről"
        }
    }

    var line: String {
        switch self {
        case .living: "A felület hangulata és mozgása a napodhoz igazodik: reggel, edzés előtt, pihenőnapon, kímélő módban."
        case .dashboard: "A Ma oldal maga dönti el, mi kerüljön előre, és megmondja, miért."
        case .blocks: "A beszélgetésben a válasz alatt ellenőrzött számok, grafikonok és összehasonlítások jelennek meg."
        case .twin: "Mit tud és mit feltételez rólad az Atlas, honnan — és te mondod meg, mi maradjon."
        case .discovery: "Összefüggések a napjaidban, őszinte bizonyossággal és más lehetséges magyarázatokkal."
        case .experiment: "Egy ötletet néhány hétig kipróbálsz, és a saját napjaidból derül ki, működik-e."
        case .agent: "Több teendő egy jóváhagyással, lépésenként követve, visszavonhatóan."
        case .safety: "Minden javaslat és beírás átmegy egy egészségvédelmi ellenőrzésen."
        case .vision: "Lelet, mérlegkép, táblázat beolvasása előnézettel; mozdulatelemzés állóképekből."
        case .review: "A hét, a hónap vagy az év jelenetekben elmesélve, bizonyítékokkal."
        case .interaction: "Bármire rábökhetsz — grafikonra, felfedezésre, edzésre —, és arról beszélgettek tovább."
        }
    }

    var badge: DemoBadge {
        switch self {
        case .blocks, .discovery, .review: .improved
        case .safety: .safety
        default: .new
        }
    }

    var icon: String {
        switch self {
        case .living: "sun.horizon"
        case .dashboard: "rectangle.stack"
        case .blocks: "text.bubble"
        case .twin: "person.crop.circle.badge.questionmark"
        case .discovery: "sparkle.magnifyingglass"
        case .experiment: "flask"
        case .agent: "list.bullet.rectangle"
        case .safety: "shield.lefthalf.filled"
        case .vision: "doc.viewfinder"
        case .review: "film.stack"
        case .interaction: "hand.tap"
        }
    }

    var tone: VKHeroTone {
        switch self {
        case .living, .dashboard: .ma
        case .blocks, .interaction: .alvas
        case .twin, .review: .naplo
        case .discovery, .experiment: .regeneracio
        case .agent, .safety: .terheles
        case .vision: .kaja
        }
    }

    var hue: Color {
        switch self {
        case .living, .dashboard: VK.terheles2
        case .blocks, .interaction: VK.alvas2
        case .twin, .review: VK.terheles2
        case .discovery, .experiment: VK.regen2
        case .agent, .safety: VK.terheles
        case .vision: VKHue.kaja.light
        }
    }

    @ViewBuilder var page: some View {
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
            line: "A sikertelen lépés újra átmegy a biztonsági ellenőrzésen; ami már nem engedett, nem fut le.",
            screen: .agent, state: "retryRefused"),
    DemoFix(title: "Ha egy lépés most már megerősítést kérne",
            line: "Nem próbálja újra csendben, hanem új tervet ajánl, amit te hagysz jóvá.",
            screen: .agent, state: "retryNeedsYes"),
    DemoFix(title: "Újrapróbálás csak a visszavonási időn belül",
            line: "24 óra után a terv lezárul, nem futtatható újra.",
            screen: .agent, state: "retryExpired"),
    DemoFix(title: "Kevés napból nincs ítélet",
            line: "A kísérlet csak akkor mondja, hogy bevált, ha a különbség valószínűleg nem a véletlen műve.",
            screen: .experiment, state: "inconclusive"),
    DemoFix(title: "Kísérlet legfeljebb 28 napig",
            line: "A hosszabbítás sem viheti túl a biztonságos határon.",
            screen: .experiment, state: "extendTooLong"),
    DemoFix(title: "Szigorúbb felfedezés-statisztika",
            line: "A korrekció minden megvizsgált párra számol, nem csak a megmutatottakra.",
            screen: .discovery, state: "exploratory"),
    DemoFix(title: "Kikapcsolt adat nem szivárog át",
            line: "Öt helyen került át mégis — mostantól sehol: iker, kísérlet, felfedezés, élő felület, visszatekintés.",
            screen: .twin, state: "withheld"),
    DemoFix(title: "„Most ne tanulj” napjai kimaradnak",
            line: "A visszatekintés szövegébe sem kerül be, amit a szünet alatt írtál.",
            screen: .review, state: "dataOff"),
    DemoFix(title: "Indul kikapcsolt kísérletekkel is",
            line: "Ha a kísérletek ki vannak kapcsolva, a felfedezés ezt mondja, és nem omlik össze semmi.",
            screen: .discovery, state: "noTemplate"),
]

struct HubView: View {
    let open: (DemoScreen, String?) -> Void
    @AppStorage(VKAppearance.storageKey) private var look = VKAppearance.fallback.rawValue

    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                hero
                VStack(spacing: VK.gap) {
                    DemoExplain(note: "Ez egy bemutató app az Atlas Intelligencia minden új és javított képességéről, az app mostani kinézetével. "
                                + "Minden szám és szöveg kitalált példa; nem kapcsolódik a szerverhez, és semmit nem ment el. "
                                + "Minden képernyő tetején az Állapot sorban váltogathatod, mit lássál: normál, betöltés, üres, hiba, nincs net, kikapcsolt adat.")
                    VKSectionTitle("Új és bővített képességek")
                    ForEach(DemoScreen.allCases) { s in screenRow(s) }
                    VKSectionTitle("Javítva a független átnézés után")
                    VKCard(padding: 6) {
                        VStack(spacing: 0) {
                            ForEach(Array(fixes.enumerated()), id: \.element.id) { i, f in
                                fixRow(f)
                                if i < fixes.count - 1 { Divider().overlay(VK.hairline).padding(.leading, 52) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                VKBoopFace(size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bemutató").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                    Text("Atlas Intelligencia").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                        .minimumScaleFactor(0.7).lineLimit(1)
                }
            }
            Text("Tizenegy képesség, mindegyik több állapotban. Koppints egyre, és nézd meg, hogyan működik.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            VKSegments(["Sötét", "Világos"], selected: Binding(
                get: { look == VKAppearance.light.rawValue ? "Világos" : "Sötét" },
                set: { look = $0 == "Világos" ? VKAppearance.light.rawValue : VKAppearance.dark.rawValue }))
        }
        .padding(.horizontal, 16).padding(.top, 20).padding(.bottom, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { VKHeroPanel(tone: .ma) }
    }

    private func screenRow(_ s: DemoScreen) -> some View {
        Button { open(s, nil) } label: {
            HStack(alignment: .top, spacing: 14) {
                VKGlossIcon(symbol: s.icon, hue: s.hue, size: 22)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(s.title).font(.headline).foregroundStyle(VK.ink)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink3)
                    }
                    Text(s.line).font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    DemoBadgeView(badge: s.badge)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { VKCardBackground() }
            .contentShape(RoundedRectangle(cornerRadius: VK.cardRadius))
        }
        .buttonStyle(VKPressStyle())
        .accessibilityHint("Megnyitja a bemutatót")
    }

    private func fixRow(_ f: DemoFix) -> some View {
        Button { open(f.screen, f.state) } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "checkmark.seal.fill").font(.title3).foregroundStyle(VK.better).frame(width: 28)
                VStack(alignment: .leading, spacing: 3) {
                    Text(f.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Text(f.line).font(.footnote).foregroundStyle(VK.ink2).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Megnézem: \(f.screen.title)").font(.footnote.weight(.semibold)).foregroundStyle(f.screen.hue)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
