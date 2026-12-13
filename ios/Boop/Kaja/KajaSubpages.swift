import SwiftUI
import BoopCore
import BoopDesign

// The Kaja page's sub-pages (mezo-r36n9.288.8): the score, one contributor, the search page and the goals.

struct KVSubHead: View {
    let title: String
    let onClose: () -> Void
    var body: some View { VKPageHead(title).padding(.top, 4).padding(.bottom, 6) }
}

// MARK: - Score detail: why this number, what it is made of

struct KajaScorePage: View {
    let model: KVModel
    let onClose: () -> Void
    let onMeal: (UUID) -> Void

    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    private var weekAverage: Int? {
        let s = model.week.compactMap(\.score)
        return s.isEmpty ? nil : Int((Double(s.reduce(0, +)) / Double(s.count)).rounded())
    }

    var body: some View {
        let plus = model.factors.filter { $0.points > 0 }.reduce(0) { $0 + $1.points }
        let minus = model.factors.filter { $0.points < 0 }.reduce(0) { $0 + $1.points }
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                KVSubHead(title: "Kaja-pontszám", onClose: onClose)
                HStack(spacing: 18) {
                    VKDialRing(value: model.score.map(Double.init), word: model.dayWord, hue: .kaja,
                               state: model.locked ? .locked : (model.score == nil ? .nodata : .normal), size: 130,
                               endLabels: false, accessibilityName: "Kaja-pontszám")
                    VStack(alignment: .leading, spacing: 6) {
                        Text(model.dayWord.map(kajaSentence) ?? (model.locked ? "Még zárva" : "Nincs pontszám"))
                            .font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                        Text(averageLine).font(.subheadline).foregroundStyle(VK.ink2)
                    }
                }
                .padding(.vertical, 8)
                if !model.locked, let score = model.score {
                    VKGlassCard {
                        VStack(alignment: .leading, spacing: 14) {
                            VKCardHead(icon: "plusminus", title: "Így jön ki", arrow: false)
                            line("Ami felfelé vitte", String(format: "+%.0f", plus), VK.better)
                            line("Ami lehúzta", String(format: "−%.0f", abs(minus)), VK.worse)
                            Rectangle().fill(VK.hairline).frame(height: 1)
                            line("Kaja-pontszám", "\(score)", VK.ink)
                            GeometryReader { geo in
                                HStack(spacing: 2) {
                                    ForEach(model.factors.filter { $0.points > 0 }.sorted { $0.points > $1.points }) { f in
                                        Rectangle().fill(f.hue).frame(width: max(2, geo.size.width * f.points / 100))
                                    }
                                    ForEach(model.factors.filter { $0.points < 0 }) { f in
                                        Rectangle().fill(VK.worse.opacity(0.8)).frame(width: max(2, geo.size.width * abs(f.points) / 100))
                                    }
                                    Spacer(minLength: 0)
                                }
                                .clipShape(Capsule())
                            }
                            .frame(height: 12)
                            .accessibilityHidden(true)
                            Text("Minden színes szelet egy tényező. Amihez ma nincs adat, kimarad, és nem von le.")
                                .font(.footnote).foregroundStyle(VK.ink3)
                        }
                    }
                    .vkTint(VKHue.kaja.strong, at: .topTrailing, strength: 0.16)
                }
                if !model.meals.isEmpty {
                    VKSectionTitle("Étkezésenként")
                    VKGlassCard(padding: 14) {
                        VStack(spacing: 12) {
                            ForEach(model.meals) { m in
                                Button { onMeal(m.id) } label: {
                                    HStack(spacing: 12) {
                                        Text(KVModel.time(m.hour)).font(.footnote).monospacedDigit().foregroundStyle(VK.ink3)
                                        Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1)
                                        Spacer()
                                        VKMiniScore(score: m.score, size: 30)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name)" + (m.score.map { ", pontszám \($0)" } ?? ""))
                            }
                        }
                    }
                }
                if !model.week.isEmpty {
                    VKSectionTitle("A hét napjai")
                    VKGlassCard {
                        HStack(alignment: .bottom, spacing: 10) {
                            ForEach(Array(model.week.enumerated()), id: \.offset) { i, d in
                                VStack(spacing: 6) {
                                    if let v = d.score {
                                        Text("\(v)").font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink2)
                                    }
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(d.score != nil ? AnyShapeStyle(LinearGradient(colors: [VKHue.kaja.light, VKHue.kaja.strong], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(VK.track))
                                        .frame(height: d.score.map { max(8, CGFloat($0) * 1.0) } ?? 8)
                                    Text(Self.letters[i % 7]).font(.caption2.weight(.semibold))
                                        .foregroundStyle(d.date == model.date ? VK.ink : VK.ink3)
                                }
                                .frame(maxWidth: .infinity)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("\(Self.letters[i % 7]): " + (d.score.map { "\($0) pont" } ?? (d.locked ? "zárva" : "nincs pontszám")))
                            }
                        }
                        .frame(height: 136, alignment: .bottom)
                    }
                }
                VKSectionTitle("Hogyan számolunk?")
                Text("A pontszám a minőségi tényezőkből adódik össze. A felfelé vivők együtt legfeljebb 100 pontot adnak, a határok túllépése levon. Amihez nincs adat, az kimarad, és a többi tényező súlya nő. Csak akkor nyílik meg, ha a napi kalóriacélod 40 %-át már rögzítetted.")
                    .font(.subheadline).foregroundStyle(VK.ink2).padding(.horizontal, 4)
            }
            .padding(.horizontal, 16).padding(.bottom, 80)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: onClose)
    }

    private var averageLine: String {
        guard let avg = weekAverage else { return "Ezen a héten még nincs több pontszám." }
        guard let s = model.score else { return "A heti átlagod \(avg)." }
        let d = s - avg
        return d == 0 ? "Pont a heti átlagod (\(avg))." : "A heti átlagod \(avg) — ez \(abs(d)) ponttal \(d > 0 ? "jobb" : "gyengébb")."
    }

    private func line(_ t: String, _ v: String, _ c: Color) -> some View {
        HStack { Text(t).font(.body).foregroundStyle(VK.ink2); Spacer(); Text(v).font(.headline).monospacedDigit().foregroundStyle(c) }
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Contributor detail — a page of its own

struct KajaFactorPage: View {
    let factor: KVFactor
    let model: KVModel
    var days: [String] = []
    var week: [String: [KVFactor]] = [:]
    var dayMeals: [String: [KVMeal]] = [:]
    var onSwitch: (KVFactor) -> Void = { _ in }
    var onMore: () -> Void = {}
    let onClose: () -> Void
    let onMeal: (UUID) -> Void

    /// The tapped day on the strip (nil = the day the Kaja page shows); the detail below follows it.
    @State private var picked: String?
    private var day: String { picked ?? model.date }
    private var isShownDay: Bool { day == model.date }
    /// This factor on the picked day: the page's own on the shown day, otherwise the loaded day's (missing = no data).
    private var cur: KVFactor {
        if isShownDay { return factor }
        return week[day]?.first { $0.key == factor.key } ?? KVFactor(missing: factor.key)
    }
    private var dayLabel: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let o = DateFormatter(); o.locale = Locale(identifier: "hu_HU"); o.dateFormat = "MMM d., EEEE"
        return f.date(from: day).map { o.string(from: $0) } ?? day
    }

    private var copy: KVFactorCopy { KVFactorCopy.of(factor.key, isLimit: factor.isLimit) }
    private var meals: [KVMeal] {
        let pool = isShownDay ? model.meals : (dayMeals[day] ?? [])
        return cur.mealIds.compactMap { id in pool.first { $0.id == id } }
    }
    private var fraction: Double { cur.max > 0 ? min(abs(cur.points) / cur.max, 1) : 0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                KVSubHead(title: factor.name, onClose: onClose)
                KVFactorPills(factors: KVFactor.all(model.factors), selected: factor.key, onPick: onSwitch)
                    .padding(.horizontal, -16)
                KVFactorWeekChart(factor: factor, days: days, week: week, shown: model.date, selected: day, onMore: onMore,
                                  onPick: { d in withAnimation(.smooth(duration: 0.25)) { picked = d == model.date ? nil : d } })
                    .padding(.horizontal, -16)
                if !isShownDay {
                    HStack {
                        Text(dayLabel).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        Spacer()
                        Button("Vissza a naphoz") { withAnimation(.smooth(duration: 0.25)) { picked = nil } }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(factor.hue)
                    }
                    .padding(.horizontal, 4)
                }
                heroCard
                if !meals.isEmpty {
                    VKSectionTitle(factor.isLimit ? (isShownDay ? "Ami ma lehúzta" : "Ami aznap lehúzta") : (isShownDay ? "Ami ma adta" : "Ami aznap adta"))
                    VKGlassCard(padding: 14) {
                        VStack(spacing: 12) {
                            ForEach(meals) { m in
                                Button { onMeal(m.id) } label: {
                                    HStack(spacing: 12) {
                                        VKGlossIcon(symbol: m.icon, hue: factor.hue, size: 17).frame(width: 34, height: 34)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(2)
                                            Text("\(KVModel.time(m.hour)) · \(m.kcal) kcal").font(.caption).foregroundStyle(VK.ink3)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(m.name), \(KVModel.time(m.hour))")
                                .accessibilityHint("Megnyitja az étkezést")
                            }
                        }
                    }
                }
                VKSectionTitle(factor.isLimit ? "Hogyan kerüld" : "Hogyan javíts rajta")
                VKGlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(copy.tips, id: \.self) { t in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Circle().fill(factor.hue).frame(width: 6, height: 6).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
                                Text(t).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .vkTint(factor.hue, at: .topLeading, strength: 0.12)
                VKSectionTitle("Mit mér és miért")
                VKGlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(copy.what).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        Text(copy.why).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            Image(systemName: "info.circle").font(.caption)
                            Text("Forrás: az ételeid összetevői · európai táplálkozási ajánlás")
                        }.font(.caption).foregroundStyle(VK.ink3)
                    }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 80)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: onClose)
    }

    private var heroCard: some View {
        VKGlassCard {
            HStack(alignment: .center, spacing: 18) {
                ZStack {
                    Circle().stroke(VK.track, lineWidth: 10)
                    Circle().trim(from: 0, to: fraction)
                        .stroke(AngularGradient(colors: [factor.hue.opacity(0.4), factor.hue], center: .center),
                                style: StrokeStyle(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(-90))
                        .shadow(color: factor.hue.opacity(0.7), radius: 8)
                    VKGlossIcon(symbol: factor.icon, hue: factor.hue, size: 28, art: factor.key)
                }
                .frame(width: 92, height: 92)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(cur.hasData ? KVFactorRow(factor: cur).signed + " pont" : "Nincs adat")
                        .font(.system(size: 36, weight: .light)).monospacedDigit()
                        .foregroundStyle(cur.points > 0 ? VK.better : (cur.points < 0 ? VK.worse : VK.ink))
                    Text(cur.note).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(!cur.hasData ? "Ha rögzítesz hozzá ételt vagy adatot, beleszámít a napba."
                         : factor.isLimit ? "Legfeljebb \(Int(cur.max.rounded())) pontot vonhat le."
                                          : "Legfeljebb \(Int(cur.max.rounded())) pontot adhat.")
                        .font(.footnote).foregroundStyle(VK.ink3)
                }
            }
        }
        .vkTint(factor.hue, at: .topLeading, strength: 0.22)
        .accessibilityElement(children: .combine)
    }
}

