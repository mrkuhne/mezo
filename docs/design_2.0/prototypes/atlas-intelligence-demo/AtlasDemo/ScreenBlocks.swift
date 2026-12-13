import SwiftUI
import BoopDesign

// Válaszok kártyákkal (contract §3.1 generative UI): under the answer text Atlas shows typed blocks. The server supplies
// every number; the model only picks the kinds. Blocks arrive with the finished message. Example data invented.

private enum BlocksState: String, DemoState {
    case sleepTrend, loadRecovery, twoWeeks, daily, uncertain, refused, dataOff, streaming

    var label: String {
        switch self {
        case .sleepTrend: "Alvás trend"
        case .loadRecovery: "Terhelés és regeneráció"
        case .twoWeeks: "Két edzéshét"
        case .daily: "Mai összefoglaló"
        case .uncertain: "Hiányos adat"
        case .refused: "Kihagyott blokk"
        case .dataOff: "Kikapcsolt adat"
        case .streaming: "Válasz érkezik"
        }
    }

    var note: String {
        switch self {
        case .sleepTrend: "A válasz alatt ellenőrzött számok, egy 14 napos grafikon és egy megfigyelés jelenik meg. A forrásokat összecsukva találod."
        case .loadRecovery: "Két dolog együtt jár: ezt ki is mondja a kártya. Azt nem állítja, hogy az egyik okozza a másikat."
        case .twoWeeks: "Két hét egymás mellett, a változással, alatta a napok táblázata."
        case .daily: "A mai nap egy pillantásra, és egy kérdés: a választott lehetőség úgy megy el, mintha te írtad volna be."
        case .uncertain: "Kevés adatnál az Atlas a kötőjelet mutatja, nem tippel, és kimondja, hogy kevés az adat."
        case .refused: "Ha egy kártya olyat állítana, amit az adatok nem támasztanak alá, az Atlas elhagyja, és megmondja, miért. A többi kártya marad."
        case .dataOff: "Ha kikapcsoltál egy adatkört, az Atlas ezt kimondja, nem hallgatja el, és megmutatja, hol kapcsolhatod vissza."
        case .streaming: "A szöveg szavanként érkezik. A kártyák nem jönnek darabonként: a kész üzenettel együtt jelennek meg."
        }
    }

    var fix: String? {
        switch self {
        case .refused: "Egy elutasított kártya miatt nem esik szét az egész válasz: csak az az egy marad ki."
        case .dataOff: "A kikapcsolt adatkörről nem kérdez rá a háttérben, és ezt a válaszban meg is mondja."
        default: nil
        }
    }

    var question: String {
        switch self {
        case .sleepTrend: "Hogy alszom mostanában?"
        case .loadRecovery: "Összefügg a terhelésem a regenerációmmal?"
        case .twoWeeks: "Hasonlítsd össze az utolsó két edzéshetemet!"
        case .daily: "Mutasd a mai napomat!"
        case .uncertain: "Mennyit aludtam a hétvégén?"
        case .refused: "Miért aludtam rosszul tegnap?"
        case .dataOff: "Mennyit aludtam a héten?"
        case .streaming: "Hogy ment a múlt heti edzés?"
        }
    }
}

private let sleepDays: [Double?] = [7.2, 6.8, 7.5, 7.0, 6.4, 7.8, 8.1, 7.4, 7.0, 6.9, 7.6, 7.9, 7.3, 7.7]
private let loadDays: [Double?] = [62, 70, 55, 48, 74, 80, 40, 66, 72, 58, 44, 78, 82, 50]

struct BlocksScreen: View {
    @State private var state = BlocksState.initial(.sleepTrend)

    var body: some View {
        DemoPage(screen: .blocks, state: $state) { s in
            VStack(alignment: .leading, spacing: 16) {
                ChatUserBubble(text: s.question)
                answer(s)
            }
            composer
        }
    }

