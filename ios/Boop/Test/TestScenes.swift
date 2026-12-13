import SwiftUI
import BoopCore
import BoopDesign

// The Test tab in the page rhythm (mezo-r36n9.342): Alvás, Súly, Testadatok as three equal full-width scenes, the
// metric groups as carousels.

/// One group of measurements as a swipeable row of the existing trend cards.
struct TestGroupCarousel: View {
    let group: TestState.Group

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VKSectionTitle(group.title).id(group.id)
            if group.metrics.contains(where: \.measured) {
                VKSceneCarousel(items: group.metrics, widthFraction: 0.82) { m in
                    VKTrendCard(icon: m.icon, title: m.title, value: m.value, unit: m.unit,
                                status: m.status.map { ($0.text, $0.color, $0.icon) }, series: m.series, band: m.band,
                                hue: m.hue, accessibility: m.accessibility)
                        .vkTint(m.hue, strength: 0.30)
                }
            } else {
                VKCard {
                    Text(group.empty).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - Test v2: Alvás · Súly · Testadatok as three equal scenes in one carousel (owner 2026-12-10)

/// One big tile per scene: its colour world, a drawn object bleeding off the corner, content top-down, actions at the bottom.
private struct TestSceneTile<Content: View>: View {
    let a: Color
    let b: Color
    let art: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(.horizontal, 22).padding(.vertical, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background {
                ZStack(alignment: .topTrailing) {
                    LinearGradient(colors: [a.opacity(0.50), b.opacity(0.22), a.opacity(0.10)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading)
                    Circle().fill(a.opacity(0.25)).frame(width: 300).blur(radius: 80).offset(x: 90, y: 40)
                    Image(art).resizable().scaledToFit().frame(width: 140, height: 140)
                        .rotationEffect(.degrees(-10)).offset(x: 10, y: 50).accessibilityHidden(true)
                }
                .vkSceneFade()
            }
    }
}

struct TestSceneCarousel: View {
    let state: TestState
    let testadatok: TestadatokStore?
    let onSleep: () -> Void
    let onSleepLog: () -> Void
    let onWeight: () -> Void
    let onWeightLog: () -> Void
    let onTestadatok: () -> Void
    let onWizard: () -> Void

    
    var body: some View {
        VKSceneCarousel(items: TestScene.allCases, height: 450, fullBleed: true) { s in
            switch s {
            case .sleep: sleepTile.vkZoomSource(ShellPage.room(RoomEntry(.alvas)))
            case .weight: weightTile.vkZoomSource(ShellPage.room(RoomEntry(.suly)))
            case .body: bodyTile.vkZoomSource(ShellPage.testadatok(.page))
            }
        }
        .padding(.top, 6)
    }

    private func big(_ t: String, _ unit: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(t).font(.system(size: 60, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(VK.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            if let unit { Text(unit).font(.title2.weight(.medium)).foregroundStyle(VK.ink2) }
        }
    }

    private var sleepTile: some View {
        let s = state.sleep
        return TestSceneTile(a: VK.alvas, b: VK.alvas2, art: "kaja-ikon-sleep") {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onSleep) {
                    VStack(alignment: .leading, spacing: 12) {
                        VKEyebrow("Alvás · tegnap éjjel", VK.alvas2)
                        big(s.lastNight ?? "Nincs éjszaka")
                        if let t = s.times { Text(t).font(.title3).foregroundStyle(VK.ink2) }
                        HStack(spacing: 10) {
                            if let st = s.status { VKStatus(st.text, color: st.color, icon: st.icon) }
                            if let sc = s.score { Text("\(sc) pont").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2) }
                        }
                        Spacer(minLength: 0)
                        if !s.nights.compactMap({ $0 }).isEmpty {
                            TestNightBars(nights: s.nights, band: s.band, hue: VK.alvas, light: VK.alvas2).frame(height: 120)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja az éjszaka részleteit")
                TestActionRow(primary: "Részletek", onPrimary: onSleep, secondary: "Rögzítés", onSecondary: onSleepLog)
            }
        }
    }

    private var weightTile: some View {
        let w = state.weight
        return TestSceneTile(a: VK.terheles2, b: VK.terheles, art: "kaja-ikon-weight") {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onWeight) {
                    VStack(alignment: .leading, spacing: 12) {
                        VKEyebrow("Súly", VK.terheles2)
                        if let g = w.goal { Text(g).font(.title3.weight(.semibold)).foregroundStyle(VK.ink) }
                        // the trend is the hero; the scale's latest weigh-in sits beside it
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            if let kg = w.kg { big(kg, "kg") } else { big("–") }
                        }
                        if let p = w.pace {
                            HStack(spacing: 6) {
                                if let up = w.paceUp {
                                    Image(systemName: up ? "arrow.up.right" : "arrow.down.right")
                                        .font(.subheadline.weight(.heavy)).accessibilityHidden(true)
                                }
                                Text("Trend · \(p)")
                            }
                            .font(.title3.weight(.semibold)).foregroundStyle(w.paceColor)
                        }
                        if let when = w.latestWhen, let kg = w.latestKg {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(when): \(kg) kg").font(.headline).foregroundStyle(VK.ink)
                                if let d = w.latestDelta { Text(d).font(.subheadline).foregroundStyle(VK.ink2) }
                            }
                        }
                        if let t = w.toGoal {
                            HStack(spacing: 8) {
                                Image(systemName: "flag.checkered").font(.headline).foregroundStyle(VK.terheles2).accessibilityHidden(true)
                                Text(t).font(.headline).foregroundStyle(VK.ink)
                            }
                        }
                        if let n = w.note { Text(n).font(.footnote).foregroundStyle(VK.ink3) }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja a Súly részleteit")
                TestActionRow(primary: "Részletek", onPrimary: onWeight, secondary: "Mérés", onSecondary: onWeightLog)
            }
        }
    }

    private var bodyTile: some View {
        let (goal, series, m, hasData) = testBodyParts(testadatok)
        let store = testadatok
        return TestSceneTile(a: VK.regen, b: VK.alvas, art: "kaja-ikon-target") {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onTestadatok) {
                    VStack(alignment: .leading, spacing: 12) {
                        VKEyebrow("Testadatok és célok", VK.regen2)
                        if hasData {
                            Text("Napi alap").font(.subheadline).foregroundStyle(VK.ink2)
                            big(m.base, "kcal")
                            if let goal { TDPill(text: goal.pill, color: VK.terheles, icon: goal.trajectory.symbol) }
                            if let line = m.sourceLine { Text(line).font(.subheadline).foregroundStyle(VK.ink2) }
                        } else if store?.loading ?? false {
                            RoundedRectangle(cornerRadius: 8).fill(VK.track).frame(height: 54).accessibilityLabel("Betöltés")
                        } else {
                            Text("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                                .font(.title3).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        if series.count > 1 { TDSpark(values: series, hue: VK.regen).frame(height: 90) }
                        if hasData, let f = m.footnote { Text(f).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true) }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja a testadatokat és a célokat")
                Button(action: m.wizard ? onWizard : onTestadatok) {
                    Label(m.primaryLabel, systemImage: "arrow.right")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ground)
                        .frame(maxWidth: .infinity, minHeight: 46).background(Capsule().fill(VK.fg))
                }
                .buttonStyle(.plain)
                .accessibilityHint(m.wizard ? "Elindítja a vezetett beállítást" : "Megnyitja a testadatokat és a célokat")
            }
        }
    }
}


/// What the Testadatok scene reads from the store, shared by both looks (the old scene and Fényasztal's panel).
@MainActor
func testBodyParts(_ store: TestadatokStore?) -> (goal: TDGoalSummary?, series: [Double], scene: TestBodyScene, hasData: Bool) {
    let goal = TDGoalSummary(season: store?.season)
    let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
    let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
    let hasData = store?.profile != nil || store?.energy != nil
    let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                          learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                          needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
    return (goal, series, m, hasData)
}
