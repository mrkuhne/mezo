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
        case .uncertain: "Kevés adatnál Atlas a kötőjelet mutatja, nem tippel, és kimondja, hogy kevés az adat."
        case .refused: "Ha egy kártya olyat állítana, amit az adatok nem támasztanak alá, Atlas elhagyja, és megmondja, miért. A többi kártya marad."
        case .dataOff: "Ha kikapcsoltál egy adatkört, Atlas ezt kimondja, nem hallgatja el, és megmutatja, hol kapcsolhatod vissza."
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

    var answer: String {
        switch self {
        case .sleepTrend: "Az elmúlt két hétben átlagosan 7,3 órát aludtál, a szokásos sávodon belül. Itt vannak a számok."
        case .loadRecovery: "Igen, a két dolog együtt jár nálad. Ez nem azt jelenti, hogy az egyik okozza a másikat."
        case .twoWeeks: "A múlt héten eggyel több edzésed volt, és kicsit nagyobb a terhelésed is."
        case .daily: "Ma eddig jól haladsz. Itt a nap egy pillantásra."
        case .uncertain: "A hétvégéről kevés alvásadatom van, ezért nem mondok számot."
        case .refused: "Pontos okot nem tudok mondani, de megmutatom, mit látok. Egy kártyát kihagytam."
        case .dataOff: "Az alvásodat most nem nézhetem meg, mert kikapcsoltad az alvásadatok használatát. Az edzésedről tudok mondani."
        case .streaming: "A múlt heti edzésed jól sikerült, a súlyaid közül három felment, és…"
        }
    }
}

private let sleepDays: [Double] = [7.2, 6.8, 7.5, 7.0, 6.4, 7.8, 8.1, 7.4, 7.0, 6.9, 7.6, 7.9, 7.3, 7.7]
private let loadDays: [Double] = [62, 70, 55, 48, 74, 80, 40, 66, 72, 58, 44, 78, 82, 50]

struct BlocksScreen: View {
    @State private var state = BlocksState.initial(.sleepTrend)

