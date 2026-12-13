import SwiftUI
import BoopCore
import BoopDesign

/// **The food score opened up** (Étel → the score orbit) in the Csillagkép look (`mezo-r36n9.436`): the representative
/// detail page of Étel. The shipped `KajaScorePage`'s inputs and content — the day's score and verdict against the week,
/// how it adds up (every factor a segment of one line), the meals by their own score, the week's days — on the night
/// sky, one instrument instead of four cards.
struct CKEtelScorePage: View {
    let model: KVModel
    let onClose: () -> Void
    let onMeal: (UUID) -> Void

    private var plus: Double { model.factors.filter { $0.points > 0 }.reduce(0) { $0 + $1.points } }
    private var minus: Double { model.factors.filter { $0.points < 0 }.reduce(0) { $0 + $1.points } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CK.section) {
                hero
                if !model.locked, let score = model.score { sum(score) }
                if !model.meals.isEmpty { meals }
                if !model.week.isEmpty { week }
                VStack(alignment: .leading, spacing: 10) {
                    CKSectionHead("Hogyan számolunk?")
                    Text("A pontszám a minőségi tényezőkből adódik össze. A felfelé vivők együtt legfeljebb 100 pontot adnak, a határok túllépése levon. Amihez nincs adat, az kimarad, és a többi tényező súlya nő. Csak akkor nyílik meg, ha a napi kalóriacélod 40 %-át már rögzítetted.")
                        .ckBody().fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, CK.margin)
            .padding(.top, CK.hit + 18)
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background { CKSky(hue: CK.gold, seed: 13) }
        .overlay(alignment: .topLeading) {
            CKIconButton("chevron.left", label: "Vissza", action: onClose).padding(.leading, CK.margin - 6).padding(.top, 4)
        }
    }

    private var hero: some View {
        VStack(spacing: 14) {
            Text("Étel-pontszám").ckLabel(CK.gold).accessibilityAddTraits(.isHeader)
            CKOrbit(value: model.locked ? nil : model.score.map { Double($0) / 100 }, hue: CK.gold, line: 7) {
                VStack(spacing: 2) {
                    if model.locked {
                        Image(systemName: "lock").font(.title2.weight(.light)).foregroundStyle(CK.ink2)
                        Text("még \(model.kcalToUnlock) kcal").font(.ckFixed(13)).foregroundStyle(CK.ink3)
                    } else {
                        Text(model.score.map { "\($0)" } ?? "–").font(.ckDisplay(68, .light, relativeTo: .largeTitle))
                            .foregroundStyle(model.score == nil ? CK.ink3 : CK.ink)
                        Text("pont").font(.footnote).foregroundStyle(CK.ink3)
                    }
                }
            }
            .frame(width: 220, height: 220)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(model.locked ? "Étel-pontszám: még zárva, még \(model.kcalToUnlock) kilokalória kell hozzá."
                                             : "Étel-pontszám: " + (model.score.map { "\($0) pont" } ?? "nincs pontszám"))
            Text(model.dayWord.map(kajaSentence) ?? (model.locked ? "Még zárva" : "Nincs pontszám"))
                .font(.ckDisplay(26, .regular, relativeTo: .title2)).foregroundStyle(CK.ink).multilineTextAlignment(.center)
            Text(model.scoreAverageLine).ckBody().multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    /// „Így jön ki": up, down, the sum, and the factors as segments of one line.
    private func sum(_ score: Int) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("Így jön ki")
            VStack(alignment: .leading, spacing: 12) {
                line("Ami felfelé vitte", String(format: "+%.0f", plus), CK.mint)
                line("Ami lehúzta", String(format: "−%.0f", abs(minus)), CK.rose)
                Rectangle().fill(CK.hairline).frame(height: 1)
                line("Étel-pontszám", "\(score)", CK.ink)
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        let ups = model.factors.filter { $0.points > 0 }.sorted { $0.points > $1.points }
                        ForEach(Array(ups.enumerated()), id: \.element.id) { i, f in
                            Capsule().fill(CK.gold.opacity(max(1 - Double(i) * 0.12, 0.35)))
                                .frame(width: max(2, geo.size.width * f.points / 100))
                        }
                        ForEach(model.factors.filter { $0.points < 0 }) { f in
                            Capsule().fill(CK.rose).frame(width: max(2, geo.size.width * abs(f.points) / 100))
                        }
                        Spacer(minLength: 0)
                    }
                }
                .frame(height: 6)
                .background(Capsule().fill(CK.track))
                .accessibilityHidden(true)
                Text("Minden szelet egy tényező. Amihez ma nincs adat, kimarad, és nem von le.")
                    .font(.footnote).foregroundStyle(CK.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .ckPanel(.lit, glow: CK.gold)
        }
    }

    private var meals: some View {
        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("Étkezésenként")
            VStack(spacing: 0) {
                ForEach(Array(model.meals.enumerated()), id: \.element.id) { i, m in
                    if i > 0 { Rectangle().fill(CK.hairline).frame(height: 1).padding(.leading, 16) }
                    Button { onMeal(m.id) } label: {
                        HStack(spacing: 12) {
                            Text(KVModel.time(m.hour)).font(.ckFixed(13)).foregroundStyle(CK.ink3).frame(width: 46, alignment: .leading)
                            Text(m.name).font(.body).foregroundStyle(CK.ink).lineLimit(1)
                            Spacer(minLength: 8)
                            CKOrbit(value: m.score.map { Double($0) / 100 }, hue: CK.gold, line: 2.5) {
                                Text(m.score.map { "\($0)" } ?? "–").font(.ckFixed(12, .medium)).foregroundStyle(CK.ink)
                            }
                            .frame(width: 34, height: 34)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(CK.ink3)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CKPressStyle())
                    .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name)" + (m.score.map { ", pontszám \($0)" } ?? ""))
                }
            }
            .ckPanel()
        }
    }

    private var week: some View {
        let lit = model.week.firstIndex { $0.date == model.date }
        return VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("A hét napjai")
            VStack(spacing: 8) {
                CKBars(values: model.week.map { $0.score.map(Double.init) }, lit: lit, hue: CK.gold, band: nil)
                    .frame(height: 96)
                HStack(spacing: 0) {
                    ForEach(Array(model.week.enumerated()), id: \.offset) { i, d in
                        VStack(spacing: 2) {
                            Text(d.score.map { "\($0)" } ?? (d.locked ? "zár" : "–")).font(.ckFixed(11)).foregroundStyle(i == lit ? CK.ink : CK.ink2)
                            Text(KajaScorePage.letters[i % 7]).font(.ckFixed(11, .medium)).foregroundStyle(i == lit ? CK.ink : CK.ink3)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(KajaScorePage.letters[i % 7]): " + (d.score.map { "\($0) pont" } ?? (d.locked ? "zárva" : "nincs pontszám")))
                    }
                }
            }
            .padding(16)
            .ckPanel()
        }
    }

    private func line(_ t: String, _ v: String, _ c: Color) -> some View {
        HStack {
            Text(t).font(.body).foregroundStyle(CK.ink2)
            Spacer()
            Text(v).font(.ckFixed(20, .medium)).foregroundStyle(c)
        }
        .accessibilityElement(children: .combine)
    }
}
