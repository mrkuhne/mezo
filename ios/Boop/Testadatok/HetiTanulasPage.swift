import SwiftUI
import BoopCore
import BoopDesign

// Heti tanulás (`mezo-r36n9.288.29`, spec §6.5): how the learned kcal base moved last week and why — the week's days
// (each markable complete / incomplete when it was logged, in the last 56 days, before today), the reasons, what the
// learning needs, the last 12 weeks and a short explainer. Only the latest week has the server's full explanation; an
// older week shows what its history row carries plus its own day strip.

/// The door every entry goes through (Ma's card, A heted, the Testadatok page in both looks, the `het` start): with the
/// „Új kinézet" switch on the Porcelán page (`PHetiTanulasPage`, row 26), off the classic page below, unchanged.
struct HetiTanulasPage: View {
    let store: TestadatokStore
    let suly: SulyStore?
    let onClose: () -> Void

    var body: some View {
        if PorcelanLook.on {
            PHetiTanulasPage(store: store, suly: suly, onClose: onClose)
        } else {
            HetiTanulasClassicPage(store: store, suly: suly, onClose: onClose)
        }
    }
}

struct HetiTanulasClassicPage: View {
    let store: TestadatokStore
    let suly: SulyStore?
    let onClose: () -> Void
    /// The picked week (`weekStart`); nil = the latest.
    @State private var picked: String?
    @State private var days: [TDIntakeDay] = []
    @State private var daysLoading = false
    @State private var daySheet: TDDayTile?
    @State private var explainer = false
    @State private var usable28: Int?
    @State private var toast: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let hue = VKHue.regeneracio
    private var weeks: [TDWeek] { store.history?.weeks ?? [] }
    private var latest: TDWeek? { weeks.last }
    private var week: TDWeek? { picked.flatMap { p in weeks.first { $0.weekStart == p } } ?? latest }
    private var isLatest: Bool { week?.weekStart == latest?.weekStart }
    private var weighIns: Set<String> { Set(suly?.snapshot?.logs.map(\.date) ?? []) }
    private var tiles: [TDDayTile] { tdDayTiles(week: days, weighIns: weighIns, today: store.today) }
    private var cardForWeek: TDWeeklyCard? { store.card.flatMap { $0.weekStart == week?.weekStart ? $0 : nil } }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: VK.gap) {
                    hero.id("top")
                    VStack(spacing: VK.gap) {
                        if store.offline { TDOfflineLine(text: "Nincs internet" + (store.ageText.map { " · \($0)" } ?? "") + ". Jelölni csak nettel lehet.") }
                        if week != nil {
                            if !isLatest { olderNote }
                            dayStrip
                            if isLatest, let x = store.explanation, x.weekStart == week?.weekStart { whyCard(x) }
                        }
                        gaugeCard.id("gauge")
                        if weeks.count > 0 { historyCard.id("history") }
                        explainerCard.id("explainer")
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 60)
            }
            .scrollIndicators(.hidden)
            .onChange(of: picked) { withAnimation(anim) { proxy.scrollTo("top", anchor: .top) } }
            #if DEBUG
            // Simulator review: `-tdScroll gauge|history|explainer`, `-tdExplainer YES`, `-tdWeek N` (weeks back), `-tdDay N` (day sheet).
            .task {
                let d = UserDefaults.standard
                if d.bool(forKey: "tdExplainer") { explainer = true }
                try? await Task.sleep(for: .milliseconds(1500))
                if let n = d.string(forKey: "tdWeek").flatMap(Int.init), weeks.count > n { picked = weeks[weeks.count - 1 - n].weekStart }
                if let i = d.string(forKey: "tdDay").flatMap(Int.init) {
                    try? await Task.sleep(for: .milliseconds(800))
                    if tiles.indices.contains(i) { daySheet = tiles[i] }
                }
                if let to = d.string(forKey: "tdScroll") { try? await Task.sleep(for: .milliseconds(300)); proxy.scrollTo(to, anchor: .top) }
            }
            #endif
        }
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: onClose)
        .sheet(item: $daySheet) { t in
            TDDaySheet(tile: t, store: store) { await loadDays() }
                .vkSheetStyle()
        }
        .vkToast($toast)
        .task(id: week?.weekStart) { await loadDays() }
        .task {
            if store.history == nil { await store.load() }
            if suly?.snapshot == nil { await suly?.load() }
            if weeks.isEmpty { usable28 = await store.usableLast28() }
        }
        .vkScheme()
    }

    private var anim: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.35) }

    private func loadDays() async {
        guard let w = week else { days = []; return }
        daysLoading = true
        let d = await store.days(weekStart: w.weekStart)
        if week?.weekStart == w.weekStart { days = d }
        daysLoading = false
    }

    // MARK: Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            TDPageHead(title: "Heti tanulás", eyebrow: week == nil ? "Az alapod" : (isLatest ? "Legutóbbi hét" : "Korábbi hét"), onBack: onClose)
            if let w = week {
                let before = w.appliedBaseKcal - w.stepKcal
                VStack(alignment: .leading, spacing: 8) {
                    Text(tdWeekRange(w.weekStart)).font(.headline).foregroundStyle(VK.ink2)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) { heroNumbers(before, w.appliedBaseKcal) }
                        VStack(alignment: .leading, spacing: 4) { heroNumbers(before, w.appliedBaseKcal) }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Alap: \(before) helyett \(w.appliedBaseKcal) kilokalória")
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { heroStatus(w) }
                        VStack(alignment: .leading, spacing: 6) { heroStatus(w) }
                    }
                    Text(tdStatusLine(w.status) + ".").font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            } else if store.history == nil && store.problem == nil {
                RoundedRectangle(cornerRadius: 12).fill(VK.track).frame(height: 100).accessibilityLabel("Betöltés")
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Még nem tanultam").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                    Text("Addig a képletből számolom az alapodat. Ha összegyűlik elég jól felírt nap, hétfőnként megmutatom, mit tanultam.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 26)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottomTrailing) { PCHeadFigure("merleg", height: 168, maxWidth: 110).padding(.trailing, 18) }
        .background { VKHeroPanel(tone: .regeneracio) }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func heroNumbers(_ before: Int, _ after: Int) -> some View {
        Text(tdKcal(before)).font(.system(.title, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink2)
        Image(systemName: "arrow.right").font(.title3.weight(.bold)).foregroundStyle(VK.ink3)
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(tdKcal(after)).font(.system(size: 50, weight: .semibold, design: .rounded)).foregroundStyle(VK.ink)
                .contentTransition(.numericText()).minimumScaleFactor(0.6).lineLimit(1)
            Text("kcal alap").font(.subheadline).foregroundStyle(VK.ink2)
        }
    }

    @ViewBuilder private func heroStatus(_ w: TDWeek) -> some View {
        TDPill(text: tdStatusWord(w.status), color: tdStatusColor(w.status), icon: "circle.fill")
        Text(w.stepKcal == 0 ? "nem változott" : "\(tdSigned(w.stepKcal)) kcal")
            .font(.subheadline.weight(.bold)).foregroundStyle(w.stepKcal == 0 ? VK.ink2 : hue.text)
        Text("± \(w.posteriorSdKcal) kcal · \(tdConfidenceWord(w.confidence).lowercased())").font(.subheadline).foregroundStyle(VK.ink2)
    }

    private var olderNote: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { olderText; Spacer(minLength: 4); latestButton }
            VStack(alignment: .leading, spacing: 10) { olderText; latestButton }
        }
        .padding(14).background { VKGlass(radius: 18) }
    }
    private var olderText: some View {
        Text("Korábbi hétnél a részletes magyarázat nem érhető el, csak a hét összesítése.")
            .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
    }
    private var latestButton: some View {
        Button("Legutóbbi hét") { withAnimation(anim) { picked = nil } }
            .font(.footnote.weight(.semibold)).foregroundStyle(VK.ground)
            .padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(VK.fg)).buttonStyle(.plain)
    }

    // MARK: A hét napjai

    private var dayStrip: some View {
        let good = tiles.filter(\.kind.counts).count
        return VStack(alignment: .leading, spacing: 12) {
            VKGlossCardHead(symbol: "calendar", art: "edzes-calendar", hue: hue.strong, title: "A hét napjai",
                            trailing: tiles.isEmpty ? nil : "\(good) jó nap", arrow: false)
            if tiles.isEmpty {
                if daysLoading {
                    RoundedRectangle(cornerRadius: 12).fill(VK.track).frame(height: 96).accessibilityLabel("Betöltés")
                } else {
                    TDErrorLine(text: store.daysProblem.map(tdErrorText) ?? "Erről a hétről nincs napi adatom.")
                }
            } else {
                TDDayStrip(tiles: tiles) { daySheet = $0 }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { stripLegend }
                    VStack(alignment: .leading, spacing: 4) { stripLegend }
                }
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
        .vkTint(hue.strong, strength: 0.14)
    }

    @ViewBuilder private var stripLegend: some View {
        HStack(spacing: 5) {
            Circle().fill(VK.fg).frame(width: 6, height: 6).accessibilityHidden(true)
            Text("mérés volt").font(.caption).foregroundStyle(VK.ink3)
        }
        if tiles.contains(where: \.markable) {
            Text("Koppints egy napra a jelöléshez").font(.caption).foregroundStyle(VK.ink3)
        }
    }

    // MARK: Miért

    private func whyCard(_ x: TDExplanation) -> some View {
        let needDays = cardForWeek?.minUsableDays ?? 4, needWeigh = cardForWeek?.minWeighInDays ?? 2
        return VStack(alignment: .leading, spacing: 12) {
            VKGlossCardHead(symbol: "questionmark", art: "ikon-question", hue: VK.terheles2, title: "Miért", arrow: false)
            Text(x.usableDays >= needDays && x.weighInDays >= needWeigh
                 ? "Elég jó napod és mérésed volt, ezért frissítettem az alapot."
                 : "Kevés jó nap vagy mérés volt, ezért a régi alap marad.")
                .font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            whyLine("edzes-check", "checkmark", VK.better, "Jó napok", "\(x.usableDays) volt, \(needDays) kell", x.usableDays >= needDays)
            whyLine("ikon-weight", "scalemass.fill", VK.terheles2, "Mérések", "\(x.weighInDays) volt, \(needWeigh) kell", x.weighInDays >= needWeigh)
            if x.unloggedDays > 0 || !x.excludedDays.isEmpty {
                whyLine("ikon-question", "minus", VK.terheles, "Kihagyott napok",
                        "\(x.unloggedDays + x.excludedDays.count) nap nem számított: üres vagy szokatlanul kevés volt", nil)
            }
            ForEach(x.waterEvents, id: \.date) { e in
                whyLine("water", "drop.fill", KajaHue.water, "Víz-ingadozás",
                        "\(tdDateText(e.date, year: false)): \(e.kg > 0 ? "+" : "−")\(tdKg(abs(e.kg))) kg, ezt kiszűrtem", nil)
            }
            Text("A felírt evésedet összevetettem azzal, ahogy a súlytrended mozgott. Ha kevesebbet mutat a mérleg, mint amit az evésed alapján várnék, többet égetsz, mint gondoltam — és fordítva.")
                .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
        .vkTint(VK.terheles2, strength: 0.12)
    }

    private func whyLine(_ art: String, _ symbol: String, _ c: Color, _ k: String, _ v: String, _ ok: Bool?) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VKGlossIcon(symbol: symbol, hue: c, size: 13, art: art).frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(k).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(v).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            if let ok {
                PCSymbol(ok ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundStyle(ok ? VK.better : VK.worse)
                    .accessibilityLabel(ok ? "megvan" : "nincs meg")
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Mennyi kell a tanuláshoz

    private var gauge: TDGauge {
        guard let w = week else { return .collecting(have: usable28 ?? 0, need: 10) }
        if isLatest { return tdGauge(week: w, card: cardForWeek, usableLast28: usable28 ?? 0) }
        return .weekly(goodDays: w.usableDays, needDays: 4, weighIns: w.weighInDays, needWeighIns: 2)
    }

    private var gaugeCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VKGlossCardHead(symbol: "target", art: "ikon-target", hue: hue.strong, title: "Mennyi kell a tanuláshoz", arrow: false)
            switch gauge {
            case .collecting:
                TDCollecting(have: usable28)
            case .weekly(let good, let needDays, let weigh, let needWeigh):
                Text("Heti \(needDays) jól felírt nap és \(needWeigh) mérés").font(.headline).foregroundStyle(VK.ink)
                TDGaugeRow(label: "Jó napok", have: good, need: needDays, color: VK.better)
                TDGaugeRow(label: "Mérések", have: weigh, need: needWeigh, color: VK.terheles2)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
    }

    // MARK: Korábbi hetek

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            VKGlossCardHead(symbol: "chart.bar.fill", art: "ikon-trend", hue: hue.strong, title: "Korábbi hetek",
                            trailing: "\(weeks.count) hét", arrow: false)
            TDWeeksChart(weeks: weeks, selected: week?.weekStart) { s in
                withAnimation(anim) { picked = s == latest?.weekStart ? nil : s }
            }
            .frame(height: 150)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { chartLegend }
                VStack(alignment: .leading, spacing: 4) { chartLegend }
            }
            Text("Koppints egy hétre a részleteiért.").font(.caption).foregroundStyle(VK.ink3)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
        .vkTint(hue.strong, strength: 0.12)
    }

    @ViewBuilder private var chartLegend: some View {
        ForEach(["updated", "stable", "holding", "learning"], id: \.self) { s in
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 2).fill(tdStatusColor(s)).frame(width: 8, height: 8).accessibilityHidden(true)
                Text(tdStatusWord(s)).font(.caption).foregroundStyle(VK.ink3)
            }
        }
    }

    // MARK: Hogyan számolok?

    private var explainerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { withAnimation(anim) { explainer.toggle() } } label: {
                HStack(spacing: 8) {
                    VKGlossIcon(symbol: "questionmark", hue: VK.neutralIcon, size: 14, art: "ikon-question").frame(width: 28, height: 28)
                    Text("Hogyan számolok?").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    Spacer()
                    Image(systemName: "chevron.down").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink3)
                        .rotationEffect(.degrees(explainer ? 180 : 0)).accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(explainer ? "kinyitva" : "becsukva")
            if explainer {
                explain("Képlet és tanult alap", "Az elején egy képletből becsülöm, mennyit égetsz: a korodból, a magasságodból, a súlyodból és az életmódodból. Utána hetente összevetem azzal, amit felírsz, és ahogy a súlyod mozog — így az alap egyre inkább rólad szól.")
                explain("Miért hagyok ki napokat?", "Ha egy nap nem írtál fel semmit, vagy szokatlanul keveset a szokásos napjaidhoz képest, valószínűleg hiányos. Ezeket kihagyom, hogy ne higgyem azt, kevesebbet eszel, mint valójában. Te bármikor jelölheted: teljes volt vagy hiányos.")
                explain("Mit jelent a ± szám?", "Mennyire vagyok biztos az alapban. Minél több jó napod és mérésed van, annál kisebb.")
                explain("Az elején", weeks.isEmpty
                        ? "Az első tanuláshoz 4 hét alatt 10 jól felírt nap kell. Még gyűjtöm a napokat: \(min(usable28 ?? 0, 10)) / 10."
                        : "Az első tanuláshoz 4 hét alatt 10 jól felírt nap kellett. Azóta hetente 4 jó nap és 2 mérés elég egy frissítéshez.")
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
    }

    private func explain(_ t: String, _ b: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            Text(b).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .transition(.opacity)
        .accessibilityElement(children: .combine)
    }
}
