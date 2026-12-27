import SwiftUI

/// A card head in the Kaja-minta look (spec §12, `mezo-r36n9.288.24`): the area's glossy 3D icon instead of the quiet
/// glyph, the title, an optional trailing note and the arrow when the card opens something.
public struct VKGlossCardHead: View {
    let symbol: String
    var art: String?
    let hue: Color
    let title: String
    var trailing: String?
    var arrow: Bool
    public init(symbol: String, art: String? = nil, hue: Color, title: String, trailing: String? = nil, arrow: Bool = true) {
        self.symbol = symbol; self.art = art; self.hue = hue; self.title = title; self.trailing = trailing; self.arrow = arrow
    }
    public var body: some View {
        HStack(spacing: 8) {
            VKGlossIcon(symbol: symbol, hue: hue, size: 15, art: art).frame(width: 28, height: 28)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(.footnote.weight(.medium)).foregroundStyle(VK.ink3) }
            if arrow {
                Image(systemName: "arrow.right").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3)
                    .accessibilityHidden(true)
            }
        }
    }
}
