import SwiftUI

// ATLAS · Porcelán — the character and the card built round it (round 7, owner 2026-12-17). One person, the user's
// mirror, goes through all five pages; Atlas's own voice stays the pearl (`PCAtlasMark`). Every page has ONE scene
// card, and it is the page's only coloured card.

/// The character's pictures. Two people with the same clothes: the profile's sex picks one, nothing is ever guessed.
public enum PCFigure {
    /// The picture of a scene („etel", „iras" …), or nil when the profile gives no sex or the picture is missing.
    public static func name(_ scene: String, sex: String?) -> String? {
        let who: String
        switch sex { case "M": who = "m"; case "F": who = "f"; default: return nil }
        #if DEBUG
        // `-pcFig a|b|c`: the three candidates on the real card, before the owner's choice
        if let c = UserDefaults.standard.string(forKey: "pcFig") {
            let n = "pc-fig-jelolt-\(c)-\(who)"
            return PCObject.exists(n) ? n : nil
        }
        #endif
        let n = "pc-fig-\(scene)-\(who)"
        return PCObject.exists(n) ? n : nil
    }
}

private struct PCFigureSexKey: EnvironmentKey { static let defaultValue: String? = nil }
public extension EnvironmentValues {
    /// „M" / „F" from the profile; nil = not given, the cards show their object instead of a person.
    var pcFigureSex: String? { get { self[PCFigureSexKey.self] } set { self[PCFigureSexKey.self] = newValue } }
}

/// A scene card: the words on the left, the figure on the right with room of its own — its head rises a little over the
/// card's edge, its lower end goes behind `foot` (a white panel with the numbers) or behind the card's bottom edge.
/// Words never run over the picture: the content is laid out beside it.
public struct PCSceneCard<Content: View, Foot: View>: View {
    let hue: PCHue
    let scene: String
    /// The small object shown when there is no figure.
    let object: String
    let fallback: String
    var height: CGFloat
    /// The figure's share of the card's width.
    var share: CGFloat
    /// How tall the figure is drawn against the scene's height: over 1 = it is cut by the foot or the bottom edge.
    var zoom: CGFloat
    var rise: CGFloat
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(hue: PCHue, scene: String, object: String, fallback: String, height: CGFloat = 178, share: CGFloat = 0.44,
                zoom: CGFloat = 1.32, rise: CGFloat = 22, @ViewBuilder content: () -> Content, @ViewBuilder foot: () -> Foot) {
        self.hue = hue; self.scene = scene; self.object = object; self.fallback = fallback; self.height = height
        self.share = share; self.zoom = zoom; self.rise = rise; self.content = content(); self.foot = foot()
    }

    private var hasFoot: Bool { Foot.self != EmptyView.self }

    public var body: some View {
        let picture = typeSize.isAccessibilitySize ? nil : PCFigure.name(scene, sex: sex)
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .padding(.leading, PC.tilePadding).padding(.vertical, PC.tilePadding)
                if !typeSize.isAccessibilitySize {
                    Color.clear.containerRelativeFrame(.horizontal) { w, _ in (w - 2 * PC.margin) * share }
                }
            }
            .frame(minHeight: typeSize.isAccessibilitySize ? nil : height)
            .overlay(alignment: .bottomTrailing) {
                if let picture { figure(picture) } else if !typeSize.isAccessibilitySize {
                    PCObject(object, fallback: fallback, hue: hue, size: 112, plinth: false).padding(18)
                }
            }
            if hasFoot {
                foot
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(PC.tilePadding - 2)
                    .background { PCRaised(radius: PC.tileRadius - 6) }
                    .padding(6)
            }
        }
        .environment(\.pcGroove, PC.shade(0.11))
        .background {
            PCRaised(tint: hue)
            // the light the figure stands in: the area's hue gathering behind it
            RadialGradient(colors: [hue.strong.opacity(0.34), hue.strong.opacity(0)], center: .init(x: 0.80, y: 0.30),
                           startRadius: 0, endRadius: 210)
                .clipShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        .padding(.top, picture == nil ? 0 : rise * 0.6)
    }

    private func figure(_ name: String) -> some View {
        GeometryReader { g in
            Image(name, bundle: .main).resizable().scaledToFit()
                .frame(width: g.size.width, height: (g.size.height + rise) * zoom, alignment: .top)
                .frame(width: g.size.width, height: g.size.height + rise, alignment: .top)
                // cut only at the bottom (the card's corner); the head is free to rise over the edge
                .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: hasFoot ? 0 : PC.tileRadius, style: .continuous))
                .offset(y: -rise)
        }
        .containerRelativeFrame(.horizontal) { w, _ in (w - 2 * PC.margin) * share }
        // reaches behind the foot's panel, so no strip of the card shows between the two
        .padding(.bottom, hasFoot ? -12 : 0)
        .padding(.trailing, hasFoot ? 12 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

public extension PCSceneCard where Foot == EmptyView {
    init(hue: PCHue, scene: String, object: String, fallback: String, height: CGFloat = 178, share: CGFloat = 0.44,
         zoom: CGFloat = 1.0, rise: CGFloat = 22, @ViewBuilder content: () -> Content) {
        self.init(hue: hue, scene: scene, object: object, fallback: fallback, height: height, share: share, zoom: zoom,
                  rise: rise, content: content, foot: { EmptyView() })
    }
}
