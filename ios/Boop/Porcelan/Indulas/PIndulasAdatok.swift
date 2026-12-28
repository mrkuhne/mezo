import SwiftUI
import BoopCore
import BoopDesign

// MARK: - 3. Az adataid: Health, the 60-day import, what it already shows, the calendar

/// 13 · „Kössük össze az Egészséget". One way on (Apple's rule for a page before a system dialog), and a quiet way round.
struct PIEgeszsegPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage("Kössük össze az Egészséget", why: "Csak olvasom, semmit nem írok bele.", scene: "osszekotes",
                   mark: m.mark, onBack: m.backAction) {
            VStack(alignment: .leading, spacing: 18) {
                PIFactRow(symbol: "bed.double.fill", title: "Alvás", line: "Mikor és mennyit alszol.")
                PIFactRow(symbol: "figure.run", title: "Mozgás és pulzus", line: "Lépések, edzések, nyugalmi pulzus.")
                PIFactRow(symbol: "scalemass.fill", title: "Súly", line: "Amit a mérleged oda ír.")
            }
            PCAtlasNote(text: "Amikor az iPhone megkérdezi, mennyi adatot adjon, a teljeset válaszd: így látom mind a 60 napot.")
        } foot: {
            PCStepFoot("Tovább", busy: m.busy, quiet: "Most kihagyom", onQuiet: { m.skipHealth() }) { Task { await m.connectHealth() } }
        }
    }
}

/// 14 · „Behúzom az elmúlt 60 napot": the dial fills, the counts run; done, nothing found, or failed.
struct PIBehuzasPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        let i = m.imp
        PCStepPage(Self.title(i.state), scene: "kave", mark: m.mark, onBack: i.state == .running ? nil : m.backAction) {
            switch i.state {
            case .running, .done:
                PCDial(value: i.fraction * 100, hue: .action, size: 150, valueText: "\(Int((i.fraction * 100).rounded()))", unit: "%",
                       accessibilityName: "Behúzás")
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
                // at the accessibility sizes three tiles side by side would break the words: they stack
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { counts(i) }
                    VStack(spacing: 10) { counts(i) }
                }
            case .empty:
                PCWell(padding: 18, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Nem találtam adatot.").font(PCFont.tile).foregroundStyle(PC.ink)
                        Text("Az Egészség appban: Megosztás › Appok › Atlas, és kapcsold be, amit látni engedsz.")
                            .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            case .failed:
                PCWell(padding: 18, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Most nem sikerült behúzni.").font(PCFont.tile).foregroundStyle(PC.ink)
                        Text("Az adataid megvannak az Egészségben, később is behúzom.")
                            .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } foot: {
            switch i.state {
            case .running: PCStepFoot("Tovább", disabled: true) {}
            case .done: PCStepFoot("Tovább") { m.next() }
            case .empty: PCStepFoot("Újra megnézem", quiet: "Tovább nélküle", onQuiet: { m.next() }) { Task { await m.startImport() } }
            case .failed: PCStepFoot("Újra próbálom", quiet: "Most kihagyom", onQuiet: { m.skipImport() }) { Task { await m.startImport() } }
            }
        }
        .sensoryFeedback(.success, trigger: i.state) { _, now in now == .done }
    }

    static func title(_ s: IndulasImport.State) -> String {
        switch s {
        case .running: "Behúzom az elmúlt 60 napot"
        case .done: "Megvan az elmúlt 60 nap"
        case .empty: "Üres még az Egészség"
        case .failed: "Megakadt a behúzás"
        }
    }

    @ViewBuilder private func counts(_ i: IndulasImport) -> some View {
        count(i.nights, "éjszaka")
        count(i.days, "nap")
        count(i.workouts, "edzés")
    }

    private func count(_ n: Int, _ name: String) -> some View {
        PCWell(padding: 14) {
            VStack(spacing: 2) {
                Text("\(n)").font(PCFont.number(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .contentTransition(.numericText())
                Text(name).font(PCFont.footnote).foregroundStyle(PC.ink2).lineLimit(1).fixedSize()
            }
            .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .combine)
    }
}

/// 15 · „Ezt már látom rólad": two or three things the person's own 60 days show, each with the chart that proves it.
struct PILatomPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage("Ezt már látom rólad", why: m.insights.isEmpty ? nil : "A saját adataidból, nem átlagemberekéből.",
                   mark: m.mark, onBack: m.backAction) {
            if m.insights.isEmpty {
                PIInsightSurface {
                    Text("Még kevés az adat: \(m.imp.nights) éjszakát látok, 14 kell az első összefüggéshez.")
                        .font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    Text("Addig is mindent rögzítek, és szólok, amint látok valamit.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                PCCarousel(items: m.insights, pageWidthFraction: 0.9) { PIInsightCard(insight: $0) }
            }
        } foot: {
            PCStepFoot("Tovább") { m.next() }
        }
    }
}

/// Atlas's surface (with the Atlas mark), as a card that carries a chart.
struct PIInsightSurface<Content: View>: View {
    @Environment(\.accessibilityReduceTransparency) private var solid
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                PCAtlasMark(size: 26)
                Text("ATLAS").font(PCFont.display(11, .semibold, relativeTo: .caption2)).tracking(2.4).foregroundStyle(PC.actionText)
            }
            .accessibilityHidden(true)
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            let shape = RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)
            shape.fill(LinearGradient(colors: [PC.coolSoft, solid ? PC.tile.opacity(0.7) : PCGlass.pane, PC.warmSoft], startPoint: .topLeading, endPoint: .bottomTrailing))
                .background(shape.fill(solid ? PC.tile : PCGlass.paneLow))
                .overlay(shape.strokeBorder(PC.rim, lineWidth: 1))
        }
    }
}

