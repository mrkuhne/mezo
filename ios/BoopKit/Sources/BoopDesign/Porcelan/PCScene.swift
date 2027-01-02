import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// ATLAS · Porcelán — the character and the card built round it (round 7, owner 2026-12-17). One person, the user's
// mirror, goes through all five pages; Atlas's own voice stays the Atlas mark (`PCAtlasMark`). Every page has ONE scene
// card, and it is the page's only coloured card.

/// The character's pictures. Two people with the same clothes: the profile's sex picks one, nothing is ever guessed.
public enum PCFigure {
    /// The picture of a scene („etel", „iras" …), or nil when the profile gives no sex or the picture is missing.
    public static func name(_ scene: String, sex: String?) -> String? {
        // no sex known (sign-in, a fresh account): a picture of the two of them where the scene has one, else none
        let who: String = switch sex { case "M": "m"; case "F": "f"; default: "p" }
        #if DEBUG
        // Proof round mezo-r36n9.611 (throwaway): `-pcCast porc|robot` shows the candidate cast where it has a picture.
        if let cast = UserDefaults.standard.string(forKey: "pcCast") {
            let tail = cast == "robot" ? "robot-c" : cast == "segito" ? "robot-s" : "porc-a-\(who == "p" ? "m" : who)"
            if let n = ["pc-fig-\(scene)-\(tail)", "pc-fig-\(scene)-robot-c", "pc-fig-reggel-\(tail)"].first(where: { PCObject.exists($0) }) { return n }
        }
        #endif
        return ["pc-fig-\(scene)-\(who)", "pc-fig-\(scene)-p"].first { PCObject.exists($0) }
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
    static func wholeBody(_ scene: String) -> Bool { standing.contains(scene) }
    private static let standing: Set<String> = [
        "iras", "futas", "piheno", "roplabda", "test", "hat", "mell", "lab", "far", "torzs", "ugras", "suly", "joga", "tura", "bicikli",
        "foci", "kosar", "tenisz", "trx", "cross", "sport", "merleg", "alvas", "cel", "eletmod", "seta", "terheles", "regen", "ebredes",
        "terem", "szunet", "kihagy",
    ]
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
    /// In a drawn landscape the card has no pane: the words and the figure stand in the picture, only `foot` keeps its panel.
    @Environment(\.pcOnLandscape) private var bare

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
        PCWideCard {
            if bare {
                Color.clear.contentShape(Rectangle())
            } else {
                PCRaised(tint: hue)
                    .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
                // the light the figure stands in: the area's hue gathering behind it
                RadialGradient(colors: [hue.strong.opacity(0.34), hue.strong.opacity(0)], center: .init(x: 0.80, y: 0.30),
                               startRadius: 0, endRadius: 210)
                    .clipShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
                    .allowsHitTesting(false)
            }
        } content: {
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
                        .padding(bare ? PC.tilePadding : PC.tilePadding - 2)
                        .background { PCRaised(radius: bare ? PC.tileRadius : PC.tileRadius - 6) }
                        .padding(bare ? 0 : 6)
                }
            }
            .environment(\.pcGroove, PC.shade(0.11))
        }
        .padding(.top, named == nil || typeSize.isAccessibilitySize ? 0 : rise * 0.6)
    }

    private func figure(_ name: String) -> some View {
        let whole = PCFigure.wholeBody(scene)
        let ratio = PCFigure.ratio(name)
        return GeometryReader { g in
            // as tall as the scene allows, never wider than its column …
            let room = g.size.height + rise - (whole ? 14 : 0)
            let h = min(room * (whole ? 1 : zoom), g.size.width * ratio)
            PCFigureImage(name)
                .frame(width: h / ratio, height: h)
                // on a hill a whole figure throws a soft shadow, so it stands on the ground
                .background(alignment: .bottom) {
                    if bare && whole { Ellipse().fill(PC.shade(0.34)).frame(width: h / ratio * 0.72, height: 12).blur(radius: 5).offset(y: 3) }
                }
                // … and always down to the floor: a shorter figure moves down, a taller one is cut at the bottom only
                .padding(.top, max(0, room - h))
                .frame(width: g.size.width, height: g.size.height + rise, alignment: .top)
                .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: hasFoot || bare ? 0 : PC.tileRadius, style: .continuous))
                // with no edge to end on, a cut figure melts into the hill
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.8),
                                             .init(color: bare && !hasFoot && !whole ? .clear : .black, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .offset(y: -rise)
        }
        .containerRelativeFrame(.horizontal) { w, _ in (w - 2 * PC.margin) * share }
        // reaches behind the foot's panel, so no strip of the card shows between the two; the see-through panel of a
        // landscape would show the picture's lower edge, so there it ends at the panel
        .padding(.bottom, hasFoot ? (bare ? -1 : -12) : 0)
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
            PCFigureImage(n).aspectRatio(1 / PCFigure.ratio(n), contentMode: .fit).frame(height: height * zoom)
                .frame(height: height, alignment: .top).clipped()
                .accessibilityHidden(true)
        } else {
            PCObject(object, fallback: fallback, hue: hue, size: height * 0.62, plinth: false).frame(height: height)
        }
    }
}

