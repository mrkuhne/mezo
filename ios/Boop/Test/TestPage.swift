import SwiftUI
import BoopCore
import BoopDesign

/// **Test** — the body tab (spec §5.7, §11, `mezo-r36n9.288.7`): the Egészségfigyelő summary in the lit top panel,
/// then Alvás and Súly first (owner), then every other body value as a trend card against your own usual range.
struct TestPage: View {
    let state: TestState
    let onSleep: () -> Void
    let onSleepLog: () -> Void
    let onWeight: () -> Void
    let onWeightLog: () -> Void

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: VK.gap) {
                hero
                VStack(spacing: VK.gap) {
                    TestSleepCard(sleep: state.sleep, onOpen: onSleep, onLog: onSleepLog)
                    TestWeightCard(weight: state.weight, onOpen: onWeight, onLog: onWeightLog)
                    ForEach(state.groups) { g in
                        VKSectionTitle(g.title).id(g.id)
                        ForEach(g.metrics) { m in
                            VKTrendCard(icon: m.icon, title: m.title, value: m.value, unit: m.unit,
                                        status: m.status.map { ($0.text, $0.color, $0.icon) }, series: m.series, band: m.band,
                                        hue: m.hue, accessibility: m.accessibility)
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 170)
        }
        .scrollIndicators(.hidden)
        #if DEBUG
        // Simulator review: `-testScroll comp|heart|other`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "testScroll") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            proxy.scrollTo(to, anchor: .top)
        }
        #endif
        }
        .background(VK.ground.ignoresSafeArea())
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Test").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(headline).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(state.summary?.note ?? "Egy hét mérés után látom, mi a szokásos neked.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                if let s = state.summary {
                    VKTickDial(fraction: Double(s.normal) / Double(max(s.checked, 1)), center: "\(s.normal)/\(s.checked)",
                               sub: "normál", size: 104)
                }
            }
            if let off = state.summary?.off, !off.isEmpty {
                HStack(spacing: 8) {
                    ForEach(off, id: \.self) { name in
                        HStack(spacing: 5) {
                            Circle().fill(VK.worse).frame(width: 7, height: 7)
                            Text(name).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Capsule().fill(VK.worse.opacity(0.18)))
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 26)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { VKHeroPanel(tone: state.summary == nil ? .nodata : (state.summary!.off.isEmpty ? .regeneracio : .terheles)) }
    }

    private var headline: String {
        guard let s = state.summary else { return "Még tanulom a szokásodat" }
        return s.off.isEmpty ? "Minden a megszokott tartományban" : "\(s.off.count) érték eltér a szokásostól"
    }
}

/// The Alvás lead card: last night, the Alvás score, fourteen nights as bars over your usual length.
struct TestSleepCard: View {
    let sleep: TestState.Sleep
    let onOpen: () -> Void
    let onLog: () -> Void

    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 14) {
                        VKCardHead(icon: "moon.fill", title: "Alvás", trailing: sleep.score.map { "\($0) %" })
                        HStack(alignment: .bottom, spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                if let n = sleep.lastNight {
                                    Text(n).font(.system(.largeTitle, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                                        .lineLimit(1).minimumScaleFactor(0.7)
                                } else {
                                    Text("Nincs éjszaka").font(.title2.weight(.semibold)).foregroundStyle(VK.ink3)
                                }
                                if let t = sleep.times { Text(t).font(.footnote).foregroundStyle(VK.ink3) }
                                if let s = sleep.status { VKStatus(s.text, color: s.color, icon: s.icon) }
                            }
                            .fixedSize()
                            Spacer(minLength: 0)
                            TestNightBars(nights: sleep.nights, band: sleep.band, hue: VK.alvas, light: VK.alvas2)
                                .frame(width: 150, height: 84)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Alvás: " + (sleep.lastNight ?? "nincs éjszaka") + (sleep.status.map { ", \($0.text)" } ?? ""))
                .accessibilityHint("Megnyitja az éjszaka részleteit")
                .accessibilityAddTraits(.isButton)
                TestActionRow(primary: "Éjszaka részletei", onPrimary: onOpen, secondary: "Kézi rögzítés", onSecondary: onLog)
            }
        }
    }
}