/// What a contributor measures, why it matters, and what helps — the app's own words per key (spec §6).
struct KVFactorCopy {
    let what: String
    let why: String
    let tips: [String]

    static func of(_ key: String, isLimit: Bool) -> KVFactorCopy {
        switch key {
        case "fiber": return .init(what: "A napi rostot méri a célodhoz képest.", why: "A rost lassítja a vércukor emelkedését, tovább tart jól lakottan, és a bélflórát táplálja.", tips: ["Egy marék bogyós gyümölcs vagy egy alma.", "Fél bögre lencse vagy bab egy főételben.", "Teljes kiőrlésű kenyér a fehér helyett."])
        case "plants": return .init(what: "Hányféle növényt ettél ma (zöldség, gyümölcs, gabona, hüvelyes, mag, fűszernövény).", why: "A változatos növényi étrend sokszínűbb bélflórát és több védő anyagot ad.", tips: ["Szórj magkeveréket a reggelire.", "Tegyél két-három féle zöldséget egy tálba.", "Friss fűszernövény is számít."])
        case "legumes": return .init(what: "Ettél-e ma hüvelyest vagy olajos magot.", why: "Fehérjét, rostot és jó zsírokat adnak egyszerre.", tips: ["Egy marék dió vagy mandula.", "Csicseriborsó salátába.", "Lencsefőzelék vagy babos leves."])
        case "unprocessed": return .init(what: "Az elfogyasztott kalória mekkora része jött kevéssé feldolgozott ételből.", why: "A kevéssé feldolgozott étel jobban lakat, és több tápanyagot tart meg.", tips: ["Főzz alapanyagból, ha teheted.", "Nassolni gyümölcsöt vagy magot válassz."])
        case "protein": return .init(what: "A napi fehérjét a célodhoz képest.", why: "A fehérje az izom építőköve, és a legjobban lakató tápanyag.", tips: ["Minden étkezésbe tegyél egy fehérjeforrást.", "Túró, görög joghurt, tojás gyors megoldás."])
        case "protein-spread": return .init(what: "Hány étkezésben jutott legalább 20–25 g fehérje.", why: "Az izom jobban épül, ha a fehérje több étkezésre oszlik, nem egyszerre jön.", tips: ["A reggeli is kapjon fehérjét.", "Ossz el egy nagy adagot két kisebbre."])
        case "post-workout": return .init(what: "Ettél-e fehérjét az edzésed után két órán belül.", why: "Edzés után a test gyorsabban épít, ha van miből.", tips: ["Készíts elő egy fehérjedús uzsonnát az edzés napjára."])
        case "macro-balance": return .init(what: "Mennyire közelít a fehérje, szénhidrát és zsír aránya a célodhoz.", why: "A kiegyensúlyozott arány egyenletesebb energiát ad a nap során.", tips: ["Nézd meg a makrókártyát: ami elmarad, abból egyél többet a következő étkezésben."])
        case "water": return .init(what: "A napi vizet a célodhoz képest.", why: "Már enyhe kiszáradás is rontja a koncentrációt és az edzésteljesítményt.", tips: ["Tarts magadnál palackot.", "Minden étkezéshez igyál egy pohárral."])
        case "regularity": return .init(what: "Mennyire a szokásos idődben ettél.", why: "A rendszeres étkezés kiegyensúlyozza az étvágyat és az alvást.", tips: ["Próbálj a megszokott ablakaidban enni."])
        case "veg-fruit": return .init(what: "Hány adag zöldséget és gyümölcsöt ettél.", why: "Vitaminokat, rostot és védő anyagokat adnak kevés kalóriával.", tips: ["A tányér fele legyen zöldség.", "Gyümölcs nasi helyett."])
        case "wholegrain": return .init(what: "Teljes kiőrlésű gabona a napodban.", why: "Több rost és lassabb vércukor-emelkedés, mint a fehér liszté.", tips: ["Barna rizs, teljes kiőrlésű tészta, zabpehely."])
        case "omega3": return .init(what: "Ettél-e omega-3-ban gazdag ételt (hal, dió, len-, chiamag).", why: "Az omega-3 zsírsavak a szívnek és az agynak fontosak.", tips: ["Hetente kétszer hal.", "Lenmag vagy chiamag a reggelibe."])
        case "micros": return .init(what: "Hány vitamin- és ásványianyag-célod teljesült azok közül, amelyekről van adatunk. Az ételeidet egy nyilvános élelmiszer-adatbázissal párosítjuk; amit nem ismerünk fel, az nem számít bele.", why: "Kis mennyiségben kellenek, de sok folyamat múlik rajtuk.", tips: ["A változatos, színes tányér a legegyszerűbb út.", "Grammban rögzített ételnél pontosabb a becslés."])
        case "sugar": return .init(what: "A napi összes cukor a határodhoz képest.", why: "A sok cukor gyors vércukor-kiugrást és utána fáradtságot okoz.", tips: ["Édes ital helyett víz vagy ízesítetlen tea.", "Az édességet étkezés után edd, ne éhgyomorra."])
        case "salt": return .init(what: "A napi só a határodhoz (5 g) képest.", why: "A sok só emeli a vérnyomást.", tips: ["Kóstold meg, mielőtt sózol.", "Felvágott és kész étel helyett friss alapanyag."])
        case "satfat": return .init(what: "A telített zsír a napi határodhoz képest.", why: "A sok telített zsír a koleszterinszintet emeli.", tips: ["Olívaolaj vaj helyett.", "Soványabb húsok, kevesebb felvágott."])
        case "upf": return .init(what: "Az ultra-feldolgozott ételekből jött kalória aránya.", why: "Könnyen túleszed magad belőlük, és kevesebb tápanyagot adnak.", tips: ["Nézd meg a kamrádat: mi cserélhető egyszerűbbre?"])
        case "glucose-spike": return .init(what: "Hány étkezés okozhatott becsült vércukor-kiugrást.", why: "A kiugrások után jön a visszaesés: fáradtság, éhség.", tips: ["Egyél előbb zöldséget és fehérjét, a szénhidrátot a végén.", "Egy rövid séta étkezés után sokat segít."])
        case "late-eating": return .init(what: "Mennyit ettél a szokásos lefekvésed előtti három órában.", why: "A késői, nagy étkezés rontja az alvás minőségét.", tips: ["A vacsora legyen a nap korábbi részén.", "Ha késő van, egyél kisebbet és könnyebbet."])
        case "processed-meat": return .init(what: "Mennyi feldolgozott húst ettél (felvágott, kolbász, virsli, szalonna).", why: "A rendszeres feldolgozott hús a szív és a bél egészségének árt; napi 50 g már a teljes levonást jelenti.", tips: ["Felvágott helyett tojás, túró vagy sült csirkemell.", "Ha van, inkább ritkábban és kisebb adagban."])
        case "fried": return .init(what: "Hány olajban sült ételt ettél (rántott, sült krumpli, chips, fánk).", why: "A bő olajban sütés sok kalóriát és kedvezőtlen zsírokat ad.", tips: ["Sütőben vagy légsütőben készítsd.", "Rántott helyett natúr, grillezett."])
        case "alcohol": return .init(what: "Jelölted-e alkoholt a napra.", why: "Az alkohol rontja az alvást és a regenerációt.", tips: ["Igyál mellé vizet, és ne lefekvés előtt."])
        default: return .init(what: isLimit ? "Ez a tényező levon, ha túllépsz egy határt." : "Ez a tényező pontot ad, ha eléred a célt.", why: "", tips: ["A részletek hamarosan."])
        }
    }
}

