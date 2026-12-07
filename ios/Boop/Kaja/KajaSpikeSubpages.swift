#if DEBUG
import SwiftUI
import BoopDesign

// THROWAWAY SPIKE (mezo-r36n9.288.8): the Kaja page's sub-pages.

private struct KSSubHead: View {
    let title: String
    let onClose: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Button(action: onClose) {
                Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink)
                    .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
            }.buttonStyle(.plain).accessibilityLabel("Vissza")
            Text(title).font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
            Spacer()
        }
    }
}

// MARK: - Score detail: why this number, what it is made of

struct KajaSpikeScorePage: View {
    let model: KSModel
    let onClose: () -> Void
    var body: some View {
                let minus = model.factors.filter { $0.points < 0 }.reduce(0) { $0 + $1.points }
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                KSSubHead(title: "Kaja-pontszám", onClose: onClose)
                HStack(spacing: 18) {
                    KSDialRing(value: model.score, word: "jó nap", hue: KajaHue.kaja, size: 130)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Jó nap").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                        Text("A heti átlagod 72 — ma 4 ponttal jobb.").font(.subheadline).foregroundStyle(VK.ink2)
                    }
                }
                .padding(.vertical, 8)
                VKCard {
                    VStack(alignment: .leading, spacing: 14) {
                        VKCardHead(icon: "plusminus", title: "Így jön ki", arrow: false)
                        line("Ami felfelé vitte", String(format: "+%.0f", Double(model.score) - minus), VK.better)
                        line("Ami lehúzta", String(format: "−%.0f", abs(minus)), VK.worse)
                        Rectangle().fill(VK.hairline).frame(height: 1)
                        line("Kaja-pontszám", "\(model.score)", VK.ink)
                        GeometryReader { geo in
                            HStack(spacing: 2) {
                                ForEach(model.factors.filter { $0.points > 0 }.sorted { $0.points > $1.points }) { f in
                                    Rectangle().fill(f.hue).frame(width: geo.size.width * f.points / 100)
                                }
                                ForEach(model.factors.filter { $0.points < 0 }) { f in
                                    Rectangle().fill(VK.worse.opacity(0.8)).frame(width: geo.size.width * abs(f.points) / 100)
                                }
                            }
                            .clipShape(Capsule())
                        }
                        .frame(height: 12)
                        Text("Minden színes szelet egy tényező. Amihez ma nincs adat, kimarad, és nem von le.")
                            .font(.footnote).foregroundStyle(VK.ink3)
                    }
                }
                .ksTint(KajaHue.kaja.strong, at: .topTrailing, strength: 0.16)
                VKSectionTitle("Étkezésenként")
                VKCard(padding: 14) {
                    VStack(spacing: 12) {
                        ForEach(model.meals) { m in
                            HStack(spacing: 12) {
                                Text(KSModel.time(m.hour)).font(.footnote).monospacedDigit().foregroundStyle(VK.ink3)
                                Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1)
                                Spacer()
                                KSMiniScore(score: m.score, size: 30)
                            }
                        }
                    }
                }
                VKSectionTitle("Az elmúlt hét")
                VKCard {
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(Array(zip(["H", "K", "Sze", "Cs", "P", "Szo", "V"], [72, 64, 81, model.score, 0, 0, 0])), id: \.0) { d, v in
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(v > 0 ? AnyShapeStyle(LinearGradient(colors: [KajaHue.kaja.light, KajaHue.kaja.strong], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(VK.track))
                                    .frame(height: v > 0 ? CGFloat(v) * 1.1 : 8)
                                Text(d).font(.caption2.weight(.semibold)).foregroundStyle(VK.ink3)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 130, alignment: .bottom)
                }
                VKSectionTitle("Hogyan számolunk?")
                Text("A pontszám a minőségi tényezőkből adódik össze. A felfelé vivők legfeljebb 100 pontot adnak, a határok túllépése levon. Csak akkor nyílik meg, ha a napi kalóriacélod 40 %-át már rögzítetted.")
                    .font(.subheadline).foregroundStyle(VK.ink2).padding(.horizontal, 4)
            }
            .padding(.horizontal, 16).padding(.bottom, 80)
        }
        .scrollIndicators(.hidden)
        .background(KajaSpike.ground.ignoresSafeArea())
    }
    private func line(_ t: String, _ v: String, _ c: Color) -> some View {
        HStack { Text(t).font(.body).foregroundStyle(VK.ink2); Spacer(); Text(v).font(.headline).monospacedDigit().foregroundStyle(c) }
    }
}

