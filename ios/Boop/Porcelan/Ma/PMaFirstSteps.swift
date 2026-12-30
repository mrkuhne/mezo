import SwiftUI
import BoopCore
import BoopDesign

// „Az első lépéseid" on Ma (mezo-r36n9.532): the same steps and doors as `Porcelan/Indulas`, one line a step. The
// explanation of a step is its VoiceOver hint; the ticks are the progress.

struct PMaFirstSteps: View {
    let state: ElsoLepesek
    let onOpen: (ElsoLepesek.Step) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Az első lépéseid").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, PC.tilePadding).padding(.top, 16).padding(.bottom, 8)
            ForEach(Array(state.steps.enumerated()), id: \.offset) { i, step in
                if i > 0 { PCRule(inset: typeSize.isAccessibilitySize ? PC.tilePadding : 70).padding(.trailing, PC.tilePadding) }
                row(step)
            }
        }
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pcCard { PCRaised() }
    }

    private func row(_ step: ElsoLepesek.Step) -> some View {
        let done = state.done.contains(step)
        let big = typeSize.isAccessibilitySize
        let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return Button { onOpen(step) } label: {
            layout {
                PCGlyphSeat(step.symbol, hue: done ? .action : .neutral, size: 40, disc: true)
                Text(step.title).font(PCFont.bodyStrong).foregroundStyle(done ? PC.ink2 : PC.ink)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                if !big { Spacer(minLength: 8) }
                if done {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(PC.onAction)
                        .frame(width: 24, height: 24).background(Circle().fill(PC.action)).accessibilityHidden(true)
                } else if !big {
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PC.tilePadding).padding(.vertical, 8).frame(minHeight: 58).contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .disabled(done)
        .accessibilityLabel(done ? "\(step.title), kész" : step.title)
        .accessibilityHint(done ? "" : step.line)
    }
}
