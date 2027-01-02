import SwiftUI

// ATLAS · Porcelán — the surfaces. The grammar (01-kreativ-irany.md §2): raised = tappable, pressed-in = read-only,
// flat = text. Drawn in glass (`PCGlass.swift`); the porcelain bodies here are
// what Reduce Transparency shows.

/// A page's ground: deep ink with soft lights in the page's hue, its own wash from the top-left and a companion from the
/// bottom-right. Radial gradients, no blur: free to scroll over.
public struct PCGround: View {
    @Environment(\.pcSkin) private var skin
    @Environment(\.accessibilityReduceTransparency) private var solid
    var lean: PCLean
    public init(lean: PCLean = .balanced) { self.lean = lean }
    public var body: some View {
        let w = lean.weights
        ZStack {
            skin.ground
            PCOwnWash(skin: skin, weight: w.cool)
            RadialGradient(colors: [skin.washB.opacity(w.warm), skin.washB.opacity(0)],
                           center: .init(x: 1.0, y: 0.78), startRadius: 0, endRadius: 560)
            if !solid { PCGlassLights() }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The page's own wash, anchored in points so the header's shelf can repeat it exactly.
struct PCOwnWash: View {
    let skin: PCSkin
    let weight: Double
    var body: some View {
        GeometryReader { g in
            RadialGradient(colors: [skin.washA.opacity(weight), skin.washA.opacity(0)],
                           center: .init(x: 0.05, y: 16 / Swift.max(g.size.height, 1)), startRadius: 0, endRadius: 540)
        }
    }
}

/// The raised surface: glazed porcelain lit from the upper left — a bright rim and glow on that side, a soft two-layer
/// shade on the other — in the page's white or, with a `tint`, in a pastel.
public struct PCRaised: View {
    @Environment(\.pcSkin) private var skin
    @Environment(\.pcGlassFloat) private var over
    @Environment(\.accessibilityReduceTransparency) private var solid
    var radius: CGFloat
    var floating: Bool
    var tint: PCHue?
    public init(radius: CGFloat = PC.tileRadius, floating: Bool = false, tint: PCHue? = nil) {
        self.radius = radius; self.floating = floating; self.tint = tint
    }
    public var body: some View {
        if !solid, floating || over {
            PCGlassFloat(radius: radius, tint: tint?.strong.opacity(0.3))
        } else if !solid {
            PCGlassPane(radius: radius, tint: tint)
        } else {
            porcelain
        }
    }
    @ViewBuilder private var porcelain: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        // a small control gets a small shadow: the relief scales with the piece
        let k = Swift.min(1, 0.45 + radius / 50) * PCRelief.reach
        let s = PCRelief.k
        // Built from layers the graphics chip can stretch by itself (plain shape + shadow, gradients clipped or masked):
        // a gradient *filled into* a shape is painted again by the processor on every frame its size changes.
        shape.fill(skin.tile)
            .shadow(color: PC.glow.opacity(s), radius: 6 * k, x: -4 * k, y: -4 * k)
            .shadow(color: PC.shade((floating ? 0.20 : 0.15) * s), radius: (floating ? 18 : 13) * k, x: 5 * k, y: (floating ? 11 : 8) * k)
            .shadow(color: PC.shade(0.07), radius: 1.5, x: 1, y: 1)
            .overlay {
                ZStack {
                    LinearGradient(colors: [skin.tile, skin.tileLow], startPoint: .topLeading, endPoint: .bottomTrailing)
                    if let tint {
                        tint.tint
                        LinearGradient(colors: [PC.sheen, PC.sheen.opacity(0)], startPoint: .topLeading, endPoint: .center)
                    }
                }
                .clipShape(shape)
            }
            .overlay {
                LinearGradient(colors: [PC.rim, PC.rim.opacity(0)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .mask { shape.strokeBorder(.black, lineWidth: 1.5) }
            }
            .accessibilityHidden(true)
    }
}

/// The pressed-in surface: a shade gathering under the upper-left edge, a light catching the lower-right one.
public struct PCPressed: View {
    @Environment(\.pcSkin) private var skin
    @Environment(\.accessibilityReduceTransparency) private var solid
    var radius: CGFloat
    var tint: PCHue?
    public init(radius: CGFloat = PC.wellRadius, tint: PCHue? = nil) { self.radius = radius; self.tint = tint }
    public var body: some View {
        if !solid { PCGlassWell(radius: radius, tint: tint) } else { porcelain }
    }
    @ViewBuilder private var porcelain: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill((tint?.tint ?? PC.wellSolid)
                .shadow(.inner(color: PC.shade(0.24 * PCRelief.k), radius: 4 * PCRelief.reach, x: 2.5 * PCRelief.reach, y: 2.5 * PCRelief.reach))
                .shadow(.inner(color: PC.glow.opacity(PCRelief.k), radius: 2.5, x: -2 * PCRelief.reach, y: -2 * PCRelief.reach)))
            .accessibilityHidden(true)
    }
}

/// A raised tile. Use it only for something that opens or does something (wrap it in a `Button` with `PCPress`).
/// White porcelain. `tint` glazes it in a pastel only when it is the page's `lead` card: one coloured card per page
/// (round 7), everywhere else the hue lives in the marks on it.
public struct PCTile<Content: View>: View {
    var padding: CGFloat
    var radius: CGFloat
    var tint: PCHue?
    @ViewBuilder var content: Content
    public init(padding: CGFloat = PC.tilePadding, radius: CGFloat = PC.tileRadius, tint: PCHue? = nil, lead: Bool = false, @ViewBuilder content: () -> Content) {
        self.padding = padding; self.radius = radius; self.tint = lead ? tint : nil; self.content = content()
    }
    public var body: some View {
        PCWideCard(inset: PCWide.inset(padding: padding > 0 ? padding : 16)) {   // no padding = rows that bring their own 16
            PCRaised(radius: radius, tint: tint)
                .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        } content: {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(padding)
                .environment(\.pcGroove, tint == nil ? nil : PC.shade(0.11))
                .environment(\.pcSeatLift, true)
        }
    }
}

/// A pressed-in well: a reading to look at, never to tap. `tint` counts only on the page's `lead` card, as on `PCTile`.
public struct PCWell<Content: View>: View {
    var padding: CGFloat
    var radius: CGFloat
    var tint: PCHue?
    @ViewBuilder var content: Content
    public init(padding: CGFloat = 14, radius: CGFloat = PC.wellRadius, tint: PCHue? = nil, lead: Bool = false, @ViewBuilder content: () -> Content) {
        self.padding = padding; self.radius = radius; self.tint = lead ? tint : nil; self.content = content()
    }
    public var body: some View {
        PCWideCard(inset: PCWide.inset(padding: padding > 0 ? padding : 16)) {   // no padding = rows that bring their own 16
            PCPressed(radius: radius, tint: tint)
        } content: {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(padding)
                .environment(\.pcSeatLift, false)
        }
    }
}

/// A tray: one raised surface holding open rows (a shelf), so a list is never a stack of little cards.
public struct PCTray<Content: View>: View {
    @ViewBuilder var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
        // rows bring their own side padding (`PCShelfRow`: 16): full width they start on the page's margin
        PCWideCard(inset: PCWide.inset(padding: 16)) {
            PCRaised()
        } content: {
            VStack(spacing: 0) { content }
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .environment(\.pcSeatLift, true)
        }
    }
}

/// The hairline between two rows of a tray.
public struct PCRule: View {
    var inset: CGFloat
    public init(inset: CGFloat = 18) { self.inset = inset }
    public var body: some View {
        Rectangle().fill(PC.hairline).frame(height: 1).padding(.leading, inset).accessibilityHidden(true)
    }
}

// MARK: - Press

/// The press feel of every raised thing: it sinks into the table, and the tap is felt (`PCHaptic`). Reduce Motion: it only dims.
public struct PCPress: PrimitiveButtonStyle {
    let haptic: PCHaptic
    public init(_ haptic: PCHaptic = .tap) { self.haptic = haptic }
    public func makeBody(configuration: Configuration) -> some View {
        PCFeltButton(configuration: configuration, haptic: haptic, look: PCPressLook())
    }
}

struct PCPressLook: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .brightness(configuration.isPressed ? -0.03 : 0)
            .animation(PCMotion.micro, value: configuration.isPressed)
    }
}

