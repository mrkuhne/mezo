import SwiftUI

// Surfaces: glass for what you read, porcelain for what you do, open ground for the hero.

public enum PRSurfaceKind: Sendable, Equatable {
    /// Frosted and tinted with the page's tone — the default home of information.
    case glass
    /// The same glass with less tint: a quieter second level (rows inside a section, chips).
    case thin
    /// Light glass: the same frost with a milky veil — the one lifted tile that carries the screen's action. Ink stays light.
    case porcelain
    /// A lighter pane on the frosted ground of a not-yet-redesigned page.
    case pane
}

/// A rounded tile outline with an optional bite out of the top trailing corner, where the round „open" button sits.
/// The bite is the look's signature: a tile that opens says so with its shape.
public struct PRTileShape: InsettableShape {
    public var radius: CGFloat
    /// The side of the bite (0 = a plain rounded rectangle).
    public var notch: CGFloat
    var inset: CGFloat = 0
    public init(radius: CGFloat = PR.radius, notch: CGFloat = 0) { self.radius = radius; self.notch = notch }

    public func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let rad = min(radius - inset, min(r.width, r.height) / 2)
        guard notch > 0, r.width > notch * 2, r.height > notch * 1.6 else {
            return RoundedRectangle(cornerRadius: max(rad, 0), style: .continuous).path(in: r)
        }
        let n = notch - inset
        let fillet = min(rad * 0.55, 18)
        let inner = min(n * 0.62, 30)
        var p = Path()
        p.move(to: CGPoint(x: r.minX + rad, y: r.minY))
        p.addArc(tangent1End: CGPoint(x: r.maxX - n, y: r.minY), tangent2End: CGPoint(x: r.maxX - n, y: r.minY + n), radius: fillet)
        p.addArc(tangent1End: CGPoint(x: r.maxX - n, y: r.minY + n), tangent2End: CGPoint(x: r.maxX, y: r.minY + n), radius: inner)
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY + n), tangent2End: CGPoint(x: r.maxX, y: r.maxY), radius: fillet)
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: rad)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: rad)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY), radius: rad)
        p.closeSubpath()
        return p
    }
    public func inset(by amount: CGFloat) -> PRTileShape { var s = self; s.inset += amount; return s }
}

/// The paint of a tile, without content.
public struct PRSurface: View {
    let kind: PRSurfaceKind
    let shape: PRTileShape
    @Environment(\.prTone) private var tone
    @Environment(\.prDay) private var day
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var solid
    public init(_ kind: PRSurfaceKind = .glass, shape: PRTileShape = PRTileShape()) { self.kind = kind; self.shape = shape }

