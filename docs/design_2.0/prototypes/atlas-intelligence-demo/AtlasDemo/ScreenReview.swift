import SwiftUI
import BoopDesign

// Visszatekintés (contract §3.9): a period told as a vertical sequence of scenes, one idea each, lead first, quiet last.
// The week already lives in the app as Heti tanulás; month, year and a custom period are the new part, so they lead.
// Walks are not counted as training. Example data invented.

private enum ReviewState: String, DemoState {
    case month, year, trainingWeek, restWeek, sparse, dataOff, loading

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
        case .sparse: "Ha alig írtál fel valamit, Atlas ezt mondja ki, és azt, mit érdemes naplózni. Ez nem hibaképernyő."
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

private struct ReviewNumber: Identifiable {
    var id: String { label }
    let label: String
    let value: String
    var unit: String = ""
    let before: String
    /// nil = neither good nor bad.
    var good: Bool? = nil
}

private struct ReviewEvent: Identifiable {
    var id: String { when + title }
    let when: String
    let title: String
    let detail: String
    let symbol: String
    let hue: PCHue
}

private struct ReviewChart {
    let title: String
    let status: String
    let symbol: String
    let hue: PCHue
    let values: [Double?]
    let labels: [String]
    var average: Double? = nil
    var format: (Double) -> String = { "\(Int($0))" }
    let spoken: String
    var caption: String? = nil
}

private struct ReviewPack {
    let title: String
    let prev: String
    let lead: String
    var certainty: DemoCertainty = .sure
    let numbers: [ReviewNumber]
    let trend: ReviewChart
    let events: [ReviewEvent]
    var milestones: [String] = []
    let routines: [(String, Double)]
    var quote: String = ""
    let watch: String
    var moments: [String] = []
}

private let reviewTraining = ReviewPack(
    title: "Dec. 7–13.", prev: "az előző héthez képest",
    lead: "Sűrű edzéshét volt: négyszer edzettél, és közben az alvásod is stabil maradt.",
    numbers: [ReviewNumber(label: "Edzés", value: "4", unit: "alkalom", before: "3", good: true),
              ReviewNumber(label: "Alvás átlag", value: "7:24", unit: "óra", before: "7:12", good: true),
              ReviewNumber(label: "Nyugalmi pulzus", value: "56", unit: "/perc", before: "57", good: true),
              ReviewNumber(label: "Lépés naponta", value: "8 420", before: "8 720", good: false)],
    trend: ReviewChart(title: "Alvás éjszakánként", status: "Stabil, egy rövid éjszakával", symbol: "moon.fill", hue: .lavender,
                       values: [7.6, 7.75, 7.5, 7.6, 5.67, 7.9, 7.8], labels: ["H", "K", "Sze", "Cs", "P", "Szo", "V"], average: 7.4,
                       format: { String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",") },
                       spoken: "Alvás óra naponta, átlag 7 óra 24 perc, pénteken 5 óra 40 perc"),
    events: [ReviewEvent(when: "Hétfő", title: "Felsőtest edzés", detail: "62 perc, a szokásosnál nehezebb", symbol: "dumbbell.fill", hue: .load),
             ReviewEvent(when: "Szerda", title: "Hosszú futás", detail: "7 km, könnyű tempóban", symbol: "figure.run", hue: .recovery),
             ReviewEvent(when: "Péntek", title: "Rövid éjszaka", detail: "5 óra 40 perc alvás", symbol: "moon.fill", hue: .lavender)],
    milestones: ["Először emelted 80 kg-ra a fekvenyomást.", "Három hete egyetlen edzés sem maradt ki."],
    routines: [("Esti nyújtás", 0.71), ("Reggeli kitöltés", 0.86)],
    quote: "Szerdán nagyon jól esett a futás, pedig nem volt kedvem.",
    watch: "A péntek éjszakai rövid alvás után szombaton alacsonyabb volt az energiád. Érdemes a nehéz edzés után korábban lefeküdni.")