struct PIInsightCard: View {
    let insight: IndulasInsight
    var body: some View {
        PIInsightSurface {
            chart.frame(minHeight: 190, alignment: .bottom).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)   // grows with the text, never out of the card
            Text(insight.sentence).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            Text(insight.basis).font(PCFont.footnote).foregroundStyle(PC.ink3)
        }
        .frame(minHeight: 330, alignment: .top)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var chart: some View {
        switch insight.chart {
        case .columns(let columns, let marked, let badge):
            PCColumns(columns, marked: marked, badge: badge, height: 104, summary: "")
        case .line(let values, let from, let to):
            VStack(spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(from).font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink2)
                    Spacer()
                    Text(to).font(PCFont.number(34, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                }
                PCSpark(values: values, hue: .action).frame(height: 96)
                HStack {
                    Text("60 napja").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    Spacer()
                    Text("most").font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
            }
            .accessibilityHidden(true)
        case .band(let from, let to, let usual):
            PIBedBand(from: from, to: to, usual: usual).accessibilityHidden(true)
        case .numbers(let numbers):
            HStack(alignment: .bottom, spacing: 18) {
                ForEach(numbers, id: \.label) { n in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(n.value).font(PCFont.number(34, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                            .minimumScaleFactor(0.6).lineLimit(1)
                        Text(n.label).font(PCFont.footnote).foregroundStyle(PC.ink3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

/// The evening's clock from 20:00 to 03:00 as a pressed groove: the span the bedtimes fall in, filled, and a bead at the
/// usual one.
struct PIBedBand: View {
    let from: Int, to: Int, usual: Int
    /// Minutes after 20:00, so the evening reads left to right across midnight.
    private func x(_ minute: Int) -> Double { Double((minute - 20 * 60 + 1440) % 1440) / Double(7 * 60) }
    var body: some View {
        VStack(spacing: 10) {
            Text(piClock(usual)).font(PCFont.number(34, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            GeometryReader { geo in
                let w = geo.size.width
                let a = min(max(x(from), 0), 1) * w, b = min(max(x(to), 0), 1) * w, u = min(max(x(usual), 0), 1) * w
                ZStack(alignment: .leading) {
                    Capsule().fill(PC.shade(0.06).shadow(.inner(color: PC.shade(0.16), radius: 3, y: 1)))
                    Capsule().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(b - a, 14)).offset(x: a)
                    Circle().fill(.white).frame(width: 22, height: 22).shadow(color: PC.shade(0.25), radius: 3, y: 1)
                        .offset(x: u - 11)
                }
            }
            .frame(height: 26)
            HStack {
                ForEach(["20:00", "22:00", "0:00", "2:00"], id: \.self) { t in
                    Text(t).font(PCFont.footnote).foregroundStyle(PC.ink3)
                    if t != "2:00" { Spacer() }
                }
            }
        }
    }
}

/// 16 · „A naptárad is számít".
struct PINaptarPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage("A naptárad is számít", why: "Ebből látom, mennyi időd marad edzésre és evésre.", scene: "naptar",
                   mark: m.mark, onBack: m.backAction) {
            VStack(alignment: .leading, spacing: 18) {
                PIFactRow(symbol: "calendar", title: "Mit látok belőle", line: "Mikor vagy foglalt, és mikor van szabad sávod.")
                PIFactRow(symbol: "clock.fill", title: "Mire használom", line: "Edzést és étkezést a szabad sávokba ajánlok.")
            }
        } foot: {
            PCStepFoot("Tovább", busy: m.busy) { Task { await m.connectCalendar() } }
        }
    }
}
