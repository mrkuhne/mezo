import SwiftUI
import BoopDesign

// Visszatekintés (contract §3.9): a period told as a vertical sequence of scenes, one idea each, lead first, quiet last.
// Example data invented.

private enum ReviewState: String, DemoState {
    case trainingWeek, restWeek, sparse, month, year, dataOff, loading

    var label: String {
        switch self {
        case .trainingWeek: "Edzéses hét"
        case .restWeek: "Pihenős hét"
        case .sparse: "Kevés adat"
        case .month: "Hónap"
        case .year: "Év"
        case .dataOff: "Kikapcsolt adat és szünet"
        case .loading: "Betöltés"
        }
    }

    var note: String {
        switch self {
        case .trainingWeek: "Egy sűrű edzéshét jelenetekben elmesélve: az összefoglaló nagyobb, a legvégén pedig csendes lezárás jön."
        case .restWeek: "Pihenős héten kevesebb jelenet van, és a hangnem nyugodt: a pihenés itt nem kudarc."
        case .sparse: "Ha alig írtál fel valamit, az Atlas ezt mondja ki, és azt, mit érdemes naplózni. Ez nem hibaképernyő."
        case .month: "A hónap ugyanígy épül fel, de a trend az előző hónaphoz hasonlít."
        case .year: "Az évnél új jelenet is van: a „Pillanatok”, az év emlékezetes pillanataival."
        case .dataOff: "Itt két dolog maradt ki: a kikapcsolt alvás, és a „Most ne tanulj” szünet napjai. A visszatekintés kimondja, mi hiányzik."
        case .loading: "A cím már látszik, és minden várt jelenetnek van helyőrzője."
        }
    }

    var fix: String? {
        self == .dataOff
            ? "A „Most ne tanulj” szünet napjai és az akkor írt jegyzetek kimaradnak a visszatekintésből, a kikapcsolt adat pedig sehol nem számít bele."
            : nil
    }
}

private struct Pack {
    let title: String
    let prev: String
    let lead: String
    let leadCert: DemoUncertainty
    let metrics: [MetricItem]
    let events: [TimelineEntry]
    let milestones: [String]
    let cmpLeft: String
    let cmpRight: String
    let cmp: [CompareRow]
    let routines: [(String, Double)]
    let quote: String
    let watch: String
    var moments: [String] = []
}

private func ev(_ t: String, _ title: String, _ d: String, _ icon: String, _ c: Color) -> TimelineEntry {
    TimelineEntry(time: t, title: title, detail: d, icon: icon, color: c)
}

private let training = Pack(
    title: "Heti áttekintés: dec. 7. – dec. 13.", prev: "dec. 7–13. a dec. 1–6. héthez képest",
    lead: "Sűrű edzéshét volt: négyszer edzettél, és közben az alvásod is stabil maradt.", leadCert: .low,
    metrics: [MetricItem(label: "Edzés", value: "4", unit: "alkalom", delta: "+1", good: true),
              MetricItem(label: "Átlagos alvás", value: "7:24", unit: "óra", delta: "+0:12", good: true),
              MetricItem(label: "Nyugalmi pulzus", value: "56", unit: "/perc", delta: "−1", good: true),
              MetricItem(label: "Lépés naponta", value: "8 420", unit: "", delta: "−300", good: false)],
    events: [ev("Hétfő", "Felsőtest edzés", "62 perc, a szokásosnál nehezebb", "figure.strengthtraining.traditional", VK.terheles2),
             ev("Szerda", "Hosszú futás", "7 km, könnyű tempóban", "figure.run", VK.regen2),
             ev("Péntek", "Rövid éjszaka", "5 óra 40 perc alvás", "moon.zzz", VK.alvas2)],
    milestones: ["Először emelted 80 kg-ra a fekvenyomást.", "Három hete egyetlen edzés sem maradt ki."],
    cmpLeft: "Előző hét", cmpRight: "Ez a hét",
    cmp: [CompareRow(label: "Edzés (alkalom)", a: "3", b: "4", delta: "+1", good: true),
          CompareRow(label: "Alvás (óra)", a: "7:12", b: "7:24", delta: "+0:12", good: true),
          CompareRow(label: "Lépés (nap)", a: "8 720", b: "8 420", delta: "−300", good: false)],
    routines: [("Esti nyújtás", 0.71), ("Reggeli kitöltés", 0.86)],
    quote: "Szerdán nagyon jól esett a futás, pedig nem volt kedvem.",
    watch: "A péntek éjszakai rövid alvás után szombaton alacsonyabb volt az energiád. Érdemes a nehéz edzés után korábban lefeküdni.")

