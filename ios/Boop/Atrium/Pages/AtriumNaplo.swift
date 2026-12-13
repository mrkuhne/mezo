import SwiftUI
import BoopCore
import BoopDesign

/// **Napló's instrument in the Atrium** (mezo-r36n9.428): how am I, and what happened? The day's four moments stand
/// as four small arches in one glass slab — filled when answered (with the energy given), lit gold when it is time,
/// open with „Pótlom" when a missed one can still be caught up. Taps do what the four-scene's buttons do; the scene
/// itself, with every answer, stays on the floor. The page around it is `NaploPage` (its Atrium branch).
struct AtriumNaploHero: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var doneCount: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(doneCount)").font(.atNumber(34, relativeTo: .largeTitle)).foregroundStyle(AT.ink)
                        .contentTransition(.numericText())
                    Text("/ 4").font(.atNumber(18, relativeTo: .title3)).foregroundStyle(AT.ink3)
                    Text("pillanat kész").atLabel().padding(.leading, 4)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("A nap négy pillanatából \(doneCount) kész")
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(moments) { m in arch(m) }
                }
            }
            .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 14)
            .atSlab(radius: AT.slabRadius)
            .padding(.horizontal, AT.margin)
            .padding(.bottom, 6)
        }
        .animation(reduceMotion ? nil : ATMotion.component, value: doneCount)
    }

    @ViewBuilder private func arch(_ m: DayFour.Moment) -> some View {
        let shape = ATArch(foot: 8)
        let (fill, rim, inner, caption, action): (Color, Color, String, String, (() -> Void)?) = {
            switch m.state {
            case .done(let time, let energy):
                return (AT.sage, .clear, energy.map(String.init) ?? "", CheckinFlow.clock(time, calendar), nil)
            case .now:
                return (AT.gold.opacity(0.18), AT.gold, "Most", "kitöltöm", { onNow(m.slot) })
            case .missed(let catchUp):
                return (AT.track, AT.hairline, "", catchUp ? "Pótlom" : "kimaradt", catchUp ? { onCatchUp(m.slot) } : nil)
            case .upcoming(let opens):
                return (Color.clear, AT.hairline, "", opens, nil)
            }
        }()
        let done: Bool = { if case .done = m.state { true } else { false } }()
        let body = VStack(spacing: 6) {
            ZStack {
                shape.fill(fill)
                shape.strokeBorder(rim, lineWidth: 1.2)
                Text(inner).font(done ? .atNumber(20, relativeTo: .title3) : .caption.weight(.semibold))
                    .foregroundStyle(done ? AT.onSage : AT.goldDeep)
                    .padding(.top, 10)
            }
            .frame(height: 64)
            Text(m.title).font(.caption.weight(.semibold)).foregroundStyle(AT.ink)
            Text(caption).font(.caption2).foregroundStyle(action == nil ? AT.ink3 : AT.sageDeep)
                .lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        if let action {
            Button(action: action) { body.contentShape(Rectangle()) }
                .buttonStyle(ATPressStyle(scale: 0.95))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(m.title): \(caption)")
                .accessibilityAddTraits(.isButton)
        } else {
            body
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(m, caption: caption))
        }
    }

    private func spoken(_ m: DayFour.Moment, caption: String) -> String {
        switch m.state {
        case .done(_, let energy): "\(m.title): kész, \(caption)" + (energy.map { ", energia \($0)" } ?? "")
        case .upcoming(let opens): "\(m.title): még nem nyílt meg, \(opens)"
        case .missed: "\(m.title): kimaradt"
        case .now: "\(m.title): most kitölthető"
        }
    }
}