private let reviewRest = ReviewPack(
    title: "Nov. 30. – dec. 6.", prev: "a megelőző héthez képest",
    lead: "Pihenős hét volt: egyszer edzettél, és a regenerálódásra jutott idő. Ez a terv része.",
    numbers: [ReviewNumber(label: "Edzés", value: "1", unit: "alkalom", before: "3"),
              ReviewNumber(label: "Alvás átlag", value: "7:48", unit: "óra", before: "7:23", good: true),
              ReviewNumber(label: "Nyugalmi pulzus", value: "55", unit: "/perc", before: "57", good: true),
              ReviewNumber(label: "Lépés naponta", value: "6 900", before: "8 000")],
    trend: ReviewChart(title: "Alvás éjszakánként", status: "Több pihenés", symbol: "moon.fill", hue: .lavender,
                       values: [7.5, 8.2, 7.9, 7.6, 7.4, 8.1, 7.9], labels: ["H", "K", "Sze", "Cs", "P", "Szo", "V"], average: 7.8,
                       format: { String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",") },
                       spoken: "Alvás óra naponta, átlag 7 óra 48 perc"),
    events: [ReviewEvent(when: "Kedd", title: "Pihenőnap", detail: "Nincs edzés, hosszabb alvás", symbol: "bed.double.fill", hue: .recovery),
             ReviewEvent(when: "Csütörtök", title: "Könnyű séta", detail: "45 perc, nem számít edzésnek", symbol: "figure.walk", hue: .recovery)],
    routines: [("Esti nyújtás", 0.57), ("Reggeli kitöltés", 0.71)],
    quote: "Jó volt végre kicsit lassítani.",
    watch: "Ha jövő héten újra edzel, fokozatosan told vissza a terhelést, hogy a pulzusod ne ugorjon meg.")

private let reviewMonth = ReviewPack(
    title: "November", prev: "az októberhez képest",
    lead: "Egyenletes hónap volt: 13 edzés, jó alvás, és két kisebb kihagyás a hónap közepén.",
    numbers: [ReviewNumber(label: "Edzés", value: "13", unit: "alkalom", before: "11", good: true),
              ReviewNumber(label: "Alvás átlag", value: "7:18", unit: "óra", before: "7:10", good: true),
              ReviewNumber(label: "Nyugalmi pulzus", value: "57", unit: "/perc", before: "58", good: true),
              ReviewNumber(label: "Kitöltött nap", value: "22", unit: "nap", before: "18", good: true)],
    trend: ReviewChart(title: "Edzések hetente", status: "Összesen 13, séta nélkül", symbol: "dumbbell.fill", hue: .load,
                       values: [4, 3, 2, 4], labels: ["1. hét", "2. hét", "3. hét", "4. hét"],
                       spoken: "Edzések hetente: 4, 3, 2, 4"),
    events: [ReviewEvent(when: "Nov. 9.", title: "Új edzésterv", detail: "Négynapos felosztásra váltottál", symbol: "checklist", hue: .load),
             ReviewEvent(when: "Nov. 17.", title: "Beteg nap", detail: "Két napot kihagytál, kímélő móddal", symbol: "thermometer", hue: .recovery),
             ReviewEvent(when: "Nov. 28.", title: "Személyes csúcs", detail: "Guggolás 100 kg", symbol: "trophy.fill", hue: .load)],
    milestones: ["Elérted a 100 kg-os guggolást.", "Egy hónap alatt 22 napon töltötted ki a reggelit."],
    routines: [("Esti nyújtás", 0.63), ("Reggeli kitöltés", 0.73)],
    quote: "Novemberben végre kialakult egy ritmus.",
    watch: "A hónap második felében csökkent a nyújtás. Ha fontos, érdemes újra a naptáradba tenni.")

