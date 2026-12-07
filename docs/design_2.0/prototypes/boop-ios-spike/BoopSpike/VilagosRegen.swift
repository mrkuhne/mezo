import SwiftUI

// Throwaway S0 spike (mezo-r36n9.288.1): the Regeneráció detail page (spec §5.3). Invented content only.

struct VilagosRegen: View {
    let noData: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: VTok.gap) {
                    header.id("top")
                    hero
                    valueCards
                    if noData { whyNoData }
                    interpretation.id("mid")
                    factors
                    trends.id("bottom")
                }
                .padding(.horizontal, 16).padding(.bottom, 32)
            }
            .background(alignment: .top) {
                ZStack(alignment: .top) {
                    VTok.ground
                    VHeaderWash(colors: [noData ? VTok.neutral : VTok.regen], height: 420)
                }.ignoresSafeArea()
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { proxy.scrollTo(VArgs.scroll, anchor: .top) }
        }
    }

    // Header: back, title, date selector, info
    private var header: some View {
        VStack(spacing: 14) {
            HStack {
                RoundIcon(name: "chevron.left", label: "Vissza") { dismiss() }
                Spacer()
                Text("Regeneráció").font(.headline).foregroundStyle(VTok.ink)
                Spacer()
                RoundIcon(name: "info", label: "Mit jelent?") {}
            }
            HStack(spacing: 18) {
                Image(systemName: "chevron.left").font(.footnote.weight(.semibold)).foregroundStyle(VTok.ink2)
                    .accessibilityLabel("Előző nap")
                Text("Ma, december 7.").font(.subheadline.weight(.medium)).foregroundStyle(VTok.ink)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VTok.ink3.opacity(0.5))
                    .accessibilityLabel("Következő nap")
            }
            .padding(.horizontal, 14).padding(.vertical, 7)
            .background(.white.opacity(0.75), in: .capsule)
        }
        .padding(.top, 4)
    }

    // Big ring
    private var hero: some View {
        VStack(spacing: 10) {
            ZStack {
                VRing(spec: noData ? .init(value: nil, hue: VTok.regen, hue2: VTok.regen2)
                                   : .init(value: 0.78, hue: VTok.regen, hue2: VTok.regen2),
                      size: 216, stroke: 20)
                VStack(spacing: 2) {
                    if noData {
                        Text("–").font(.system(size: 56, weight: .semibold, design: .rounded)).foregroundStyle(VTok.ink3)
                        Text("Nincs mai adat").font(.subheadline.weight(.medium)).foregroundStyle(VTok.ink2)
                    } else {
                        (Text("78").font(.system(size: 60, weight: .semibold, design: .rounded))
                         + Text("%").font(.system(size: 24, weight: .semibold, design: .rounded)).foregroundStyle(VTok.ink2))
                            .monospacedDigit().foregroundStyle(VTok.ink)
                        Text("Jó").font(.headline).foregroundStyle(VTok.regen)
                    }
                }
            }
            .padding(.vertical, 8)
            Text(noData ? "Ma reggelre nem érkezett pulzusadat" : "A szokásod felett · 30 napos átlag 71 %")
                .font(.subheadline).foregroundStyle(VTok.ink2).multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(noData ? "Regeneráció: nincs mai adat" : "Regeneráció 78 százalék, jó, a szokásod felett")
    }

    // Two value cards, coloured against the personal baseline
    private var valueCards: some View {
        HStack(spacing: VTok.gap) {
            ValueCard(title: "Nyugalmi HRV", value: noData ? nil : "58", unit: "ms",
                      delta: noData ? "nincs mai mérés" : "+6 a szokásodhoz", trend: noData ? .same : .better,
                      note: "Szokásos: 46–56")
            ValueCard(title: "Nyugalmi pulzus", value: noData ? nil : "54", unit: "/perc",
                      delta: noData ? "nincs mai mérés" : "a szokásos tartományban", trend: .same,
                      note: "Szokásos: 52–57")
        }
    }

    // "Miért nincs adat?"
    private var whyNoData: some View {
        VCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Miért nincs adat?").font(.headline).foregroundStyle(VTok.ink)
                ReasonRow(icon: "applewatch", text: "Az órád éjjel nem küldött pulzust és HRV-t. Lehet, hogy le volt merülve vagy nem volt rajtad.")
                ReasonRow(icon: "clock.arrow.circlepath", text: "Ha később szinkronizál, a pontszám magától megjelenik.")
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Tanulom a szokásodat").font(.subheadline.weight(.medium)).foregroundStyle(VTok.ink)
                        Spacer()
                        Text("9 / 14 éjszaka").font(.subheadline).monospacedDigit().foregroundStyle(VTok.ink2)
                    }
                    HStack(spacing: 3) {
                        ForEach(0..<14, id: \.self) { i in
                            Capsule().fill(i < 9 ? VTok.regen : VTok.regen.opacity(0.15)).frame(height: 6)
                        }
                    }
                }
                Text("Egészség-engedélyek ellenőrzése")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(VTok.ink)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(VTok.ground, in: .capsule)
            }
        }
    }

    // Boop interpretation
    private var interpretation: some View {
        VCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    VBoopDot(size: 26)
                    Text("Boop szerint").font(.headline).foregroundStyle(VTok.ink)
                    Spacer()
                    Text("7:42").font(.footnote).foregroundStyle(VTok.ink3)
                }
                Text(noData
                     ? "Ma nem tudom megmondani, mennyire pihentél ki. Hallgass a testedre: ha fáradt vagy, a lábnapot csináld könnyebben."
                     : "A HRV-d a szokásod felett, a pulzusod nyugodt, és tegnap közepes volt a terhelés. A tested készen áll egy rendes edzésre; ma a 20–40 % közötti terhelés az ideális.")
                    .font(.body).foregroundStyle(VTok.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // Idővonal: what went into the score
    private var factors: some View {
        VStack(alignment: .leading, spacing: 8) {
            VSectionTitle(text: "Mi számított bele")
            VCard(padding: 6) {
                VStack(spacing: 0) {
                    TimelineRow(time: "Tegnap", title: "Terhelés 52 %", detail: "Röplabda 90 perc · a célsávod felett", color: VTok.terheles, icon: "flame")
                    TimelineRow(time: "23:12", title: "Elalvás", detail: "Pulzus az első órában: 58/perc", color: VTok.alvas, icon: "moon.zzz")
                    TimelineRow(time: "4:10", title: "Legnyugodtabb pont", detail: noData ? "Nincs mérés" : "HRV 58 ms, pulzus 54/perc", color: noData ? VTok.ink3 : VTok.regen, icon: "waveform.path.ecg", planned: noData)
                    TimelineRow(time: "6:58", title: "Ébredés", detail: "7 ó 46 p alvás", color: VTok.alvas, icon: "sunrise", last: true)
                }
            }
        }
    }

    // Trends
    private var trends: some View {
        VStack(alignment: .leading, spacing: 8) {
            VSectionTitle(text: "Trendek · 30 nap")
            TrendCard(title: "Nyugalmi HRV", value: noData ? "52" : "58", unit: "ms",
                      status: "Normál tartomány", statusColor: VTok.better,
                      values: series(base: 51, amp: 5, seed: 3, gapLast: noData), band: 46...56, hue: VTok.regen)
            TrendCard(title: "Nyugalmi pulzus", value: "54", unit: "/perc",
                      status: "Normál tartomány", statusColor: VTok.better,
                      values: series(base: 55, amp: 2.2, seed: 7, gapLast: noData), band: 52...57, hue: VTok.regen)
            TrendCard(title: "Regeneráció", value: noData ? "71" : "78", unit: "%",
                      status: "A szokásod felett", statusColor: VTok.better,
                      values: series(base: 70, amp: 9, seed: 11, gapLast: noData), band: 62...80, hue: VTok.regen)
        }
    }

    private func series(base: Double, amp: Double, seed: Double, gapLast: Bool) -> [Double?] {
        (0..<30).map { i -> Double? in
            if i == 12 || (gapLast && i == 29) { return nil }
            let d = Double(i)
            return base + amp * (0.6 * sin(d * 0.55 + seed) + 0.4 * sin(d * 1.7 + seed * 2))
        }
    }
}

