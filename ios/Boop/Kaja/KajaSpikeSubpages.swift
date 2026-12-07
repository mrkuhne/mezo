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

// MARK: - Meal detail (the real build reuses today's meal detail page)

struct KajaSpikeMealPage: View {
    let meal: KSMeal
    let onClose: () -> Void
    private let dims: [(String, Double, Color)] = [
        ("Makró-arány", 0.86, VK.carbs), ("Feldolgozottság", 0.92, Color(red: 0.25, green: 0.75, blue: 0.75)),
        ("WHO-határok", 0.70, Color(red: 0.98, green: 0.45, blue: 0.65)), ("Zsírminőség", 0.81, VK.terheles2),
        ("Rost", 0.64, Color(red: 0.55, green: 0.80, blue: 0.22)), ("Növényi változatosság", 0.75, Color(red: 0.30, green: 0.78, blue: 0.45)),
        ("Energiasűrűség", 0.88, VK.fat), ("Időzítés", 0.90, Color(red: 0.62, green: 0.52, blue: 0.98)),
    ]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                KSSubHead(title: meal.name, onClose: onClose)
                HStack(spacing: 16) {
                    KSMiniScore(score: meal.score, size: 84)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(KSModel.time(meal.hour)) · \(meal.kcal) kcal").font(.headline).foregroundStyle(VK.ink)
                        HStack(spacing: 10) {
                            Text("Zs \(meal.f) g").foregroundStyle(VK.fat)
                            Text("Sz \(meal.c) g").foregroundStyle(VK.carbs)
                            Text("F \(meal.p) g").foregroundStyle(VK.protein)
                        }.font(.subheadline.weight(.semibold))
                    }
                }
                VKSectionTitle("Miből áll a pontszám")
                VKCard {
                    VStack(spacing: 12) {
                        ForEach(dims, id: \.0) { d in
                            HStack(spacing: 10) {
                                Text(d.0).font(.subheadline).foregroundStyle(VK.ink).frame(width: 150, alignment: .leading)
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(VK.track)
                                        Capsule().fill(d.2).frame(width: g.size.width * d.1)
                                    }
                                }.frame(height: 6)
                                Text("\(Int(d.1 * 100))").font(.footnote).monospacedDigit().foregroundStyle(VK.ink2).frame(width: 28, alignment: .trailing)
                            }
                        }
                    }
                }
                Text("A valódi építésben ez a mai étkezés-részletező oldal (vércukor, összetevők, javítás) — változatlanul.")
                    .font(.footnote).foregroundStyle(VK.ink3).padding(.horizontal, 4)
            }
            .padding(.horizontal, 16).padding(.bottom, 80)
        }
        .scrollIndicators(.hidden)
        .background(KajaSpike.ground.ignoresSafeArea())
    }
}

// MARK: - Contributor detail sheet

struct KajaSpikeFactorSheet: View {
    let factor: KSFactor
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(factor.hue.opacity(0.22))
                    Image(systemName: factor.icon).font(.system(size: 20, weight: .bold)).foregroundStyle(factor.hue)
                }.frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(factor.name).font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                    Text(KSFactorRow(factor: factor).signed + " pont a mai pontszámban").font(.subheadline)
                        .foregroundStyle(factor.points >= 0 ? VK.better : VK.worse)
                }
            }
            VKCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("MA").font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(VK.ink3)
                    Text(factor.note.prefix(1).uppercased() + factor.note.dropFirst()).font(.headline).foregroundStyle(VK.ink)
                    KSFactorBar(points: factor.points, max: factor.max, limit: factor.isLimit, hue: factor.hue).frame(height: 12)
                }
            }
            VKCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("AMI MA ADTA").font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(VK.ink3)
                    Text("Csirkés bulgursaláta · 11 g").font(.subheadline).foregroundStyle(VK.ink)
                    Text("Zabkása áfonyával · 8 g").font(.subheadline).foregroundStyle(VK.ink)
                    Text("Görög joghurt dióval · 3 g").font(.subheadline).foregroundStyle(VK.ink)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Mit mér?").font(.headline).foregroundStyle(VK.ink)
                Text("Mennyi rost jutott ma a tányérodra a napi célodhoz képest. A rost lassítja a vércukor emelkedését és tovább tart jól lakottan.")
                    .font(.subheadline).foregroundStyle(VK.ink2)
                Text("Tipp: egy marék bab vagy lencse a vacsorában a hiányzó 6 g-ot hozza.").font(.subheadline.weight(.medium))
                    .foregroundStyle(factor.hue).padding(.top, 4)
            }
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(KajaSpike.ground.ignoresSafeArea())
        .presentationBackground(KajaSpike.ground)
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
