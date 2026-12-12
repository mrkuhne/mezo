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

/// Once, for an existing user without a goal or an activity level: what the setup gives, „Beállítom" / „Most nem".
struct TDNudgeCard: View {
    let onStart: () -> Void
    let onLater: () -> Void
    var body: some View {
        if VKLook.current.grafit { grafit } else { classic }
    }

    /// The Graphite form (mezo-r36n9.419): a porcelain card, the same words and the same two answers.
    private var grafit: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                GRArt("armillary").frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Pontosabb napi keret pár perc alatt").font(.grTitle(19, relativeTo: .headline)).foregroundStyle(GR.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél.")
                        .font(.subheadline).foregroundStyle(GR.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { grButtons }
                VStack(spacing: 10) { grButtons }
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .grCard(radius: 22)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var grButtons: some View {
        Button(action: onStart) { GRCapsuleLabel("Beállítom", kind: .go, wide: true) }
            .buttonStyle(GRPress())
            .accessibilityHint("Elindítja a vezetett beállítást")
        Button(action: onLater) { GRCapsuleLabel("Most nem", kind: .outline, wide: true) }
            .buttonStyle(GRPress())
            .accessibilityHint("Elrejti ezt a kártyát. A Testadatok oldalon később is beállíthatod.")
    }

    private var classic: some View {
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