/// The primary action: the one teal pill on a page.
public struct PCPrimaryButton: View {
    let title: String
    var symbol: String?
    var compact: Bool
    let action: () -> Void
    public init(_ title: String, symbol: String? = nil, compact: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.symbol = symbol; self.compact = compact; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { PCSymbol(symbol).font(.subheadline.weight(.bold)).accessibilityHidden(true) }
                Text(title).font(.system(.body, design: .rounded).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .foregroundStyle(PC.onAction)
            .padding(.horizontal, compact ? 18 : 24)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? 44 : 52)
            .background {
                Capsule().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                    .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)],
                                                                   startPoint: .top, endPoint: .center), lineWidth: 1))
                    .shadow(color: PC.action.opacity(0.32), radius: 12, x: 0, y: 7)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PCPress(.primary))
    }
}

/// A quiet second action: a raised white pill with action-coloured ink. `destructive` (sign-out, delete) writes it in
/// the bad mark's red; the step itself always asks once more (the system confirmation), as before.
public struct PCSecondaryButton: View {
    let title: String
    var symbol: String?
    var destructive: Bool
    let action: () -> Void
    public init(_ title: String, symbol: String? = nil, destructive: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.symbol = symbol; self.destructive = destructive; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { PCSymbol(symbol).font(.footnote.weight(.bold)).accessibilityHidden(true) }
                Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(destructive ? PC.worseText : PC.actionText)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background { PCRaised(radius: 22) }
            .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
    }
}

