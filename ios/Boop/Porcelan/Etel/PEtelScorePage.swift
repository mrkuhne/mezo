import SwiftUI
import BoopCore
import BoopDesign

/// **The Étel score detail in Porcelán**: why this number, what it is made of. The same inputs and outputs as
/// `KajaScorePage` (read-only; a meal row opens that meal). Pushed under the Étel page, so it draws its own way back.
struct PEtelScorePage: View {
    let model: KVModel
    let onClose: () -> Void
    let onMeal: (UUID) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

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
        let plus = model.factors.filter { $0.points > 0 }.reduce(0) { $0 + $1.points }
        let minus = model.factors.filter { $0.points < 0 }.reduce(0) { $0 + $1.points }
        ScrollView {
            VStack(alignment: .leading, spacing: PC.groupGap) {
                headline
                if !model.locked, let score = model.score { breakdown(plus: plus, minus: minus, score: score) }
                if !model.meals.isEmpty { meals }
                if !model.week.isEmpty { week }
                VStack(alignment: .leading, spacing: 10) {
                    PCGroupHead("Hogyan számolunk?")
                    Text("A pontszám a minőségi tényezőkből adódik össze. A felfelé vivők együtt legfeljebb 100 pontot adnak, a határok túllépése levon. Amihez nincs adat, az kimarad, és a többi tényező súlya nő. Csak akkor nyílik meg, ha a napi kalóriacélod 40 %-át már rögzítetted.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
                }
            }
            .padding(.horizontal, PC.margin).padding(.top, 6).padding(.bottom, 132)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(spacing: 10) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onClose)
                Text("Étel-pontszám").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            .frame(height: 48).padding(.horizontal, PC.margin - 4).padding(.bottom, 4)
        }
        .background { PCGround(lean: .warm) }
    }

    // MARK: Dial and the sentence

    private var headline: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(spacing: 18))
        return PCTile {
            layout {
                PCDial(value: model.locked ? nil : model.score.map(Double.init), hue: .food, size: 132, accessibilityName: "Étel-pontszám")
                VStack(alignment: .leading, spacing: 6) {
                    Text(model.dayWord.map(kajaSentence) ?? (model.locked ? "Még zárva" : "Nincs pontszám"))
                        .font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(averageLine).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: How it adds up

    private func breakdown(plus: Double, minus: Double, score: Int) -> some View {
        let lifters = model.factors.filter { $0.points > 0 }.sorted { $0.points > $1.points }
        let pullers = model.factors.filter { $0.points < 0 }
        return VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Így jön ki")
            PCTile {
                VStack(alignment: .leading, spacing: 14) {
                    line("Ami felfelé vitte", String(format: "+%.0f", plus), PC.better)
                    line("Ami lehúzta", String(format: "−%.0f", abs(minus)), PC.worse)
                    Rectangle().fill(PC.hairline).frame(height: 1)
                    line("Étel-pontszám", "\(score)", PC.ink)
                    GeometryReader { geo in
                        HStack(spacing: 2) {
                            ForEach(Array(lifters.enumerated()), id: \.element.id) { i, f in
                                Rectangle().fill(PC.recovery.opacity(i.isMultiple(of: 2) ? 1 : 0.62))
                                    .frame(width: max(2, geo.size.width * f.points / 100))
                            }
                            ForEach(pullers) { f in
                                Rectangle().fill(PC.worse.opacity(0.8)).frame(width: max(2, geo.size.width * abs(f.points) / 100))
                            }
                            Spacer(minLength: 0)
                        }
                        .clipShape(Capsule())
                        .background(Capsule().fill(PC.well))
                    }
                    .frame(height: 12)
                    .accessibilityHidden(true)
                    Text("Minden szelet egy tényező. Amihez ma nincs adat, kimarad, és nem von le.")
                        .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func line(_ t: String, _ v: String, _ c: Color) -> some View {
        HStack {
            Text(t).font(PCFont.body).foregroundStyle(PC.ink2)
            Spacer()
            Text(v).font(PCFont.number(20, .semibold, relativeTo: .headline)).foregroundStyle(c)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Meals

    private var meals: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Étkezésenként")
            PCTray {
                ForEach(Array(model.meals.enumerated()), id: \.element.id) { i, m in
                    if i > 0 { PCRule(inset: 18) }
                    Button { onMeal(m.id) } label: {
                        PCShelfRow(title: m.name, line: KVModel.time(m.hour), opens: true) { PEtelScoreBadge(score: m.score, size: 32) }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name)" + (m.score.map { ", pontszám \($0)" } ?? ""))
                    }
                    .buttonStyle(PCPress(tick: false))
                }
            }
        }
    }

    // MARK: The week's days

    private var week: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("A hét napjai")
            PCWell(padding: 16, radius: PC.tileRadius) {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(model.week.enumerated()), id: \.offset) { i, d in
                        VStack(spacing: 6) {
                            Text(d.score.map(String.init) ?? " ").font(PCFont.number(12, .semibold, relativeTo: .caption2))
                                .foregroundStyle(PC.ink2)
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(d.score != nil
                                      ? AnyShapeStyle(LinearGradient(colors: [PC.carbs, PC.load], startPoint: .top, endPoint: .bottom))
                                      : AnyShapeStyle(PC.ink3.opacity(0.22)))
                                .frame(height: d.score.map { max(8, CGFloat($0)) } ?? 8)
                            Text(Self.letters[i % 7]).font(.system(.caption2, design: .rounded).weight(.semibold))
                                .foregroundStyle(d.date == model.date ? PC.ink : PC.ink3)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(Self.letters[i % 7]): " + (d.score.map { "\($0) pont" } ?? (d.locked ? "zárva" : "nincs pontszám")))
                    }
                }
                .frame(height: 140, alignment: .bottom)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
        }
    }
}
