import SwiftUI
import BoopCore
import BoopDesign

/// „Melyik volt?" (mezo-r36n9.303, approved spike): the uncertain line's 2–3 other items of his, most likely first,
/// with how often he logged each lately. His pick is remembered on save — next time Boop starts with it.
struct DraftSwapSheet: View {
    let item: DraftItem
    let onPick: (DraftAlternative) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                NKMono("MELYIK VOLT?").padding(.top, 22)
                Text(item.saidName.map { "„\($0)”" } ?? item.name)
                    .nkFont(22, design: .serif).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 10) {
                    current
                    ForEach(item.alternatives ?? [], id: \.name) { alt in
                        Button { onPick(alt) } label: { row(alt) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(alt.name), \(timesLine(alt.timesLogged))")
                            .accessibilityHint("Koppints, ha ez volt")
                    }
                }
                Text("Amit választasz, megjegyzem — legközelebb ezzel kezdek.")
                    .nkFont(13).foregroundStyle(.etelSoft).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20).padding(.bottom, 28)
        }
    }

    private var current: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.white.opacity(0.9)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name).nkFont(16, .medium).foregroundStyle(.white).multilineTextAlignment(.leading)
                Text("Boop tippje").nkFont(12).foregroundStyle(.etelSoft)
            }
            Spacer(minLength: 6)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.10)))
        .accessibilityElement(children: .combine)
    }

    private func row(_ alt: DraftAlternative) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "circle").foregroundStyle(.white.opacity(0.5)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(alt.name).nkFont(16, .medium).foregroundStyle(.white).multilineTextAlignment(.leading)
                Text(timesLine(alt.timesLogged)).nkFont(12).foregroundStyle(.etelSoft)
            }
            Spacer(minLength: 6)
            Text("\(huNumber(alt.amount)) \(alt.unit)").nkFont(13).foregroundStyle(.etelSoft)
        }
        .padding(14)
        .contentShape(Rectangle())
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.05)))
    }

    private func timesLine(_ n: Int) -> String {
        n > 0 ? "az elmúlt hónapokban \(n)× naplóztad" : "még nem naplóztad"
    }
}