    var body: some View {
        DemoPage(screen: .blocks, state: $state) { s in
            question(s.question)
            HStack(alignment: .top, spacing: 10) {
                PCAtlasMark(size: 22).padding(.top, 2)
                Text(s.answer).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            blocks(s)
            BlocksComposer()
        }
    }

    private func question(_ text: String) -> some View {
        HStack {
            Spacer(minLength: 50)
            Text(text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background { PCPressed(radius: 22) }
        }
    }

    @ViewBuilder
    private func blocks(_ s: BlocksState) -> some View {
        switch s {
        case .sleepTrend:
            BlocksHero(symbol: "moon.fill", title: "Alvás, 14 nap", hue: .lavender, level: .sure) {
                BlocksBig(value: "7,3", unit: "óra átlag", delta: "0,2 az előző két hétnél", good: true, up: true)
                BlocksMetrics(items: [("Legrövidebb éjszaka", "6,4 óra"), ("Leghosszabb éjszaka", "8,1 óra"),
                                      ("Sávon belül", "11 nap a 14-ből")])
            }
            BlocksCard(symbol: "chart.bar.fill", title: "Alvás és a szokásos sávod", hue: .lavender) {
                BlocksSeries(values: sleepDays, band: 7.0...8.5, hue: .lavender, from: "nov. 30.", to: "dec. 13.")
            }
            BlocksInsight(text: "A hétvégéken átlagosan 7,9 órát aludtál, hétköznap 7,1 órát.", hue: .lavender)
            BlocksSources(items: ["Alvásnapló: 14 éjszaka (nov. 30. – dec. 13.)", "Szokásos sáv: az elmúlt 60 nap átlaga"])
        case .loadRecovery:
            BlocksHero(symbol: "chart.bar.fill", title: "Terhelés és regeneráció", hue: .load) {
                Text("Amikor a terhelésed magasabb volt, másnap a regenerációd általában alacsonyabb.")
                    .font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                DemoFlow {
                    DemoTag(text: "Közepes összefüggés", hue: .load)
                    DemoTag(text: "14 nap alapján")
                }
                DemoFinePrint(text: "Együtt jár, de ez nem bizonyítja, hogy az egyik okozza a másikat.")
            }
            BlocksCard(symbol: "dumbbell.fill", title: "Terhelés a szokásos sávodhoz mérve", hue: .load) {
                BlocksSeries(values: loadDays, band: 50...75, hue: .load, from: "nov. 30.", to: "dec. 13.")
            }
            BlocksInsight(text: "A három legnehezebb napod után kétszer is gyengébb volt a regenerációd.", hue: .load)
        case .twoWeeks:
            BlocksHero(symbol: "dumbbell.fill", title: "Két hét egymás mellett", hue: .load, level: .sure) {
                BlocksCompare(label: "Edzések", left: "Előző hét", right: "Múlt hét", a: (3, "3"), b: (4, "4"), delta: "1", good: true)
                BlocksCompare(label: "Összidő", left: "Előző hét", right: "Múlt hét", a: (160, "2 óra 40 perc"), b: (205, "3 óra 25 perc"), delta: "45 perc", good: nil)
                BlocksCompare(label: "Átlagos alvás", left: "Előző hét", right: "Múlt hét", a: (7.1, "7,1 óra"), b: (7.4, "7,4 óra"), delta: "0,3 óra", good: true)
            }
            BlocksCard(symbol: "calendar", title: "Az edzések", hue: .load) {
                ForEach([("Hétfő", "Felsőtest", "52 perc"), ("Szerda", "Láb", "58 perc"), ("Péntek", "Hát és váll", "49 perc"), ("Szombat", "Séta", "46 perc")], id: \.0) { r in
                    BlocksRow(lead: r.0, title: r.1, trailing: r.2)
                }
            }
        case .daily:
            BlocksHero(symbol: "sun.max.fill", title: "A mai nap", hue: .recovery) {
                BlocksMetrics(items: [("Alvás", "7,6 óra, a sávodban"), ("Lépés", "4 120 eddig"),
                                      ("Víz", "5 pohár a 8-ból"), ("Teendők", "1 kész a 3-ból")])
            }
            BlocksCard(symbol: "clock", title: "Mi történt ma", hue: .recovery) {
                BlocksRow(lead: "7:40", title: "Reggeli kitöltés", trailing: "Kipihent vagy")
                BlocksRow(lead: "9:15", title: "Séta", trailing: "28 perc")
                BlocksRow(lead: "12:30", title: "Ebéd", trailing: "Rögzítve")
            }
            BlocksChoice(question: "Mi legyen a mai edzéssel?", options: ["Marad a terv szerint", "Legyen könnyebb", "Hagyjuk ki mára"])
        case .uncertain:
            BlocksHero(symbol: "moon.fill", title: "Alvás, hétvége", hue: .lavender, level: .thin) {
                BlocksBig(value: "–", spoken: "Nincs átlag")
                BlocksMetrics(items: [("Mért éjszaka", "1 a 2-ből")])
                Text("Kevés az adat, ezért nem tudok megbízható átlagot mondani.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        case .refused:
            BlocksHero(symbol: "moon.fill", title: "Tegnap éjjel", hue: .lavender, level: .medium) {
                BlocksBig(value: "6,1", unit: "óra alvás", delta: "1,2 órával az átlagod alatt", good: false)
                BlocksMetrics(items: [("Lefekvés", "0:20")])
            }
            BlocksInsight(text: "Tegnap 1 órával később feküdtél le a szokásosnál.", hue: .lavender)
            PCWell {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "minus.circle").foregroundStyle(PC.ink3).accessibilityHidden(true)
                    Text("Egy kártyát kihagytam: azt állította volna, hogy a késői kávé okozta a rossz alvást. Ezt az adataid nem mutatják, csak azt, hogy a kettő egy napra esett. Ugyanígy kihagyok olyan számot is, ami nincs az adatok között.")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        case .dataOff:
            BlocksDataOff()
            BlocksHero(symbol: "dumbbell.fill", title: "Edzés, a héten", hue: .load, level: .sure) {
                BlocksBig(value: "3", unit: "edzés")
                BlocksMetrics(items: [("Összidő", "2 óra 30 perc")])
            }
        case .streaming:
            DemoLoading(count: 1)
            DemoFinePrint(text: "A kártyák a kész üzenettel érkeznek.")
        }
    }
}

private struct BlocksComposer: View {
    @Environment(\.demoOpen) private var open

    var body: some View {
        HStack(spacing: 10) {
            Text("Írj Atlasnak…").font(PCFont.body).foregroundStyle(PC.ink3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background { PCPressed(radius: 22) }
            PCRoundButton("arrow.up", label: "Küldés", size: 44) { open("Beszélgetés") }
        }
        .pcNarrow()
    }
}

/// The switched-off domain, said once: the answer above already explains what it means.
private struct BlocksDataOff: View {
    @Environment(\.demoOpen) private var open

    var body: some View {
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "lock.fill", title: "Kikapcsolva: alvás", hue: .neutral)
                PCSecondaryButton("Adathasználat beállítása", symbol: "gearshape") { open("Adathasználat") }
            }
        }
    }
}

/// The answer's first card: the page's one coloured card.
private struct BlocksHero<Content: View>: View {
    let symbol: String
    let title: String
    let hue: PCHue
    var level: DemoCertainty? = nil
    @ViewBuilder var content: Content
    var body: some View {
        PCTile(tint: hue, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                DemoCardHead(symbol: symbol, title: title, hue: hue)
                content
                if let level { DemoCertaintyPill(level: level) }
            }
        }
    }
}

/// A read-only block in a well.
private struct BlocksCard<Content: View>: View {
    let symbol: String
    let title: String
    let hue: PCHue
    @ViewBuilder var content: Content
    var body: some View {
        PCWell {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: symbol, title: title, hue: hue)
                content
            }
        }
    }
}

