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
                HStack(spacing: 10) {
                    count(i.nights, "éjszaka")
                    count(i.days, "nap")
                    count(i.workouts, "edzés")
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

    private func count(_ n: Int, _ name: String) -> some View {
        PCWell(padding: 14) {
            VStack(spacing: 2) {
                Text("\(n)").font(PCFont.number(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .contentTransition(.numericText())
                Text(name).font(PCFont.footnote).foregroundStyle(PC.ink2)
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

/// Atlas's surface (the pearl), as a card that carries a chart.
struct PIInsightSurface<Content: View>: View {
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
            shape.fill(LinearGradient(colors: [PC.coolSoft, PC.tile.opacity(0.7), PC.warmSoft], startPoint: .topLeading, endPoint: .bottomTrailing))
                .background(shape.fill(PC.tile))
                .overlay(shape.strokeBorder(PC.rim, lineWidth: 1))
                .shadow(color: PC.shade(0.06), radius: 10, x: 0, y: 5)
        }
    }
}

struct PIInsightCard: View {
    let insight: IndulasInsight
    var body: some View {
        PIInsightSurface {
            chart.frame(height: 190, alignment: .bottom).frame(maxWidth: .infinity)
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