private let reviewCustom = ReviewPack(
    title: "Nov. 10. – dec. 4.", prev: "az előző, ugyanilyen hosszú időszakhoz képest",
    lead: "Ebben az időszakban egyenletesen edzettél, a kihagyás a beteg napokra esett.",
    numbers: [ReviewNumber(label: "Edzés", value: "11", unit: "alkalom", before: "10", good: true),
              ReviewNumber(label: "Alvás átlag", value: "7:20", unit: "óra", before: "7:11", good: true),
              ReviewNumber(label: "Nyugalmi pulzus", value: "57", unit: "/perc", before: "58", good: true),
              ReviewNumber(label: "Kitöltött nap", value: "19", unit: "nap", before: "16", good: true)],
    trend: ReviewChart(title: "Edzések hetente", status: "Összesen 11, séta nélkül", symbol: "dumbbell.fill", hue: .load,
                       values: [3, 2, 3, 3], labels: ["nov. 10.", "nov. 17.", "nov. 24.", "dec. 1."],
                       spoken: "Edzések hetente: 3, 2, 3, 3"),
    events: [ReviewEvent(when: "Nov. 17.", title: "Beteg nap", detail: "Két napot kihagytál, kímélő móddal", symbol: "thermometer", hue: .recovery),
             ReviewEvent(when: "Nov. 28.", title: "Személyes csúcs", detail: "Guggolás 100 kg", symbol: "trophy.fill", hue: .load)],
    milestones: ["Elérted a 100 kg-os guggolást."],
    routines: [("Esti nyújtás", 0.61), ("Reggeli kitöltés", 0.76)],
    watch: "A beteg napok után fokozatosan tért vissza a terhelés. Ez jó minta, érdemes megtartani.")

private let reviewYear = ReviewPack(
    title: "2026", prev: "2025-höz képest",
    lead: "Az év a ritmus megtalálásáról szólt: több edzés, rendszeresebb alvás, és egyre több naplózott nap.", certainty: .medium,
    numbers: [ReviewNumber(label: "Edzés", value: "118", unit: "alkalom", before: "87", good: true),
              ReviewNumber(label: "Alvás átlag", value: "7:09", unit: "óra", before: "6:48", good: true),
              ReviewNumber(label: "Nyugalmi pulzus", value: "57", unit: "/perc", before: "60", good: true),
              ReviewNumber(label: "Naplózott nap", value: "241", unit: "nap", before: "153", good: true)],
    trend: ReviewChart(title: "Edzések havonta", status: "Összesen 118, séta nélkül", symbol: "dumbbell.fill", hue: .load,
                       values: [6, 7, 11, 10, 11, 9, 10, 4, 11, 14, 13, 12],
                       labels: ["J", "F", "M", "Á", "M", "J", "J", "A", "S", "O", "N", "D"],
                       spoken: "Edzések havonta januártól: 6, 7, 11, 10, 11, 9, 10, 4, 11, 14, 13, 12",
                       caption: "Januártól decemberig"),
    events: [ReviewEvent(when: "Március", title: "Edzéstervet váltottál", detail: "Heti háromról négy edzésre", symbol: "checklist", hue: .load),
             ReviewEvent(when: "Augusztus", title: "Nyári szünet", detail: "Két hét pihenés utazás közben", symbol: "sun.max.fill", hue: .recovery),
             ReviewEvent(when: "November", title: "Személyes csúcs", detail: "Guggolás 100 kg", symbol: "trophy.fill", hue: .load)],
    milestones: ["100 kg a guggolásban.", "Száz edzés fölött az évben.", "Egy hónap, amikor minden reggel kitöltöttél."],
    routines: [("Esti nyújtás", 0.52), ("Reggeli kitöltés", 0.66)],
    quote: "Idén tanultam meg, hogy a pihenés is edzés.",
    watch: "Az év végén kevesebb a naplózott nap. Egy kis rutin a karácsonyi szünetre is jól jönne.",
    moments: ["A márciusi első 5 km-es futásod.", "Az augusztusi tengerparti hét, telefon nélkül.", "A novemberi 100 kg."])

private enum ReviewScene: String {
    case numbers = "Fő számok", trend = "Trend", events = "Fontos események", milestones = "Mérföldkövek",
         discoveries = "Felfedezések", experiments = "Kísérlet eredménye", routines = "Rutinok",
         moments = "Pillanatok", wrote = "Amit írtál", watch = "Mire figyelj", next = "Következő lépések"
}

