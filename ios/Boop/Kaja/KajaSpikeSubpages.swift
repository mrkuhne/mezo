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

// MARK: - Timeline page: score rings on top, an hour grid with „+" on each hour, meals at their time

struct KajaSpikeTimelinePage: View {
    let model: KSModel
    let onClose: () -> Void
    private let hourHeight: CGFloat = 64
    private let from = 6, to = 23

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                HStack {
                    Button(action: onClose) {
                        Image(systemName: "xmark").font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink)
                            .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
                    }.buttonStyle(.plain).accessibilityLabel("Bezárás")
                    Spacer()
                    HStack(spacing: 6) {
                        Text("Ma, december 10.").font(.headline).foregroundStyle(VK.ink)
                        Image(systemName: "chevron.down").font(.footnote.weight(.bold)).foregroundStyle(VK.ink2)
                    }
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                HStack(spacing: 8) {
                    ring("Terhelés", VKRingSpec(value: 0.18, hue: .terheles), 18)
                    ring("Regeneráció", VKRingSpec(value: 0.78, hue: .regeneracio), 78)
                    ring("Alvás", VKRingSpec(value: 0.84, hue: .alvas), 84)
                    ring("Kaja", VKRingSpec(value: model.locked ? nil : Double(model.score) / 100, hue: KajaHue.kaja),
                         model.locked ? nil : model.score)
                }
            }
            .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 16)
            ScrollView {
                ZStack(alignment: .topLeading) {
                    VStack(spacing: 0) {
                        ForEach(from..<to, id: \.self) { h in
                            HStack(spacing: 10) {
                                Text(String(format: "%02d:00", h)).font(.footnote).monospacedDigit()
                                    .foregroundStyle(h == 16 ? KajaHue.water : VK.ink3).frame(width: 46, alignment: .leading)
                                Image(systemName: "plus").font(.caption.weight(.bold)).foregroundStyle(VK.ink3)
                                    .frame(width: 26, height: 26).background(Circle().fill(.white.opacity(0.06)))
                                    .accessibilityLabel("Étkezés rögzítése \(h) órára")
                                Rectangle().fill(VK.hairline).frame(height: 1)
                            }
                            .frame(height: hourHeight, alignment: .top)
                        }
                    }
                    // now line
                    Rectangle().fill(KajaHue.water).frame(height: 1.5)
                        .offset(y: y(16.9) + 13).padding(.leading, 46)
                    // workout marker (read-only)
                    marker(at: 15.0, length: 1.0, title: "Felsőtest A · 62 perc", color: VK.terheles, icon: "dumbbell.fill")
                    ForEach(model.meals) { m in mealBlock(m) }
                }
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 80)
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.center)
        }
        .background(VK.ground.ignoresSafeArea())
    }

    private func y(_ hour: Double) -> CGFloat { CGFloat(hour - Double(from)) * hourHeight }

    private func ring(_ title: String, _ spec: VKRingSpec, _ pct: Int?) -> some View {
        VStack(spacing: 12) {
            ZStack {
                VKRing(spec: spec, size: 58, stroke: 6)
                if let pct {
                    Text("\(pct)%").font(.system(size: 14, weight: .medium)).monospacedDigit().foregroundStyle(VK.ink)
                } else {
                    Image(systemName: "lock.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(VK.ink3)
                }
            }
            Text(title).font(.caption2.weight(.medium)).foregroundStyle(VK.ink2).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private func mealBlock(_ m: KSMeal) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(KajaHue.kaja.strong.opacity(0.22))
                Image(systemName: m.icon).font(.system(size: 15, weight: .bold)).foregroundStyle(KajaHue.kaja.light)
            }.frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1)
                HStack(spacing: 8) {
                    Text("\(m.kcal) kcal").foregroundStyle(VK.ink2)
                    Text("\(m.f)").foregroundStyle(VK.fat)
                    Text("\(m.c)").foregroundStyle(VK.carbs)
                    Text("\(m.p)").foregroundStyle(VK.protein)
                }.font(.caption.weight(.medium)).monospacedDigit()
            }
            Spacer()
            Image(systemName: "arrow.right").font(.footnote.weight(.medium)).foregroundStyle(VK.ink3)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background { VKCardBackground(radius: 18) }
        .padding(.leading, 84)
        .offset(y: y(m.hour) + 4)
    }

    private func marker(at hour: Double, length: Double, title: String, color: Color, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.caption.weight(.bold)).foregroundStyle(color)
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
            Spacer()
        }
        .padding(.horizontal, 10)
        .frame(height: CGFloat(length) * hourHeight - 8, alignment: .top)
        .padding(.top, 6)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.10))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(color.opacity(0.25), lineWidth: 1)))
        .padding(.leading, 84)
        .offset(y: y(hour) + 4)
    }
}

