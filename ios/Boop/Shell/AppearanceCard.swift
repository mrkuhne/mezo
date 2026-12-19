import SwiftUI
import BoopDesign

/// Kinézet (light mode, mezo-r36n9.288.27): three tiles, each a tiny drawn page in its look — Sötét, Világos,
/// Rendszer szerint (half and half). The choice is stored at once and the whole app follows it.
struct AppearanceCard: View {
    @AppStorage(VKAppearance.storageKey) private var raw = VKAppearance.fallback.rawValue
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VKGlassCard(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    // a drawn half-moon (no SF Symbols in Boop besides chevrons)
                    ZStack {
                        Circle().strokeBorder(VK.ink3, lineWidth: 1.5)
                        Circle().fill(VK.ink3).mask(HStack(spacing: 0) { Rectangle(); Color.clear })
                    }
                    .frame(width: 14, height: 14)
                    .accessibilityHidden(true)
                    Text("Kinézet").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                }
                // the largest text sizes stack the tiles, so the names never break mid-word
                let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 10))
                layout {
                    ForEach(VKAppearance.allCases) { option in
                        tile(option)
                    }
                }
                Text(footnote).font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
            }
        }
        .sensoryFeedback(.selection, trigger: raw)
    }

    private var current: VKAppearance { VKAppearance(rawValue: raw) ?? .fallback }

    private var footnote: String {
        switch current {
        case .dark: "Az app mindig sötét."
        case .light: "Az app mindig világos."
        case .system: "Követi a telefonod beállítását: ha a telefon este sötétre vált, az app is."
        }
    }

    private func hint(_ option: AppearanceOption) -> String {
        switch option {
        case .dark: "Az app mindig sötét."
        case .light: "Az app mindig világos."
        case .system: "Követi a telefonod beállítását."
        }
    }

    private func tile(_ option: AppearanceOption) -> some View {
        let picked = option == current
        return Button { raw = option.rawValue } label: {
            VStack(spacing: 8) {
                AppearanceMiniPage(option: option)
                    .frame(height: 92)
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(picked ? VK.alvas : VK.hairline, lineWidth: picked ? 2.5 : 1))
                    .overlay(alignment: .bottomTrailing) {
                        if picked {
                            PickedMark().padding(6).transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                        }
                    }
                Text(option.label).font(.footnote.weight(picked ? .semibold : .regular))
                    .foregroundStyle(picked ? VK.ink : VK.ink2).lineLimit(2).multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.label)
        .accessibilityHint(hint(option))
        .accessibilityAddTraits(picked ? [.isSelected, .isButton] : .isButton)
        .animation(.spring(duration: 0.3), value: picked)
    }
}

private typealias AppearanceOption = VKAppearance

/// The picked tile's mark: a drawn check in an Alvás-violet disc (no SF Symbols in Boop besides chevrons).
private struct PickedMark: View {
    var body: some View {
        ZStack {
            Circle().fill(VK.alvas)
            Path { p in
                p.move(to: CGPoint(x: 5.5, y: 10.5)); p.addLine(to: CGPoint(x: 8.6, y: 13.5)); p.addLine(to: CGPoint(x: 14.5, y: 7))
            }
            .stroke(Color.white, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))   // keep-white: on the violet disc
        }
        .frame(width: 20, height: 20)
        .accessibilityHidden(true)
    }
}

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