struct ReviewScreen: View {
    @State private var state = ReviewState.initial(.month)
    @State private var custom = UserDefaults.standard.bool(forKey: "demoCustom")
    @State private var toast: String?
    @State private var pick: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        DemoPage(screen: .review, state: $state) { s in
            periodPicker(s)
            if s == .loading {
                Text(reviewTraining.title).font(PCFont.display(28)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                DemoLoading(count: 5)
            } else {
                storyboard(s)
            }
        }
        .modifier(PCToast(text: $toast))
        .onChange(of: state) { _, s in
            pick = nil
            if s != .month { custom = false }
        }
    }

    // MARK: Period

    private func periodPicker(_ s: ReviewState) -> some View {
        let selected: String = switch s {
        case .month: custom ? "Egyéni" : "Hónap"
        case .year: "Év"
        default: "Hét"
        }
        return VStack(alignment: .leading, spacing: 4) {
            DemoFlow(spacing: 8) {
                ForEach(["Hét", "Hónap", "Év", "Egyéni"], id: \.self) { p in
                    PCChip(p, selected: p == selected) {
                        custom = p == "Egyéni"
                        state = switch p {
                        case "Hét": .trainingWeek
                        case "Év": .year
                        default: .month
                        }
                    }
                }
            }
            DemoFinePrint(text: "A heti rész a Heti tanulásban már megvan; a hónap, az év és az egyéni időszak az új.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pack(_ s: ReviewState) -> ReviewPack {
        switch s {
        case .restWeek, .dataOff: reviewRest
        case .month: custom ? reviewCustom : reviewMonth
        case .year: reviewYear
        default: reviewTraining
        }
    }

    private func scenes(_ s: ReviewState) -> [ReviewScene] {
        switch s {
        case .trainingWeek: [.numbers, .trend, .events, .milestones, .discoveries, .experiments, .routines, .wrote, .watch, .next]
        case .restWeek: [.numbers, .trend, .events, .routines, .wrote, .watch, .next]
        case .sparse: [.next]
        case .month: custom ? [.numbers, .trend, .events, .milestones, .routines, .watch, .next]
            : [.numbers, .trend, .events, .milestones, .discoveries, .experiments, .routines, .watch, .next]
        case .year: [.numbers, .trend, .events, .milestones, .moments, .discoveries, .routines, .wrote, .watch, .next]
        case .dataOff: [.numbers, .trend, .watch, .next]
        case .loading: []
        }
    }

    // MARK: Storyboard

    @ViewBuilder private func storyboard(_ s: ReviewState) -> some View {
        let p = pack(s)
        hero(s, p)
        if s == .month && custom { customRange }
        if s == .dataOff { dataOffNote }
        ForEach(scenes(s), id: \.self) { sc in scene(sc, s, p) }
    }

    private func hero(_ s: ReviewState, _ p: ReviewPack) -> some View {
        let title = s == .sparse ? reviewTraining.title : p.title
        let lead: String = switch s {
        case .sparse: "Erre a hétre alig van rögzített adat, ezért most nincs mit összehasonlítani. Ez nem baj: csak keveset tudok mondani."
        case .dataOff: "Ez a hét nyugodt volt: egyszer edzettél, és a pulzusod alacsony maradt. Az alvásról nem tudok mondani semmit."
        default: p.lead
        }
        let level: DemoCertainty = s == .sparse ? .thin : (s == .dataOff ? .medium : p.certainty)
        return PCSceneCard(hue: .sky, scene: "naptar", object: "pc-obj-naplo", fallback: "book.closed.fill", height: 172, share: 0.4) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(PCFont.display(24)).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                DemoCertaintyPill(level: level)
            }
        } foot: {
            VStack(alignment: .leading, spacing: 10) {
                Text(lead).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if s != .sparse { talk("az összefoglalóról", titled: true) }
            }
        }
    }

    private var customRange: some View {
        PCWell {
            HStack(alignment: .top, spacing: 12) {
                PCStat("Ettől", value: "nov. 10.", size: 20)
                PCStat("Eddig", value: "dec. 4.", size: 20)
                Spacer(minLength: 0)
                Button { toast = "Itt választanál két napot a naptárból." } label: {
                    PCSymbol("calendar", size: 26).frame(width: 44, height: 44)
                }
                .buttonStyle(PCPlain())
                .accessibilityLabel("Időszak választása")
            }
        }
    }

