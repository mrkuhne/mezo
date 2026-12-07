import SwiftUI

// Throwaway S0 spike (mezo-r36n9.288.1), round 2: the Regeneráció detail page (spec §5.3). Invented content only.

struct VilagosRegen: View {
    let noData: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vt) private var t

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: VTok.gap) {
                    hero.id("top")
                    VStack(spacing: VTok.gap) {
                        valueCards
                        if noData { whyNoData }
                        interpretation.id("mid")
                        nightCard
                        trends.id("bottom")
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .background(alignment: .top) {
                ZStack(alignment: .top) {
                    t.ground
                    if !t.dark {
                        VLightField(colors: noData ? [Color.gray, Color.gray, Color.gray]
                                                   : [VTok.regen2, Color(red: 0.75, green: 0.93, blue: 0.85), VTok.terheles2],
                                    height: 520)
                    }
                }.ignoresSafeArea()
            }
            .overlay(alignment: .top) { topBar }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { proxy.scrollTo(VArgs.scroll, anchor: .top) }
        }
    }

    // Top bar: glass back + glass info pair
    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).foregroundStyle(t.ink)
                    .frame(width: 46, height: 46)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(.plain).accessibilityLabel("Vissza")
            Spacer()
            HStack(spacing: 18) {
                Image(systemName: "square.and.arrow.up").accessibilityLabel("Megosztás")
                Image(systemName: "info.circle").accessibilityLabel("Mit jelent?")
            }
            .font(.system(size: 18, weight: .medium)).foregroundStyle(t.ink)
            .padding(.horizontal, 18).frame(height: 46)
            .glassEffect(.regular.interactive(), in: .capsule)
        }
        .padding(.horizontal, 16).padding(.bottom, 14)
        .background {
            LinearGradient(colors: [t.ground, t.ground.opacity(0.85), t.ground.opacity(0)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
    }

    // Title, date, the big ring with the neighbouring days ghosted at the edges
    private var hero: some View {
        VStack(spacing: 6) {
            Text("Regeneráció").font(.largeTitle.weight(.bold)).foregroundStyle(t.ink)
            HStack(spacing: 6) {
                Text("Ma, dec. 7.").font(.title3.weight(.medium)).foregroundStyle(t.ink2)
                Image(systemName: "chevron.down").font(.subheadline.weight(.semibold)).foregroundStyle(t.ink2)
            }
            .accessibilityElement(children: .combine).accessibilityHint("Másik nap")
            ZStack {
                HStack {
                    GhostDay(label: "dec. 6.", value: "71")
                        .offset(x: -42)
                    Spacer()
                    GhostDay(label: "holnap", value: nil)
                        .offset(x: 42)
                }
                ZStack {
                    VRing(spec: noData ? .init(value: nil, hue: VTok.regen, hue2: VTok.regen2)
                                       : .init(value: 0.78, hue: VTok.regen, hue2: VTok.regen2),
                          size: 200, stroke: 16)
                    VStack(spacing: 2) {
                        if noData {
                            Text("–%").font(.system(size: 48, weight: .semibold, design: .rounded)).foregroundStyle(t.ink3)
                            Text("Nincs mai adat").font(.subheadline.weight(.medium)).foregroundStyle(t.ink3)
                        } else {
                            (Text("78").font(.system(size: 64, weight: t.dark ? .light : .semibold, design: t.dark ? .default : .rounded))
                             + Text("%").font(.system(size: 26, weight: .medium, design: .rounded)).foregroundStyle(t.ink2))
                                .monospacedDigit().foregroundStyle(t.ink)
                            HStack(spacing: 3) {
                                Text("Kipihent").font(.headline)
                                Image(systemName: "chevron.right").font(.caption.weight(.bold))
                            }.foregroundStyle(VTok.regen)
                        }
                    }
                }
                .padding(.vertical, 26)
            }
            Text(noData ? "Ma reggelre nem érkezett pulzusadat" : "A szokásod felett · 30 napos átlag 71 %")
                .font(.subheadline).foregroundStyle(t.ink2)
        }
        .padding(.horizontal, 16)
        .padding(.top, 56)
        .padding(.bottom, t.dark ? 26 : 6)
        .background {
            if t.dark {
                UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40, style: .continuous)
                    .fill(MeshGradient(width: 3, height: 3, points: [
                        [0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.5, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1],
                    ], colors: noData ? [
                        Color(white: 0.2), Color(white: 0.17), Color(white: 0.2),
                        Color(white: 0.15), Color(white: 0.12), Color(white: 0.14),
                        Color(white: 0.09), Color(white: 0.08), Color(white: 0.09),
                    ] : [
                        Color(red: 0.10, green: 0.30, blue: 0.24), Color(red: 0.12, green: 0.24, blue: 0.24), Color(red: 0.26, green: 0.22, blue: 0.16),
                        Color(red: 0.08, green: 0.26, blue: 0.20), Color(red: 0.10, green: 0.16, blue: 0.16), Color(red: 0.20, green: 0.16, blue: 0.14),
                        Color(red: 0.06, green: 0.11, blue: 0.10), Color(red: 0.07, green: 0.08, blue: 0.09), Color(red: 0.10, green: 0.09, blue: 0.09),
                    ]))
                    .overlay(UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [.clear, .white.opacity(0.12)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
                    .padding(.top, -120)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(noData ? "Regeneráció: nincs mai adat" : "Regeneráció 78 százalék, kipihent, a szokásod felett")
    }

    private var valueCards: some View {
        HStack(spacing: 12) {
            ValueCard(icon: "waveform.path.ecg", title: "Nyugalmi HRV", value: noData ? nil : "58", unit: "ms",
                      delta: noData ? nil : "+6 a szokásodhoz", deltaColor: VTok.better, note: "szokásos 46–56")
            ValueCard(icon: "heart.fill", title: "Nyugalmi pulzus", value: noData ? nil : "54", unit: "/perc",
                      delta: noData ? nil : "a szokásos sávban", deltaColor: t.ink2, note: "szokásos 52–57")
        }
    }

    private var whyNoData: some View {
        VCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill").foregroundStyle(t.ink2)
                    Text("Miért nincs adat?").font(.headline).foregroundStyle(t.ink)
                    Spacer()
                    Image(systemName: "arrow.right").foregroundStyle(t.ink3)
                }
                Text("Az órád éjjel nem küldött pulzust és HRV-t. Lehet, hogy le volt merülve, vagy nem volt rajtad. Ha később szinkronizál, a pontszám magától megjelenik.")
                    .font(.subheadline).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Tanulom a szokásodat").font(.subheadline.weight(.semibold)).foregroundStyle(t.ink)
                        Spacer()
                        Text("9 / 14 éjszaka").font(.subheadline).monospacedDigit().foregroundStyle(t.ink2)
                    }
                    VTickBar(fraction: 9.0 / 14.0, hue: VTok.regen, count: 14).frame(height: 18)
                }
            }
        }
    }

    private var interpretation: some View {
        VCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    VBoopDot(size: 24)
                    Text(noData ? "Hallgass ma a testedre" : "Készen állsz a lábnapra")
                        .font(.title3.weight(.semibold)).foregroundStyle(t.ink)
                }
                Text(noData
                     ? "Ma nem tudom megmondani, mennyire pihentél ki. Ha erősnek érzed magad, edzhetsz rendesen; ha fáradt vagy, a lábnapot csináld könnyebben, és este tedd az órát töltőre."
                     : "A HRV-d a szokásod felett, a pulzusod nyugodt, és a tegnapi röplabdát jól kiheverted. Ma a 20–40 % közötti terhelés az ideális; a lábnap pont ide illik.")
                    .font(.body).foregroundStyle(t.ink).lineSpacing(3)
                    .lineLimit(4)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.72),
                                                 .init(color: .black.opacity(0.15), location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                HStack {
                    Text("7:42").font(.footnote).foregroundStyle(t.ink3)
                    Spacer()
                    Image(systemName: "arrow.right").font(.body.weight(.semibold)).foregroundStyle(t.ink)
                        .frame(width: 42, height: 42).background(t.ink.opacity(t.dark ? 0.12 : 0.06), in: .circle)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // The night, as one glowing curve: lit where HRV rose above the usual band
    private var nightCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            VSectionTitle(text: "Az éjszakád")
            VCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("HRV az éjjel").font(.subheadline.weight(.semibold)).foregroundStyle(t.ink2)
                        Spacer()
                        HStack(spacing: 5) {
                            Circle().fill(VTok.regen).frame(width: 7, height: 7).shadow(color: VTok.regen, radius: 3)
                            Text("a szokásod felett").font(.caption).foregroundStyle(t.ink2)
                        }
                    }
                    ZStack(alignment: .topLeading) {
                        // ghosted values behind the curve
                        VStack(alignment: .leading, spacing: 18) {
                            Text("Mély alvás 1 ó 34 p").font(.caption.weight(.medium))
                            Text("Legnyugodtabb 4:10").font(.caption.weight(.medium))
                        }
                        .foregroundStyle(t.ink3.opacity(0.55))
                        .padding(.top, 8)
                        VGlowLine(values: noData ? nightGap : night, band: 44...56, hue: VTok.regen,
                                  highlight: .above, lineWidth: 2.4, showBand: false, endDot: false)
                            .frame(height: 140)
                    }
                    HStack {
                        ForEach(["23:12", "1", "2", "3", "4", "5", "6:58"], id: \.self) { l in
                            Text(l).font(.caption2.weight(.medium)).monospacedDigit().foregroundStyle(t.ink3)
                            if l != "6:58" { Spacer() }
                        }
                    }
                }
            }
        }
    }

    private var trends: some View {
        VStack(alignment: .leading, spacing: 8) {
            VSectionTitle(text: "Trendek")
            TrendCard(icon: "leaf.fill", title: "Regeneráció", value: noData ? nil : "78", unit: "%",
                      status: noData ? nil : ("A szokásod felett", VTok.better),
                      values: series(base: 70, amp: 9, seed: 11, gapLast: noData), band: 62...80, hue: VTok.regen)
            TrendCard(icon: "waveform.path.ecg", title: "Nyugalmi HRV", value: noData ? nil : "58", unit: "ms",
                      status: noData ? nil : ("Normál tartomány", VTok.better),
                      values: series(base: 51, amp: 6, seed: 3, gapLast: noData), band: 46...56, hue: VTok.regen)
            TrendCard(icon: "heart.fill", title: "Nyugalmi pulzus", value: noData ? nil : "54", unit: "/perc",
                      status: noData ? nil : ("Normál tartomány", VTok.better),
                      values: series(base: 55, amp: 2.6, seed: 7, gapLast: noData), band: 52...57, hue: VTok.terheles)
            TrendCard(icon: "lungs.fill", title: "Légzésszám", value: noData ? nil : "14,2", unit: "/perc",
                      status: noData ? nil : ("Normál tartomány", VTok.better),
                      values: series(base: 14.2, amp: 0.6, seed: 5, gapLast: noData), band: 13.5...15, hue: VTok.alvas)
        }
    }

    private var night: [Double?] {
        (0..<64).map { i in
            let d = Double(i)
            return 47 + 6 * sin(d * 0.21) + 4 * sin(d * 0.63 + 1) + (i > 30 && i < 44 ? 6 * sin((d - 30) / 14 * .pi) : 0)
        }
    }
    private var nightGap: [Double?] { night.enumerated().map { $0.offset > 18 && $0.offset < 52 ? nil : $0.element } }

    private func series(base: Double, amp: Double, seed: Double, gapLast: Bool) -> [Double?] {
        (0..<30).map { i -> Double? in
            if i == 12 || (gapLast && i == 29) { return nil }
            let d = Double(i)
            return base + amp * (0.55 * sin(d * 0.55 + seed) + 0.45 * sin(d * 1.9 + seed * 2))
        }
    }
}