private struct BlocksBig: View {
    let value: String
    var unit: String? = nil
    var delta: String? = nil
    var good: Bool? = nil
    /// The change's direction, drawn as a small arrow before the plain number.
    var up: Bool? = nil
    var spoken: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value).font(PCFont.number(48, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                    .accessibilityLabel(spoken ?? value)
                if let unit { Text(unit).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
            }
            if let delta {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if let up {
                        Image(systemName: up ? "arrow.up" : "arrow.down").font(.caption.weight(.bold))
                            .accessibilityLabel(up ? "több" : "kevesebb")
                    }
                    Text(delta).font(PCFont.footnote.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(good == nil ? PC.ink2 : (good! ? PC.better : PC.worseText))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Label and value pairs, one under the other so nothing is squeezed.
private struct BlocksMetrics: View {
    let items: [(String, String)]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items, id: \.0) { m in
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        label(m.0); Spacer(minLength: 0); value(m.1)
                    }
                    VStack(alignment: .leading, spacing: 2) { label(m.0); value(m.1) }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
    private func label(_ t: String) -> some View {
        Text(t).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
    }
    private func value(_ t: String) -> some View {
        Text(t).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
    }
}

/// One line over the usual band, first and last day under it.
private struct BlocksSeries: View {
    let values: [Double]
    let band: ClosedRange<Double>
    let hue: PCHue
    let from: String
    let to: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Canvas { ctx, size in
                let lo = min(values.min() ?? 0, band.lowerBound), hi = max(values.max() ?? 1, band.upperBound)
                let pad = max((hi - lo) * 0.12, 0.001)
                func y(_ v: Double) -> CGFloat { size.height * CGFloat(1 - (v - lo + pad) / (hi - lo + 2 * pad)) }
                let zone = CGRect(x: 0, y: y(band.upperBound), width: size.width, height: y(band.lowerBound) - y(band.upperBound))
                ctx.fill(Path(roundedRect: zone, cornerRadius: 6), with: .color(hue.strong.opacity(0.18)))
                let step = (size.width - 12) / CGFloat(max(values.count - 1, 1))
                var line = Path()
                for (i, v) in values.enumerated() {
                    let p = CGPoint(x: 6 + CGFloat(i) * step, y: y(v))
                    if i == 0 { line.move(to: p) } else { line.addLine(to: p) }
                }
                ctx.stroke(line, with: .color(hue.strong), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                if let last = values.last {
                    let p = CGPoint(x: size.width - 6, y: y(last))
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10)), with: .color(hue.strong))
                }
            }
            .frame(height: 110)
            .accessibilityLabel("Grafikon a szokásos sávoddal, \(from) és \(to) között")
            HStack {
                Text(from)
                Spacer()
                Text(to)
            }
            .font(PCFont.footnote).foregroundStyle(PC.ink3)
        }
    }
}

