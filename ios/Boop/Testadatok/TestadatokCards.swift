import SwiftUI
import BoopCore
import BoopDesign

// Testadatok és célok (`mezo-r36n9.288.29`): the goal as he reads it, the Test tab's entry card and the one-time
// nudge for an existing user without a goal or an activity level.

/// His goal, read from the active season (the goal lives in its draft).
struct TDGoalSummary: Equatable {
    let trajectory: TDTrajectory
    let targetKg: Double?
    let tempo: TDTempo?
    let kgPerWeek: Double?
    let targetDate: String?
    let startKg: Double?

    init?(season: EvadOverview?) {
        guard let s = season else { return nil }
        let d = s.season.draft
        trajectory = TDTrajectory(rawValue: d.trajectory) ?? .maintain
        targetKg = trajectory == .maintain ? nil : (d.targetWeightKg ?? s.pillars.weight.targetKg)
        tempo = tdTempo(of: d)
        kgPerWeek = s.pillars.weight.kgPerWeek ?? s.weight.kgPerWeek ?? d.kgPerWeek
        targetDate = s.pillars.weight.targetDate
        startKg = s.weight.series.first?.kg
    }

    /// „Fogyás · 80,0 kg felé · Közepes tempó".
    var line: String {
        guard trajectory != .maintain, let t = targetKg else { return "Tartás · a mostani súlyod körül" }
        return "\(trajectory.title) · \(tdKg(t)) kg felé" + (tempo.map { " · \($0.name) tempó" } ?? "")
    }
    var pill: String {
        guard trajectory != .maintain, let t = targetKg else { return "Tartás" }
        return "\(trajectory.title) · \(tdKg(t)) kg"
    }
}

/// What he still has to give, in words: „nem, magasság".
func tdMissingWords(_ m: [TDMissing]) -> String {
    m.map { x -> String in
        switch x {
        case .sex: "nem"
        case .height: "magasság"
        case .birthDate: "születési dátum"
        case .activity: "életmód"
        case .goal: "cél"
        }
    }.joined(separator: ", ")
}

/// „Testadatok és célok" on the Test tab: the base, the goal in one line, the 12-week base, what is missing.
struct TestTestadatokCard: View {
    let store: TestadatokStore?
    let onOpen: () -> Void
    let onWizard: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var missing: [TDMissing] {
        guard let store, let p = store.profile else { return [] }
        return tdMissing(profile: p, hasGoal: store.hasGoal, sleep: store.sleep)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 14) {
                    VKGlossCardHead(symbol: "target", art: "ikon-target", hue: VK.regen, title: "Testadatok és célok")
                    summary
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a testadatokat és a célokat")
            if !missing.isEmpty {
                Button(action: onWizard) {
                    Label("Kitöltöm lépésről lépésre", systemImage: "arrow.right").font(.subheadline.weight(.semibold))
                        .foregroundStyle(VK.ground).frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(VK.fg))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Elindítja a vezetett beállítást")
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
        .vkTint(VK.regen, strength: 0.22)
    }

    @ViewBuilder private var summary: some View {
        if let store, store.profile != nil || store.energy != nil {
            let goal = TDGoalSummary(season: store.season)
            let series = (store.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                : AnyLayout(HStackLayout(alignment: .bottom, spacing: 14))
            layout {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Napi alap").font(.caption).foregroundStyle(VK.ink3)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(store.energy.map { tdKcal($0.baseKcal) } ?? "–")
                            .font(.system(.largeTitle, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                        Text("kcal").font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    if let goal {
                        TDPill(text: goal.pill, color: VK.terheles, icon: goal.trajectory.symbol)
                    }
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                if series.count > 1 {
                    TDSpark(values: series, hue: VK.regen).frame(maxWidth: 130).frame(height: 60)
                }
            }
            Text(footnote(store, goal: goal)).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        } else if store?.loading ?? false {
            RoundedRectangle(cornerRadius: 8).fill(VK.track).frame(height: 54).accessibilityLabel("Betöltés")
        } else {
            Text("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func footnote(_ store: TestadatokStore, goal: TDGoalSummary?) -> String {
        var parts: [String] = []
        if goal == nil { parts.append("Még nincs célod") }
        if let e = store.energy {
            parts.append((e.baseSource == "learned" ? "Tanult alap" : "Képlet szerint") + ", mai keret \(tdKcal(e.targetKcal)) kcal")
        }
        if let need = store.sleep?.targetMinutes ?? store.season?.season.sleepNeedMin { parts.append("alvásigény \(tdNeedText(need))") }
        if !missing.isEmpty { parts.append("\(missing.count) adat hiányzik") }
        if let age = store.ageText { parts.append(age) }
        return parts.joined(separator: " · ")
    }
}

/// Once, for an existing user without a goal or an activity level: what the setup gives, „Beállítom" / „Most nem".
struct TDNudgeCard: View {
    let onStart: () -> Void
    let onLater: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VKBoopDot(size: 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Pontosabb napi keret pár perc alatt").font(.headline).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { buttons }
                VStack(spacing: 10) { buttons }
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
        .vkTint(VK.regen, strength: 0.26)
        .accessibilityElement(children: .contain)
    }
    @ViewBuilder private var buttons: some View {
        Button(action: onStart) {
            Text("Beállítom").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ground)
                .frame(maxWidth: .infinity, minHeight: 46).background(Capsule().fill(VK.fg))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Elindítja a vezetett beállítást")
        Button(action: onLater) {
            Text("Most nem").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(VK.fg.opacity(0.08)).overlay(Capsule().strokeBorder(VK.fg.opacity(0.16))))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Elrejti ezt a kártyát. A Testadatok oldalon később is beállíthatod.")
    }
}