// MARK: - Meal detail — today's meal page (photo, pills, macros, score + eight dimensions, blood sugar, foods,
// Javítás · Törlés) carried over and restyled in the new kit

struct KajaSpikeMealPage: View {
    let meal: KSMeal
    let onClose: () -> Void
    private struct Dim: Identifiable { let id: String; let name: String; let value: Int; let hue: Color; let icon: String }
    private let dims: [Dim] = [
        Dim(id: "macro", name: "Makró-arány", value: 86, hue: VK.carbs, icon: "chart.pie.fill"),
        Dim(id: "nova", name: "Feldolgozottság", value: 92, hue: Color(red: 0.25, green: 0.75, blue: 0.75), icon: "sparkles"),
        Dim(id: "who", name: "WHO-határok", value: 70, hue: Color(red: 0.98, green: 0.45, blue: 0.65), icon: "checkmark.shield.fill"),
        Dim(id: "fat", name: "Zsírminőség", value: 81, hue: VK.terheles2, icon: "drop.triangle.fill"),
        Dim(id: "micro", name: "Rost", value: 64, hue: Color(red: 0.55, green: 0.80, blue: 0.22), icon: "leaf.fill"),
        Dim(id: "plant", name: "Növények", value: 75, hue: Color(red: 0.30, green: 0.78, blue: 0.45), icon: "square.grid.3x3.fill"),
        Dim(id: "density", name: "Energiasűrűség", value: 88, hue: VK.fat, icon: "scalemass.fill"),
        Dim(id: "context", name: "Időzítés", value: 90, hue: Color(red: 0.62, green: 0.52, blue: 0.98), icon: "clock.fill"),
    ]
    private let foods: [(String, String, Int)] = [("Bulgur, főtt", "180 g", 151), ("Csirkemell, sült", "140 g", 231),
                                                   ("Paradicsom", "120 g", 22), ("Uborka", "100 g", 12),
                                                   ("Feta", "40 g", 106), ("Olívaolaj", "10 g", 88)]

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: VK.gap) {
                    hero
                    VStack(alignment: .leading, spacing: VK.gap) {
                        macroTiles
                        scoreCard
                        dimensionGrid
                        glucoseCard
                        foodsCard
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 130)
            }
            .scrollIndicators(.hidden)
            actionBar
        }
        .background(KajaSpike.ground.ignoresSafeArea())
    }

    /// The photo (or the drawn food when there is none) under the title, a gradient so white type reads.
    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [Color(red: 0.42, green: 0.48, blue: 0.20), Color(red: 0.22, green: 0.30, blue: 0.16), KajaSpike.ground],
                           startPoint: .topTrailing, endPoint: .bottom)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: meal.icon).font(.system(size: 120, weight: .bold)).foregroundStyle(.white.opacity(0.10))
                        .padding(.top, 70).padding(.trailing, 20)
                }
                .frame(height: 300)
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40, style: .continuous))
                .padding(.top, -60)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    pill("Ebéd", "fork.knife", tinted: true)
                    pill(KSModel.time(meal.hour), "clock")
                    pill("6 tétel", nil)
                }
                Text(meal.name).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20).padding(.bottom, 22)
        }
        .overlay(alignment: .topLeading) {
            Button(action: onClose) {
                Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink)
                    .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
            }.buttonStyle(.plain).accessibilityLabel("Vissza").padding(.leading, 16).padding(.top, 4)
        }
    }

    private func pill(_ t: String, _ icon: String?, tinted: Bool = false) -> some View {
        HStack(spacing: 5) {
            if let icon { Image(systemName: icon).font(.caption.weight(.bold)) }
            Text(t).font(.footnote.weight(.semibold))
        }
        .foregroundStyle(tinted ? KajaHue.kaja.light : VK.ink2)
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(tinted ? KajaHue.kaja.strong.opacity(0.22) : .white.opacity(0.10)))
    }

    private var macroTiles: some View {
        HStack(spacing: 8) {
            tile("\(meal.kcal)", "kcal", VK.ink, nil)
            tile("\(meal.p) g", "fehérje", VK.protein, Double(meal.p) / 140)
            tile("\(meal.c) g", "szénhidrát", VK.carbs, Double(meal.c) / 290)
            tile("\(meal.f) g", "zsír", VK.fat, Double(meal.f) / 85)
        }
    }

    private func tile(_ v: String, _ label: String, _ hue: Color, _ share: Double?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(v).font(.system(.headline, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(hue == VK.ink ? VK.ink3 : hue)
            if let share {
                GeometryReader { g in
                    ZStack(alignment: .leading) { Capsule().fill(VK.track); Capsule().fill(hue).frame(width: g.size.width * min(share, 1)) }
                }.frame(height: 4)
                Text("a napi \(Int((share * 100).rounded())) %-a").font(.caption2).foregroundStyle(VK.ink3).lineLimit(1).minimumScaleFactor(0.7)
            } else {
                Text("a napi cél 24 %-a").font(.caption2).foregroundStyle(VK.ink3).lineLimit(1).minimumScaleFactor(0.7).padding(.top, 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background { VKCardBackground(radius: 18) }
        .ksTint(hue == VK.ink ? KajaHue.kaja.strong : hue, at: .topLeading, strength: 0.14)
    }

    private var scoreCard: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    KSDialRing(value: meal.score, word: "erős", hue: KajaHue.kaja, size: 112)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Kiegyensúlyozott, laktató ebéd").font(.headline).foregroundStyle(VK.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.seal.fill").font(.caption2.weight(.bold))
                            Text("biztos becslés · 6 tételből")
                        }.font(.caption).foregroundStyle(VK.ink3)
                    }
                }
                HStack(alignment: .top, spacing: 10) {
                    VKBoopDot(size: 22)
                    Text("Sok fehérje és teljes kiőrlésű gabona; a feta miatt a só kicsit magas. Legközelebb fele adag feta, több uborka.")
                        .font(.subheadline).foregroundStyle(VK.ink2).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .ksTint(KajaHue.kaja.strong, at: .topLeading, strength: 0.16)
    }

    private var dimensionGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            VKSectionTitle("Miből áll össze")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(dims) { d in
                    VStack(spacing: 8) {
                        ZStack {
                            Circle().stroke(VK.track, lineWidth: 4)
                            Circle().trim(from: 0, to: Double(d.value) / 100)
                                .stroke(d.hue, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
                                .shadow(color: d.hue.opacity(0.6), radius: 4)
                            Image(systemName: d.icon).font(.system(size: 13, weight: .bold)).foregroundStyle(d.hue)
                        }
                        .frame(width: 42, height: 42)
                        Text(d.name).font(.caption2.weight(.semibold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                            .lineLimit(2).minimumScaleFactor(0.8).frame(height: 28, alignment: .top)
                        Text("\(d.value)").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background { VKCardBackground(radius: 18) }
                    .overlay(alignment: .topTrailing) {
                        if d.id == "micro" { badge("gyenge", VK.worse) } else if d.id == "nova" { badge("erős", VK.better) }
                    }
                }
            }
        }
    }

    private func badge(_ t: String, _ c: Color) -> some View {
        Text(t).font(.system(size: 9, weight: .bold)).foregroundStyle(c)
            .padding(.horizontal, 5).padding(.vertical, 2).background(Capsule().fill(c.opacity(0.18))).padding(5)
    }

    private var glucoseCard: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VKCardHead(icon: "waveform.path.ecg", title: "Vércukor-válasz", arrow: true)
                }
                Text("Egy szelídebb domb.").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                KSGlucoseCurve(meals: [KSMeal(hour: 0.3, name: "", kcal: 0, p: 0, c: 0, f: 0, icon: "", glucose: 1)], from: 0, to: 3.2, now: 3.2, hourLabels: false)
                    .frame(height: 90)
                Text("Energia: egyenletes · vissza az alapra: kb. 2 óra · éhség: későn").font(.footnote).foregroundStyle(VK.ink3)
            }
        }
        .ksTint(VK.terheles2, at: .topTrailing, strength: 0.14)
    }

    private var foodsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            VKSectionTitle("Miből állt")
            VKCard(padding: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        Image(systemName: "book.closed.fill").font(.caption.weight(.bold)).foregroundStyle(VK.carbs)
                        Text("Csirkés bulgursaláta receptből").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                    }.padding(.bottom, 8)
                    ForEach(Array(foods.enumerated()), id: \.offset) { k, f in
                        if k > 0 { Rectangle().fill(VK.hairline).frame(height: 1) }
                        HStack {
                            Text(f.0).font(.subheadline).foregroundStyle(VK.ink)
                            Spacer()
                            Text(f.1).font(.footnote).foregroundStyle(VK.ink3)
                            Text("\(f.2) kcal").font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(VK.ink2)
                                .frame(width: 64, alignment: .trailing)
                        }
                        .padding(.vertical, 10)
                    }
                }
            }
        }
    }

    private var actionBar: some View {
        HStack(spacing: 10) {
            Label("Javítás", systemImage: "pencil").font(.headline).foregroundStyle(.black)
                .frame(maxWidth: .infinity, minHeight: 50).background(Capsule().fill(KajaHue.kaja.light))
            Label("Törlés", systemImage: "trash").font(.headline).foregroundStyle(VK.worse)
                .frame(maxWidth: .infinity, minHeight: 50).glassEffect(.regular, in: .capsule)
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 6)
        .background(LinearGradient(colors: [.clear, KajaSpike.ground], startPoint: .top, endPoint: .center).ignoresSafeArea())
    }
}

