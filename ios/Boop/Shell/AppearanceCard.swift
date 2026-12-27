import SwiftUI
import BoopDesign

/// A thumbnail page (also the Porcelán account sheet's choice tiles): ground, a hero band in the brand's warm tones, two cards and a ring — drawn in its own look.
struct AppearanceMiniPage: View {
    let option: VKAppearance

    var body: some View {
        GeometryReader { geo in
            ZStack {
                switch option {
                case .dark: page(dark: true)
                case .light: page(dark: false)
                case .system:
                    page(dark: false)
                    page(dark: true).mask(HalfMask().frame(width: geo.size.width, height: geo.size.height))
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityHidden(true)
    }

    private func page(dark: Bool) -> some View {
        let ground = dark ? Color(red: 0.125, green: 0.13, blue: 0.145) : Color(red: 0.937, green: 0.937, blue: 0.953)
        // fixed colours: each tile draws its own look whatever the app's current one is (keep-white)
        let card = dark ? Color.white.opacity(0.09) : Color.white
        let line = dark ? Color.white.opacity(0.30) : Color.black.opacity(0.16)
        let hero = dark ? [Color(red: 0.36, green: 0.20, blue: 0.16), Color(red: 0.20, green: 0.17, blue: 0.30)]
                        : [Color(red: 1.0, green: 0.86, blue: 0.80), Color(red: 0.88, green: 0.86, blue: 1.0)]
        return VStack(spacing: 5) {
            ZStack {
                UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10)
                    .fill(LinearGradient(colors: hero, startPoint: .topLeading, endPoint: .bottomTrailing))
                Circle().trim(from: 0, to: 0.72).stroke(VK.terheles, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90)).frame(width: 18, height: 18)
            }
            .frame(height: 34)
            ForEach(0..<2, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(card)
                    .shadow(color: dark ? .clear : .black.opacity(0.08), radius: 2, y: 1)
                    .overlay(alignment: .leading) {
                        Capsule().fill(line).frame(width: 22, height: 3).padding(.leading, 6)
                    }
                    .frame(height: 16).padding(.horizontal, 6)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ground)
    }
}

/// The diagonal split of the „Rendszer szerint" tile: the dark half sits bottom-right.
private struct HalfMask: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.closeSubpath()
        return p
    }
}
