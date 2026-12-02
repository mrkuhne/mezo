import SwiftUI

// Shared parts of the ceremonial pages: card ground, main button, pinned footer and status-bar veil
// (mezo-r36n9.240, look approved in #157).

/// A solid enough ground for a card: text reads the same wherever the page is scrolled.
public struct CeremonyCard: ViewModifier {
    let gold: Bool

    public init(gold: Bool = false) { self.gold = gold }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        content
            .background {
                shape.fill(Color(hex: 0x1A222C).opacity(0.94))
                    .overlay {
                        if gold {
                            shape.fill(LinearGradient(colors: [Color(hex: 0xC9782A).opacity(0.42), Color(hex: 0x8A4A1C).opacity(0.14)],
                                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                        }
                    }
                    .overlay(shape.stroke(LinearGradient(colors: gold ? [NK.gold.opacity(0.85), NK.gold.opacity(0.2)]
                                                                      : [.white.opacity(0.18), .white.opacity(0.04)],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
            }
    }
}

/// The page's main button.
public struct CeremonyButton: View {
    let title: String, hue: Hue, chevron: Bool
    let action: () -> Void

    public init(title: String, hue: Hue, chevron: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.hue = hue; self.chevron = chevron; self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title).nkFont(17, .semibold).lineLimit(1).minimumScaleFactor(0.5)
                if chevron {
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).accessibilityHidden(true)
                }
            }
            .foregroundStyle(NK.ground)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Capsule().fill(hue.glow))
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
    }
}

/// The buttons' own ground at the bottom of the page: content fades out under it.
public struct CeremonyFooter<Content: View>: View {
    let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) { self.content = content }

    public var body: some View {
        content()
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 8)
            .background {
                LinearGradient(stops: [.init(color: NK.ground.opacity(0), location: 0),
                                       .init(color: NK.ground.opacity(0.96), location: 0.28),
                                       // Solid from behind the button: large text must not show through below it.
                                       .init(color: NK.ground, location: 0.5)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea(edges: .bottom)
            }
    }
}

/// Once the page is scrolled, the status bar gets a dark veil so nothing reads through it.
public struct CeremonyStatusVeil: ViewModifier {
    let safeTop: CGFloat
    @State private var scrolled = false

    public init(safeTop: CGFloat) { self.safeTop = safeTop }

    public func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 12 } action: { scrolled = $1 }
            .overlay(alignment: .top) {
                LinearGradient(stops: [.init(color: NK.ground, location: 0), .init(color: NK.ground.opacity(0.9), location: 0.6),
                                       .init(color: NK.ground.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                    .frame(height: safeTop + 22)
                    .ignoresSafeArea(edges: .top)
                    .opacity(scrolled ? 1 : 0)
                    .animation(.easeOut(duration: 0.2), value: scrolled)
                    .allowsHitTesting(false)
            }
    }
}