/// The figure in the head of a sheet, a step or a page: no card and no words of its own, so it changes nothing around
/// it. Cut pictures end on the head's lower edge (`floor` = 0), whole-body ones stand a little above it. It draws nothing
/// without a picture and at accessibility sizes, where the words need the room. VoiceOver never hears it.
public struct PCHeadFigure: View {
    let scene: String
    let height: CGFloat
    let maxWidth: CGFloat
    /// The picture ends in the open, not on an edge: a cut figure then melts away at the bottom.
    let melts: Bool
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ scene: String, height: CGFloat = 132, maxWidth: CGFloat = 132, melts: Bool = false) {
        self.scene = scene; self.height = height; self.maxWidth = maxWidth; self.melts = melts
    }
    public var body: some View {
        if !typeSize.isAccessibilitySize, let n = PCFigure.name(scene, sex: sex) {
            let whole = PCFigure.wholeBody(scene)
            let floor: CGFloat = whole && !melts ? 12 : 0
            let ratio = PCFigure.ratio(n)
            let h = min(height - floor, maxWidth * ratio)
            PCFigureImage(n)
                .frame(width: h / ratio, height: h)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.82), .init(color: melts && !whole ? .clear : .black, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .padding(.bottom, floor)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .id(n)
                .transition(.opacity)
        }
    }
}

/// A dial (or any head piece) with the figure beside it: the piece keeps its size and moves left to make room; without a
/// picture it stands alone in the middle, as before.
public struct PCBeside<Content: View>: View {
    let scene: String, height: CGFloat, maxWidth: CGFloat, content: Content
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ scene: String, height: CGFloat = 190, maxWidth: CGFloat = 140, @ViewBuilder content: () -> Content) {
        self.scene = scene; self.height = height; self.maxWidth = maxWidth; self.content = content()
    }
    public var body: some View {
        if PCFigure.shows(scene, sex: sex, typeSize: typeSize) {
            HStack(alignment: .bottom, spacing: 6) {
                content.frame(maxWidth: .infinity)
                PCHeadFigure(scene, height: height, maxWidth: maxWidth, melts: true)
            }
        } else { content }
    }
}

/// A sub-page's large title with the figure standing behind the top edge of the first card. `gap` is the space the page
/// leaves between its blocks, so the figure reaches the card.
public struct PCPageLead: View {
    let title: String, scene: String, height: CGFloat, gap: CGFloat
    public init(_ title: String, scene: String, height: CGFloat = 148, gap: CGFloat = PC.groupGap) {
        self.title = title; self.scene = scene; self.height = height; self.gap = gap
    }
    public var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Text(title).font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, gap)
            PCHeadFigure(scene, height: height, maxWidth: 170).padding(.trailing, 14)
        }
        .padding(.top, -20)
        .padding(.bottom, -gap)
    }
}

public extension PCFigure {
    /// Whether the scene has a picture for this profile: a caller keeps its own graphic when it does not.
    static func shows(_ scene: String, sex: String?, typeSize: DynamicTypeSize) -> Bool {
        !typeSize.isAccessibilitySize && name(scene, sex: sex) != nil
    }
}

/// A figure's picture with its two small motions, where the catalog has the extra stills for it: `<name>-pislog` (only
/// the visor, eyes closed) and `<name>-ragyog` (only the chest ring, lit). Both lie exactly over the base picture, so
/// nothing else moves. He blinks now and then, and the ring lights up softly every few seconds. Still under Reduce
/// Motion, in Low Power Mode and in review stills (`-pcStill`). SPIKE (mezo-r36n9.611).
public struct PCFigureImage: View {
    let name: String
    @State private var closed = false
    @State private var lit = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(_ name: String) { self.name = name }
    private var blink: String? { PCObject.exists(name + "-pislog") ? name + "-pislog" : nil }
    private var glow: String? { PCObject.exists(name + "-ragyog") ? name + "-ragyog" : nil }
    private var moves: Bool {
        !reduceMotion && !ProcessInfo.processInfo.isLowPowerModeEnabled && !UserDefaults.standard.bool(forKey: "pcStill")
    }
    public var body: some View {
        Image(name, bundle: .main).resizable()
            .overlay { if let glow { Image(glow, bundle: .main).resizable().opacity(lit) } }
            .overlay { if let blink { Image(blink, bundle: .main).resizable().opacity(closed ? 1 : 0) } }
            .task(id: name) {
                guard moves, blink != nil else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(Double.random(in: 2.6...5.5)))
                    let twice = Int.random(in: 0..<5) == 0
                    for _ in 0..<(twice ? 2 : 1) {
                        closed = true
                        try? await Task.sleep(for: .milliseconds(130))
                        closed = false
                        try? await Task.sleep(for: .milliseconds(170))
                    }
                }
            }
            .task(id: name) {
                guard moves, glow != nil else { return }
                try? await Task.sleep(for: .seconds(1.2))
                while !Task.isCancelled {
                    withAnimation(.easeInOut(duration: 1.1)) { lit = 1 }
                    try? await Task.sleep(for: .seconds(1.5))
                    withAnimation(.easeInOut(duration: 1.6)) { lit = 0 }
                    try? await Task.sleep(for: .seconds(Double.random(in: 5...8)))
                }
            }
    }
}