private let rest = Pack(
    title: "Heti áttekintés: nov. 30. – dec. 6.", prev: "nov. 30. – dec. 6. a megelőző héthez képest",
    lead: "Pihenős hét volt: egyszer edzettél, és a regenerálódásra jutott idő. Ez a terv része.", leadCert: .low,
    metrics: [MetricItem(label: "Edzés", value: "1", unit: "alkalom", delta: "−2", good: nil),
              MetricItem(label: "Átlagos alvás", value: "7:48", unit: "óra", delta: "+0:25", good: true),
              MetricItem(label: "Nyugalmi pulzus", value: "55", unit: "/perc", delta: "−2", good: true),
              MetricItem(label: "Lépés naponta", value: "6 900", unit: "", delta: "−1 100", good: nil)],
    events: [ev("Kedd", "Pihenőnap", "Nincs edzés, hosszabb alvás", "bed.double", VK.regen2),
             ev("Csütörtök", "Könnyű séta", "45 perc, nyugodt tempó", "figure.walk", VK.regen2)],
    milestones: [],
    cmpLeft: "Előző hét", cmpRight: "Ez a hét",
    cmp: [CompareRow(label: "Edzés (alkalom)", a: "3", b: "1", delta: "−2"),
          CompareRow(label: "Alvás (óra)", a: "7:23", b: "7:48", delta: "+0:25", good: true)],
    routines: [("Esti nyújtás", 0.57), ("Reggeli kitöltés", 0.71)],
    quote: "Jó volt végre kicsit lassítani.",
    watch: "Ha jövő héten újra edzel, fokozatosan told vissza a terhelést, hogy a pulzusod ne ugorjon meg.")

private let month = Pack(
    title: "Havi áttekintés: november", prev: "november az októberhez képest",
    lead: "Egyenletes hónap volt: 13 edzés, jó alvás, és két kisebb kihagyás a hónap közepén.", leadCert: .low,
    metrics: [MetricItem(label: "Edzés", value: "13", unit: "alkalom", delta: "+2", good: true),
              MetricItem(label: "Átlagos alvás", value: "7:18", unit: "óra", delta: "+0:08", good: true),
              MetricItem(label: "Nyugalmi pulzus", value: "57", unit: "/perc", delta: "−1", good: true),
              MetricItem(label: "Napi kitöltés", value: "22", unit: "nap", delta: "+4", good: true)],
    events: [ev("Nov. 9.", "Új edzésterv", "Négynapos felosztásra váltottál", "list.bullet.clipboard", VK.terheles2),
             ev("Nov. 17.", "Beteg nap", "Két napot kihagytál, kímélő móddal", "cross.case", VK.regen2),
             ev("Nov. 28.", "Személyes csúcs", "Guggolás 100 kg", "trophy", VK.terheles2)],
    milestones: ["Elérted a 100 kg-os guggolást.", "Egy hónap alatt 22 napon töltötted ki a reggelit."],
    cmpLeft: "Október", cmpRight: "November",
    cmp: [CompareRow(label: "Edzés (alkalom)", a: "11", b: "13", delta: "+2", good: true),
          CompareRow(label: "Alvás (óra)", a: "7:10", b: "7:18", delta: "+0:08", good: true),
          CompareRow(label: "Kitöltött nap", a: "18", b: "22", delta: "+4", good: true)],
    routines: [("Esti nyújtás", 0.63), ("Reggeli kitöltés", 0.73)],
    quote: "Novemberben végre kialakult egy ritmus.",
    watch: "A hónap második felében csökkent a nyújtás. Ha fontos, érdemes újra a naptáradba tenni.")

