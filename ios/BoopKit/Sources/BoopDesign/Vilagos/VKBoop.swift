import SwiftUI

/// Boop's face in the new look: a small amber orb with a soft glow.
public struct VKBoopDot: View {
    var size: CGFloat
    public init(size: CGFloat = 28) { self.size = size }
    public var body: some View {
        ZStack {
            Circle().fill(VK.terheles.opacity(0.35)).blur(radius: size * 0.25).frame(width: size * 1.3, height: size * 1.3)
            Circle()
                .fill(RadialGradient(colors: [Color(red: 1, green: 0.93, blue: 0.76), VK.terheles2, VK.terheles],
                                     center: .init(x: 0.32, y: 0.28), startRadius: 1, endRadius: size * 0.75))
                .frame(width: size, height: size)
        }
        .accessibilityHidden(true)
    }
}

/// „Boop üzenete": the coaching card — title next to Boop's face, the text fading out over its last lines, the
/// time and an arrow into the chat. The whole card is one button.
public struct VKBoopMessageCard: View {
    let title: String
    let text: String
    let time: String?
    let onOpen: () -> Void
    var lineLimit: Int
    public init(title: String, text: String, time: String?, lineLimit: Int = 5, onOpen: @escaping () -> Void) {
        self.title = title; self.text = text; self.time = time; self.lineLimit = lineLimit; self.onOpen = onOpen
    }
    public var body: some View {
        Button(action: onOpen) {
            VKTintCard(hue: VK.terheles, strength: 0.18, padding: 22) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        VKBoopDot(size: 30)
                        Text(title).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    }
                    Text(text).font(.body).lineSpacing(3).foregroundStyle(VK.ink.opacity(0.88))
                        .multilineTextAlignment(.leading).lineLimit(lineLimit)
                        .fixedSize(horizontal: false, vertical: true)
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.62),
                                                     .init(color: .black.opacity(0.35), location: 1)],
                                             startPoint: .top, endPoint: .bottom))
                    HStack {
                        if let time { Text(time).font(.footnote).foregroundStyle(VK.ink3) }
                        Spacer()
                        Image(systemName: "arrow.right").font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                            .frame(width: 44, height: 44).background(.white.opacity(0.10), in: .circle)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Boop üzenete: \(title). \(text)")
        .accessibilityHint("Megnyitja a beszélgetést Booppal")
        .accessibilityAddTraits(.isButton)
    }
}