// MARK: - One search page: pills to switch, filters, real recipes · usual meals · the pantry

struct KajaSearchPage: View {
    let onClose: () -> Void
    let onLog: (MealStart) -> Void
    /// The card opens the thing itself (recipe page, pantry item sheet) to read or edit it; the „+" logs it.
    var onOpenRecipe: (UUID) -> Void = { _ in }
    var onOpenPantry: (PantryRow) -> Void = { _ in }
    /// The pill the page opens on (the Kavics Étel page's search chips: Receptek · Szokásos · Kamra).
    var initialMode: Mode = .all
    @Environment(\.foodClient) private var food
    @State private var mode = Mode.all
    @State private var seeded = false
    @State private var query = ""
    @State private var filters: Set<Filter> = []
    @State private var recipes: [Recipe] = []
    @State private var usuals: [UsualMeal] = []
    @State private var pantry: [PantryRow] = []
    @State private var loading = true
    @State private var failed = false

    enum Mode: String, CaseIterable { case all = "Mind", recipes = "Receptek", usuals = "Szokásos", pantry = "Kamra" }
    enum Filter: String, CaseIterable { case starred = "Kedvencek", protein = "Magas fehérje", quick = "15 perc alatt", home = "Van itthon" }

    private struct Row: Identifiable {
        let id: String, title: String, sub: String, glyph: String, color: Color, start: MealStart?
        var open: (() -> Void)? = nil
        /// A pantry food's own drawing (its food group, `food-<art>`); nil = the glyph's picture.
        var picture: String? = nil
        /// Energy and macros, drawn with their icons under the line (the same chips as the composer and timeline).
        var macros: [(DayMacro, Double)] = []
    }

