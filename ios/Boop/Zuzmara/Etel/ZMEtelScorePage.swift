import SwiftUI
import BoopCore
import BoopDesign

/// The day-score page of Étel in Atlas · Zúzmara (mezo-r36n9.439): `KajaScorePage`'s content and actions — the dial with
/// the day's word and the week average, „Így jön ki" (what lifted, what pulled, the slices), the meals with their
/// scores (each opens its meal page), the week's days and „Hogyan számolunk?" — on the frost board.
struct ZMEtelScorePage: View {
    let model: KVModel
    let onClose: () -> Void
    let onMeal: (UUID) -> Void
    /// Opens a factor's page (the same destination the classic list opens).
    var onFactor: (KVFactor) -> Void = { _ in }
    @Environment(\.dynamicTypeSize) private var type

    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    private var weekAverage: Int? {
        let s = model.week.compactMap(\.score)
        return s.isEmpty ? nil : Int((Double(s.reduce(0, +)) / Double(s.count)).rounded())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZM.gap) {
                head.padding(.bottom, 6)
                focus.zmReveal(0)
                if !model.locked, let score = model.score { breakdown(score).zmReveal(1) }
                ZMEtelFactorGrid(factors: KVFactor.all(model.factors), onTap: onFactor).zmReveal(2)
                if !model.meals.isEmpty { meals.zmReveal(2) }
                if !model.week.isEmpty { week.zmReveal(3) }
                how.zmReveal(4)
            }
            .padding(.horizontal, ZM.margin)
            .padding(.bottom, ZM.bottomClearance)
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(Self.reviewAnchor)
        .background { ZMGround() }
    }

    /// Simulator review: `-zmScroll 0…1` opens this page scrolled too (as every `ZMPage`). Nil in use.
    private static var reviewAnchor: UnitPoint? {
        #if DEBUG
        let v = UserDefaults.standard.double(forKey: "zmScroll")
        return v > 0 ? UnitPoint(x: 0.5, y: v) : nil
        #else
        return nil
        #endif
    }

    // MARK: - head

    private var head: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZMCoinButton(.back, label: "Vissza", hint: "Vissza az Étel oldalra", action: onClose)
            VStack(alignment: .leading, spacing: 2) {
                Text("ATLAS · ÉTEL").font(.caption.weight(.bold)).tracking(4).foregroundStyle(ZM.glacier)
                    .accessibilityHidden(true)
                Text("Étel-pontszám").font(.system(.largeTitle, weight: .light)).foregroundStyle(ZM.ink)
                    .accessibilityAddTraits(.isHeader).lineLimit(1).minimumScaleFactor(0.7)
                Text(ZMDay.dateLine(model.date)).font(.subheadline.weight(.medium)).foregroundStyle(ZM.ink2)
            }
        }
        .padding(.top, 6)
    }

    // MARK: - the dial and the week average

    private var focus: some View {
        ZMTile(.slate, padding: 18) {
            if type.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 16) { dial; words }
            } else {
                HStack(alignment: .center, spacing: 18) { dial; words }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var dial: some View {
        ZMDial(value: model.locked ? nil : model.score.map(Double.init), max: 100,
               text: model.locked || model.score == nil ? "–" : nil,
               word: model.locked ? "zárva" : (model.score == nil ? "nincs adat" : "pont"), size: 112)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityLabel(model.locked ? "Étel-pontszám: zárva" : model.score.map { "Étel-pontszám: \($0)" } ?? "Nincs pontszám")
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZMLabel("A nap szava")
            Text(model.dayWord.map(kajaSentence) ?? (model.locked ? "Még zárva" : "Nincs pontszám"))
                .font(.system(.title2, design: .serif).weight(.medium)).zmInk(.primary)
                .fixedSize(horizontal: false, vertical: true)
            ZMVoice(averageLine)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var averageLine: String {
        guard let avg = weekAverage else { return "Ezen a héten még nincs több pontszám." }
        guard let s = model.score else { return "A heti átlagod \(avg)." }
        let d = s - avg
        return d == 0 ? "Pont a heti átlagod (\(avg))." : "A heti átlagod \(avg) — ez \(abs(d)) ponttal \(d > 0 ? "jobb" : "gyengébb")."
    }

    // MARK: - Így jön ki

    private func breakdown(_ score: Int) -> some View {
        let lifts = model.factors.filter { $0.points > 0 }.sorted { $0.points > $1.points }
        let pulls = model.factors.filter { $0.points < 0 }
        let plus = lifts.reduce(0) { $0 + $1.points }
        let minus = pulls.reduce(0) { $0 + $1.points }
        return ZMTile(.milk) {
            VStack(alignment: .leading, spacing: 14) {
                ZMLabel("Így jön ki")
                line("Ami felfelé vitte", String(format: "+%.0f", plus), ZM.good)
                line("Ami lehúzta", String(format: "−%.0f", abs(minus)), ZM.watch)
                Rectangle().fill(ZM.hairline).frame(height: 1)
                HStack(alignment: .firstTextBaseline) {
                    Text("Étel-pontszám").font(.body).foregroundStyle(ZM.ink2)
                    Spacer()
                    ZMNumeral("\(score)", size: 40)
                }
                .accessibilityElement(children: .combine)
                GeometryReader { g in
                    HStack(spacing: 2) {
                        ForEach(Array(lifts.enumerated()), id: \.element.id) { i, f in
                            Rectangle().fill(ZM.glacier.opacity(max(0.35, 1 - Double(i) * 0.08)))
                                .frame(width: max(2, g.size.width * f.points / 100))
                        }
                        ForEach(pulls) { f in
                            Rectangle().fill(ZM.watch.opacity(0.85)).frame(width: max(2, g.size.width * abs(f.points) / 100))
                        }
                        Spacer(minLength: 0)
                    }
                    .background(Capsule().fill(ZM.frost))
                    .clipShape(Capsule())
                }
                .frame(height: 10)
                .accessibilityElement()
                .accessibilityLabel("Minden szelet egy tényező. Amihez ma nincs adat, kimarad, és nem von le.")
            }
        }
    }

    private func line(_ t: String, _ v: String, _ c: Color) -> some View {
        HStack {
            HStack(spacing: 8) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.body).foregroundStyle(ZM.ink2) }
            Spacer()
            Text(v).font(.headline).monospacedDigit().foregroundStyle(ZM.ink)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Étkezésenként

    private var meals: some View {
        VStack(alignment: .leading, spacing: ZM.gap) {
            ZMSectionHead("Étkezésenként")
            ZMTile(.milk, padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(model.meals.enumerated()), id: \.element.id) { i, m in
                        if i > 0 { Rectangle().fill(ZM.hairline).frame(height: 1).padding(.leading, 68) }
                        Button { onMeal(m.id) } label: {
                            HStack(spacing: 12) {
                                ZMFoodView(ZMFood.match(m.name, slot: m.slot), size: 40, shadow: false)
                                Text(KVModel.time(m.hour)).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(ZM.ink3)
                                Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 6)
                                ZMCoin(m.score.map(String.init) ?? "–", progress: m.score.map { Double($0) / 100 }, size: 38)
                                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                            }
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .frame(minHeight: 56).contentShape(.rect)
                        }
                        .buttonStyle(ZMPressStyle(tick: false))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name)" + (m.score.map { ", pontszám \($0)" } ?? ""))
                        .accessibilityHint("Megnyitja az étkezést")
                        .accessibilityAddTraits(.isButton)
                    }
                }
            }
        }
    }

    // MARK: - A hét napjai

    private var week: some View {
        let days = model.week
        let selected = days.firstIndex { $0.date == model.date }
        return VStack(alignment: .leading, spacing: ZM.gap) {
            ZMSectionHead("A hét napjai")
            ZMTile(.milk) {
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                            Text(d.score.map(String.init) ?? " ").font(.caption2.weight(i == selected ? .bold : .semibold))
                                .monospacedDigit().foregroundStyle(i == selected ? ZM.ink : ZM.ink2)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    ZMBars(days.map { Double($0.score ?? 0) / 100 }, highlight: selected,
                           labels: days.indices.map { Self.letters[$0 % 7] },
                           dashed: Set(days.indices.filter { days[$0].score == nil }))
                        .frame(height: 130)
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("A hét napjai: " + days.indices.map { i in
                "\(Self.letters[i % 7]): " + (days[i].score.map { "\($0) pont" } ?? (days[i].locked ? "zárva" : "nincs pontszám"))
            }.joined(separator: ", "))
        }
    }

    // MARK: - Hogyan számolunk?

    private var how: some View {
        VStack(alignment: .leading, spacing: ZM.gap) {
            ZMSectionHead("Hogyan számolunk?")
            ZMTile(.milk) {
                Text("A pontszám a minőségi tényezőkből adódik össze. A felfelé vivők együtt legfeljebb 100 pontot adnak, a határok túllépése levon. Amihez nincs adat, az kimarad, és a többi tényező súlya nő. Csak akkor nyílik meg, ha a napi kalóriacélod 40 %-át már rögzítetted.")
                    .font(.subheadline).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
