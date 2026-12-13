import SwiftUI
import BoopCore
import BoopDesign

/// The two tabs of the score page.
enum KVEtelScoreTab: String, CaseIterable, Identifiable {
    case points, glucose
    var id: String { rawValue }
    var title: String { self == .points ? "Pontszám" : "Vércukor" }
}

/// The quality score page in the Kavics look (representative detail page no. 2). Same data and routes as
/// `KajaScorePage` (the model, the meal route) with the glucose line as its second tab: a big inlaid ring the tile
/// zooms into, the two tabs as a pressed segment, the composition of the day, the meals, the week.
struct KVEtelScorePage: View {
    let model: KVModel
    var tab: KVEtelScoreTab = .points
    let onClose: () -> Void
    let onMeal: (UUID) -> Void

    @State private var shown: KVEtelScoreTab
    @State private var howOpen = KVEtelScorePage.reviewOpen
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var segment

    init(model: KVModel, tab: KVEtelScoreTab = .points, onClose: @escaping () -> Void, onMeal: @escaping (UUID) -> Void) {
        self.model = model; self.tab = tab; self.onClose = onClose; self.onMeal = onMeal
        _shown = State(initialValue: tab)
    }

    private static var reviewOpen: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "kvOpen")
        #else
        false
        #endif
    }

    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    private var big: Bool { type.isAccessibilitySize }

    private var weekAverage: Int? {
        let s = model.week.compactMap(\.score)
        return s.isEmpty ? nil : Int((Double(s.reduce(0, +)) / Double(s.count)).rounded())
    }

    private var averageLine: String {
        guard let avg = weekAverage else { return "Ezen a héten még nincs több pontszám." }
        guard let s = model.score else { return "A heti átlagod \(avg)." }
        let d = s - avg
        return d == 0 ? "Pont a heti átlagod (\(avg))." : "A heti átlagod \(avg) — ez \(abs(d)) ponttal \(d > 0 ? "jobb" : "gyengébb")."
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: KV.s20) {
                hero
                segmented
                Group {
                    switch shown {
                    case .points: pointsTab
                    case .glucose: glucoseTab
                    }
                }
                .transition(.opacity)
            }
            .padding(.horizontal, KV.margin)
            .padding(.top, KV.s8)
            .padding(.bottom, KV.s40 + KV.s20)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { topRow }
        .kvGround()
        .vkZoomPage("etel.score.\(tab.rawValue)")
    }

    // MARK: Top row

    private var topRow: some View {
        HStack(spacing: 12) {
            KVRoundButton(symbol: "chevron.left", label: "Vissza", size: 40, action: onClose)
            Text("Étel-pontszám").font(KVType.headline).foregroundStyle(KV.ink).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, KV.margin)
        .frame(height: 54)
        .background { KV.ground.ignoresSafeArea(edges: .top) }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    // MARK: Hero

    private var hero: some View {
        let state = model.locked ? "zárva" : (model.score == nil ? "nincs pontszám" : "")
        return HStack(spacing: KV.s20) {
            KVRing(value: model.locked ? nil : model.score.map { Double($0) / 100 }, hue: .honey,
                   size: big ? 120 : 150, line: 13) {
                VStack(spacing: 0) {
                    Text(model.locked ? "–" : (model.score.map(String.init) ?? "–")).font(KVType.numXL).foregroundStyle(KV.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text("pont").font(KVType.caption).foregroundStyle(KV.ink2)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(model.dayWord.map(kajaSentence) ?? (model.locked ? "Még zárva" : "Nincs pontszám"))
                    .font(KVType.title).foregroundStyle(KV.ink).fixedSize(horizontal: false, vertical: true)
                Text(averageLine).font(KVType.callout).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvRaised(tint: KVHue.honey.tint)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Étel-pontszám" + (model.score.map { ": \($0) pont" } ?? "") + ". "
                            + (model.dayWord ?? state) + ". " + averageLine)
    }

    // MARK: The pressed segment

    private var segmented: some View {
        HStack(spacing: 0) {
            ForEach(KVEtelScoreTab.allCases) { t in
                Button {
                    withAnimation(KVMotion.pick(KVMotion.component, reduce: reduceMotion)) { shown = t }
                } label: {
                    Text(t.title).font(KVType.bodyStrong)
                        .foregroundStyle(shown == t ? KV.ink : KV.ink2)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if shown == t {
                                KVRaisedShape(radius: 18, lift: 0.5).padding(2)
                                    .matchedGeometryEffect(id: "thumb", in: segment)
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(shown == t ? .isSelected : [])
            }
        }
        .padding(3)
        .kvWell(radius: 22)
        .sensoryFeedback(.selection, trigger: shown)
    }

    // MARK: Pontszám tab

    @ViewBuilder private var pointsTab: some View {
        let plus = model.factors.filter { $0.points > 0 }.reduce(0) { $0 + $1.points }
        let minus = model.factors.filter { $0.points < 0 }.reduce(0) { $0 + $1.points }
        if !model.locked, let score = model.score {
            VStack(alignment: .leading, spacing: KV.s16) {
                Text("Így jön ki").kvLabel(KVHue.honey.ink)
                line("Ami felfelé vitte", String(format: "+%.0f", plus), KVHue.sage.ink)
                line("Ami lehúzta", "\u{2212}" + String(format: "%.0f", abs(minus)), KVHue.brick.ink)
                KVHair()
                line("Étel-pontszám", "\(score)", KV.ink)
                composition
                Text("Minden szelet egy tényező. Amihez ma nincs adat, kimarad, és nem von le.")
                    .font(KVType.caption).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(KV.s20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .kvFlat(radius: KV.rCard, tint: KV.sand.opacity(0.35))
        }
        if !model.meals.isEmpty {
            VStack(alignment: .leading, spacing: KV.s12) {
                Text("Étkezésenként").kvLabel()
                ForEach(model.meals) { m in mealRow(m) }
            }
        }
        if !model.week.isEmpty { weekCard }
        KVExpander(closedTitle: "Hogyan számolunk?", openTitle: "Elrejtem", hue: .honey, open: $howOpen) {
            Text("A pontszám a minőségi tényezőkből adódik össze. A felfelé vivők együtt legfeljebb 100 pontot adnak, a határok túllépése levon. Amihez nincs adat, az kimarad, és a többi tényező súlya nő. Csak akkor nyílik meg, ha a napi kalóriacélod 40 %-át már rögzítetted.")
                .font(KVType.callout).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, KV.s8)
        }
    }

    private func line(_ t: String, _ v: String, _ c: Color) -> some View {
        HStack {
            Text(t).font(KVType.body).foregroundStyle(KV.ink2)
            Spacer(minLength: 8)
            Text(v).font(KVType.numM).foregroundStyle(c)
        }
        .accessibilityElement(children: .combine)
    }

    /// The day's composition: one inlaid groove, a slice per factor (sage = adds, brick = takes).
    private var composition: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                KVWellShape(radius: 7)
                HStack(spacing: 2) {
                    ForEach(model.factors.filter { $0.points > 0 }.sorted { $0.points > $1.points }) { f in
                        Rectangle().fill(KVHue.honey.strong).frame(width: max(2, geo.size.width * f.points / 100))
                    }
                    ForEach(model.factors.filter { $0.points < 0 }) { f in
                        Rectangle().fill(KVHue.brick.strong).frame(width: max(2, geo.size.width * abs(f.points) / 100))
                    }
                    Spacer(minLength: 0)
                }
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .padding(2)
            }
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }

    private func mealRow(_ m: KVMeal) -> some View {
        Button { onMeal(m.id) } label: {
            HStack(spacing: 12) {
                Text(KVModel.time(m.hour)).font(KVType.numS).foregroundStyle(KV.ink2).frame(width: 50, alignment: .leading)
                Text(m.name).font(KVType.bodyStrong).foregroundStyle(KV.ink).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 6)
                KVEtelScoreMark(score: m.score, size: 40)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(KV.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, KV.s16).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .kvRaised(radius: KV.rTile, lift: 0.7)
            .contentShape(RoundedRectangle(cornerRadius: KV.rTile, style: .continuous))
        }
        .buttonStyle(.kvPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name)" + (m.score.map { ", pontszám \($0)" } ?? ""))
    }

    private var weekCard: some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            Text("A hét napjai").kvLabel()
            VStack(spacing: 8) {
                KVMiniBars(values: model.week.map { $0.score.map(Double.init) },
                           highlight: model.week.firstIndex { $0.date == model.date }, hue: .honey)
                    .frame(height: 96)
                HStack(spacing: 3) {
                    ForEach(Array(model.week.enumerated()), id: \.offset) { i, d in
                        VStack(spacing: 2) {
                            Text(d.score.map(String.init) ?? "–").font(KVType.caption).monospacedDigit().foregroundStyle(KV.ink2)
                            Text(Self.letters[i % 7]).font(KVType.label)
                                .foregroundStyle(d.date == model.date ? KVHue.honey.ink : KV.ink3)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(Self.letters[i % 7]): " + (d.score.map { "\($0) pont" } ?? (d.locked ? "zárva" : "nincs pontszám")))
                    }
                }
            }
            .padding(KV.s16)
            .frame(maxWidth: .infinity)
            .kvFlat(radius: KV.rCard, tint: KV.sand.opacity(0.35))
        }
    }

    // MARK: Vércukor tab

    @ViewBuilder private var glucoseTab: some View {
        let word = model.locked ? nil : model.glucoseWord.map(kajaSentence)
        VStack(alignment: .leading, spacing: KV.s12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Vércukorhatás").kvLabel(KVHue.honey.ink)
                Spacer(minLength: 6)
                KVChip(text: "becsült")
            }
            Text(word ?? "–").font(KVType.title).foregroundStyle(word == nil ? KV.ink3 : KV.ink)
            Text(word == nil ? (model.locked ? "zárva" : "nincs adat")
                              : (model.spikes == 0 ? "Nem volt nagy kiugrás." : "\(model.spikes) várható kiugrás."))
                .font(KVType.callout).foregroundStyle(KV.ink2)
            if !model.meals.isEmpty {
                KVEtelGlucoseCurve(meals: model.meals, now: model.nowHour ?? 23, onMeal: onMeal)
                    .frame(height: 170).padding(.top, KV.s8)
                KVEtelGlucoseLegend()
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KV.sand.opacity(0.35))
        if !model.meals.isEmpty {
            VStack(alignment: .leading, spacing: KV.s12) {
                Text("Étkezésenként").kvLabel()
                ForEach(model.meals) { m in glucoseRow(m) }
            }
        } else {
            KVEmpty(title: "Erre a napra nincs rögzített étkezés.", hue: .honey)
        }
    }

    private func glucoseRow(_ m: KVMeal) -> some View {
        let hue: KVHue? = switch m.glucose { case .low: .sage; case .mid: .honey; case .high: .brick; case nil: nil }
        return Button { onMeal(m.id) } label: {
            HStack(spacing: 12) {
                Text(KVModel.time(m.hour)).font(KVType.numS).foregroundStyle(KV.ink2).frame(width: 50, alignment: .leading)
                Text(m.name).font(KVType.bodyStrong).foregroundStyle(KV.ink).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 6)
                KVChip(text: m.glucose?.word ?? "nincs adat", hue: hue)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(KV.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, KV.s16).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .kvRaised(radius: KV.rTile, lift: 0.7)
            .contentShape(RoundedRectangle(cornerRadius: KV.rTile, style: .continuous))
        }
        .buttonStyle(.kvPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name), vércukorhatás: \(m.glucose?.word ?? "nincs adat")")
    }
}
