import SwiftUI

// Throwaway S0 spike (mezo-r36n9.288.1): root + the Ma page. Invented content only.

enum VArgs {
    static var screen: String { UserDefaults.standard.string(forKey: "vilagosScreen") ?? "ma" }
    static var variant: String { UserDefaults.standard.string(forKey: "vilagosVariant") ?? "" }
    static var scroll: String { UserDefaults.standard.string(forKey: "vilagosScroll") ?? "top" }
}

struct VilagosRoot: View {
    @State private var tab = 0
    @State private var path: [String] = VArgs.screen == "regen" ? ["regen"] : []
    var body: some View {
        NavigationStack(path: $path) {
            VilagosMa(open: { path.append($0) })
                .navigationDestination(for: String.self) { _ in
                    VilagosRegen(noData: VArgs.variant == "nodata")
                }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if path.isEmpty { VBottomChrome(tab: $tab) }
        }
        .preferredColorScheme(.light)
        .tint(VTok.ink)
    }
}

struct VilagosMa: View {
    let open: (String) -> Void
    private var learning: Bool { VArgs.variant == "learning" }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: VTok.gap) {
                    header.id("top")
                    rings
                    boopCard
                    kajaCard.id("mid")
                    sportCard
                    healthCard
                    timeline.id("bottom")
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(alignment: .top) {
                ZStack(alignment: .top) {
                    VTok.ground
                    VHeaderWash(colors: [VTok.terheles, VTok.regen, VTok.alvas])
                }
                .ignoresSafeArea()
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { proxy.scrollTo(VArgs.scroll, anchor: .top) }
        }
    }

    // 1. Date + greeting + profile
    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Button {} label: {
                    HStack(spacing: 4) {
                        Text("Hétfő, december 7.").font(.subheadline.weight(.medium))
                        Image(systemName: "chevron.down").font(.caption.weight(.semibold))
                    }.foregroundStyle(VTok.ink2)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Korábbi napok")
                Text("Jó reggelt!").font(.largeTitle.weight(.bold)).foregroundStyle(VTok.ink)
            }
            Spacer()
            Text("K").font(.headline).foregroundStyle(VTok.ink)
                .frame(width: 42, height: 42).background(.white, in: .circle)
                .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
                .accessibilityLabel("Profil")
        }
        .padding(.top, 8).padding(.horizontal, 4)
    }

    // 2. Three rings
    private var rings: some View {
        VCard(padding: 14) {
            HStack(alignment: .top, spacing: 4) {
                VScoreRing(title: "Terhelés",
                           spec: .init(value: 0.34, hue: VTok.terheles, hue2: VTok.terheles2, band: 0.20...0.40),
                           caption: "Mai cél 20–40 %")
                    .onTapGesture { open("terheles") }
                Button { open("regen") } label: {
                    VScoreRing(title: "Regeneráció",
                               spec: learning
                                ? .init(value: nil, hue: VTok.regen, hue2: VTok.regen2, learning: (5, 14))
                                : .init(value: 0.78, hue: VTok.regen, hue2: VTok.regen2),
                               caption: learning ? "Tanul: 5 / 14 éjszaka" : "A szokásod felett")
                }.buttonStyle(.plain)
                VScoreRing(title: "Alvás",
                           spec: .init(value: 0.84, hue: VTok.alvas, hue2: VTok.alvas2),
                           caption: "7 ó 46 p")
                    .onTapGesture { open("alvas") }
            }
        }
    }

    // 3. Boop üzenete
    private var boopCard: some View {
        VCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    VBoopDot(size: 26)
                    Text("Boop üzenete").font(.headline).foregroundStyle(VTok.ink)
                    Spacer()
                    Text("7:42").font(.footnote).foregroundStyle(VTok.ink3)
                }
                Text(learning
                     ? "Még tanulom a szokásos éjszakáidat, ezért a regenerációt csak becsülöm. A 7 ó 46 p alvás jó alap: a tervezett lábnap belefér."
                     : "Jól kipihented magad, a regenerációd a szokásod felett van. A lábnap belefér, de a terhelést tartsd 40 % alatt, és ma este 23 óra előtt feküdj le.")
                    .font(.body).foregroundStyle(VTok.ink).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 4) {
                    Text("Beszélgetés Boopkal").font(.subheadline.weight(.semibold))
                    Image(systemName: "arrow.right").font(.footnote.weight(.semibold))
                }.foregroundStyle(VTok.terheles)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // 4. Kaja
    private var kajaCard: some View {
        VCard {
            VStack(alignment: .leading, spacing: 12) {
                VCardHead(title: "Kaja", trailing: "Étel-pontszám 82")
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("1 240").font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit()
                    Text("/ 2 300 kcal").font(.subheadline).foregroundStyle(VTok.ink2)
                }.foregroundStyle(VTok.ink)
                ProgressBar(value: 0.54, color: VTok.terheles)
                HStack(spacing: 14) {
                    Macro(name: "Fehérje", value: "86 / 150 g", frac: 0.57, color: Color(red: 0.86, green: 0.36, blue: 0.40))
                    Macro(name: "Szénhidrát", value: "120 / 240 g", frac: 0.5, color: Color(red: 0.95, green: 0.70, blue: 0.25))
                    Macro(name: "Zsír", value: "38 / 75 g", frac: 0.51, color: Color(red: 0.36, green: 0.62, blue: 0.86))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // 5. Sport
    private var sportCard: some View {
        VCard {
            VStack(alignment: .leading, spacing: 12) {
                VCardHead(title: "Sport", trailing: "17:30")
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VTok.terheles.opacity(0.14))
                        .frame(width: 52, height: 52)
                        .overlay(Image(systemName: "figure.strengthtraining.traditional").font(.title3).foregroundStyle(VTok.terheles))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lábnap").font(.title3.weight(.semibold)).foregroundStyle(VTok.ink)
                        Text("5 gyakorlat · kb. 55 perc").font(.subheadline).foregroundStyle(VTok.ink2)
                    }
                    Spacer()
                    Text("Indítás").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 9).background(VTok.ink, in: .capsule)
                }
                Divider().overlay(VTok.hairline)
                HStack {
                    Text("Ma eddig").font(.footnote).foregroundStyle(VTok.ink2)
                    Spacer()
                    Text("6 240 lépés · 310 aktív kcal").font(.footnote.weight(.medium)).foregroundStyle(VTok.ink)
                }
            }
        }
    }

    // 6. Egészségfigyelő
    private var healthCard: some View {
        VCard {
            VStack(alignment: .leading, spacing: 12) {
                VCardHead(title: "Egészségfigyelő")
                HStack(spacing: 10) {
                    Circle().fill(VTok.better).frame(width: 10, height: 10)
                    Text("Minden a megszokott tartományban").font(.body.weight(.medium)).foregroundStyle(VTok.ink)
                }
                HStack(spacing: 0) {
                    ForEach(["Pulzus", "HRV", "Légzés", "Oxigén", "Hőmérs."], id: \.self) { n in
                        VStack(spacing: 6) {
                            Capsule().fill(VTok.better.opacity(0.85)).frame(width: 26, height: 6)
                            Text(n).font(.caption2).foregroundStyle(VTok.ink2).lineLimit(1).minimumScaleFactor(0.7)
                        }.frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // 8. Idővonal
    private var timeline: some View {
        VStack(alignment: .leading, spacing: 8) {
            VSectionTitle(text: "Idővonal")
            VCard(padding: 6) {
                VStack(spacing: 0) {
                    TimelineRow(time: "23:12", title: "Alvás", detail: "7 ó 46 p · ébredés 6:58", color: VTok.alvas, icon: "moon.zzz")
                    TimelineRow(time: "7:20", title: "Check-in", detail: "Energia 4/5 · stressz 2/5", color: VTok.regen, icon: "checkmark.circle")
                    TimelineRow(time: "8:05", title: "Reggeli", detail: "Zabkása, áfonya · 520 kcal", color: VTok.terheles, icon: "fork.knife")
                    TimelineRow(time: "12:40", title: "Ebéd", detail: "Csirke, rizs, saláta · 720 kcal", color: VTok.terheles, icon: "fork.knife")
                    TimelineRow(time: "17:30", title: "Lábnap", detail: "Tervezett", color: VTok.ink3, icon: "figure.strengthtraining.traditional", planned: true, last: true)
                }
            }
        }
    }
}

private struct ProgressBar: View {
    let value: Double
    let color: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.14))
                Capsule().fill(color).frame(width: g.size.width * value)
            }
        }.frame(height: 8)
    }
}

private struct Macro: View {
    let name: String, value: String
    let frac: Double
    let color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(name).font(.caption).foregroundStyle(VTok.ink2).lineLimit(1).minimumScaleFactor(0.8)
            ProgressBar(value: frac, color: color).frame(height: 5)
            Text(value).font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(VTok.ink).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TimelineRow: View {
    let time: String, title: String, detail: String
    let color: Color
    let icon: String
    var planned = false
    var last = false
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(time).font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(VTok.ink2)
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: 52, alignment: .trailing).padding(.top, 9)
            VStack(spacing: 0) {
                Circle()
                    .fill(planned ? .white : color.opacity(0.14))
                    .overlay(Circle().stroke(planned ? VTok.ink3 : .clear, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
                    .overlay(Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundStyle(planned ? VTok.ink3 : color))
                    .frame(width: 32, height: 32)
                if !last { Rectangle().fill(VTok.hairline).frame(width: 2).frame(maxHeight: .infinity) }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(planned ? VTok.ink2 : VTok.ink)
                Text(detail).font(.subheadline).foregroundStyle(VTok.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 5).padding(.bottom, last ? 8 : 16)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.top, 6)
        .accessibilityElement(children: .combine)
    }
}
