import SwiftUI
import BoopCore
import BoopDesign

// Nothing fits (spike screen 3b): no split passes every rule with these settings. The server's fixes as buttons
// („Legyen 75 perc", „Egy izom Hangsúly helyett Építés", „Legyen 5 nap"), and the closest plan kept apart, grey, never
// offered as a normal choice.

struct UjBlokkNemFer: View {
    let model: NewBlockModel
    let candidates: WireCandidates
    let onOpenSeason: (_ note: String?) -> Void
    @State private var showClosest = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var closest: WireCandidate? { candidates.candidates.first }

    var body: some View {
        card
        if let closest { closestCard(closest) }
    }

    private var card: some View {
        let longest = closest?.longest ?? 0
        let overTime = longest > model.minutes
        let fixes = candidates.fixes.compactMap { f in planFixTitle(f, days: model.days.count).map { (f, $0) } }
        return VKGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                edzesIcon(PlanMark.symbol(.timer), hue: PlanInk.accent, size: 26.4).frame(width: 44, height: 44)
                Text(overTime ? "Ebbe az időbe most nem fér bele jó terv" : "Így most nem fér bele jó terv")
                    .font(.title3.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text((overTime ? "A legrövidebb felosztásnál is kb. \(longest) perc lenne egy nap, a határod \(model.minutes) perc. " : "")
                     + "Hibás tervet nem ajánlok, inkább megmutatom, min múlik.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                if !fixes.isEmpty {
                    Text("Ez megoldaná").font(.subheadline.weight(.semibold)).foregroundStyle(PlanInk.accent)
                        .padding(.top, 4)
                    VStack(spacing: 8) {
                        ForEach(Array(fixes.enumerated()), id: \.offset) { _, item in
                            fixButton(item.1, sub(item.0)) { apply(item.0) }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func sub(_ fix: WireFix) -> String {
        switch fix.code {
        case "more_minutes": "újra megnézem vele"
        case "fewer_emphasis": model.fewerEmphasisMuscle(fix).map { "\(SubMuscles.groupName($0)) Építésre megy" } ?? "az Alapoknál állíthatod"
        default: "az Évad oldalon"
        }
    }

    private func apply(_ fix: WireFix) {
        if model.applyFix(fix) == .needsSeasonDays {
            onOpenSeason("Az edzésnapok számát az évadodnál állíthatod át.")
        }
    }

    private func fixButton(_ title: String, _ sub: String, _ action: @escaping () -> Void) -> some View {
        Button { withAnimation(reduceMotion ? nil : .snappy) { action() } } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                    Text(sub).font(.footnote).foregroundStyle(VK.ink3)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(VK.ink3)
            }
            .padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.08)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The closest plan, kept apart and grey.
    private func closestCard(_ c: WireCandidate) -> some View {
        let longer = c.longest - model.minutes
        return VStack(alignment: .leading, spacing: 12) {
            Button { withAnimation(reduceMotion ? nil : .snappy) { showClosest.toggle() } } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("A legközelebbi, ha mégis kéred").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
                        Text("\(c.splitLabel) · ~\(c.longest) perc" + (longer > 0 ? " · \(longer) perccel hosszabb" : ""))
                            .font(.footnote).foregroundStyle(VK.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 6)
                    Image(systemName: showClosest ? "chevron.up" : "chevron.down").font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(VK.ink3)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if showClosest {
                UjBlokkDayBars(minutes: UjBlokkDayBars.minutes(c.evaluation), limit: model.minutes)
                UjBlokkPillButton(title: "Mégis ezt kérem") { Task { await model.choose(c) } }
                if let e = model.createError {
                    Text("Nem sikerült elindítani. \(planErrorText(e))").font(.footnote).foregroundStyle(PlanInk.warn)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(VK.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
        .opacity(0.85)
    }
}