    public var body: some View {
        switch kind {
        case .porcelain:
            // light glass: the frost, a deepened tone tint (keeps white text readable), a milky white veil and a brighter rim
            let base = day ? tone.day : tone.night
            ZStack {
                if solid {
                    base.overlay(Color.white.opacity(0.08))   // Reduce Transparency: a solid, dark-ish tinted fill — never white
                } else {
                    PRFrost(tone)
                    base.opacity(day ? 0.90 : 0.66)
                    if day { Color.black.opacity(PR.liftShadeDay) }
                    Color.white.opacity(day ? PR.liftVeilDay : PR.liftVeilNight)
                    LinearGradient(colors: [.white.opacity(day ? 0.15 : 0.14), .clear], startPoint: .topLeading, endPoint: .center)
                    PRRainLayer(porcelain: false)
                }
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [.white.opacity(contrast == .increased ? 0.85 : 0.62), .white.opacity(contrast == .increased ? 0.5 : 0.16)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            }
            .shadow(color: .black.opacity(day ? 0.12 : 0.26), radius: 14, y: 8)
        case .glass, .thin, .pane:
            let tint = (day ? tone.day : tone.night).opacity(kind == .glass ? (day ? 0.66 : 0.62) : kind == .thin ? (day ? 0.42 : 0.40) : (day ? 0.34 : 0.30))
            PRFrost(tone)
                .overlay(tint)
                .overlay(Color.white.opacity(kind == .pane ? 0.07 : 0))
                // the sheen: light falls from the top leading corner
                .overlay(LinearGradient(colors: [.white.opacity(day ? 0.16 : 0.08), .clear], startPoint: .topLeading, endPoint: .center))
                .overlay(PRRainLayer(porcelain: false))
                .clipShape(shape)
                .overlay {
                    shape.strokeBorder(LinearGradient(colors: [.white.opacity(contrast == .increased ? 0.7 : 0.42), .white.opacity(contrast == .increased ? 0.4 : 0.08)],
                                                      startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                }
        }
    }
}

/// A tile: a surface with padded content. Give it `onOpen` and it grows the corner bite with the round arrow.
public struct PRTile<Content: View>: View {
    let kind: PRSurfaceKind
    var radius: CGFloat
    var padding: CGFloat
    var openLabel: String?
    var onOpen: (() -> Void)?
    /// Fill the height the row offers (two tiles side by side end on one line).
    var stretch: Bool
    @ViewBuilder var content: Content

    public init(_ kind: PRSurfaceKind = .glass, radius: CGFloat = PR.radius, padding: CGFloat = PR.pad,
                openLabel: String? = nil, onOpen: (() -> Void)? = nil, stretch: Bool = false, @ViewBuilder content: () -> Content) {
        self.kind = kind; self.radius = radius; self.padding = padding
        self.openLabel = openLabel; self.onOpen = onOpen; self.stretch = stretch; self.content = content()
    }

    private static var notch: CGFloat { 58 }

    public var body: some View {
        let shape = PRTileShape(radius: radius, notch: onOpen == nil ? 0 : Self.notch)
        content
            .frame(maxWidth: .infinity, maxHeight: stretch ? .infinity : nil, alignment: .topLeading)
            .padding(padding)
            .environment(\.prLifted, kind == .porcelain)
            .background { PRSurface(kind, shape: shape) }
            .contentShape(shape)
            // the whole tile opens its page, not only the corner arrow (inner buttons still take their own taps)
            .onTapGesture { onOpen?() }
            .overlay(alignment: .topTrailing) {
                if let onOpen {
                    PROpenButton(label: openLabel ?? "Megnyitás", action: onOpen)
                        .frame(width: Self.notch - 8, height: Self.notch - 8)
                }
            }
    }
}

/// The round arrow that lives in a tile's corner bite.
public struct PROpenButton: View {
    let label: String
    let action: () -> Void
    @Environment(\.prTone) private var tone
    @Environment(\.prDay) private var day
    public init(label: String, action: @escaping () -> Void) { self.label = label; self.action = action }
    public var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.up.right").font(.system(size: 16, weight: .medium)).foregroundStyle(PR.ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { Circle().fill((day ? tone.day : tone.night).opacity(0.55)).overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1)) }
                .contentShape(Circle())
        }
        .buttonStyle(PRPressStyle())
        .accessibilityLabel(label)
    }
}

/// The look's press: a quick, small sink — every tappable thing answers the finger at once.
public struct PRPressStyle: ButtonStyle {
    var scale: CGFloat
    public init(scale: CGFloat = 0.96) { self.scale = scale }
    public func makeBody(configuration: Configuration) -> some View {
        PRPressBody(configuration: configuration, scale: scale)
    }
}

private struct PRPressBody: View {
    let configuration: ButtonStyleConfiguration
    let scale: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduce ? scale : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(PRMotion.micro, value: configuration.isPressed)
    }
}

// ── buttons, chips ───────────────────────────────────────────────────────────────────────────────────────────

public enum PRButtonKind: Sendable { case primary, secondary, quiet }

/// The pill. Primary is the brightest thing on its ground: porcelain on glass, teal on porcelain.
public struct PRPill: View {
    let title: String
    var icon: String?
    var kind: PRButtonKind
    var wide: Bool
    let action: () -> Void
    @Environment(\.prOnPorcelain) private var porcelain
    @Environment(\.prLifted) private var lifted
    @Environment(\.prDay) private var day

    public init(_ title: String, icon: String? = nil, kind: PRButtonKind = .primary, wide: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.icon = icon; self.kind = kind; self.wide = wide; self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 15, weight: .semibold)) }
                Text(title).font(.pr(16, .medium, relativeTo: .body)).lineLimit(1).minimumScaleFactor(0.85)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 20)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: 48)
            .background { Capsule().fill(fill).overlay(Capsule().strokeBorder(stroke, lineWidth: 1)) }
            .contentShape(Capsule())
        }
        .buttonStyle(PRPressStyle())
    }

    private var ink: Color {
        switch kind {
        case .primary: (porcelain || lifted) ? .white : PR.onPorcelain
        case .secondary, .quiet: porcelain ? PR.onPorcelain : PR.ink
        }
    }
    private var fill: Color {
        switch kind {
        case .primary: (porcelain || lifted) ? PR.teal : PR.porcelain(day: day)
        case .secondary: porcelain ? PR.onPorcelain.opacity(0.07) : .white.opacity(0.16)
        case .quiet: .clear
        }
    }
    private var stroke: Color {
        switch kind {
        case .primary: .clear
        case .secondary: porcelain ? PR.porcelainLine : .white.opacity(0.30)
        case .quiet: .clear
        }
    }
}