// MARK: - Contributor detail — a page of its own

struct KajaSpikeFactorPage: View {
    let factor: KSFactor
    let onClose: () -> Void
    private let week: [(String, Double)] = [("H", 24), ("K", 31), ("Sze", 19), ("Cs", 36), ("P", 27), ("Szo", 22), ("Ma", 29)]
    private let goal = 35.0
    private let sources: [(String, Double)] = [("Csirkés bulgursaláta", 11), ("Zabkása áfonyával", 8), ("Banán", 3.1), ("Görög joghurt dióval", 2.4)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                KSSubHead(title: factor.name, onClose: onClose)
                heroCard
                scaleCard
                VKSectionTitle("Ami ma adta")
                sourcesCard
                VKSectionTitle("Az elmúlt hét")
                weekCard
                VKSectionTitle("Ötletek a hiányzó 6 g-hoz")
                tipsRow
                VKSectionTitle("Mit mér és miért")
                VKCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("A napi rostbevitelt a célodhoz képest. A cél a korod és a kalóriacélod alapján: 35 g.")
                            .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        Text("A rost lassítja a vércukor emelkedését, tovább tart jól lakottan, és a bélflórát táplálja.")
                            .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            Image(systemName: "info.circle").font(.caption)
                            Text("Forrás: az ételeid összetevői · EFSA-ajánlás")
                        }.font(.caption).foregroundStyle(VK.ink3)
                    }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 80)
        }
        .scrollIndicators(.hidden)
        .background(KajaSpike.ground.ignoresSafeArea())
    }

    private var heroCard: some View {
        VKCard {
            HStack(alignment: .center, spacing: 18) {
                ZStack {
                    Circle().stroke(VK.track, lineWidth: 10)
                    Circle().trim(from: 0, to: 29 / goal)
                        .stroke(AngularGradient(colors: [factor.hue.opacity(0.4), factor.hue], center: .center),
                                style: StrokeStyle(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(-90))
                        .shadow(color: factor.hue.opacity(0.7), radius: 8)
                    Image(systemName: factor.icon).font(.system(size: 26, weight: .bold)).foregroundStyle(factor.hue)
                }
                .frame(width: 92, height: 92)
                VStack(alignment: .leading, spacing: 4) {
                    (Text("29").font(.system(size: 44, weight: .light)) + Text(" / 35 g").font(.title3.weight(.medium)).foregroundStyle(VK.ink3))
                        .monospacedDigit().foregroundStyle(VK.ink)
                    Text(KSFactorRow(factor: factor).signed + " pont a Kaja-pontszámban")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(factor.points >= 0 ? VK.better : VK.worse)
                    Text("Még 6 g a teljes 10 ponthoz").font(.footnote).foregroundStyle(VK.ink3)
                }
            }
        }
        .ksTint(factor.hue, at: .topLeading, strength: 0.22)
    }

    /// How grams turn into points: the scale with today's position.
    private var scaleCard: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                VKCardHead(icon: "ruler", title: "Így ad pontot", arrow: false)
                GeometryReader { g in
                    let w = g.size.width
                    ZStack(alignment: .leading) {
                        Capsule().fill(LinearGradient(colors: [factor.hue.opacity(0.15), factor.hue], startPoint: .leading, endPoint: .trailing))
                            .frame(height: 10)
                        ForEach([0.0, 0.5, 1.0], id: \.self) { t in
                            Rectangle().fill(.white.opacity(0.4)).frame(width: 1, height: 16).offset(x: w * t - 0.5)
                        }
                        Circle().fill(.white).frame(width: 18, height: 18).shadow(color: factor.hue, radius: 6)
                            .offset(x: w * (29 / goal) - 9)
                    }
                    .frame(height: 18)
                }
                .frame(height: 18)
                HStack {
                    Text("0 g · 0 pont"); Spacer(); Text("17 g · 5"); Spacer(); Text("35 g · 10")
                }.font(.caption2).monospacedDigit().foregroundStyle(VK.ink3)
            }
        }
    }

    private var sourcesCard: some View {
        VKCard(padding: 14) {
            VStack(spacing: 12) {
                ForEach(sources, id: \.0) { s in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(s.0).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                            Spacer()
                            Text(String(format: "%.1f g", s.1).replacingOccurrences(of: ".", with: ",")).font(.footnote).monospacedDigit().foregroundStyle(VK.ink2)
                        }
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(VK.track)
                                Capsule().fill(factor.hue).frame(width: g.size.width * s.1 / 29)
                            }
                        }.frame(height: 5)
                    }
                }
            }
        }
    }

    private var weekCard: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(week, id: \.0) { d in
                        VStack(spacing: 6) {
                            Text("\(Int(d.1))").font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(d.1 >= goal ? factor.hue : VK.ink3)
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(d.0 == "Ma" ? AnyShapeStyle(LinearGradient(colors: [factor.hue, factor.hue.opacity(0.6)], startPoint: .top, endPoint: .bottom))
                                                  : AnyShapeStyle(factor.hue.opacity(0.35)))
                                .frame(height: CGFloat(d.1) * 2.6)
                            Text(d.0).font(.caption2.weight(.semibold)).foregroundStyle(d.0 == "Ma" ? VK.ink : VK.ink3)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 130, alignment: .bottom)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(.white.opacity(0.5)).frame(height: 1).offset(y: -CGFloat(goal) * 2.6 - 18)
                        .overlay(alignment: .trailing) { Text("cél").font(.caption2).foregroundStyle(VK.ink3).offset(y: -CGFloat(goal) * 2.6 - 28) }
                }
                Text("Heti átlag: 27 g — a cél 77 %-a").font(.footnote).foregroundStyle(VK.ink3)
            }
        }
    }

    private var tipsRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                tip("Lencse", "fél bögre", "+8 g", "circle.hexagongrid.fill")
                tip("Málna", "1 marék", "+4 g", "leaf.fill")
                tip("Chia mag", "1 evőkanál", "+5 g", "sparkles")
                tip("Brokkoli", "150 g", "+4 g", "carrot.fill")
            }
        }
        .scrollIndicators(.hidden)
    }

    private func tip(_ name: String, _ amount: String, _ gain: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Circle().fill(factor.hue.opacity(0.22))
                Image(systemName: icon).font(.system(size: 15, weight: .bold)).foregroundStyle(factor.hue)
            }.frame(width: 36, height: 36)
            Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            Text(amount).font(.caption).foregroundStyle(VK.ink3)
            Text(gain).font(.headline).foregroundStyle(factor.hue)
        }
        .frame(width: 112, alignment: .leading)
        .padding(14)
        .background { VKCardBackground(radius: 20) }
        .ksTint(factor.hue, at: .topLeading, strength: 0.14)
    }
}