    @ViewBuilder
    private func answer(_ s: BlocksState) -> some View {
        switch s {
        case .sleepTrend:
            ChatAtlasAnswer(text: "Az elmúlt két hétben átlagosan 7 óra 20 percet aludtál, a szokásos sávodon belül. Itt vannak a számok.") {
                BlockCard(title: "Alvás, 14 nap", icon: "moon.stars", uncertainty: .low) {
                    MetricGroupBlock(items: [
                        MetricItem(label: "Átlag", value: "7,3", unit: "óra", delta: "+0,2 az előző két hétnél", good: true),
                        MetricItem(label: "Legrövidebb éjszaka", value: "6,4", unit: "óra"),
                        MetricItem(label: "Leghosszabb éjszaka", value: "8,1", unit: "óra"),
                        MetricItem(label: "Sávon belül", value: "11", unit: "nap a 14-ből"),
                    ])
                }
                BlockCard(title: "Alvás napról napra", icon: "chart.xyaxis.line") {
                    SeriesBlock(values: sleepDays, band: 7.0...8.5, hue: VK.alvas2, from: "nov. 30.", to: "dec. 13.",
                                caption: "A sáv a szokásos tartományod.")
                }
                BlockCard(title: "Megfigyelés", icon: "lightbulb") {
                    TextBlock(kind: .insight, text: "A hétvégéken átlagosan 7,9 órát aludtál, hétköznap 7,1 órát.")
                }
                BlockCard(title: "Honnan tudom?", icon: "doc.text.magnifyingglass") {
                    SourcesBlock(items: ["Alvásnapló: 14 éjszaka (nov. 30. – dec. 13.)", "Szokásos sáv: az elmúlt 60 nap átlaga"])
                }
            }
        case .loadRecovery:
            ChatAtlasAnswer(text: "Igen, a két dolog együtt jár nálad. Ez nem azt jelenti, hogy az egyik okozza a másikat.") {
                BlockCard(title: "Terhelés és regeneráció", icon: "arrow.left.arrow.right", uncertainty: .moderate) {
                    EvidenceBlock(statement: "Amikor a terhelésed magasabb volt, másnap a regenerációd általában alacsonyabb.",
                                  strength: "Közepes összefüggés", days: 14)
                }
                BlockCard(title: "Terhelés, 14 nap", icon: "chart.xyaxis.line") {
                    SeriesBlock(values: loadDays, band: 50...75, hue: VK.terheles2, from: "nov. 30.", to: "dec. 13.",
                                caption: "Magasabb érték: nagyobb terhelés.")
                }
                BlockCard(title: "Megfigyelés", icon: "lightbulb") {
                    TextBlock(kind: .insight, text: "A három legnehezebb napod után kétszer is gyengébb volt a regenerációd.")
                }
            }
        case .twoWeeks:
            ChatAtlasAnswer(text: "A múlt héten eggyel több edzésed volt, és kicsit nagyobb a terhelésed is.") {
                BlockCard(title: "Két hét egymás mellett", icon: "rectangle.split.2x1", uncertainty: .low) {
                    ComparisonBlock(left: "Előző hét", right: "Múlt hét", rows: [
                        CompareRow(label: "Edzések", a: "3", b: "4", delta: "+1", good: true),
                        CompareRow(label: "Összidő", a: "2 ó 40", b: "3 ó 25", delta: "+45 p", good: nil),
                        CompareRow(label: "Átlagos alvás", a: "7,1 ó", b: "7,4 ó", delta: "+0,3 ó", good: true),
                    ])
                }
                BlockCard(title: "Az edzések", icon: "tablecells") {
                    TableBlock(columns: ["Nap", "Edzés", "Idő"], rows: [
                        ["Hétfő", "Felsőtest", "52 p"], ["Szerda", "Láb", "58 p"], ["Péntek", "Hát és váll", "49 p"], ["Szombat", "Séta", "46 p"],
                    ])
                }
            }
        case .daily:
            ChatAtlasAnswer(text: "Ma eddig jól haladsz. Itt a nap egy pillantásra.") {
                BlockCard(title: "A mai nap", icon: "sun.max") {
                    MetricGroupBlock(items: [
                        MetricItem(label: "Alvás", value: "7,6", unit: "óra", delta: "a sávodban", good: true),
                        MetricItem(label: "Lépés", value: "4 120", unit: "eddig"),
                        MetricItem(label: "Víz", value: "5", unit: "pohár a 8-ból"),
                        MetricItem(label: "Teendők", value: "1", unit: "kész a 3-ból"),
                    ])
                }
                BlockCard(title: "Mi történt ma", icon: "clock") {
                    TimelineBlock(rows: [
                        TimelineEntry(time: "07:40", title: "Reggeli kitöltés", detail: "Kipihent vagy", icon: "checklist", color: VK.regen2),
                        TimelineEntry(time: "09:15", title: "Séta", detail: "28 perc", icon: "figure.walk", color: VK.terheles2),
                        TimelineEntry(time: "12:30", title: "Ebéd", detail: "Rögzítve", icon: "fork.knife", color: VK.alvas2),
                    ])
                }
                BlockCard(title: "Kérdés", icon: "questionmark.bubble") {
                    ChoiceBlock(question: "Mi legyen a mai edzéssel?", options: ["Marad a terv szerint", "Legyen könnyebb", "Hagyjuk ki mára"])
                }
            }
        case .uncertain:
            ChatAtlasAnswer(text: "A hétvégéről kevés alvásadatom van, ezért nem mondok számot.") {
                BlockCard(title: "Alvás, hétvége", icon: "moon.stars", uncertainty: .insufficient) {
                    MetricGroupBlock(items: [
                        MetricItem(label: "Átlag", value: "–", unit: "óra"),
                        MetricItem(label: "Mért éjszaka", value: "1", unit: "a 2-ből"),
                    ])
                    Text("Kevés az adat, ezért nem tudok megbízható átlagot mondani.")
                        .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        case .refused:
            ChatAtlasAnswer(text: "Pontos okot nem tudok mondani, de megmutatom, mit látok. Egy kártyát kihagytam.") {
                BlockCard(title: "Tegnap éjjel", icon: "moon.stars", uncertainty: .moderate) {
                    MetricGroupBlock(items: [
                        MetricItem(label: "Alvás", value: "6,1", unit: "óra", delta: "-1,2 az átlagodnál", good: false),
                        MetricItem(label: "Lefekvés", value: "00:20", unit: ""),
                    ])
                }
                BlockCard(title: "Megfigyelés", icon: "lightbulb") {
                    TextBlock(kind: .insight, text: "Tegnap 1 órával később feküdtél le a szokásosnál.")
                }
                RemovedBlockNote(text: "Egy kártyát kihagytam: azt állította volna, hogy a késői kávé okozta a rossz alvást. Ezt az adataid nem mutatják, csak azt, hogy a kettő egy napra esett. Ugyanígy kihagyok olyan számot is, ami nincs az adatok között.")
            }
        case .dataOff:
            ChatAtlasAnswer(text: "Az alvásodat most nem nézhetem meg, mert kikapcsoltad az alvásadatok használatát. Az edzésedről tudok mondani.") {
                DemoDataOffCard(domain: "alvás", text: "Amíg ki van kapcsolva, az Atlas nem olvassa az alvásadataidat, és nem is számol velük. Bármikor visszakapcsolhatod.")
                BlockCard(title: "Edzés, a héten", icon: "figure.strengthtraining.traditional", uncertainty: .low) {
                    MetricGroupBlock(items: [
                        MetricItem(label: "Edzések", value: "3", unit: "db"),
                        MetricItem(label: "Összidő", value: "2 ó 30", unit: ""),
                    ])
                }
            }
        case .streaming:
            ChatAtlasAnswer(text: "A múlt heti edzésed jól sikerült, a súlyaid közül három felment, és…", thinking: true) {
                DemoLoading(label: "A kártyák a kész üzenettel érkeznek", heights: [130])
            }
        }
    }

    private var composer: some View {
        HStack(spacing: 10) {
            Text("Írj Atlasnak…").font(.body).foregroundStyle(VK.ink3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background { Capsule().fill(VK.track) }
            Image(systemName: "arrow.up.circle.fill").font(.system(size: 32)).foregroundStyle(VK.ink3)
                .accessibilityLabel("Küldés")
        }
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Üzenetmező, csak bemutató")
    }
}