/// A round raised button, 44 pt to the finger (header corners, a tile's small action).
public struct PCRoundButton: View {
    let symbol: String
    let label: String
    var filled: Bool
    var size: CGFloat
    var weight: Font.Weight
    let action: () -> Void
    public init(_ symbol: String, label: String, filled: Bool = false, size: CGFloat = 44, weight: Font.Weight = .semibold,
                action: @escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.filled = filled; self.size = size; self.weight = weight; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            PCSymbol(symbol)
                .font(.system(size: size * 0.38, weight: weight, design: .rounded))
                .foregroundStyle(filled ? PC.onAction : PC.ink)
                .frame(width: size, height: size)
                .background {
                    if filled {
                        Circle().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                            .shadow(color: PC.action.opacity(0.32), radius: 10, x: 0, y: 6)
                    } else {
                        PCRaised(radius: size / 2)
                    }
                }
                .frame(width: Swift.max(size, 44), height: Swift.max(size, 44))   // 44-pt target even when drawn smaller
                .contentShape(Circle())
        }
        .buttonStyle(PCPress(filled ? .primary : .tap))
        .accessibilityLabel(label)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A choice chip: pressed-in when idle, teal when chosen.
public struct PCChip: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    public init(_ title: String, selected: Bool, action: @escaping () -> Void) {
        self.title = title; self.selected = selected; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(selected ? PC.onAction : PC.ink2)
                .padding(.horizontal, 16).frame(minHeight: 40)
                .background {
                    if selected { Capsule().fill(PC.action) } else { PCPressed(radius: 20) }
                }
                .contentShape(Capsule())
                .frame(minHeight: 44)
        }
        .buttonStyle(PCPress())
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - Small pieces

/// A place for an icon in front of a row or a card's words. The icon stands bare (owner, 2026-12-30: „a szürke kör nem
/// kell köré"); `disc` keeps the round seat with the bevelled edge of `PCSeatDisc` where the seat itself shows a state
/// (picked or not, done or not). A bare icon starts on the seat's leading edge, so it lines up with the card's head over
/// it and the words under it (owner, 2026-12-31); `centered` where the seat is a picture of its own.
public struct PCGlyphSeat: View {
    let symbol: String
    var hue: PCHue
    var size: CGFloat
    var disc: Bool
    var centered: Bool
    public init(_ symbol: String, hue: PCHue = .neutral, size: CGFloat = 40, disc: Bool = false, centered: Bool = false) {
        self.symbol = symbol; self.hue = hue; self.size = size; self.disc = disc; self.centered = centered
    }
    public var body: some View {
        if disc || centered {
            // bare, even a small seat keeps the clay picture (under 15 pt it would fall back to the drawn glyph)
            PCSymbol(symbol, size: disc ? size * 0.42 : max(size * 0.42, 15))
                .foregroundStyle(hue.text)
                .frame(width: size, height: size)
                .background { if disc { PCSeatDisc(fill: hue.soft, size: size) } }
                .accessibilityHidden(true)
        } else {
            // the column is no wider than the picture needs, so the words stand close to it, as in a card's head;
            // `size` keeps the row's height. A 38 seat is 28 wide: a rule under a row's words starts at 16 + 28 + 12 = 56.
            PCLeadIcon(fallback: symbol, hue: hue, size: max(size * 0.54, 20))
                .frame(width: (size * 0.74).rounded(), height: size, alignment: .leading)
        }
    }
}

/// A group's head: its title, an optional quiet line, an optional door on the right.
public struct PCGroupHead: View {
    let title: String
    var line: String?
    var door: String?
    var onDoor: (() -> Void)?
    public init(_ title: String, line: String? = nil, door: String? = nil, onDoor: (() -> Void)? = nil) {
        self.title = title; self.line = line; self.door = door; self.onDoor = onDoor
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                if let line { Text(line).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true) }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)   // above it a long word would break (as `PCCardHead`)
            Spacer(minLength: 8)
            if let door, let onDoor {
                Button(action: onDoor) {
                    HStack(spacing: 3) {
                        Text(door).font(.system(.subheadline, design: .rounded).weight(.semibold))
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).accessibilityHidden(true)
                    }
                    .foregroundStyle(PC.actionText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
            }
        }
    }
}