private let year = Pack(
    title: "Éves áttekintés: 2026", prev: "2026 a 2025-höz képest",
    lead: "Az év a ritmus megtalálásáról szólt: több edzés, rendszeresebb alvás, és egyre több naplózott nap.", leadCert: .moderate,
    metrics: [MetricItem(label: "Edzés", value: "118", unit: "alkalom", delta: "+31", good: true),
              MetricItem(label: "Átlagos alvás", value: "7:09", unit: "óra", delta: "+0:21", good: true),
              MetricItem(label: "Nyugalmi pulzus", value: "57", unit: "/perc", delta: "−3", good: true),
              MetricItem(label: "Naplózott nap", value: "241", unit: "nap", delta: "+88", good: true)],
    events: [ev("Március", "Edzéstervet váltottál", "Heti háromról négy edzésre", "list.bullet.clipboard", VK.terheles2),
             ev("Augusztus", "Nyári szünet", "Két hét pihenés utazás közben", "sun.max", VK.regen2),
             ev("November", "Személyes csúcs", "Guggolás 100 kg", "trophy", VK.terheles2)],
    milestones: ["100 kg a guggolásban.", "Száz edzés fölött az évben.", "Egy hónap, amikor minden reggel kitöltöttél."],
    cmpLeft: "2025", cmpRight: "2026",
    cmp: [CompareRow(label: "Edzés (alkalom)", a: "87", b: "118", delta: "+31", good: true),
          CompareRow(label: "Alvás (óra)", a: "6:48", b: "7:09", delta: "+0:21", good: true)],
    routines: [("Esti nyújtás", 0.52), ("Reggeli kitöltés", 0.66)],
    quote: "Idén tanultam meg, hogy a pihenés is edzés.",
    watch: "Az év végén kevesebb a naplózott nap. Egy kis rutin a karácsonyi szünetre is jól jönne.",
    moments: ["A márciusi első 5 km-es futásod.", "Az augusztusi tengerparti hét, telefon nélkül.", "A novemberi 100 kg."])

private enum Scene: String {
    case summary = "Összefoglaló", numbers = "Fő számok", events = "Fontos események", milestones = "Mérföldkövek",
         trend = "Trend", discoveries = "Felfedezések", experiments = "Kísérletek eredménye", routines = "Rutinok",
         moments = "Pillanatok", wrote = "Amit írtál", watch = "Mire figyelj", next = "Következő lépések"
    var icon: String {
        switch self {
        case .summary: "text.alignleft"
        case .numbers: "number"
        case .events: "calendar"
        case .milestones: "flag.checkered"
        case .trend: "chart.line.uptrend.xyaxis"
        case .discoveries: "sparkle.magnifyingglass"
        case .experiments: "flask"
        case .routines: "repeat"
        case .moments: "camera.aperture"
        case .wrote: "quote.opening"
        case .watch: "eye"
        case .next: "arrow.turn.down.right"
        }
    }
    var narrative: String {
        switch self {
        case .summary: ""
        case .numbers: "A legfontosabb számok az időszakról."
        case .events: "Ami kiemelkedett, sorrendben."
        case .milestones: "Amit először vagy utoljára értél el."
        case .trend: "Az előző időszakhoz hasonlítva."
        case .discoveries: "Egy összefüggés, ami az időszakban megerősödött."
        case .experiments: "Egy saját kísérleted lezárult."
        case .routines: "Mennyire tartottad a megszokott rendet."
        case .moments: "Az év emlékezetes pillanatai."
        case .wrote: "A saját szavaid, változtatás nélkül."
        case .watch: "Egy dolog, amire érdemes odafigyelni."
        case .next: "Innen így mehetsz tovább; semmi nem indul el, amíg te el nem indítod."
        }
    }
}

struct ReviewScreen: View {
    @State private var state = ReviewState.initial(.trainingWeek)
    @State private var custom = false
    @State private var toast: String?
    @State private var pick: String?

