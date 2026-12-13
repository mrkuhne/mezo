import SwiftUI
import BoopCore
import BoopDesign

/// The global „+" panel in the Gleccser look (mezo-r36n9.430): the same picks as `CaptureSheet` (the meal entrances
/// first, then the quick doors, hidden areas still filtered), each a porcelain bead in its page's cold hue with its
/// name. Rises from the „+" in the Ask-Atlas row; no head, no text line (owner 2026-12-07).
struct GLCaptureSheet: View {
    let onPick: (CapturePick) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: GL.s4) {
            Text("Étkezés").glLabel().accessibilityAddTraits(.isHeader)
            grid(CaptureSheet.foodChips.map { ($0.title, nil, $0.pick) })
            GLDivider(inset: 0)
            Text("Gyors rögzítés").glLabel().accessibilityAddTraits(.isHeader)
            grid(CaptureSheet.doors.map { ($0.title, $0.sub, $0.pick) })
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: GL.rPane))
        .background(RoundedRectangle(cornerRadius: GL.rPane, style: .continuous).fill(GL.frostHigh.opacity(0.6)))
        .shadow(color: GL.shadow, radius: 30, y: 12)
    }

    private func grid(_ items: [(title: String, sub: String?, pick: CapturePick)]) -> some View {
        let columns = typeSize.isAccessibilitySize ? 2 : 4
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: columns), spacing: 16) {
            ForEach(items, id: \.title) { item in
                Button { onPick(item.pick) } label: {
                    VStack(spacing: 8) {
                        GLBead(CaptureSheet.icon(item.pick), tint: Self.tint(item.pick), size: 50)
                        Text(item.title).font(GLType.text(12, .semibold, relativeTo: .caption)).foregroundStyle(GL.ink)
                            .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(GLPressStyle())
                .accessibilityLabel(item.sub.map { "\(item.title) · \($0)" } ?? item.title)
            }
        }
    }

    /// Each pick in the hue of the page it belongs to; all from the one cold family.
    static func tint(_ pick: CapturePick) -> Color {
        switch pick {
        case .meal: GLTint.etel.strong
        case .quick(.water): GL.azure
        case .quick(.supplements): GLTint.etel.strong
        case .quick(.sport), .area: GLTint.edzes.strong
        case .quick(.weight): GLTint.test.strong
        case .quick(.sleep): GL.hAlvas
        case .quick(.journal), .cover: GLTint.naplo.strong
        case .penzExpense, .reminder: GL.ink2
        }
    }
}