// MARK: - Search page (Receptek · Ételek · Kamra)

struct KajaSpikeSearchPage: View {
    let onClose: () -> Void
    @State private var mode = 1
    @State private var query = ""
    private let foods: [(String, String, String)] = [
        ("Görög joghurt 2 %", "150 g · 110 kcal", "takeoutbag.and.cup.and.straw.fill"),
        ("Zabpehely", "60 g · 225 kcal", "cup.and.saucer.fill"),
        ("Csirkemell, sült", "150 g · 240 kcal", "fork.knife"),
        ("Banán", "1 db · 105 kcal", "leaf.fill"),
        ("Dió", "30 g · 196 kcal", "circle.hexagongrid.fill"),
        ("Teljes kiőrlésű kenyér", "2 szelet · 180 kcal", "square.split.bottomrightquarter.fill"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            KSSubHead(title: ["Receptek", "Ételek", "Kamra"][mode], onClose: onClose)
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { i in
                    Button { mode = i } label: {
                        Text(["Receptek", "Ételek", "Kamra"][i]).font(.subheadline.weight(.semibold))
                            .foregroundStyle(mode == i ? VK.ink : VK.ink3)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Capsule().fill(mode == i ? .white.opacity(0.14) : .white.opacity(0.04)))
                    }.buttonStyle(.plain)
                }
            }
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(VK.ink3)
                TextField("", text: $query, prompt: Text("Keress ételt, terméket").foregroundStyle(VK.ink3))
                    .foregroundStyle(VK.ink)
                Image(systemName: "barcode.viewfinder").foregroundStyle(VK.ink2).accessibilityLabel("Vonalkód")
            }
            .padding(14).background { VKCardBackground(radius: 18) }
            Text("LEGUTÓBB ÉS SZOKOTT").font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(VK.ink3)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(foods, id: \.0) { f in
                        HStack(spacing: 12) {
                            ZStack {
                                Circle().fill(KajaHue.kaja.strong.opacity(0.2))
                                Image(systemName: f.2).font(.system(size: 14, weight: .bold)).foregroundStyle(KajaHue.kaja.light)
                            }.frame(width: 36, height: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(f.0).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                                Text(f.1).font(.caption).foregroundStyle(VK.ink3)
                            }
                            Spacer()
                            Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                                .frame(width: 32, height: 32).background(Circle().fill(.white.opacity(0.1)))
                                .accessibilityLabel("Rögzítem")
                        }
                        .padding(12).background { VKCardBackground(radius: 18) }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 16)
        .background(VK.ground.ignoresSafeArea())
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
        .background(VK.ground.ignoresSafeArea())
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

// MARK: - All contributors

struct KajaSpikeFactorsPage: View {
    let model: KSModel
    let onClose: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                KSSubHead(title: "Minőségi tényezők", onClose: onClose)
                Text("Ami ma felfelé vitte és ami lehúzta a Kaja-pontszámot. Amihez ma nincs adat, az nem látszik és nem von le.")
                    .font(.subheadline).foregroundStyle(VK.ink2)
                VKSectionTitle("Felfelé visz")
                KSFactorList(factors: model.factors.filter { $0.points > 0 }.sorted { $0.points > $1.points })
                VKSectionTitle("Lefelé visz")
                KSFactorList(factors: model.factors.filter { $0.points <= 0 }.sorted { $0.points < $1.points })
            }
            .padding(.horizontal, 16).padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
    }
}
#endif