    private var dataOffNote: some View {
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "lock.fill", title: "Mi maradt ki", status: "Alvás és 2 szünetes nap", hue: .neutral)
                Text("Az alvás ki van kapcsolva, ezért kimaradt. 2 nap „Most ne tanulj” szünet nem számít bele, és az akkor írt jegyzeteid sem kerülnek a szövegbe.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                PCSecondaryButton(typeSize.isAccessibilitySize ? "Beállítás" : "Adathasználat beállítása", symbol: "gearshape") {}
            }
        }
    }

    /// A scene card: the Ma-card head, a small „Beszéljünk erről" button, the evidence.
    private func card<C: View>(_ sc: ReviewScene, symbol: String, status: String?, hue: PCHue, title: String? = nil,
                               @ViewBuilder content: () -> C) -> some View {
        PCTile {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 8) {
                    DemoCardHead(symbol: symbol, title: title ?? sc.rawValue, status: status, hue: hue)
                    talk("erről: \((title ?? sc.rawValue).lowercased())")
                }
                content()
            }
        }
    }

    @ViewBuilder private func talk(_ about: String, titled: Bool = false) -> some View {
        if titled && !typeSize.isAccessibilitySize {
            PCSecondaryButton("Beszéljünk erről", symbol: "bubble.left.fill") { toast = "Itt indulna a beszélgetés \(about)." }
        } else {
            Button { toast = "Itt indulna a beszélgetés \(about)." } label: {
                Image(systemName: "bubble.left").font(.body.weight(.semibold)).foregroundStyle(PC.ink2)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(PCPlain())
            .accessibilityLabel("Beszéljünk \(about)")
        }
    }

    @ViewBuilder private func scene(_ sc: ReviewScene, _ s: ReviewState, _ p: ReviewPack) -> some View {
        switch sc {
        case .numbers:
            card(sc, symbol: "chart.bar.fill", status: "A régi érték \(p.prev)", hue: .sky) {
                ReviewNumbers(items: s == .dataOff ? p.numbers.filter { $0.label != "Alvás átlag" } : p.numbers)
            }
        case .trend:
            if s == .dataOff {
                card(sc, symbol: "dumbbell.fill", status: "A két pontozott nap szünet volt", hue: .load, title: "Edzés percek naponta") {
                    PCWeekBars(values: [nil, 0, 0, 0, 48, nil, 0], labels: ["H", "K", "Sze", "Cs", "P", "Szo", "V"], hue: .load, lit: 4)
                        .frame(height: 110)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Edzés percek naponta: pénteken 48 perc, hétfő és szombat szünet, a többi nap nulla")
                }
            } else {
                chart(sc, p.trend)
            }
        case .events:
            card(sc, symbol: "calendar", status: nil, hue: .sky) {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(p.events) { e in
                        HStack(alignment: .top, spacing: 12) {
                            PCGlyphSeat(e.symbol, hue: e.hue, size: 38)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(e.when) · \(e.title)").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(e.detail).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        case .milestones:
            card(sc, symbol: "trophy.fill", status: "Amit először értél el", hue: .sky) {
                ReviewLines(lines: p.milestones, symbol: "star.fill")
            }
        case .moments:
            card(sc, symbol: "star.fill", status: "Az év emlékezetes pillanatai", hue: .sky) {
                ReviewLines(lines: p.moments, symbol: "sparkles")
            }
        case .discoveries:
            card(sc, symbol: "sparkles", status: "Elég erős, 34 nap alapján", hue: .recovery) {
                Text("Ha többet alszol, másnap jellemzően energikusabb vagy.")
                    .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                ReviewPair(values: [5.1, 6.8], labels: ["7 óra alatt", "7 óra felett"], hue: .recovery, lit: 1,
                           spoken: "Átlagos energia 10-ből: 7 óra alvás alatt 5,1, felette 6,8")
                DemoFinePrint(text: "Átlagos energia 10-ből, az alvás hossza szerint.")
            }
        case .experiments:
            card(sc, symbol: "flask", status: "Nem eldönthető", hue: .neutral, title: "Esti képernyőmentes óra") {
                ReviewPair(values: [6.4, 6.3], labels: ["Vele", "Nélküle"], hue: .sky, lit: -1,
                           spoken: "Átlagos energia 10-ből: képernyőmentes órával 6,4, nélküle 6,3")
                Text("14 nap alatt nem látszott biztos különbség. Ez nem azt jelenti, hogy nincs hatása.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        case .routines:
            card(sc, symbol: "checklist", status: "A napok hány százalékában", hue: .sky) {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(p.routines, id: \.0) { r in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(r.0).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                Text("\(Int(r.1 * 100))%").font(PCFont.number(20)).foregroundStyle(PC.ink).fixedSize()
                            }
                            PCBar(fraction: r.1, hue: .sky)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        case .wrote:
            card(sc, symbol: "book.closed.fill", status: "A te szavaid", hue: .sky) {
                PCWell {
                    Text("„\(p.quote)”").font(PCFont.body.italic()).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                .pcNarrow()
            }
        case .watch:
            PCAtlasNote(title: "Mire figyelj",
                        text: s == .dataOff ? "Ha az alvást újra bekapcsolod, pontosabb képet tudok adni a pihenésről." : p.watch,
                        door: "Beszéljünk erről", doorSymbol: "bubble.left.fill") {
                toast = "Itt indulna a beszélgetés arról, mire figyelj."
            }
        case .next:
            VStack(alignment: .leading, spacing: 8) {
                Text("Semmi nem indul el, amíg te el nem indítod.").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                DemoFlow(spacing: 8) {
                    ForEach(s == .sparse ? ["Mit naplózzak?", "Melyik időszakról van adat?"]
                            : ["Mutasd a jövő heti tervet", "Mit érdemes másképp csinálnom?"], id: \.self) { o in
                        PCChip(o, selected: pick == o) {
                            pick = o
                            toast = "Itt indulna a beszélgetés: \(o)"
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func chart(_ sc: ReviewScene, _ c: ReviewChart) -> some View {
        card(sc, symbol: c.symbol, status: c.status, hue: c.hue, title: c.title) {
            PCWeekBars(values: c.values, labels: c.labels, hue: c.hue, average: c.average,
                       valueText: c.values.count > 8 ? nil : c.format)
                .frame(height: 130)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(c.spoken)
            if let caption = c.caption { DemoFinePrint(text: caption) }
        }
    }
}

/// Two readings side by side, each with its number on top.
private struct ReviewPair: View {
    let values: [Double]
    let labels: [String]
    let hue: PCHue
    /// The column drawn solid; -1 = neither stands out.
    let lit: Int
    let spoken: String

    var body: some View {
        PCWeekBars(values: values.map { Optional($0) }, labels: labels, hue: hue, lit: lit,
                   valueText: { String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",") })
            .frame(height: 130)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
    }
}

/// The period's main numbers, two beside each other (one under the other at the largest sizes), each with the old value.
private struct ReviewNumbers: View {
    let items: [ReviewNumber]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .topLeading), count: typeSize.isAccessibilitySize ? 1 : 2)
        LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
            ForEach(items) { n in
                VStack(alignment: .leading, spacing: 2) {
                    PCStat(n.label, value: n.value, unit: n.unit.isEmpty ? nil : n.unit, size: 30)
                    Text("előtte \(n.before)").font(PCFont.footnote.weight(.semibold))
                        .foregroundStyle(n.good == nil ? PC.ink3 : (n.good == true ? PC.better : PC.worseText))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(n.good == nil ? "" : (n.good == true ? "javult" : "romlott"))
            }
        }
    }
}

private struct ReviewLines: View {
    let lines: [String]
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(lines, id: \.self) { line in
                HStack(alignment: .top, spacing: 10) {
                    PCSymbol(symbol, size: 20).accessibilityHidden(true)
                    Text(line).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