// MARK: - One search page: pills to switch, filters

struct KajaSpikeSearchPage: View {
    let onClose: () -> Void
    @State private var mode = 0
    @State private var query = ""
    @State private var filters: Set<String> = ["Magas fehérje"]
    private let modes = ["Mind", "Receptek", "Ételek", "Kamra"]
    private let chips = ["Kedvencek", "Magas fehérje", "15 perc alatt", "Vegetáriánus", "Van itthon", "Alacsony vércukorhatás"]
    private let rows: [(String, String, String, String)] = [
        ("Csirkés bulgursaláta", "recept · 25 perc · 620 kcal · F 44 g", "book.closed.fill", "Receptek"),
        ("Görög joghurt 2 %", "étel · 150 g · 110 kcal · F 15 g", "takeoutbag.and.cup.and.straw.fill", "Ételek"),
        ("Tonhalas tészta", "recept · 15 perc · 540 kcal · F 38 g", "book.closed.fill", "Receptek"),
        ("Túró, sovány", "kamra · 2 doboz · 100 g: 72 kcal · F 13 g", "cabinet.fill", "Kamra"),
        ("Csirkemell, sült", "étel · 150 g · 240 kcal · F 46 g", "fork.knife", "Ételek"),
        ("Tojás", "kamra · 6 db · 1 db: 72 kcal · F 6 g", "cabinet.fill", "Kamra"),
        ("Lencsefőzelék", "recept · 35 perc · 480 kcal · F 26 g", "book.closed.fill", "Receptek"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            KSSubHead(title: "Keresés", onClose: onClose)
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(VK.ink3)
                TextField("", text: $query, prompt: Text("Recept, étel, termék").foregroundStyle(VK.ink3)).foregroundStyle(VK.ink)
                Image(systemName: "barcode.viewfinder").foregroundStyle(VK.ink2).accessibilityLabel("Vonalkód")
            }
            .padding(14).background { VKCardBackground(radius: 18) }
            HStack(spacing: 6) {
                ForEach(modes.indices, id: \.self) { i in
                    Button { mode = i } label: {
                        Text(modes[i]).font(.subheadline.weight(.semibold)).foregroundStyle(mode == i ? Color.black : VK.ink2)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Capsule().fill(mode == i ? AnyShapeStyle(KajaHue.kaja.light) : AnyShapeStyle(.white.opacity(0.07))))
                    }.buttonStyle(.plain)
                }
            }
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    Image(systemName: "line.3.horizontal.decrease").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        .frame(width: 34, height: 32).background(Capsule().strokeBorder(VK.ink3, lineWidth: 1))
                    ForEach(chips, id: \.self) { c in
                        let on = filters.contains(c)
                        Button { if on { filters.remove(c) } else { filters.insert(c) } } label: {
                            HStack(spacing: 4) {
                                if on { Image(systemName: "checkmark").font(.caption2.weight(.bold)) }
                                Text(c).font(.footnote.weight(.semibold))
                            }
                            .foregroundStyle(on ? KajaHue.kaja.light : VK.ink2)
                            .padding(.horizontal, 12).frame(height: 32)
                            .background(Capsule().fill(on ? KajaHue.kaja.strong.opacity(0.18) : .clear))
                            .overlay(Capsule().strokeBorder(on ? KajaHue.kaja.strong.opacity(0.6) : VK.ink3.opacity(0.6), lineWidth: 1))
                        }.buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(rows.filter { mode == 0 || $0.3 == modes[mode] }, id: \.0) { r in
                        HStack(spacing: 12) {
                            ZStack {
                                Circle().fill(color(r.3).opacity(0.2))
                                Image(systemName: r.2).font(.system(size: 14, weight: .bold)).foregroundStyle(color(r.3))
                            }.frame(width: 38, height: 38)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.0).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                                Text(r.1).font(.caption).foregroundStyle(VK.ink3)
                            }
                            Spacer()
                            Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                                .frame(width: 32, height: 32).background(Circle().fill(.white.opacity(0.1)))
                                .accessibilityLabel("Rögzítem")
                        }
                        .padding(12).background { VKCardBackground(radius: 18) }
                    }
                }
                .padding(.bottom, 100)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 16)
        .background(KajaSpike.ground.ignoresSafeArea())
    }
    private func color(_ kind: String) -> Color {
        switch kind { case "Receptek": VK.carbs; case "Kamra": Color(red: 0.85, green: 0.62, blue: 0.35); default: KajaHue.kaja.light }
    }
}

