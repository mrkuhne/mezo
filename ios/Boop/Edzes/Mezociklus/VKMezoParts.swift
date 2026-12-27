import SwiftUI
import BoopCore
import BoopDesign

// The mezociklus pages' small pieces in the Világos dress (S6 `mezo-r36n9.288.10`, step 10c): a bar, a card head with a
// trailing view, a swipe row that is never inside a card. Built only from `VK*` tokens.

/// A level 0…1 as a slim bar in the training hue, with an optional tick (the lowest useful level).
struct VKMezoBar: View {
    let level: Double
    var tick: Double?
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(VK.track).frame(height: height)
                Capsule().fill(LinearGradient(colors: [VK.terheles, VK.terheles2], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(height, g.size.width * CGFloat(max(0, min(1, level)))), height: height)
                    .opacity(level <= 0 ? 0 : 1)
                if let tick {
                    Rectangle().fill(VK.ink2).frame(width: 2, height: height + 6)
                        .offset(x: g.size.width * CGFloat(max(0, min(1, tick))) - 1)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: height + 6)
        .accessibilityHidden(true)
    }
}

/// A card head: a small glyph, a quiet title, and any view at the trailing edge (a tag, a „…" menu, an age).
struct VKMezoHead<Trailing: View>: View {
    let icon: String
    let title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 7) {
            PCSymbol(icon).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3).accessibilityHidden(true)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            trailing
        }
        .frame(minHeight: 28)
    }
}

/// A small colour key under a chart.
struct VKMezoLegend: View {
    let items: [(Color, String)]
    var body: some View {
        HStack(spacing: 14) {
            ForEach(items.indices, id: \.self) { i in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3).fill(items[i].0).frame(width: 12, height: 12)
                    Text(items[i].1).font(.caption).foregroundStyle(VK.ink2)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