/// A small choice chip (filters, units, inner tabs).
public struct PRChip: View {
    let title: String
    var icon: String?
    var selected: Bool
    let action: () -> Void
    @Environment(\.prOnPorcelain) private var porcelain
    public init(_ title: String, icon: String? = nil, selected: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.icon = icon; self.selected = selected; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 12, weight: .semibold)) }
                Text(title).font(.pr(14, .medium, relativeTo: .subheadline)).lineLimit(1)
            }
            .foregroundStyle(selected ? PR.onPorcelain : (porcelain ? PR.onPorcelain2 : PR.ink))
            .padding(.horizontal, 14).frame(minHeight: 36)
            .background {
                Capsule().fill(selected ? Color.white : (porcelain ? PR.onPorcelain.opacity(0.06) : .white.opacity(0.14)))
                    .overlay(Capsule().strokeBorder(porcelain ? PR.porcelainLine : .white.opacity(selected ? 0 : 0.24), lineWidth: 1))
            }
            .frame(minHeight: PR.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(PRPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A round icon button on glass (header controls, steppers).
public struct PRRoundButton: View {
    let icon: String
    let label: String
    var size: CGFloat
    let action: () -> Void
    @Environment(\.prOnPorcelain) private var porcelain
    public init(_ icon: String, label: String, size: CGFloat = PR.touch, action: @escaping () -> Void) {
        self.icon = icon; self.label = label; self.size = size; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: size * 0.38, weight: .medium))
                .foregroundStyle(porcelain ? PR.onPorcelain : PR.ink)
                .frame(width: size, height: size)
                .background { Circle().fill(porcelain ? PR.onPorcelain.opacity(0.07) : .white.opacity(0.16)).overlay(Circle().strokeBorder(porcelain ? PR.porcelainLine : .white.opacity(0.28), lineWidth: 1)) }
                // a small disc still answers a full 44-point finger
                .frame(width: max(size, PR.touch), height: max(size, PR.touch))
                .contentShape(Rectangle())
        }
        .buttonStyle(PRPressStyle(scale: 0.92))
        .accessibilityLabel(label)
    }
}

// ── small text pieces ────────────────────────────────────────────────────────────────────────────────────────

/// „88 SCR": a thin number with its unit set small beside it.
public struct PRValue: View {
    let value: String
    var unit: String?
    var font: Font
    public init(_ value: String, unit: String? = nil, font: Font = .prNumber) { self.value = value; self.unit = unit; self.font = font }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value).font(font).monospacedDigit().contentTransition(.numericText()).prInk(1)
            if let unit { Text(unit.uppercased()).font(.pr(13, .medium, relativeTo: .caption)).tracking(0.6).prInk(3) }
        }
        .lineLimit(1).minimumScaleFactor(0.6)
        .accessibilityElement(children: .combine)
    }
}

/// A tile's quiet title line.
public struct PRTileTitle: View {
    let title: String
    var trailing: String?
    public init(_ title: String, trailing: String? = nil) { self.title = title; self.trailing = trailing }
    public var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.prHeadline).prInk(1).lineLimit(2)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(.prLabel).prInk(3).lineLimit(1) }
        }
        .accessibilityAddTraits(.isHeader)
    }
}

/// A section's open heading, set straight on the backdrop.
public struct PRSectionTitle: View {
    let title: String
    var note: String?
    public init(_ title: String, note: String? = nil) { self.title = title; self.note = note }
    public var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.pr(22, .light, relativeTo: .title2)).foregroundStyle(PR.ink)
            Spacer(minLength: 8)
            if let note { Text(note).font(.prLabel).foregroundStyle(PR.ink2) }
        }
        .padding(.horizontal, 14).padding(.top, 18).padding(.bottom, 4)
        .shadow(color: .black.opacity(0.25), radius: 6, y: 1)
        .accessibilityAddTraits(.isHeader)
    }
}