/// A status word in a soft capsule (in range, needs you, done).
public struct PCStatusPill: View {
    let text: String
    var hue: PCHue
    public init(_ text: String, hue: PCHue = .recovery) { self.text = text; self.hue = hue }
    public var body: some View {
        Text(text).font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(hue.text)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(hue.soft))
            .lineLimit(1)
    }
}

/// A row of a shelf: a glyph seat, a title with a quiet line, a trailing value, and the chevron when it opens.
public struct PCShelfRow<Trailing: View>: View {
    let symbol: String?
    var hue: PCHue
    let title: String
    var line: String?
    var opens: Bool
    @ViewBuilder var trailing: Trailing
    public init(symbol: String? = nil, hue: PCHue = .neutral, title: String, line: String? = nil, opens: Bool = false,
                @ViewBuilder trailing: () -> Trailing) {
        self.symbol = symbol; self.hue = hue; self.title = title; self.line = line; self.opens = opens
        self.trailing = trailing()
    }
    public var body: some View {
        HStack(spacing: 12) {
            if let symbol { PCGlyphSeat(symbol, hue: hue, size: 38) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if let line {
                    Text(line).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing
            if opens {
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

public extension PCShelfRow where Trailing == EmptyView {
    init(symbol: String? = nil, hue: PCHue = .neutral, title: String, line: String? = nil, opens: Bool = false) {
        self.init(symbol: symbol, hue: hue, title: title, line: line, opens: opens) { EmptyView() }
    }
}

/// Atlas speaking outside the chat: a cool-to-warm ribbon with the Atlas mark. One per group at most.
public struct PCAtlasNote: View {
    let title: String?
    let text: String
    /// A quiet stamp beside the name („ma 07:42").
    var stamp: String?
    var door: String?
    /// When set, the door is drawn as this icon (the door text becomes its spoken label) — the text-diet pages.
    var doorSymbol: String?
    @Environment(\.accessibilityReduceTransparency) private var solid
    var onOpen: (() -> Void)?
    public init(title: String? = nil, text: String, stamp: String? = nil, door: String? = nil, doorSymbol: String? = nil,
                onOpen: (() -> Void)? = nil) {
        self.title = title; self.text = text; self.stamp = stamp; self.door = door; self.doorSymbol = doorSymbol; self.onOpen = onOpen
    }
    public var body: some View {
        let body = HStack(alignment: .top, spacing: 12) {
            PCAtlasMark(size: 34)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("ATLAS").font(PCFont.display(11, .semibold, relativeTo: .caption2)).tracking(2.4).foregroundStyle(PC.actionText)
                    if let stamp { Text(stamp).font(.system(.caption2, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3) }
                }
                if let title {
                    Text(title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(2)
                if let door, onOpen != nil, let doorSymbol {
                    PCSymbol(doorSymbol).font(.subheadline.weight(.semibold)).foregroundStyle(PC.actionText)
                        .frame(minWidth: 38, minHeight: 38, alignment: .leading)
                        .accessibilityLabel(door)
                } else if let door, onOpen != nil {
                    HStack(spacing: 3) {
                        Text(door).font(.system(.subheadline, design: .rounded).weight(.semibold))
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).accessibilityHidden(true)
                    }
                    .foregroundStyle(PC.actionText).padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pcCard(padding: 16) {
            let shape = RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)
            shape.fill(LinearGradient(colors: [PC.coolSoft, solid ? PC.tile.opacity(0.7) : PCGlass.pane, PC.warmSoft],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                .background(shape.fill(solid ? PC.tile : PCGlass.paneLow))
                .overlay(shape.strokeBorder(PC.rim, lineWidth: 1))
        }
        if let onOpen {
            Button(action: onOpen) { body }.buttonStyle(PCPress())
        } else {
            body.accessibilityElement(children: .combine)
        }
    }
}

/// The Atlas mark: five bands in the areas' colours, each one's round head lying on the next one's tail, with an open
/// centre. The app icon is the same drawing (`ios/tools/genatlasicon.swift`): change the two together.
public struct PCAtlasMark: View {
    var size: CGFloat
    static let bands = PCWoven.areas
    public init(size: CGFloat = 32) { self.size = size }
    public var body: some View {
        Canvas { ctx, canvas in Self.draw(&ctx, side: canvas.width) }
            .frame(width: size, height: size)
            .shadow(color: PC.shade(0.12), radius: size * 0.06, x: 0, y: size * 0.04)
            .accessibilityHidden(true)
    }

    /// The mark between two places of its turn, counted in bands from the top (0 ... 5): the whole mark is `0 ... 5`,
    /// `0 ... 2.5` is the first two bands and half of the third. `PCWriting` draws it growing and leaving.
    static func draw(_ ctx: inout GraphicsContext, side s: CGFloat, from tail: Double = 0, to lead: Double = 5) {
        let c = CGPoint(x: s / 2, y: s / 2), w = s * 0.24, r = (s - w) / 2
        var ring = Path(ellipseIn: CGRect(x: 0, y: 0, width: s, height: s))
        ring.addEllipse(in: CGRect(x: w, y: w, width: s - 2 * w, height: s - 2 * w))
        ctx.clip(to: ring, style: FillStyle(eoFill: true))
        // from the last to the first; then the front half of the last again, so the overlap runs all the way round
        for (i, half) in [(4, 0.0), (3, 0.0), (2, 0.0), (1, 0.0), (0, 0.0), (4, 0.5)] {
            let from = max(half, tail - Double(i)), to = min(1, lead - Double(i))
            guard to > from else { continue }
            let start = Double(i) * 72 - 90, end = (start + 72 * to) * .pi / 180
            let head = Path(ellipseIn: CGRect(x: c.x + cos(end) * r - w / 2, y: c.y + sin(end) * r - w / 2, width: w, height: w))
            var arc = Path()
            arc.addArc(center: c, radius: r, startAngle: .degrees(start + 72 * from), endAngle: .degrees(start + 72 * to), clockwise: false)
            ctx.drawLayer { layer in
                layer.addFilter(.shadow(color: PC.shade(0.24), radius: s * 0.03))
                layer.fill(head, with: .color(bands[i]))
            }
            ctx.stroke(arc, with: .color(bands[i]), style: StrokeStyle(lineWidth: w, lineCap: .butt))
            ctx.fill(head, with: .color(bands[i]))
        }
    }
}

/// A loading bone on the porcelain. One that stands for a card (no fixed width, a card's corners) runs the full width
/// as the card will (`PCWide`).
public struct PCBone: View {
    var width: CGFloat?
    var height: CGFloat
    var radius: CGFloat
    @State private var lit = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(width: CGFloat? = nil, height: CGFloat = 14, radius: CGFloat = 7) {
        self.width = width; self.height = height; self.radius = radius
    }
    public var body: some View {
        if width == nil, radius >= PC.wellRadius { bone.pcWide() } else { bone }
    }

    private var bone: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(PC.well)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil)
            .opacity(lit ? 0.55 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { lit = true }
            }
            .accessibilityHidden(true)
    }
}
