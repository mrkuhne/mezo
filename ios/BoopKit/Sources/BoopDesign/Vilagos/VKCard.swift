import SwiftUI

/// The kit's card: radius 24, a faint white fill fading down, a 1 pt border lit at the top, no shadow (spec §11).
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

public struct VKCardBackground: View {
    var radius: CGFloat
    public init(radius: CGFloat = VK.cardRadius) { self.radius = radius }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(LinearGradient(colors: [.white.opacity(0.085), .white.opacity(0.035)], startPoint: .top, endPoint: .bottom))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.14), .white.opacity(0.03)],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 1))
    }
}

/// A card's head: a small glyph and a quiet title, an optional trailing note, and the arrow when it opens something.
public struct VKCardHead: View {
    let icon: String
    let title: String
    var trailing: String?
    var arrow: Bool
    public init(icon: String, title: String, trailing: String? = nil, arrow: Bool = true) {
        self.icon = icon; self.title = title; self.trailing = trailing; self.arrow = arrow
    }
    public var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3).accessibilityHidden(true)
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

public struct VKSectionTitle: View {
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 14).padding(.horizontal, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

/// „● Normál tartomány" — a status line in a semantic colour.
public struct VKStatus: View {
    let text: String
    var color: Color
    var icon: String
    public init(_ text: String, color: Color = VK.better, icon: String = "checkmark.circle.fill") {
        self.text = text; self.color = color; self.icon = icon
    }
    public var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.subheadline).accessibilityHidden(true)
            Text(text).font(.subheadline.weight(.semibold))
        }
        .foregroundStyle(color)
    }
}

/// A big number with a small, lighter unit.
public struct VKNumber: View {
    let value: String
    let unit: String
    var font: Font
    var muted: Bool
    public init(_ value: String, unit: String, font: Font = .system(.largeTitle, design: .rounded).weight(.semibold),
                muted: Bool = false) {
        self.value = value; self.unit = unit; self.font = font; self.muted = muted
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value).font(font).monospacedDigit().foregroundStyle(muted ? VK.ink3 : VK.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(unit).font(.title3.weight(.medium)).foregroundStyle(VK.ink3).lineLimit(1)
        }
    }
}