private struct RoundIcon: View {
    let name: String, label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: name).font(.system(size: 15, weight: .semibold)).foregroundStyle(VTok.ink)
                .frame(width: 40, height: 40).background(.white, in: .circle)
                .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }
}

private struct ValueCard: View {
    let title: String
    let value: String?
    let unit: String
    let delta: String
    let trend: VTrend
    let note: String
    var body: some View {
        VCard(padding: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.subheadline).foregroundStyle(VTok.ink2).lineLimit(1).minimumScaleFactor(0.8)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value ?? "–").font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit()
                        .foregroundStyle(value == nil ? VTok.ink3 : VTok.ink)
                    Text(unit).font(.subheadline).foregroundStyle(VTok.ink2)
                }
                HStack(spacing: 5) {
                    if trend != .same {
                        Image(systemName: "arrow.up.right").font(.caption.weight(.bold))
                    }
                    Text(delta).font(.caption.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                }.foregroundStyle(trend.color)
                Text(note).font(.caption).foregroundStyle(VTok.ink3)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ReasonRow: View {
    let icon: String, text: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).font(.body).foregroundStyle(VTok.ink2).frame(width: 24)
                .accessibilityHidden(true)
            Text(text).font(.subheadline).foregroundStyle(VTok.ink).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct TrendCard: View {
    let title: String, value: String, unit: String
    let status: String
    let statusColor: Color
    let values: [Double?]
    let band: ClosedRange<Double>
    let hue: Color
    var body: some View {
        VCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.headline).foregroundStyle(VTok.ink)
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VTok.ink3)
                }
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(value).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
                            Text(unit).font(.footnote).foregroundStyle(VTok.ink2)
                        }.foregroundStyle(VTok.ink)
                        VChip(text: status, color: statusColor)
                    }
                    .fixedSize()
                    VSpark(values: values, band: band, hue: hue).frame(height: 56)
                }
                Text("Sáv: a szokásos tartományod").font(.caption).foregroundStyle(VTok.ink3)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
