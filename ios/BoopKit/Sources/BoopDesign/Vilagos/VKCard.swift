import SwiftUI

/// The kit's card: radius 24 on the §12 glass (spec §12.2; was the flat §11 card until mezo-r36n9.288.22).
public struct VKCard<Content: View>: View {
    var padding: CGFloat
    @ViewBuilder var content: Content
    public init(padding: CGFloat = 18, @ViewBuilder content: () -> Content) {
        self.padding = padding; self.content = content()
    }
    public var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background { VKCardBackground() }
    }
}

/// Every kit card's ground: the §12 glass (rim, sheen, halo, shadow — owner 2026-12-08, mezo-r36n9.288.22).
public struct VKCardBackground: View {
    var radius: CGFloat
    public init(radius: CGFloat = VK.cardRadius) { self.radius = radius }
    public var body: some View { VKGlass(radius: radius) }
}

public struct VKSectionTitle: View {
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 14).padding(.horizontal, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