    private var rows: [Row] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        func hit(_ s: String) -> Bool { q.isEmpty || s.lowercased().contains(q) }
        var out: [Row] = []
        if mode == .all || mode == .recipes, !filters.contains(.home) {
            for r in recipes where hit(r.name) {
                let s = Double(max(r.servings, 1))
                let p = r.macros.p / s, kcal = r.macros.kcal / s
                let mins = (r.prepMins ?? 0) + (r.cookMins ?? 0)
                if filters.contains(.starred) && !r.starred { continue }
                if filters.contains(.protein) && p < 25 { continue }
                if filters.contains(.quick) && (mins == 0 || mins > 15) { continue }
                var parts = ["recept"]
                if mins > 0 { parts.append("\(mins) perc") }
                parts.append("adagonként")
                var start = MealStart(entrance: .recipe); start.recipe = r
                out.append(Row(id: "r" + r.id.uuidString, title: r.name, sub: parts.joined(separator: " · "),
                               glyph: "book.closed.fill", color: VK.carbs, start: start,
                               open: { [onOpenRecipe] in onOpenRecipe(r.id) }, macros: [(.kcal, kcal), (.protein, p)]))
            }
        }
        if mode == .all || mode == .usuals, !filters.contains(.quick), !filters.contains(.home), !filters.contains(.starred) {
            for u in usuals where hit(u.title) {
                if filters.contains(.protein) { continue }
                var start = MealStart(entrance: .usual); start.usual = u
                out.append(Row(id: "u" + u.key, title: u.title,
                               sub: "szokásos · \(u.count)×",
                               glyph: "arrow.counterclockwise", color: VKHue.kaja.light, start: start,
                               macros: u.kcal.map { [(.kcal, Double($0))] } ?? []))
            }
        }
        if mode == .all || mode == .pantry, !filters.contains(.quick), !filters.contains(.starred) {
            for p in pantry where hit(p.name) {
                if filters.contains(.home) && !p.onShelf { continue }
                if filters.contains(.protein) && (p.proteinG ?? 0) < 15 { continue }
                let basis = p.per.map { "\(Int($0)) \(p.unit ?? "g")" } ?? ""
                let facts: [(DayMacro, Double)] = [p.kcal.map { (DayMacro.kcal, $0) }, p.proteinG.map { (DayMacro.protein, $0) }].compactMap { $0 }
                let sub = (["kamra"] + (p.brand.map { [$0] } ?? []) + (basis.isEmpty || facts.isEmpty ? [] : [basis + "-onként"]))
                    .joined(separator: " · ")
                let start = p.servingFacts.map { MealStart(entrance: .serving, serving: $0) }
                out.append(Row(id: "p" + ((p.id ?? p.catalogId)?.uuidString ?? p.name), title: p.name, sub: sub,
                               glyph: "cabinet.fill", color: Color(red: 0.85, green: 0.62, blue: 0.35), start: start,
                               open: { [onOpenPantry] in onOpenPantry(p) }, picture: "food-\(EtelGroup.of(p.category).art)", macros: facts))
            }
        }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            KVSubHead(title: "Keresés", onClose: onClose)
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(VK.ink3).accessibilityHidden(true)
                TextField("", text: $query, prompt: Text("Recept, étel, termék").foregroundStyle(VK.ink3))
                    .foregroundStyle(VK.ink).submitLabel(.search).accessibilityLabel("Keresés")
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(VK.ink3) }
                        .accessibilityLabel("Törlés")
                }
            }
            .padding(14).background { VKGlass(radius: 18) }
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(Mode.allCases, id: \.self) { m in
                        Button { mode = m } label: {
                            Text(m.rawValue).font(.subheadline.weight(.semibold)).foregroundStyle(mode == m ? Color.black : VK.ink2)
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(Capsule().fill(mode == m ? AnyShapeStyle(VKHue.kaja.light) : AnyShapeStyle(VK.fg.opacity(0.07))))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(mode == m ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(Filter.allCases, id: \.self) { c in
                        let on = filters.contains(c)
                        Button { if on { filters.remove(c) } else { filters.insert(c) } } label: {
                            HStack(spacing: 4) {
                                if on { Image(systemName: "checkmark").font(.caption2.weight(.bold)) }
                                Text(c.rawValue).font(.footnote.weight(.semibold))
                            }
                            .foregroundStyle(on ? VKHue.kaja.light : VK.ink2)
                            .padding(.horizontal, 12).frame(minHeight: 32)
                            .background(Capsule().fill(on ? VKHue.kaja.strong.opacity(0.18) : .clear))
                            .overlay(Capsule().strokeBorder(on ? VKHue.kaja.strong.opacity(0.6) : VK.ink3.opacity(0.6), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            ScrollView {
                LazyVStack(spacing: 8) {
                    let list = rows
                    if loading && list.isEmpty {
                        VKSkeleton("Töltöm a listát") {
                            VStack(spacing: 18) {
                                ForEach(0..<6, id: \.self) { _ in
                                    HStack(spacing: 12) {
                                        VKBone(38, height: 38, radius: 12)
                                        VStack(alignment: .leading, spacing: 8) { VKBone(170); VKBone(110, height: 10) }
                                        Spacer(minLength: 0)
                                    }
                                }
                            }
                            .vkShimmer()
                        }
                        .padding(.top, 12)
                    } else if list.isEmpty {
                        Text(failed ? "Most nem érem el a listákat. Húzd le, vagy próbáld újra később."
                                    : (query.isEmpty ? "Nincs találat ezekkel a szűrőkkel." : "Nincs találat erre: „\(query)”."))
                            .font(.subheadline).foregroundStyle(VK.ink3).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity).padding(.top, 40)
                    }
                    ForEach(list) { r in
                        HStack(spacing: 8) {
                            Button { if let o = r.open { o() } else if let s = r.start { onLog(s) } } label: {
                                HStack(spacing: 12) {
                                    if let pic = r.picture, UIImage(named: pic) != nil {
                                        Image(pic).resizable().scaledToFit().frame(width: 36, height: 36).frame(width: 38, height: 38)
                                            .accessibilityHidden(true)
                                    } else {
                                        VKGlossIcon(symbol: r.glyph, hue: r.color, size: 19).frame(width: 38, height: 38)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(r.title).font(.body.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                        Text(r.sub).font(.caption).foregroundStyle(VK.ink3).lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                        if !r.macros.isEmpty {
                                            HStack(spacing: 8) {
                                                ForEach(r.macros, id: \.0) {
                                                    VKMacroChip(macro: $0.0, amount: $0.1, iconSize: 13, font: .caption.weight(.semibold), capsule: false)
                                                }
                                            }
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(r.open == nil && r.start == nil)
                            .accessibilityLabel(([r.title, r.sub] + r.macros.map { "\(Int($0.1.rounded())) \($0.0.spokenUnit) \($0.0 == .kcal ? "" : $0.0.word)" }).joined(separator: ", "))
                            .accessibilityHint(r.open != nil ? "Megnyitja: megnézheted és szerkesztheted" : (r.start != nil ? "Rögzítem" : ""))
                            if let s = r.start {
                                Button { onLog(s) } label: {
                                    Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                                        .frame(width: 36, height: 36).background(Circle().fill(VK.fg.opacity(0.1)))
                                        .frame(width: 44, height: 44).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(r.title) rögzítése")
                            }
                        }
                        .padding(.vertical, 8).padding(.leading, 12).padding(.trailing, 4)
                        .background { VKGlass(radius: 18) }
                    }
                }
                .padding(.bottom, 100)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
        }
        .padding(.horizontal, 16)
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: onClose)
        .onAppear { if !seeded { seeded = true; mode = initialMode } }
        .task { await load() }
        .task(id: query) {
            guard let food, !query.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(300))
            if Task.isCancelled { return }
            if let p = try? await food.pantry(query: query) { pantry = p }
        }
    }

    private func load() async {
        guard let food else { loading = false; failed = true; return }
        async let r = try? food.recipes()
        async let u = try? food.usuals()
        async let p = try? food.pantry()
        let (rr, uu, pp) = await (r, u, p)
        recipes = rr ?? []; usuals = uu ?? []; pantry = pp ?? []
        failed = rr == nil && uu == nil && pp == nil
        loading = false
    }
}

// MARK: - Goals page

struct KajaGoalsPage: View {
    let model: KVModel
    let onClose: () -> Void
    let onSet: (String, Double?) async -> Bool
    @State private var editing: KVGoal?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                KVSubHead(title: "Kaja-célok", onClose: onClose)
                Text("A célokat a korod, a súlyod és az edzésnapjaid alapján számoljuk az európai ajánlásból. Bármelyiket átírhatod.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                section("Energia és makrók", model.goalsEnergy)
                section("Érd el", model.goalsTarget)
                section("Ne lépd túl", model.goalsLimit)
            }
            .padding(.horizontal, 16).padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: onClose)
        .sheet(item: $editing) { g in
            KVGoalEditor(goal: g, onSet: onSet) { editing = nil }
                .vkSheetStyle([.medium])
        }
    }

    @ViewBuilder private func section(_ title: String, _ goals: [KVGoal]) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                VKSectionTitle(title)
                VKGlassCard {
                    VStack(spacing: 16) {
                        ForEach(goals) { g in
                            VStack(alignment: .leading, spacing: 6) {
                                KVGoalBar(goal: g)
                                HStack {
                                    Text(g.own ? "Automatikus: \(KVGoalEditor.fmt(g.auto)) \(g.unit)" : "Automatikusan számolva")
                                        .font(.caption).foregroundStyle(VK.ink3)
                                    Spacer()
                                    if RutinFeature.enabled {
                                        // goals and limits are set in the Rutin (spec §7)
                                        Text("A Rutinban módosítod").font(.caption).foregroundStyle(VK.ink3)
                                    } else {
                                        Button("Átírom") { editing = g }
                                            .font(.caption.weight(.semibold)).foregroundStyle(VKHue.kaja.text)
                                            .accessibilityLabel("\(g.name) célját átírom")
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// One goal's number: type your own, or go back to the computed one.
struct KVGoalEditor: View {
    let goal: KVGoal
    let onSet: (String, Double?) async -> Bool
    let onDone: () -> Void
    @State private var text = ""
    @State private var saving = false
    @FocusState private var focused: Bool

    /// Water reads in litres on screen; the server stores millilitres.
    private var scale: Double { goal.unit == "l" ? 1000 : 1 }
    private var parsed: Double? {
        Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)).flatMap { $0 > 0 ? $0 : nil }
    }

    static func fmt(_ v: Double) -> String {
        v != floor(v) ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : String(Int(v))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(goal.name).font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
            Text("Automatikusan: \(Self.fmt(goal.auto)) \(goal.unit)").font(.subheadline).foregroundStyle(VK.ink2)
            HStack {
                TextField("", text: $text, prompt: Text(Self.fmt(goal.goal)).foregroundStyle(VK.ink3))
                    .keyboardType(.decimalPad).font(.system(size: 34, weight: .light)).monospacedDigit()
                    .foregroundStyle(VK.ink).focused($focused).accessibilityLabel("Új cél, \(goal.unit)")
                Text(goal.unit).font(.title3).foregroundStyle(VK.ink3)
            }
            .padding(14).background { VKGlass(radius: 18) }
            Button {
                guard let v = parsed else { return }
                Task { saving = true; if await onSet(goal.key, v * scale) { onDone() }; saving = false }
            } label: {
                Text("Mentem").font(.headline).foregroundStyle(.black).frame(maxWidth: .infinity, minHeight: 50)
                    .background(Capsule().fill(VKHue.kaja.light))
            }
            .buttonStyle(.plain).disabled(parsed == nil || saving).opacity(parsed == nil ? 0.5 : 1)
            if goal.own {
                Button {
                    Task { saving = true; if await onSet(goal.key, nil) { onDone() }; saving = false }
                } label: {
                    Text("Vissza az automatikusra").font(.subheadline.weight(.semibold)).foregroundStyle(VKHue.kaja.text)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain).disabled(saving)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(VK.ground.ignoresSafeArea())
        .onAppear { focused = true }
    }
}


// MARK: - Factor page: the pill row and the 7-day timeline (owner 2026-12-08, mezo-r36n9.298)

/// Every factor as an icon pill; the selected one also shows its name. Tapping switches the page to that factor.
struct KVFactorPills: View {
    let factors: [KVFactor]
    let selected: String
    let onPick: (KVFactor) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(factors) { f in
                        let on = f.key == selected
                        Button { onPick(f) } label: {
                            HStack(spacing: 6) {
                                VKGlossIcon(symbol: f.icon, hue: f.hue, size: 14, art: f.key).frame(width: 28, height: 28)
                                if on { Text(f.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1) }
                            }
                            .padding(.leading, 6).padding(.trailing, on ? 14 : 6).frame(height: 42)
                            .background(Capsule().fill(on ? f.hue.opacity(0.28) : VK.fg.opacity(0.06)))
                            .overlay(Capsule().strokeBorder(on ? f.hue.opacity(0.7) : VK.fg.opacity(0.10), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .id(f.key)
                        .accessibilityLabel(f.name)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
            .onChange(of: selected) { _, k in withAnimation(.smooth) { proxy.scrollTo(k, anchor: .center) } }
        }
    }
}

/// The chosen factor on each of the 7 days up to the shown day: a bar per day (its points against that day's
/// maximum), the points above it, the day under it; a day without data keeps an empty track and a dash.
struct KVFactorWeekChart: View {
    let factor: KVFactor
    let days: [String]
    let week: [String: [KVFactor]]
    let shown: String
    var selected: String? = nil
    var onMore: () -> Void = {}
    var onPick: (String) -> Void = { _ in }
    @State private var lead: String?
    @State private var keep: String?

    private struct Day: Identifiable {
        let id: String
        let label: String
        let number: String
        let value: KVFactor?
    }

    private var rows: [Day] {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let names = ["V", "H", "K", "Sze", "Cs", "P", "Szo"]
        var cal = Calendar(identifier: .gregorian); cal.timeZone = .current
        return days.map { d in
            let date = f.date(from: d) ?? Date()
            let hit = week[d]?.first { $0.key == factor.key }
            return Day(id: d, label: names[cal.component(.weekday, from: date) - 1], number: String(cal.component(.day, from: date)),
                       value: (hit?.hasData ?? false) ? hit : nil)
        }
    }

    private func text(_ v: KVFactor?) -> String {
        guard let v else { return "–" }
        let p = v.points.rounded()
        return p > 0 ? "+\(Int(p))" : (p < 0 ? "−\(Int(abs(p)))" : "0")
    }

    /// No card: the strip runs to both screen edges. Seven days stand clear, the one before and after fade out
    /// to show it scrolls; it opens on the shown day and loads older days as it nears the start.
    var body: some View {
        let rows = rows
        let loaded = !days.isEmpty && rows.contains { week[$0.id] != nil }
        let start = lead.flatMap { id in rows.firstIndex { $0.id == id } } ?? max(rows.count - 7, 0)
        let visible = rows.isEmpty ? [] : Array(rows[start..<min(start + 7, rows.count)])
        let known = visible.compactMap(\.value)
        let avg = known.isEmpty ? nil : known.map(\.points).reduce(0, +) / Double(known.count)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(rangeTitle(visible)).font(.headline).foregroundStyle(VK.ink)
                Spacer()
                if let avg {
                    Text("átlag \(avg > 0 ? "+" : avg < 0 ? "−" : "")\(String(format: "%.1f", abs(avg)).replacingOccurrences(of: ".", with: ","))")
                        .font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink3)
                        .contentTransition(.numericText())
                }
            }
            .padding(.horizontal, 16)
            GeometryReader { geo in
                let w = geo.size.width / 9
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .bottom, spacing: 0) {
                        ForEach(rows) { d in
                            Button { onPick(d.id) } label: {
                                column(d, isShown: d.id == shown, isPicked: d.id == (selected ?? shown), w: w)
                                    .padding(.horizontal, 5).frame(width: w).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                                .id(d.id)
                                .onAppear {
                                    guard d.id == rows.first?.id, days.count < 63, keep == nil else { return }
                                    keep = lead ?? rows[max(rows.count - 7, 0)].id
                                    onMore()
                                }
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, w, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $lead, anchor: .leading)
                .defaultScrollAnchor(.trailing)
                .scrollIndicators(.hidden)
                // Older days arrive at the front: hold the strip on the day it showed, then allow the next load.
                .onChange(of: days.first) {
                    guard let k = keep else { return }
                    lead = k
                    Task { try? await Task.sleep(for: .milliseconds(400)); keep = nil }
                }
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black.opacity(0.3), location: 0.07),
                                             .init(color: .black, location: 1.0 / 9 + 0.02), .init(color: .black, location: 8.0 / 9 - 0.02),
                                             .init(color: .black.opacity(0.3), location: 0.93), .init(color: .clear, location: 1)],
                                     startPoint: .leading, endPoint: .trailing))
                .overlay { if !loaded {
                        VKSkeleton("Töltöm a napokat") {
                            HStack(alignment: .bottom, spacing: 14) {
                                ForEach([90, 130, 110, 160, 120, 150, 100], id: \.self) { VKBone(height: CGFloat($0), radius: 12) }
                            }
                            .vkShimmer()
                        }
                        .padding(.horizontal, 20)
                    } }
            }
            .frame(height: 250)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rangeTitle(visible) + ": " + visible.map { "\($0.label) \($0.number): \($0.value == nil ? "nincs adat" : text($0.value) + " pont")" }.joined(separator: ", "))
        .accessibilityHint("Húzd jobbra vagy balra a korábbi napokért")
    }

    /// „Az elmúlt 7 nap" at the newest week, otherwise the dates the clear seven span.
    private func rangeTitle(_ v: [Day]) -> String {
        guard let first = v.first, let last = v.last else { return "Az elmúlt 7 nap" }
        if last.id == days.last { return "Az elmúlt 7 nap" }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let m = DateFormatter(); m.locale = Locale(identifier: "hu_HU"); m.dateFormat = "MMM d."
        guard let a = f.date(from: first.id), let b = f.date(from: last.id) else { return "Az elmúlt 7 nap" }
        return "\(m.string(from: a)) – \(m.string(from: b))"
    }

    private func column(_ d: Day, isShown: Bool, isPicked: Bool, w: CGFloat) -> some View {
        let v = d.value
        let frac = v.map { $0.max > 0 ? min(abs($0.points) / $0.max, 1) : 0 } ?? 0
        let bad = factor.isLimit && (v?.points ?? 0) < 0
        let color = bad ? VK.worse : factor.hue
        return VStack(spacing: 6) {
            Text(text(v)).font(.caption.weight(.bold)).monospacedDigit()
                .foregroundStyle(v == nil ? VK.ink3 : (bad ? VK.worse : ((v?.points ?? 0) > 0 ? VK.better : VK.ink2)))
                .lineLimit(1).minimumScaleFactor(0.7)
            VKTickColumn(fraction: v == nil ? nil : frac, color: color, picked: isPicked)
            Text(d.label).font(.caption2.weight(.semibold)).foregroundStyle(isPicked || isShown ? VK.ink : VK.ink3)
            Text(d.number).font(.footnote.weight(isPicked ? .bold : .regular)).monospacedDigit()
                .foregroundStyle(isPicked ? VK.ink : VK.ink2)
                .frame(width: 28, height: 22)
                .background(Capsule().fill(isPicked ? factor.hue.opacity(0.35) : .clear))
        }
        .frame(maxWidth: .infinity)
    }
}