private struct BlocksInsight: View {
    let text: String
    let hue: PCHue
    var body: some View {
        BlocksCard(symbol: "sparkles", title: "Megfigyelés", hue: hue) {
            Text(text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct BlocksSources: View {
    let items: [String]
    @State private var open = false
    var body: some View {
        PCWell {
            VStack(alignment: .leading, spacing: 8) {
                Button { withAnimation(.smooth(duration: 0.25)) { open.toggle() } } label: {
                    HStack(spacing: 8) {
                        PCSymbol("doc.text.fill", size: 22).accessibilityHidden(true)
                        Text("Honnan tudom?").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: open ? "chevron.up" : "chevron.down").font(.footnote.weight(.bold))
                            .foregroundStyle(PC.ink3).accessibilityHidden(true)
                    }
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPlain())
                .accessibilityValue(open ? "nyitva" : "csukva")
                if open {
                    ForEach(items, id: \.self) { t in
                        Text(t).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

/// One measure in two periods: a bar each on the same scale, the change beside the name.
private struct BlocksCompare: View {
    let label: String
    let left: String
    let right: String
    let a: (Double, String)
    let b: (Double, String)
    let delta: String
    let good: Bool?
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DemoFlow {
                Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Image(systemName: "arrow.up").font(.caption.weight(.bold))
                    Text(delta).font(PCFont.bodyStrong)
                }
                .foregroundStyle(good == true ? PC.better : PC.ink2)
            }
            row(left, a, dim: true)
            row(right, b, dim: false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(left) \(a.1), \(right) \(b.1), \(delta) növekedés")
    }
    private func row(_ name: String, _ v: (Double, String), dim: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            DemoFlow {
                Text(name).font(PCFont.footnote).foregroundStyle(PC.ink3)
                Text(v.1).font(PCFont.footnote.weight(.semibold)).foregroundStyle(dim ? PC.ink2 : PC.ink)
            }
            PCBar(fraction: v.0 / max(a.0, b.0), hue: .load, height: 6).opacity(dim ? 0.45 : 1)
        }
    }
}

private struct BlocksRow: View {
    let lead: String
    let title: String
    let trailing: String
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(lead).font(PCFont.footnote).foregroundStyle(PC.ink3).frame(minWidth: 56, alignment: .leading)
                Text(title).font(PCFont.body).foregroundStyle(PC.ink)
                Spacer(minLength: 8)
                Text(trailing).font(PCFont.footnote).foregroundStyle(PC.ink2)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(lead).font(PCFont.footnote).foregroundStyle(PC.ink3)
                Text(title).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Text(trailing).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct BlocksChoice: View {
    let question: String
    let options: [String]
    @State private var picked: String?
    var body: some View {
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                Text(question).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                DemoFlow {
                    ForEach(options, id: \.self) { o in PCChip(o, selected: picked == o) { picked = o } }
                }
                if let picked {
                    Text("Elküldve: „\(picked)”").font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