/// The Súly lead card: trend weight, the weekly pace against the season's goal, thirty days of weigh-ins.
struct TestWeightCard: View {
    let weight: TestState.Weight
    let onOpen: () -> Void
    let onLog: () -> Void

    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 14) {
                        VKCardHead(icon: "scalemass.fill", title: "Súly", trailing: weight.lastWeighIn)
                        HStack(alignment: .bottom, spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                if let kg = weight.kg { VKNumber(kg, unit: "kg") }
                                else { Text("Nincs mérés").font(.title2.weight(.semibold)).foregroundStyle(VK.ink3) }
                                if let p = weight.pace { Text(p).font(.subheadline.weight(.semibold)).foregroundStyle(weight.paceColor) }
                                if let g = weight.goal { Text(g).font(.footnote).foregroundStyle(VK.ink3) }
                            }
                            .fixedSize()
                            Spacer(minLength: 0)
                            if weight.series.compactMap({ $0 }).count > 1 {
                                VKGlowLine(values: weight.series.compactMap { $0 }, band: nil, hue: VK.terheles2).frame(width: 150, height: 84)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Súly: " + (weight.kg.map { "\($0) kilogramm" } ?? "nincs mérés") + (weight.pace.map { ", \($0)" } ?? ""))
                .accessibilityHint("Megnyitja a Súly részleteit")
                .accessibilityAddTraits(.isButton)
                TestActionRow(primary: "Súly részletei", onPrimary: onOpen, secondary: "Mérés rögzítése", onSecondary: onLog)
            }
        }
    }
}

/// Two quiet buttons at the bottom of a lead card.
struct TestActionRow: View {
    let primary: String
    let onPrimary: () -> Void
    let secondary: String
    let onSecondary: () -> Void
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { buttons }
            VStack(spacing: 10) { buttons }
        }
    }
    @ViewBuilder private var buttons: some View {
        pill(primary, icon: "arrow.right", action: onPrimary)
        pill(secondary, icon: "plus", action: onSecondary)
    }
    private func pill(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.footnote.weight(.bold)).accessibilityHidden(true)
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
            }
            .foregroundStyle(VK.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Capsule().fill(.white.opacity(0.08)))
            .overlay(Capsule().strokeBorder(.white.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

/// Fourteen nights as bars, your usual length as a faint strip; the last night lit in the hue. A missing night
/// is a dotted stub, never a zero bar.
struct TestNightBars: View {
    let nights: [Double?]
    let band: ClosedRange<Double>?
    let hue: Color
    let light: Color

    var body: some View {
        Canvas { ctx, size in
            guard !nights.isEmpty else { return }
            let vs = nights.compactMap { $0 } + (band.map { [$0.lowerBound, $0.upperBound] } ?? [])
            let hi = (vs.max() ?? 480) * 1.12, lo = 0.0
            func y(_ v: Double) -> CGFloat { size.height * CGFloat(1 - (v - lo) / max(hi - lo, 1)) }
            let n = CGFloat(nights.count)
            let slot = size.width / n, w = max(slot * 0.56, 3)
            if let band {
                let top = y(band.upperBound), bottom = y(band.lowerBound)
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: top, width: size.width, height: max(bottom - top, 1)), cornerRadius: 4),
                         with: .color(hue.opacity(0.16)))
            }
            for (i, v) in nights.enumerated() {
                let x = slot * CGFloat(i) + (slot - w) / 2
                let last = i == nights.count - 1
                guard let v else {
                    ctx.stroke(Path { p in p.move(to: CGPoint(x: x + w / 2, y: size.height - 2)); p.addLine(to: CGPoint(x: x + w / 2, y: size.height - 12)) },
                               with: .color(VK.ink3), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1.5, 3]))
                    continue
                }
                let rect = CGRect(x: x, y: y(v), width: w, height: size.height - y(v))
                let path = Path(roundedRect: rect, cornerRadius: w / 2)
                if last {
                    var glow = ctx
                    glow.addFilter(.blur(radius: 6))
                    glow.fill(path, with: .color(hue.opacity(0.8)))
                    ctx.fill(path, with: .linearGradient(Gradient(colors: [light, hue]), startPoint: CGPoint(x: 0, y: rect.minY),
                                                         endPoint: CGPoint(x: 0, y: rect.maxY)))
                } else {
                    let inBand = band?.contains(v) ?? true
                    ctx.fill(path, with: .color(inBand ? VK.curveBase.opacity(0.55) : light.opacity(0.75)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
