import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// The brand pieces: the ATLAS wordmark with its globe mark (always on screen on a main page), Atlas's own orb
// (the AI's face in the bar and the chat entry), and the porcelain object — the one sculptural thing each main
// page carries in its header.

/// The globe mark: a circle, one meridian, the equator — drawn, never an image.
public struct GLGlobeMark: View {
    var size: CGFloat
    var color: Color
    public init(size: CGFloat = 18, color: Color = GL.azure) { self.size = size; self.color = color }
    public var body: some View {
        ZStack {
            Circle().strokeBorder(color, lineWidth: size * 0.10)
            Ellipse().strokeBorder(color, lineWidth: size * 0.085).frame(width: size * 0.46)
            Rectangle().fill(color).frame(height: size * 0.085).padding(.horizontal, size * 0.08)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// „ATLAS” — the wordmark every main page shows.
public struct GLWordmark: View {
    var compact: Bool
    public init(compact: Bool = false) { self.compact = compact }
    public var body: some View {
        HStack(spacing: compact ? 6 : 7) {
            GLGlobeMark(size: compact ? 15 : 18)
            Text("ATLAS").font(GLType.display(compact ? 12.5 : 14, .bold, relativeTo: .footnote))
                .tracking(compact ? 2.6 : 3.4).foregroundStyle(GL.ink)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
        .accessibilityAddTraits(.isHeader)
    }
}

/// Atlas's orb — the AI's face: a small bead of lit ice.
public struct GLAtlasOrb: View {
    var size: CGFloat
    public init(size: CGFloat = 26) { self.size = size }
    public var body: some View {
        Circle()
            .fill(RadialGradient(colors: [Color(hex: 0xD9F4FF), Color(hex: 0x4FB3FF), Color(hex: 0x1267C4)],
                                 center: .init(x: 0.34, y: 0.28), startRadius: 0, endRadius: size * 0.72))
            .overlay(Circle().fill(RadialGradient(colors: [.white.opacity(0.95), .clear],
                                                  center: .init(x: 0.32, y: 0.24), startRadius: 0, endRadius: size * 0.22)))
            .overlay(Circle().strokeBorder(.white.opacity(0.55), lineWidth: 0.8))
            .frame(width: size, height: size)
            .shadow(color: Color(hex: 0x1273D4).opacity(0.35), radius: size * 0.18, x: 0, y: size * 0.08)
            .accessibilityHidden(true)
    }
}

/// Which porcelain object.
public enum GLObjectKind: String, Sendable, CaseIterable {
    case globe, pear, feather, kettlebell, torsoM = "torso-m", torsoF = "torso-f"
    /// The asset's name in the kit's catalogue.
    public var asset: String { "gl-\(rawValue)" }
    var symbol: String {
        switch self {
        case .globe: "globe.europe.africa.fill"
        case .pear: "leaf.fill"
        case .feather: "pencil.and.scribble"
        case .kettlebell: "dumbbell.fill"
        case .torsoM, .torsoF: "figure.stand"
        }
    }
}

/// The page's porcelain object: the generated picture when it is in the catalogue, a drawn porcelain bead with
/// the page's sign otherwise. It rests on a soft pool of the page's tint and, unless motion is reduced, breathes
/// slowly (a 3-pt rise over six seconds) — the only decorative motion on a main page.
public struct GLObject: View {
    let kind: GLObjectKind
    var tint: GLTint
    var size: CGFloat
    @State private var up = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.colorScheme) private var scheme
    public init(_ kind: GLObjectKind, tint: GLTint = .ma, size: CGFloat = 120) {
        self.kind = kind; self.tint = tint; self.size = size
    }
    public var body: some View {
        ZStack {
            // the pool of light under it
            Ellipse().fill(RadialGradient(colors: [tint.soft.opacity(scheme == .dark ? 0.45 : 0.55), .clear],
                                          center: .center, startRadius: 0, endRadius: size * 0.5))
                .frame(width: size * 0.95, height: size * 0.26)
                .offset(y: size * 0.44)
            art.offset(y: up ? -3 : 3)
        }
        .frame(width: size, height: size)
        .onAppear {
            guard !reduce else { return }
            withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { up = true }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var art: some View {
        if GLObject.has(kind.asset) {
            Image(kind.asset, bundle: .module).resizable().interpolation(.high).scaledToFit()
                .frame(width: size, height: size)
        } else {
            bead
        }
    }

    /// The drawn stand-in: a glazed porcelain sphere with the page's sign pressed into it.
    private var bead: some View {
        let d = size * 0.74
        return Circle()
            .fill(RadialGradient(colors: [.white, Color(hex: 0xE6F1FB), tint.soft.opacity(0.9), tint.strong.opacity(0.55)],
                                 center: .init(x: 0.34, y: 0.26), startRadius: 0, endRadius: d * 0.80))
            .overlay(Circle().fill(RadialGradient(colors: [.white.opacity(0.95), .clear],
                                                  center: .init(x: 0.30, y: 0.22), startRadius: 0, endRadius: d * 0.26)))
            .overlay(Image(systemName: kind.symbol).font(.system(size: d * 0.36, weight: .medium))
                .foregroundStyle(tint.strong.opacity(0.55)))
            .overlay(Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1))
            .frame(width: d, height: d)
            .shadow(color: tint.strong.opacity(0.28), radius: d * 0.16, x: 0, y: d * 0.10)
    }

    static func has(_ name: String) -> Bool {
        #if canImport(UIKit)
        return UIImage(named: name, in: .module, compatibleWith: nil) != nil
        #else
        return false
        #endif
    }
}

public extension View {
    /// Turns a coloured glossy picture into porcelain under the Gleccser look: no colour of its own, only the
    /// ice's light on it. The old kit's drawn objects stay in use this way and still belong to the one hue.
    @ViewBuilder func glPorcelain(_ on: Bool = GLLook.on) -> some View {
        if on { saturation(0).contrast(0.9).brightness(0.07).colorMultiply(Color(hex: 0xD9E9FA)) } else { self }
    }
}
