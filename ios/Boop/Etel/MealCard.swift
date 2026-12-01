import SwiftUI
import BoopCore
import BoopDesign

/// Which dimension of which meal a sheet explains.
struct DimensionSelection: Identifiable {
    let entry: DimensionEntry
    let mealTitle: String
    let coachNote: String?
    var id: String { "\(mealTitle)-\(entry.id)" }
}

/// All eight dimensions, always: four across, two rows (two across at the narrowest widths, so no name is cut).
struct DimensionGrid: View {
    let entries: [DimensionEntry]
    let onTap: (DimensionEntry) -> Void
    @State private var width: CGFloat = 300

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: width < 230 ? 2 : 4)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(entries) { e in
                Button { onTap(e) } label: {
                    VStack(spacing: 5) {
                        Text(e.points.map(String.init) ?? "–").font(.custom(Lagy.outfitFamily, size: 17).weight(.medium))
                            .foregroundStyle(e.points == nil ? .white.opacity(0.45) : .white)
                        Capsule().fill(.white.opacity(0.1)).frame(height: 3)
                            .overlay(alignment: .leading) {
                                GeometryReader { g in
                                    Capsule().fill(Hue.fuel.glow.opacity(0.9)).frame(width: g.size.width * Double(e.points ?? 0) / 100)
                                }
                            }
                        Text(e.name).nkFont(9.5).foregroundStyle(.white.opacity(0.55)).lineLimit(2).minimumScaleFactor(0.7)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.vertical, 9).padding(.horizontal, 6).frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.06)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(e.name): \(e.points.map { "\($0) pont a százból" } ?? "nincs adat")")
                .accessibilityHint("Megnyitja a magyarázatát")
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}