    private var periodBinding: Binding<String> {
        Binding(
            get: {
                switch state {
                case .month: custom ? "Egyéni" : "Hónap"
                case .year: "Év"
                default: "Hét"
                }
            },
            set: { p in
                custom = p == "Egyéni"
                switch p {
                case "Hét": state = .trainingWeek
                case "Hónap", "Egyéni": state = .month
                default: state = .year
                }
            })
    }

    var body: some View {
        DemoPage(screen: .review, state: $state) { s in
            VKSegments(["Hét", "Hónap", "Év", "Egyéni"], selected: periodBinding)
            if s == .loading { loading } else { storyboard(s) }
        }
        .vkToast($toast)
        .onChange(of: state) { pick = nil }
    }

    private func pack(_ s: ReviewState) -> Pack {
        switch s {
        case .trainingWeek: training
        case .restWeek, .dataOff: rest
        case .month: custom ? customPack : month
        case .year: year
        default: training
        }
    }

    private var customPack: Pack {
        let p = month
        return Pack(title: "Egyéni időszak: nov. 10. – dec. 4.", prev: "az előző, ugyanilyen hosszú időszakhoz képest", lead: p.lead,
                    leadCert: p.leadCert, metrics: p.metrics, events: p.events, milestones: p.milestones, cmpLeft: "Előző",
                    cmpRight: "Ez", cmp: p.cmp, routines: p.routines, quote: p.quote, watch: p.watch)
    }

    private func scenes(_ s: ReviewState) -> [Scene] {
        switch s {
        case .trainingWeek: [.summary, .numbers, .events, .milestones, .trend, .discoveries, .experiments, .routines, .wrote, .watch, .next]
        case .restWeek: [.summary, .numbers, .events, .trend, .routines, .wrote, .watch, .next]
        case .sparse: [.summary, .next]
        case .month: [.summary, .numbers, .events, .milestones, .trend, .discoveries, .experiments, .routines, .watch, .next]
        case .year: [.summary, .numbers, .events, .milestones, .moments, .trend, .discoveries, .routines, .wrote, .watch, .next]
        case .dataOff: [.summary, .numbers, .trend, .watch, .next]
        case .loading: []
        }
    }

    private var loading: some View {
        VStack(alignment: .leading, spacing: VK.gap) {
            Text("Heti áttekintés: dec. 7. – dec. 13.").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
            DemoLoading(label: "A jelenetek töltődnek", heights: [150, 110, 110, 90, 90])
        }
    }

    // MARK: storyboard