/// A neighbouring day, ghosted at the edge — there, but not in the way.
private struct GhostDay: View {
    let label: String
    let value: String?
    @Environment(\.vt) private var t
    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(t.track, lineWidth: 10).frame(width: 96, height: 96)
                if value != nil {
                    Circle().trim(from: 0, to: 0.71).stroke(VTok.regen.opacity(0.6), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90)).frame(width: 96, height: 96)
                }
                Text(value.map { "\($0)%" } ?? "–").font(.system(size: 22, weight: .semibold, design: .rounded)).foregroundStyle(t.ink2)
            }
            Text(label).font(.caption.weight(.medium)).foregroundStyle(t.ink2)
        }
        .opacity(0.32)
        .blur(radius: 1.2)
        .accessibilityHidden(true)
    }
}

private struct ValueCard: View {
    let icon: String, title: String
    let value: String?
    let unit: String
    let delta: String?
    let deltaColor: Color
    let note: String
    @Environment(\.vt) private var t
    var body: some View {
        VCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: icon).font(.footnote.weight(.semibold)).foregroundStyle(t.ink3)
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(t.ink2).lineLimit(1).minimumScaleFactor(0.75)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                Rectangle().fill(t.hairline).frame(height: 1)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(value ?? "—").font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit()
                            .foregroundStyle(value == nil ? t.ink3 : t.ink)
                        Text(unit).font(.headline).foregroundStyle(t.ink3)
                    }
                    if let delta {
                        Text(delta).font(.caption.weight(.semibold)).foregroundStyle(deltaColor).lineLimit(1).minimumScaleFactor(0.75)
                    }
                    Text(note).font(.caption).foregroundStyle(t.ink3)
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct TrendCard: View {
    let icon: String, title: String
    let value: String?
    let unit: String
    let status: (String, Color)?
    let values: [Double?]
    let band: ClosedRange<Double>
    let hue: Color
    @Environment(\.vt) private var t
    var body: some View {
        VCard {
            VStack(alignment: .leading, spacing: 8) {
                VCardHead(icon: icon, title: title)
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 8) {
                        if let value {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text(value).font(.system(.largeTitle, design: .rounded).weight(.semibold)).monospacedDigit()
                                    .foregroundStyle(t.ink)
                                Text(unit).font(.title3.weight(.medium)).foregroundStyle(t.ink3)
                            }
                        } else {
                            Text("Nincs mai adat").font(.title2.weight(.semibold)).foregroundStyle(t.ink3)
                        }
                        if let status {
                            VStatus(text: status.0, color: status.1)
                        } else {
                            VStatus(text: "Tegnap még volt", color: t.ink3, icon: "clock")
                        }
                    }
                    .fixedSize()
                    Spacer(minLength: 0)
                    VGlowLine(values: values, band: band, hue: hue).frame(width: 150, height: 70)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
