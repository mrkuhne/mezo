import SwiftUI
import BoopCore
import BoopDesign

// The Kaja page's sub-pages (mezo-r36n9.288.8): the score, one contributor, the search page and the goals.

struct KVSubHead: View {
    let title: String
    let onClose: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            KVBackButton(onClose: onClose)
            Text(title).font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                .lineLimit(2).minimumScaleFactor(0.8)
            Spacer()
        }
    }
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
                    VKCard {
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
                    .kajaTint(VKHue.kaja.strong, at: .topTrailing, strength: 0.16)
                }
                if !model.meals.isEmpty {
                    VKSectionTitle("Étkezésenként")
                    VKCard(padding: 14) {
                        VStack(spacing: 12) {
                            ForEach(model.meals) { m in
                                Button { onMeal(m.id) } label: {
                                    HStack(spacing: 12) {
                                        Text(KVModel.time(m.hour)).font(.footnote).monospacedDigit().foregroundStyle(VK.ink3)
                                        Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1)
                                        Spacer()
                                        KVMiniScore(score: m.score, size: 30)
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
                    VKCard {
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
    let onClose: () -> Void
    let onMeal: (UUID) -> Void

    private var copy: KVFactorCopy { KVFactorCopy.of(factor.key, isLimit: factor.isLimit) }
    private var meals: [KVMeal] { factor.mealIds.compactMap { id in model.meals.first { $0.id == id } } }
    private var fraction: Double { factor.max > 0 ? min(abs(factor.points) / factor.max, 1) : 0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                KVSubHead(title: factor.name, onClose: onClose)
                heroCard
                if !meals.isEmpty {
                    VKSectionTitle(factor.isLimit ? "Ami ma lehúzta" : "Ami ma adta")
                    VKCard(padding: 14) {
                        VStack(spacing: 12) {
                            ForEach(meals) { m in
                                Button { onMeal(m.id) } label: {
                                    HStack(spacing: 12) {
                                        ZStack {
                                            Circle().fill(factor.hue.opacity(0.2))
                                            Image(systemName: m.icon).font(.system(size: 13, weight: .bold)).foregroundStyle(factor.hue)
                                        }.frame(width: 34, height: 34)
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
                VKCard {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(copy.tips, id: \.self) { t in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Circle().fill(factor.hue).frame(width: 6, height: 6).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
                                Text(t).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .kajaTint(factor.hue, at: .topLeading, strength: 0.12)
                VKSectionTitle("Mit mér és miért")
                VKCard {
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
    }

    private var heroCard: some View {
        VKCard {
            HStack(alignment: .center, spacing: 18) {
                ZStack {
                    Circle().stroke(VK.track, lineWidth: 10)
                    Circle().trim(from: 0, to: fraction)
                        .stroke(AngularGradient(colors: [factor.hue.opacity(0.4), factor.hue], center: .center),
                                style: StrokeStyle(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(-90))
                        .shadow(color: factor.hue.opacity(0.7), radius: 8)
                    Image(systemName: factor.icon).font(.system(size: 26, weight: .bold)).foregroundStyle(factor.hue)
                }
                .frame(width: 92, height: 92)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(KVFactorRow(factor: factor).signed + " pont")
                        .font(.system(size: 36, weight: .light)).monospacedDigit()
                        .foregroundStyle(factor.points > 0 ? VK.better : (factor.points < 0 ? VK.worse : VK.ink))
                    Text(factor.note).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(factor.isLimit ? "Legfeljebb \(Int(factor.max.rounded())) pontot vonhat le."
                                        : "Legfeljebb \(Int(factor.max.rounded())) pontot adhat.")
                        .font(.footnote).foregroundStyle(VK.ink3)
                }
            }
        }
        .kajaTint(factor.hue, at: .topLeading, strength: 0.22)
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
    @Environment(\.foodClient) private var food
    @State private var mode = Mode.all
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
                parts.append("\(Int(kcal.rounded())) kcal · F \(Int(p.rounded())) g / adag")
                var start = MealStart(entrance: .recipe); start.recipe = r
                out.append(Row(id: "r" + r.id.uuidString, title: r.name, sub: parts.joined(separator: " · "),
                               glyph: "book.closed.fill", color: VK.carbs, start: start))
            }
        }
        if mode == .all || mode == .usuals, !filters.contains(.quick), !filters.contains(.home), !filters.contains(.starred) {
            for u in usuals where hit(u.title) {
                if filters.contains(.protein) { continue }
                var start = MealStart(entrance: .usual); start.usual = u
                out.append(Row(id: "u" + u.key, title: u.title,
                               sub: "szokásos · \(u.count)×" + (u.kcal.map { " · \($0) kcal" } ?? ""),
                               glyph: "arrow.counterclockwise", color: VKHue.kaja.light, start: start))
            }
        }
        if mode == .all || mode == .pantry, !filters.contains(.quick), !filters.contains(.starred) {
            for p in pantry where hit(p.name) {
                if filters.contains(.home) && !p.onShelf { continue }
                if filters.contains(.protein) && (p.proteinG ?? 0) < 15 { continue }
                let basis = p.per.map { "\(Int($0)) \(p.unit ?? "g")" } ?? ""
                let facts = [p.kcal.map { "\(Int($0.rounded())) kcal" }, p.proteinG.map { "F \(Int($0.rounded())) g" }].compactMap { $0 }
                let sub = (["kamra"] + (p.brand.map { [$0] } ?? []) + (basis.isEmpty ? [] : [basis + ": " + facts.joined(separator: " · ")]))
                    .joined(separator: " · ")
                let start = p.servingFacts.map { MealStart(entrance: .serving, serving: $0) }
                out.append(Row(id: "p" + ((p.id ?? p.catalogId)?.uuidString ?? p.name), title: p.name, sub: sub,
                               glyph: "cabinet.fill", color: Color(red: 0.85, green: 0.62, blue: 0.35), start: start))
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
            .padding(14).background { VKCardBackground(radius: 18) }
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(Mode.allCases, id: \.self) { m in
                        Button { mode = m } label: {
                            Text(m.rawValue).font(.subheadline.weight(.semibold)).foregroundStyle(mode == m ? Color.black : VK.ink2)
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(Capsule().fill(mode == m ? AnyShapeStyle(VKHue.kaja.light) : AnyShapeStyle(.white.opacity(0.07))))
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
                        ProgressView().tint(VK.ink2).padding(.top, 40)
                    } else if list.isEmpty {
                        Text(failed ? "Most nem érem el a listákat. Húzd le, vagy próbáld újra később."
                                    : (query.isEmpty ? "Nincs találat ezekkel a szűrőkkel." : "Nincs találat erre: „\(query)”."))
                            .font(.subheadline).foregroundStyle(VK.ink3).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity).padding(.top, 40)
                    }
                    ForEach(list) { r in
                        Button { if let s = r.start { onLog(s) } } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle().fill(r.color.opacity(0.2))
                                    Image(systemName: r.glyph).font(.system(size: 14, weight: .bold)).foregroundStyle(r.color)
                                }.frame(width: 38, height: 38)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.title).font(.body.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(2)
                                    Text(r.sub).font(.caption).foregroundStyle(VK.ink3).lineLimit(2)
                                }
                                Spacer()
                                if r.start != nil {
                                    Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                                        .frame(width: 32, height: 32).background(Circle().fill(.white.opacity(0.1)))
                                }
                            }
                            .padding(12).background { VKCardBackground(radius: 18) }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(r.start == nil)
                        .accessibilityLabel("\(r.title), \(r.sub)")
                        .accessibilityHint(r.start != nil ? "Rögzítem" : "Ehhez nincs mennyiségi adat")
                    }
                }
                .padding(.bottom, 100)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
        }
        .padding(.horizontal, 16)
        .background(VK.ground.ignoresSafeArea())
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
        .sheet(item: $editing) { g in
            KVGoalEditor(goal: g, onSet: onSet) { editing = nil }
                .presentationDetents([.medium])
        }
    }

    @ViewBuilder private func section(_ title: String, _ goals: [KVGoal]) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                VKSectionTitle(title)
                VKCard {
                    VStack(spacing: 16) {
                        ForEach(goals) { g in
                            VStack(alignment: .leading, spacing: 6) {
                                KVGoalBar(goal: g)
                                HStack {
                                    Text(g.own ? "Automatikus: \(KVGoalEditor.fmt(g.auto)) \(g.unit)" : "Automatikusan számolva")
                                        .font(.caption).foregroundStyle(VK.ink3)
                                    Spacer()
                                    Button("Átírom") { editing = g }
                                        .font(.caption.weight(.semibold)).foregroundStyle(VKHue.kaja.light)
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
            .padding(14).background { VKCardBackground(radius: 18) }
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
                    Text("Vissza az automatikusra").font(.subheadline.weight(.semibold)).foregroundStyle(VKHue.kaja.light)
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
