import SwiftUI

// Throwaway S0 spike (mezo-r36n9.288.1), round 2: root + the Ma page. Invented content only.

enum VArgs {
    static var screen: String { UserDefaults.standard.string(forKey: "vilagosScreen") ?? "ma" }
    static var variant: String { UserDefaults.standard.string(forKey: "vilagosVariant") ?? "" }
    static var scroll: String { UserDefaults.standard.string(forKey: "vilagosScroll") ?? "top" }
    static var dark: Bool { UserDefaults.standard.string(forKey: "vilagosTheme") == "dark" }
}

struct VilagosRoot: View {
    @State private var tab = 0
    @State private var path: [String] = VArgs.screen == "regen" ? ["regen"] : []
    private let theme: VTheme = VArgs.dark ? .darkTheme : .light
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
        .environment(\.vt, theme)
        .preferredColorScheme(theme.dark ? .dark : .light)
        .tint(theme.ink)
    }
}

struct VilagosMa: View {
    let open: (String) -> Void
    @Environment(\.vt) private var t
    private var learning: Bool { VArgs.variant == "learning" }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: VTok.gap) {
                    hero.id("top")
                    VStack(spacing: VTok.gap) {
                        boopCard
                        kajaCard.id("mid")
                        sportCard
                        healthCard
                        timeline.id("bottom")
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .background(alignment: .top) {
                ZStack(alignment: .top) {
                    t.ground
                    if !t.dark { VLightField(colors: [VTok.terheles2, VTok.regen2, VTok.alvas2]) }
                }.ignoresSafeArea()
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { proxy.scrollTo(VArgs.scroll, anchor: .top) }
        }
    }

    // Header + three rings. Light: on the lit ground. Dark: inside one glowing panel.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 22) {
            header
            rings
        }
        .padding(.horizontal, 16)
        .padding(.bottom, t.dark ? 26 : 4)
        .background {
            if t.dark {
                UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40, style: .continuous)
                    .fill(MeshGradient(width: 3, height: 3, points: [
                        [0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.6, 0.45], [1, 0.55], [0, 1], [0.5, 1], [1, 1],
                    ], colors: [
                        Color(red: 0.36, green: 0.20, blue: 0.16), Color(red: 0.30, green: 0.18, blue: 0.20), Color(red: 0.20, green: 0.17, blue: 0.30),
                        Color(red: 0.42, green: 0.22, blue: 0.17), Color(red: 0.22, green: 0.16, blue: 0.19), Color(red: 0.16, green: 0.20, blue: 0.24),
                        Color(red: 0.16, green: 0.12, blue: 0.13), Color(red: 0.11, green: 0.10, blue: 0.12), Color(red: 0.10, green: 0.12, blue: 0.14),
                    ]))
                    .overlay(UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [.clear, .white.opacity(0.12)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
                    .padding(.top, -120)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 10) {
                Button {} label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Ma").font(.subheadline).foregroundStyle(t.ink2)
                        HStack(spacing: 6) {
                            Text("dec. 7., hétfő").font(.title3.weight(.semibold)).foregroundStyle(t.ink)
                            Image(systemName: "chevron.down").font(.subheadline.weight(.semibold)).foregroundStyle(t.ink2)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityHint("Korábbi napok")
                Text("Jó reggelt!").font(.title.weight(.bold)).foregroundStyle(t.ink).padding(.top, 8)
            }
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "figure.run").font(.subheadline.weight(.semibold)).foregroundStyle(VTok.regen)
                    .frame(width: 38, height: 38).background(VTok.regen.opacity(0.14), in: .circle)
                    .accessibilityLabel("Mai mozgás")
                Text("K").font(.subheadline.weight(.bold)).foregroundStyle(VTok.alvas)
                    .frame(width: 38, height: 38).background(VTok.alvas.opacity(0.14), in: .circle)
                    .accessibilityLabel("Profil")
            }
            .padding(5)
            .glassEffect(.regular, in: .capsule)
        }
        .padding(.top, 6)
    }

    private var rings: some View {
        HStack(alignment: .top, spacing: 4) {
            Button { open("terheles") } label: {
                VScoreRing(title: "Terhelés",
                           spec: .init(value: 0.34, hue: VTok.terheles, hue2: VTok.terheles2, band: 0.20...0.40),
                           caption: "Mai cél 20–40 %")
            }.buttonStyle(.plain)
            Button { open("regen") } label: {
                VScoreRing(title: "Regeneráció",
                           spec: learning
                            ? .init(value: nil, hue: VTok.regen, hue2: VTok.regen2, learning: (5, 14))
                            : .init(value: 0.78, hue: VTok.regen, hue2: VTok.regen2),
                           caption: learning ? "Még tanulja a szokásod" : "A szokásod felett")
            }.buttonStyle(.plain)
            Button { open("alvas") } label: {
                VScoreRing(title: "Alvás",
                           spec: .init(value: 0.84, hue: VTok.alvas, hue2: VTok.alvas2),
                           caption: "7 ó 46 p")
            }.buttonStyle(.plain)
        }
    }

    // Boop üzenete — title, the text fading out, time + round arrow
    private var boopCard: some View {
        VCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    VBoopDot(size: 24)
                    Text(learning ? "Jó alap a mai napra" : "Ma belefér egy rendes edzés")
                        .font(.title3.weight(.semibold)).foregroundStyle(t.ink)
                }
                Text(learning
                     ? "Még tanulom a szokásos éjszakáidat, ezért a regenerációt csak becsülöm. A 7 ó 46 perc alvás jó alap, a lábnap belefér; figyeld, hogy érzed magad a bemelegítésnél, és ha nehéz, vegyél vissza a súlyokból."
                     : "Jól kipihented magad, a regenerációd a szokásod felett van. A lábnap belefér, de a terhelést tartsd 40 % alatt, és ma este 23 óra előtt feküdj le, hogy holnap is így indulj.")
                    .font(.body).foregroundStyle(t.ink).lineSpacing(3)
                    .lineLimit(4)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.72),
                                                 .init(color: .black.opacity(0.15), location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                HStack {
                    Text("7:42").font(.footnote).foregroundStyle(t.ink3)
                    Spacer()
                    Image(systemName: "arrow.right").font(.body.weight(.semibold)).foregroundStyle(t.ink)
                        .frame(width: 42, height: 42)
                        .background(t.ink.opacity(t.dark ? 0.12 : 0.06), in: .circle)
                        .accessibilityLabel("Beszélgetés Boopkal")
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // Kaja — calories + dot-matrix macros
    private var kajaCard: some View {
        VCard {
            VStack(alignment: .leading, spacing: 14) {
                VCardHead(icon: "fork.knife", title: "Kaja", trailing: "Étel-pontszám 82")
                VNumber(value: "1 240", unit: "/ 2 300 kcal")
                HStack(alignment: .top, spacing: 12) {
                    MacroDots(name: "Fehérje", value: "86 g", frac: 0.57, hue: Color(red: 0.95, green: 0.38, blue: 0.52))
                    MacroDots(name: "Szénhidrát", value: "120 g", frac: 0.50, hue: Color(red: 0.98, green: 0.72, blue: 0.20))
                    MacroDots(name: "Zsír", value: "38 g", frac: 0.51, hue: Color(red: 0.40, green: 0.62, blue: 0.98))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // Sport — today's workout, steps as a tick bar
    private var sportCard: some View {
        VCard {
            VStack(alignment: .leading, spacing: 14) {
                VCardHead(icon: "figure.strengthtraining.traditional", title: "Sport", trailing: "17:30")
                HStack(spacing: 14) {
                    ZStack {
                        VRaisedDisc().frame(width: 54, height: 54)
                        Image(systemName: "figure.strengthtraining.traditional").font(.title3.weight(.semibold))
                            .foregroundStyle(LinearGradient(colors: [VTok.terheles2, VTok.terheles], startPoint: .top, endPoint: .bottom))
                    }
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lábnap").font(.title3.weight(.semibold)).foregroundStyle(t.ink)
                        Text("5 gyakorlat · kb. 55 perc").font(.subheadline).foregroundStyle(t.ink2)
                    }
                    Spacer()
                    Text("Indítás").font(.subheadline.weight(.semibold)).foregroundStyle(t.dark ? .black : .white)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(t.ink, in: .capsule)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Lépés").font(.footnote.weight(.medium)).foregroundStyle(t.ink2)
                        Spacer()
                        Text("6 240").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(t.ink)
                        + Text(" / 9 000").font(.footnote).foregroundStyle(t.ink3)
                    }
                    VTickBar(fraction: 0.69, hue: VTok.terheles).frame(height: 22)
                }
            }
        }
    }

    // Egészségfigyelő — summary + lit tick dial
    private var healthCard: some View {
        VCard {
            VStack(alignment: .leading, spacing: 10) {
                VCardHead(icon: "waveform.path.ecg", title: "Egészségfigyelő")
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Minden a megszokott tartományban").font(.title3.weight(.semibold)).foregroundStyle(t.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Pulzus, HRV, légzés, oxigén, hőmérséklet").font(.footnote).foregroundStyle(t.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    VTickDial(fraction: 1, center: "5/5", sub: "normál")
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 8) {
            VSectionTitle(text: "Idővonal")
            VCard(padding: 8) {
                VStack(spacing: 0) {
                    TimelineRow(time: "23:12", title: "Alvás", detail: "7 ó 46 p · ébredés 6:58", color: VTok.alvas, icon: "moon.zzz.fill")
                    TimelineRow(time: "7:20", title: "Check-in", detail: "Energia 4/5 · stressz 2/5", color: VTok.regen, icon: "checkmark")
                    TimelineRow(time: "8:05", title: "Reggeli", detail: "Zabkása, áfonya · 520 kcal", color: VTok.terheles, icon: "fork.knife")
                    TimelineRow(time: "12:40", title: "Ebéd", detail: "Csirke, rizs, saláta · 720 kcal", color: VTok.terheles, icon: "fork.knife")
                    TimelineRow(time: "17:30", title: "Lábnap", detail: "Tervezett", color: t.ink3, icon: "figure.strengthtraining.traditional", planned: true, last: true)
                }
            }
        }
    }
}

private struct MacroDots: View {
    let name: String, value: String
    let frac: Double
    let hue: Color
    @Environment(\.vt) private var t
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(t.ink)
                Text(name).font(.caption).foregroundStyle(t.ink2).lineLimit(1).minimumScaleFactor(0.7)
            }
            VDots(fraction: frac, hue: hue, cols: 7, rows: 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TimelineRow: View {
    let time: String, title: String, detail: String
    let color: Color
    let icon: String
    var planned = false
    var last = false
    @Environment(\.vt) private var t
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(time).font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(t.ink3)
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: 52, alignment: .trailing).padding(.top, 10)
            VStack(spacing: 0) {
                ZStack {
                    if planned {
                        Circle().strokeBorder(t.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                    } else {
                        Circle().fill(color.opacity(t.dark ? 0.25 : 0.14))
                        Circle().fill(color).frame(width: 30, height: 30).blur(radius: 10).opacity(t.dark ? 0.5 : 0.25)
                    }
                    Image(systemName: icon).font(.system(size: 13, weight: .bold)).foregroundStyle(planned ? t.ink3 : color)
                }
                .frame(width: 34, height: 34)
                if !last {
                    Rectangle().fill(LinearGradient(colors: [color.opacity(0.35), t.hairline], startPoint: .top, endPoint: .bottom))
                        .frame(width: 2).frame(maxHeight: .infinity)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(planned ? t.ink2 : t.ink)
                Text(detail).font(.subheadline).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 6).padding(.bottom, last ? 8 : 18)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.top, 6)
        .accessibilityElement(children: .combine)
    }
}
