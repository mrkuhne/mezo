import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// ATLAS · Porcelán — the character and the card built round it (round 7, owner 2026-12-17). One person, the user's
// mirror, goes through all five pages; Atlas's own voice stays the pearl (`PCAtlasMark`). Every page has ONE scene
// card, and it is the page's only coloured card.

/// The character's pictures. Two people with the same clothes: the profile's sex picks one, nothing is ever guessed.
public enum PCFigure {
    /// The picture of a scene („etel", „iras" …), or nil when the profile gives no sex or the picture is missing.
    public static func name(_ scene: String, sex: String?) -> String? {
        let who: String
        switch sex { case "M": who = "m"; case "F": who = "f"; default: return nil }
        let n = "pc-fig-\(scene)-\(who)"
        return PCObject.exists(n) ? n : nil
    }
}

extension PCFigure {
    /// Height over width of the picture.
    static func ratio(_ name: String) -> CGFloat {
        #if canImport(UIKit)
        if let s = UIImage(named: name)?.size, s.width > 0 { return s.height / s.width }
        #endif
        return 1.8
    }
    /// Scenes drawn head to foot: they stand on the card's floor. The others are cut by its lower edge.
    static func wholeBody(_ scene: String) -> Bool { ["iras", "futas", "piheno", "roplabda", "test"].contains(scene) }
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
    var objectSize: CGFloat
    /// false = the figure steps out and the words take the whole width (while typing).
    var figureShown: Bool
    /// false = no panel yet (nothing to put in it); the content above keeps its identity.
    var footShown: Bool
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(hue: PCHue, scene: String, object: String, fallback: String, height: CGFloat = 178, share: CGFloat = 0.44,
                zoom: CGFloat = 1.32, rise: CGFloat = 22, objectSize: CGFloat = 112, figureShown: Bool = true, footShown: Bool = true,
                @ViewBuilder content: () -> Content, @ViewBuilder foot: () -> Foot) {
        self.hue = hue; self.scene = scene; self.object = object; self.fallback = fallback; self.height = height
        self.share = share; self.zoom = zoom; self.rise = rise; self.objectSize = objectSize; self.figureShown = figureShown; self.footShown = footShown
        self.content = content(); self.foot = foot()
    }

    private var hasFoot: Bool { Foot.self != EmptyView.self && footShown }
    private var besides: Bool { figureShown && !typeSize.isAccessibilitySize }

    public var body: some View {
        let named = PCFigure.name(scene, sex: sex)
        let picture = besides ? named : nil
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .padding(.leading, PC.tilePadding).padding(.vertical, PC.tilePadding)
                    .padding(.trailing, besides ? 0 : PC.tilePadding)
                if besides {
                    Color.clear.containerRelativeFrame(.horizontal) { w, _ in (w - 2 * PC.margin) * share }
                }
            }
            .frame(minHeight: typeSize.isAccessibilitySize ? nil : height)
            .overlay(alignment: .bottomTrailing) {
                if let picture { figure(picture).transition(.opacity) } else if besides {
                    PCObject(object, fallback: fallback, hue: hue, size: objectSize, plinth: false).padding(18)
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
        .padding(.top, named == nil || typeSize.isAccessibilitySize ? 0 : rise * 0.6)
    }

    private func figure(_ name: String) -> some View {
        let whole = PCFigure.wholeBody(scene)
        let ratio = PCFigure.ratio(name)
        return GeometryReader { g in
            // as tall as the scene allows, never wider than its column …
            let room = g.size.height + rise - (whole ? 14 : 0)
            let h = min(room * (whole ? 1 : zoom), g.size.width * ratio)
            Image(name, bundle: .main).resizable()
                .frame(width: h / ratio, height: h)
                // … and always down to the floor: a shorter figure moves down, a taller one is cut at the bottom only
                .padding(.top, max(0, room - h))
                .frame(width: g.size.width, height: g.size.height + rise, alignment: .top)
                .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: hasFoot ? 0 : PC.tileRadius, style: .continuous))
                .offset(y: -rise)
        }
        .containerRelativeFrame(.horizontal) { w, _ in (w - 2 * PC.margin) * share }
        // reaches behind the foot's panel, so no strip of the card shows between the two
        .padding(.bottom, hasFoot ? -12 : 0)
        .padding(.trailing, hasFoot || PCFigure.wholeBody(scene) ? 12 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

public extension PCSceneCard where Foot == EmptyView {
    init(hue: PCHue, scene: String, object: String, fallback: String, height: CGFloat = 178, share: CGFloat = 0.44,
         zoom: CGFloat = 1.0, rise: CGFloat = 22, objectSize: CGFloat = 112, figureShown: Bool = true, @ViewBuilder content: () -> Content) {
        self.init(hue: hue, scene: scene, object: object, fallback: fallback, height: height, share: share, zoom: zoom,
                  rise: rise, objectSize: objectSize, figureShown: figureShown, content: content, foot: { EmptyView() })
    }
}

/// The figure alone (a half of Ma's card, the head of a sheet), or its object when there is no figure.
public struct PCFigureView: View {
    let scene: String
    let object: String
    let fallback: String
    let hue: PCHue
    let height: CGFloat
    /// Over 1 = the lower part is cut away (something stands in front of it).
    var zoom: CGFloat
    @Environment(\.pcFigureSex) private var sex
    public init(_ scene: String, object: String, fallback: String, hue: PCHue, height: CGFloat, zoom: CGFloat = 1) {
        self.scene = scene; self.object = object; self.fallback = fallback; self.hue = hue; self.height = height; self.zoom = zoom
    }
    public var body: some View {
        if let n = PCFigure.name(scene, sex: sex) {
            Image(n, bundle: .main).resizable().scaledToFit().frame(height: height * zoom)
                .frame(height: height, alignment: .top).clipped()
                .accessibilityHidden(true)
        } else {
            PCObject(object, fallback: fallback, hue: hue, size: height * 0.62, plinth: false).frame(height: height)
        }
    }
}