// MARK: - Goals page

struct KajaSpikeGoalsPage: View {
    let model: KSModel
    let onClose: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                KSSubHead(title: "Kaja-célok", onClose: onClose)
                Text("A célokat a korod, a súlyod és az edzésnapjaid alapján számoljuk az európai ajánlásból. Bármelyiket átírhatod.")
                    .font(.subheadline).foregroundStyle(VK.ink2)
                section("Energia és makrók", model.goalsEnergy)
                section("Érd el", model.goalsTarget, note: "Vitaminok és ásványi anyagok: hamarosan, a következő lépésben")
                section("Ne lépd túl", model.goalsLimit)
            }
            .padding(.horizontal, 16).padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background(KajaSpike.ground.ignoresSafeArea())
    }
    private func section(_ title: String, _ goals: [KSGoal], note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VKSectionTitle(title)
            if let note { Text(note).font(.footnote).foregroundStyle(VK.ink3).padding(.horizontal, 4) }
            VKCard {
                VStack(spacing: 16) {
                    ForEach(goals) { g in
                        VStack(alignment: .leading, spacing: 6) {
                            KSGoalBar(goal: g)
                            HStack {
                                Text(g.weekAvg.map { "7 napos átlag: \(Int($0.rounded())) \(g.unit)" } ?? "7 napos átlag: nincs adat")
                                    .font(.caption).foregroundStyle(VK.ink3)
                                Spacer()
                                Text("Átírom").font(.caption.weight(.semibold)).foregroundStyle(KajaHue.kaja.light)
                            }
                        }
                    }
                }
            }
        }
    }
}

#endif