    @ViewBuilder private func storyboard(_ s: ReviewState) -> some View {
        let p = s == .sparse ? sparsePack : pack(s)
        Text(s == .sparse ? "Heti áttekintés: dec. 7. – dec. 13." : p.title)
            .font(.title3.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        if s == .dataOff { dataOffNote }
        ForEach(scenes(s), id: \.self) { sc in sceneCard(sc, s, p) }
        if s == .dataOff {
            DemoFinePrint(text: "A kihagyott adatok miatt a kép hiányos; ezt a bizonytalanság jelzi.", icon: "questionmark.circle")
        }
    }

    private var sparsePack: Pack { rest }

    private var dataOffNote: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "eye.slash").font(.headline).foregroundStyle(VK.ink2)
                    Text("Mi maradt ki").font(.headline).foregroundStyle(VK.ink)
                    Spacer(minLength: 0)
                    UncertaintyChip(level: .moderate)
                }
                Text("Az alvás ki van kapcsolva, ezért kimaradt. 2 nap „Most ne tanulj” szünet nem számít bele, és az akkor írt jegyzeteid sem kerülnek a szövegbe.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                VKButton("Adathasználat beállítása", primary: false, icon: "slider.horizontal.3", height: 44) {}.vkHug()
            }
        }
    }

    @ViewBuilder private func sceneCard(_ sc: Scene, _ s: ReviewState, _ p: Pack) -> some View {
        let lead = sc == .summary
        let quiet = sc == .next
        VKCard(padding: lead ? 20 : 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: sc.icon).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                    Text(sc.rawValue).font(lead ? .headline : .subheadline.weight(.semibold)).foregroundStyle(lead ? VK.ink : VK.ink2)
                    Spacer(minLength: 0)
                    if lead { UncertaintyChip(level: s == .sparse ? .high : (s == .dataOff ? .moderate : p.leadCert)) }
                }
                if lead {
                    Text(summaryText(s, p)).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                } else if !sc.narrative.isEmpty {
                    Text(sc.narrative).font(.footnote).foregroundStyle(quiet ? VK.ink3 : VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                sceneBody(sc, s, p)
                if s != .sparse || lead {
                    Button { toast = "Itt indulna a beszélgetés erről: \(sc.rawValue.lowercased())." } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "bubble.left")
                            Text("Beszéljünk erről")
                        }
                        .font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2).frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .opacity(quiet ? 0.92 : 1)
    }

    private func summaryText(_ s: ReviewState, _ p: Pack) -> String {
        switch s {
        case .sparse: "Erre a hétre alig van rögzített adat, ezért most nincs mit összehasonlítani. Ez nem baj: csak keveset tudok mondani."
        case .dataOff: "Ez a hét nyugodt volt: egyszer edzettél, és a pulzusod alacsony maradt. Az alvásról nem tudok mondani semmit."
        default: p.lead
        }
    }

    @ViewBuilder private func sceneBody(_ sc: Scene, _ s: ReviewState, _ p: Pack) -> some View {
        switch sc {
        case .summary: EmptyView()
        case .numbers:
            MetricGroupBlock(items: s == .dataOff ? p.metrics.filter { $0.label != "Átlagos alvás" } : p.metrics)
        case .events: TimelineBlock(rows: p.events)
        case .milestones:
            VStack(alignment: .leading, spacing: 8) {
                ForEach(p.milestones, id: \.self) { m in TextBlock(kind: .insight, text: m) }
            }
        case .trend:
            ComparisonBlock(left: p.cmpLeft, right: p.cmpRight,
                            rows: s == .dataOff ? p.cmp.filter { !$0.label.hasPrefix("Alvás") } : p.cmp)
        case .discoveries:
            EvidenceBlock(statement: "Ha többet alszol, másnap jellemzően energikusabb vagy.", strength: "Elég erős", days: 34)
        case .experiments:
            VStack(alignment: .leading, spacing: 8) {
                Text("Esti képernyőmentes óra").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                HStack(spacing: 8) {
                    DemoTag("Nem eldönthető", color: VK.ink2)
                    UncertaintyChip(level: .high)
                }
                Text("A 14 nap alatt nem látszott biztos különbség. Ez nem azt jelenti, hogy nincs hatása.")
                    .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        case .routines:
            VStack(alignment: .leading, spacing: 12) {
                ForEach(p.routines, id: \.0) { r in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(r.0).font(.subheadline).foregroundStyle(VK.ink)
                            Spacer()
                            Text("\(Int(r.1 * 100)) %").font(.subheadline.monospacedDigit()).foregroundStyle(VK.ink2)
                        }
                        VKTickBar(fraction: r.1, hue: VK.regen2)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        case .moments:
            VStack(alignment: .leading, spacing: 8) {
                ForEach(p.moments, id: \.self) { m in TextBlock(kind: .insight, text: m) }
            }
        case .wrote:
            HStack(alignment: .top, spacing: 10) {
                Rectangle().fill(VK.ink3).frame(width: 3)
                VStack(alignment: .leading, spacing: 4) {
                    Text("„\(p.quote)”").font(.body.italic()).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    Text("Te írtad").font(.caption).foregroundStyle(VK.ink3)
                }
            }
        case .watch: TextBlock(kind: .recommendation, text: s == .dataOff ? "Ha az alvást újra bekapcsolod, pontosabb képet tudok adni a pihenésről." : p.watch)
        case .next:
            FlowChips(options: s == .sparse ? ["Mit naplózzak?", "Melyik időszakról van adat?"] : ["Mutasd a jövő heti tervet", "Mit érdemes másképp csinálnom?"],
                      picked: $pick)
        }
    }
}
