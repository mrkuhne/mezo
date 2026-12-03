import SwiftUI

public extension View {
    /// The Napkelte card: white 7 % glass, continuous corners, a 1 pt top-light stroke. No coloured glow (spec §4.3).
    /// A room may paint it opaque instead (`NKRoomLook.card`).
    func nkGlass(_ radius: CGFloat = 26) -> some View {
        modifier(NKGlassModifier(radius: radius))
    }
}

/// White primary pill (dark text) or a 10 % white secondary pill.
public struct NKPill: View {
    let title: String, glyph: String?, primary: Bool, wide: Bool, action: () -> Void
    public init(_ title: String, glyph: String? = nil, primary: Bool = true, wide: Bool = true, action: @escaping () -> Void) {
        self.title = title; self.glyph = glyph; self.primary = primary; self.wide = wide; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let glyph { NKGlyph(glyph, primary ? NK.ground : .white, size: 16) }
                Text(title).nkFont(16, .semibold).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(primary ? NK.ground : .white)
            .padding(.horizontal, 22)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: 52)
            .background {
                // RPG look (kor-4 main pill): cream to amber with a soft glow; the secondary stays a quiet capsule.
                if primary {
                    Capsule().fill(LinearGradient(colors: [NK.cream, NK.amber], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .background(Capsule().fill(NK.amber).blur(radius: 18).opacity(0.35).padding(6))
                } else {
                    Capsule().fill(.white.opacity(0.06)).overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 1))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
    }
}

/// Monospaced caps label ("BOOP MONDJA").
public struct NKMono: View {
    let text: String, wraps: Bool
    @Environment(\.nkRoomLook) private var look
    @Environment(\.colorSchemeContrast) private var contrast
    /// - Parameter wraps: wrap between words instead of truncating (a card head at the accessibility sizes).
    public init(_ text: String, wraps: Bool = false) { self.text = text; self.wraps = wraps }
    public var body: some View {
        Text(text).nkFont(12, .medium, design: .monospaced).tracking(1.4).foregroundStyle(look.soft(0.6, contrast))
            .lineLimit(wraps ? nil : 1).minimumScaleFactor(wraps ? 1 : 0.8)
            .fixedSize(horizontal: false, vertical: wraps)
    }
}

/// Up = better than yesterday (green), down = worse (rose). The only status colours outside orbs and skies.
public struct Trend: View {
    let up: Bool, size: CGFloat
    public init(up: Bool, size: CGFloat = 9) { self.up = up; self.size = size }
    public var body: some View {
        Path { p in
            if up { p.move(to: CGPoint(x: size / 2, y: 0)); p.addLine(to: CGPoint(x: size, y: size)); p.addLine(to: CGPoint(x: 0, y: size)) }
            else { p.move(to: .zero); p.addLine(to: CGPoint(x: size, y: 0)); p.addLine(to: CGPoint(x: size / 2, y: size)) }
            p.closeSubpath()
        }
        .fill(LinearGradient(colors: up ? [Color(hex: 0x43C59E), Color(hex: 0x167A5F)] : [Color(hex: 0xF0508C), Color(hex: 0xA8195A)],
                             startPoint: .top, endPoint: .bottom))
        .frame(width: size, height: size)
        .accessibilityLabel(up ? "jobb" : "rosszabb")
    }
}

/// A Lágy glyph tinted as one colour for the dark look. The four whose artwork relies on white inner detail would
/// flatten into a blob, so they are drawn as thin outlines on the same 64-unit grid — as are the Napkelte-only glyphs
/// `mic` (voice) and `offline` (a cloud with a slash, "nincs net"; B3, spike `RMicGlyph` / `ROfflineGlyph`).
public struct NKGlyph: View {
    static let outlined: Set<String> = ["check-ink", "clock-ink", "camera-ink", "book-sage", "mic", "offline", "e-penz", "e-level",
                                        "body-cream", "cup-cream", "cycle-ink",
                                        "evad-ink", "most-ink", "het-ink", "terv-ink", "kiserlet-ink", "napok-ink", "atnezes-ink", "ball-sun"]
    let name: String, color: Color, size: CGFloat
    public init(_ name: String, _ color: Color, size: CGFloat = 18) { self.name = name; self.color = color; self.size = size }

    public var body: some View {
        Group {
            if Self.outlined.contains(name) {
                Canvas { ctx, s in
                    let k = s.width / 64
                    func P(_ f: (inout Path) -> Void) -> Path { var p = Path(); f(&p); return p.applying(CGAffineTransform(scaleX: k, y: k)) }
                    let st = StrokeStyle(lineWidth: 5 * k, lineCap: .round, lineJoin: .round)
                    switch name {
                    case "check-ink":
                        ctx.stroke(P { $0.addEllipse(in: CGRect(x: 9, y: 9, width: 46, height: 46)) }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 21, y: 33)); $0.addLine(to: CGPoint(x: 28, y: 40)); $0.addLine(to: CGPoint(x: 43, y: 24)) }, with: .color(color), style: st)
                    case "clock-ink":
                        ctx.stroke(P { $0.addEllipse(in: CGRect(x: 9, y: 9, width: 46, height: 46)) }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 32, y: 20)); $0.addLine(to: CGPoint(x: 32, y: 32)); $0.addLine(to: CGPoint(x: 40, y: 37)) }, with: .color(color), style: st)
                    case "cycle-ink":
                        // The mezociklus (mezo-r36n9.177): a ring that turns back on itself, and three weeks climbing inside it.
                        ctx.stroke(P { $0.addArc(center: CGPoint(x: 32, y: 32), radius: 23, startAngle: .degrees(-60), endAngle: .degrees(250), clockwise: false) }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 43, y: 8)); $0.addLine(to: CGPoint(x: 44, y: 13)); $0.addLine(to: CGPoint(x: 38, y: 15)) }, with: .color(color), style: st)
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 23, y: 42)); $0.addLine(to: CGPoint(x: 23, y: 36))
                            $0.move(to: CGPoint(x: 32, y: 42)); $0.addLine(to: CGPoint(x: 32, y: 30))
                            $0.move(to: CGPoint(x: 41, y: 42)); $0.addLine(to: CGPoint(x: 41, y: 24))
                        }, with: .color(color), style: st)
                    case "body-cream":
                        // A standing figure: the head, and the shoulders narrowing to the waist and out to the hips.
                        ctx.stroke(P { $0.addEllipse(in: CGRect(x: 24, y: 6, width: 16, height: 16)) }, with: .color(color), style: st)
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 16, y: 58))
                            $0.addCurve(to: CGPoint(x: 18, y: 30), control1: CGPoint(x: 20, y: 50), control2: CGPoint(x: 20, y: 40))
                            $0.addCurve(to: CGPoint(x: 46, y: 30), control1: CGPoint(x: 22, y: 26), control2: CGPoint(x: 42, y: 26))
                            $0.addCurve(to: CGPoint(x: 48, y: 58), control1: CGPoint(x: 44, y: 40), control2: CGPoint(x: 44, y: 50))
                        }, with: .color(color), style: st)
                    case "cup-cream":
                        // A mug with its handle and two wisps of steam: the drink door (mezo-r36n9.160).
                        ctx.stroke(P { $0.addRoundedRect(in: CGRect(x: 12, y: 24, width: 30, height: 30), cornerSize: CGSize(width: 7, height: 7)) }, with: .color(color), style: st)
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 42, y: 30))
                            $0.addCurve(to: CGPoint(x: 42, y: 46), control1: CGPoint(x: 56, y: 30), control2: CGPoint(x: 56, y: 46))
                        }, with: .color(color), style: st)
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 22, y: 16)); $0.addCurve(to: CGPoint(x: 22, y: 6), control1: CGPoint(x: 18, y: 13), control2: CGPoint(x: 26, y: 9))
                            $0.move(to: CGPoint(x: 32, y: 16)); $0.addCurve(to: CGPoint(x: 32, y: 6), control1: CGPoint(x: 28, y: 13), control2: CGPoint(x: 36, y: 9))
                        }, with: .color(color), style: st)
                    case "ball-sun":
                        // A volleyball (the Sport area, `mezo-r36n9.203`): the ball and its three panel seams.
                        ctx.stroke(P { $0.addEllipse(in: CGRect(x: 8, y: 8, width: 48, height: 48)) }, with: .color(color), style: st)
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 32, y: 32)); $0.addCurve(to: CGPoint(x: 20, y: 11), control1: CGPoint(x: 32, y: 22), control2: CGPoint(x: 27, y: 14))
                            $0.move(to: CGPoint(x: 32, y: 32)); $0.addCurve(to: CGPoint(x: 55, y: 38), control1: CGPoint(x: 41, y: 37), control2: CGPoint(x: 49, y: 40))
                            $0.move(to: CGPoint(x: 32, y: 32)); $0.addCurve(to: CGPoint(x: 18, y: 52), control1: CGPoint(x: 24, y: 37), control2: CGPoint(x: 19, y: 44))
                        }, with: .color(color), style: st)
                    case "camera-ink":
                        ctx.stroke(P { $0.addRoundedRect(in: CGRect(x: 8, y: 18, width: 48, height: 34), cornerSize: CGSize(width: 10, height: 10)) }, with: .color(color), style: st)
                        ctx.stroke(P { $0.addEllipse(in: CGRect(x: 23, y: 26, width: 18, height: 18)) }, with: .color(color), style: st)
                        ctx.fill(P { $0.addRoundedRect(in: CGRect(x: 23, y: 11, width: 18, height: 8), cornerSize: CGSize(width: 4, height: 4)) }, with: .color(color))
                    case "mic":
                        ctx.stroke(P { $0.addRoundedRect(in: CGRect(x: 23, y: 8, width: 18, height: 32), cornerSize: CGSize(width: 9, height: 9)) }, with: .color(color), style: st)
                        ctx.stroke(P { $0.addArc(center: CGPoint(x: 32, y: 30), radius: 16, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false) }, with: .color(color), style: st)
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 32, y: 46)); $0.addLine(to: CGPoint(x: 32, y: 56))
                            $0.move(to: CGPoint(x: 24, y: 56)); $0.addLine(to: CGPoint(x: 40, y: 56))
                        }, with: .color(color), style: st)
                    case "e-penz":
                        // Pénz's own mark (the Élet spike's): a coin with the forint's F and its two bars.
                        ctx.stroke(P { $0.addEllipse(in: CGRect(x: 8, y: 8, width: 48, height: 48)) }, with: .color(color), style: st)
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 36, y: 18)); $0.addLine(to: CGPoint(x: 26, y: 18)); $0.addLine(to: CGPoint(x: 26, y: 46))
                            $0.move(to: CGPoint(x: 19, y: 29)); $0.addLine(to: CGPoint(x: 39, y: 29))
                            $0.move(to: CGPoint(x: 19, y: 38)); $0.addLine(to: CGPoint(x: 39, y: 38))
                        }, with: .color(color), style: st)
                    case "e-level":
                        // Levél's own mark (the spike's): an envelope whose flap is a soft wave, the morning sun
                        // rising over its top edge.
                        ctx.stroke(P { $0.addRoundedRect(in: CGRect(x: 7, y: 24, width: 50, height: 32), cornerSize: CGSize(width: 8, height: 8)) },
                                   with: .color(color), style: st)
                        ctx.stroke(P { p in
                            p.move(to: CGPoint(x: 11, y: 30))
                            p.addCurve(to: CGPoint(x: 32, y: 43), control1: CGPoint(x: 19, y: 33), control2: CGPoint(x: 25, y: 43))
                            p.addCurve(to: CGPoint(x: 53, y: 30), control1: CGPoint(x: 39, y: 43), control2: CGPoint(x: 45, y: 33))
                        }, with: .color(color), style: st)
                        ctx.stroke(P { $0.addArc(center: CGPoint(x: 45, y: 19), radius: 6, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false) },
                                   with: .color(color), style: st)
                    case "evad-ink":
                        // Évad's own mark (spike 2026-11-27): the evening sun half under the horizon, held between two
                        // brackets — a stretch of weeks with a beginning and an end.
                        ctx.stroke(P { $0.addArc(center: CGPoint(x: 32, y: 40), radius: 12, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false) }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 14, y: 40)); $0.addLine(to: CGPoint(x: 50, y: 40)) }, with: .color(color), style: st)
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 13, y: 14)); $0.addLine(to: CGPoint(x: 7, y: 14)); $0.addLine(to: CGPoint(x: 7, y: 52)); $0.addLine(to: CGPoint(x: 13, y: 52))
                            $0.move(to: CGPoint(x: 51, y: 14)); $0.addLine(to: CGPoint(x: 57, y: 14)); $0.addLine(to: CGPoint(x: 57, y: 52)); $0.addLine(to: CGPoint(x: 51, y: 52))
                        }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 32, y: 14)); $0.addLine(to: CGPoint(x: 32, y: 20)) }, with: .color(color), style: st)
                    case "most-ink":
                        // Most (the mid-week glance): an orb filled to a wave, with a needle-dot at its rim — "where I stand".
                        ctx.stroke(P { $0.addEllipse(in: CGRect(x: 9, y: 9, width: 46, height: 46)) }, with: .color(color), style: st)
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 13, y: 36))
                            $0.addCurve(to: CGPoint(x: 32, y: 36), control1: CGPoint(x: 19, y: 30), control2: CGPoint(x: 26, y: 30))
                            $0.addCurve(to: CGPoint(x: 51, y: 36), control1: CGPoint(x: 38, y: 42), control2: CGPoint(x: 45, y: 42))
                        }, with: .color(color), style: st)
                        ctx.fill(P { $0.addEllipse(in: CGRect(x: 28, y: 16, width: 8, height: 8)) }, with: .color(color))
                    case "het-ink":
                        // Hét (the week behind and ahead): seven days rising on a soft arc, the last one ringed.
                        for (i, y) in [44.0, 38, 33, 30, 33, 38].enumerated() {
                            ctx.fill(P { $0.addEllipse(in: CGRect(x: 5 + Double(i) * 8.4, y: y - 3, width: 6, height: 6)) }, with: .color(color))
                        }
                        ctx.stroke(P { $0.addEllipse(in: CGRect(x: 51, y: 38, width: 10, height: 10)) }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 6, y: 56)); $0.addLine(to: CGPoint(x: 58, y: 56)) }, with: .color(color), style: st)
                    case "terv-ink":
                        // Terv (the big plan): a path winding up to a flag on a summit.
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 8, y: 56))
                            $0.addCurve(to: CGPoint(x: 30, y: 40), control1: CGPoint(x: 26, y: 56), control2: CGPoint(x: 12, y: 42))
                            $0.addCurve(to: CGPoint(x: 44, y: 24), control1: CGPoint(x: 46, y: 38), control2: CGPoint(x: 34, y: 26))
                        }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 44, y: 24)); $0.addLine(to: CGPoint(x: 44, y: 6)) }, with: .color(color), style: st)
                        ctx.fill(P { $0.move(to: CGPoint(x: 44, y: 6)); $0.addLine(to: CGPoint(x: 58, y: 11)); $0.addLine(to: CGPoint(x: 44, y: 16)); $0.closeSubpath() }, with: .color(color))
                    case "kiserlet-ink":
                        // Kísérlet: a flask with a bubble rising out of its liquid.
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 25, y: 8)); $0.addLine(to: CGPoint(x: 39, y: 8))
                            $0.move(to: CGPoint(x: 27, y: 8)); $0.addLine(to: CGPoint(x: 27, y: 26)); $0.addLine(to: CGPoint(x: 12, y: 52))
                            $0.addQuadCurve(to: CGPoint(x: 16, y: 57), control: CGPoint(x: 11, y: 57))
                            $0.addLine(to: CGPoint(x: 48, y: 57)); $0.addQuadCurve(to: CGPoint(x: 52, y: 52), control: CGPoint(x: 53, y: 57))
                            $0.addLine(to: CGPoint(x: 37, y: 26)); $0.addLine(to: CGPoint(x: 37, y: 8))
                        }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 18, y: 43)); $0.addLine(to: CGPoint(x: 46, y: 43)) }, with: .color(color), style: st)
                        ctx.fill(P { $0.addEllipse(in: CGRect(x: 29, y: 31, width: 6, height: 6)) }, with: .color(color))
                    case "napok-ink":
                        // Napok (the last days): three day cards stacked, the front one with a sun-dot.
                        ctx.stroke(P { $0.move(to: CGPoint(x: 18, y: 8)); $0.addLine(to: CGPoint(x: 50, y: 8)) }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 13, y: 17)); $0.addLine(to: CGPoint(x: 53, y: 17)) }, with: .color(color), style: st)
                        ctx.stroke(P { $0.addRoundedRect(in: CGRect(x: 8, y: 26, width: 48, height: 30), cornerSize: CGSize(width: 8, height: 8)) }, with: .color(color), style: st)
                        ctx.fill(P { $0.addEllipse(in: CGRect(x: 17, y: 35, width: 10, height: 10)) }, with: .color(color))
                        ctx.stroke(P { $0.move(to: CGPoint(x: 34, y: 40)); $0.addLine(to: CGPoint(x: 46, y: 40)) }, with: .color(color), style: st)
                    case "atnezes-ink":
                        // Heti átnézés: a week-circle turning back on itself around a tick.
                        ctx.stroke(P { $0.addArc(center: CGPoint(x: 32, y: 32), radius: 23, startAngle: .degrees(-50), endAngle: .degrees(260), clockwise: false) }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 47, y: 7)); $0.addLine(to: CGPoint(x: 47, y: 15)); $0.addLine(to: CGPoint(x: 39, y: 15)) }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 22, y: 33)); $0.addLine(to: CGPoint(x: 29, y: 40)); $0.addLine(to: CGPoint(x: 43, y: 25)) }, with: .color(color), style: st)
                    case "offline":
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 18, y: 48)); $0.addLine(to: CGPoint(x: 46, y: 48))
                            $0.addArc(center: CGPoint(x: 46, y: 38), radius: 10, startAngle: .degrees(90), endAngle: .degrees(-60), clockwise: true)
                            $0.addArc(center: CGPoint(x: 32, y: 28), radius: 14, startAngle: .degrees(-20), endAngle: .degrees(-170), clockwise: true)
                            $0.addArc(center: CGPoint(x: 18, y: 38), radius: 10, startAngle: .degrees(-100), endAngle: .degrees(90), clockwise: true)
                        }, with: .color(color), style: st)
                        ctx.stroke(P { $0.move(to: CGPoint(x: 10, y: 10)); $0.addLine(to: CGPoint(x: 54, y: 56)) }, with: .color(color), style: st)
                    default:
                        ctx.stroke(P { $0.addRoundedRect(in: CGRect(x: 14, y: 10, width: 36, height: 44), cornerSize: CGSize(width: 8, height: 8)) }, with: .color(color), style: st)
                        ctx.stroke(P {
                            $0.move(to: CGPoint(x: 24, y: 24)); $0.addLine(to: CGPoint(x: 40, y: 24))
                            $0.move(to: CGPoint(x: 24, y: 32)); $0.addLine(to: CGPoint(x: 40, y: 32))
                            $0.move(to: CGPoint(x: 24, y: 40)); $0.addLine(to: CGPoint(x: 32, y: 40))
                        }, with: .color(color), style: st)
                    }
                }
            } else {
                Image("g-\(name)", bundle: .module).renderingMode(.template).resizable().scaledToFit().foregroundStyle(color)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A glass capsule that slides in from the top for 2.2 s ("Kávé · hozzáadva"), with a success haptic.
/// With an action ("Visszavonom") it stays 6 s and the action is a white text button at its end.
public struct NKToast: ViewModifier {
    @Binding var text: String?
    var action: String?
    var onAction: () -> Void = {}
    public func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let t = text {
                    HStack(spacing: 8) {
                        NKGlyph("check-ink", .white, size: 15)
                        Text(t).nkFont(14, .semibold).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                        if let action {
                            Button {
                                onAction()
                                withAnimation(.easeInOut) { text = nil }
                            } label: {
                                Text(action).nkFont(14, .bold).foregroundStyle(NK.ground)
                                    .padding(.horizontal, 12).frame(minHeight: 30)
                                    .background(Capsule().fill(.white))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.leading, 16).padding(.trailing, action == nil ? 16 : 6).frame(minHeight: 42)
                    // The glass is a background that takes no touches: glass wrapped around the content swallowed every
                    // tap on the action, so Visszavonás never fired (mezo-r36n9.184, iOS 27 simulator).
                    .background { Color.clear.glassEffect(.regular, in: .capsule).allowsHitTesting(false) }
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: t) {
                        try? await Task.sleep(for: .seconds(action == nil ? 2.2 : 6))
                        withAnimation(.easeInOut) { if text == t { text = nil } }
                    }
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: text)
            .sensoryFeedback(.success, trigger: text) { _, new in new != nil }
    }
}

public extension View {
    func nkToast(_ text: Binding<String?>) -> some View { modifier(NKToast(text: text)) }
    /// A toast with one action at its end (e.g. undo); `action == nil` behaves like the plain toast.
    func nkToast(_ text: Binding<String?>, action: String?, onAction: @escaping () -> Void) -> some View {
        modifier(NKToast(text: text, action: action, onAction: onAction))
    }
}

/// Boop speaks: a tiny still orb, "BOOP", one serif sentence with a bold phrase, an optional soft action.
public struct NKBoopCard: View {
    let pre: String, em: String, post: String, action: String?, onAction: () -> Void
    public init(pre: String, em: String, post: String, action: String? = nil, onAction: @escaping () -> Void = {}) {
        self.pre = pre; self.em = em; self.post = post; self.action = action; self.onAction = onAction
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                StillOrb(palette: Hue.forma.orb, size: 22, level: 0.85)
                NKMono("BOOP")
            }
            (Text(pre) + Text(em).bold().foregroundColor(.white) + Text(post))
                .nkFont(18, design: .serif).lineSpacing(4).foregroundStyle(.white.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
            if let action { NKPill(action, primary: false, wide: false, action: onAction) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nkGlass()
        .accessibilityElement(children: .combine)
    }
}

/// A glass input with a mono label and its problem line (rose) under it. Same typing rules as `LagyField.Kind`.
public struct NKField: View {
    let label: String
    @Binding var text: String
    let kind: LagyField.Kind, content: UITextContentType?, problem: String?
    public init(_ label: String, text: Binding<String>, kind: LagyField.Kind = .name, content: UITextContentType? = nil, problem: String? = nil) {
        self.label = label; self._text = text; self.kind = kind; self.content = content; self.problem = problem
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased()).nkFont(11, .medium, design: .monospaced).tracking(1.2).foregroundStyle(.white.opacity(0.6))
            Group {
                if kind == .password { SecureField("", text: $text) } else { TextField("", text: $text) }
            }
            .nkFont(17).foregroundStyle(.white).tint(.white)
            .keyboardType(kind == .email ? .emailAddress : (kind == .code ? .asciiCapable : .default))
            .textContentType(content)
            .textInputAutocapitalization(kind.capitalizesWords ? .words : .never)
            .autocorrectionDisabled(kind.autocorrectionDisabled)
            .padding(.horizontal, 16).frame(minHeight: 52)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.07)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(problem == nil ? .white.opacity(0.12) : Color(hex: 0xF06A9A).opacity(0.9), lineWidth: 1))
            .accessibilityLabel(label)
            if let problem {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Circle().fill(Color(hex: 0xF06A9A)).frame(width: 6, height: 6)
                    Text(problem).nkFont(13).foregroundStyle(Color(hex: 0xF7A8C4)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// A full-screen painted sky with the content floating over it (sign-in, the greeting, offline).
public struct NKSkyScreen<Content: View>: View {
    let hue: Hue, onBack: (() -> Void)?, content: Content
    public init(hue: Hue, onBack: (() -> Void)?, @ViewBuilder content: () -> Content) { self.hue = hue; self.onBack = onBack; self.content = content() }
    public var body: some View {
        ZStack(alignment: .topLeading) {
            // RPG look (kor-4 `Ground`): near black with two soft lights, the hue's and the plum.
            ZStack {
                NK.ground
                RadialGradient(colors: [hue.glow.opacity(0.34), .clear], center: .init(x: 0.95, y: 0.42), startRadius: 0, endRadius: 420)
                RadialGradient(colors: [NK.plum.opacity(0.30), .clear], center: .init(x: 0.02, y: 0.85), startRadius: 0, endRadius: 440)
            }
            .ignoresSafeArea()
            ScrollView { content.padding(.horizontal, 20).padding(.bottom, 40) }
                .scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left").nkFont(16, .semibold).foregroundStyle(.white)
                        .frame(width: 44, height: 44).glassEffect(.clear, in: .circle)
                }
                .buttonStyle(.plain).accessibilityLabel("Vissza").padding(.leading, 16).padding(.top, 4)
            }
        }
        .preferredColorScheme(.dark)
    }
}

/// A small status pill: white 10 % (plain) or rose (warn).
public struct NKTag: View {
    let text: String, warn: Bool
    public init(_ text: String, warn: Bool = false) { self.text = text; self.warn = warn }
    public var body: some View {
        Text(text).nkFont(12.5, .semibold).lineLimit(1)
            .foregroundStyle(warn ? Color(hex: 0xF7A8C4) : .white.opacity(0.85))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(warn ? Color(hex: 0xF06A9A).opacity(0.16) : .white.opacity(0.1)))
    }
}

/// A list row: glyph in a glass circle, title, status tags, optional chevron.
public struct NKRow: View {
    let glyph: String, title: String, tags: [NKTag], chevron: Bool
    public init(glyph: String, title: String, tags: [NKTag] = [], chevron: Bool = false) {
        self.glyph = glyph; self.title = title; self.tags = tags; self.chevron = chevron
    }
    public var body: some View {
        HStack(spacing: 14) {
            NKGlyph(glyph, .white, size: 18).frame(width: 44, height: 44).background(Circle().fill(.white.opacity(0.1)))
            VStack(alignment: .leading, spacing: 6) {
                Text(title).nkFont(16.5, .medium).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                if !tags.isEmpty { HStack(spacing: 6) { ForEach(tags.indices, id: \.self) { tags[$0] } } }
            }
            Spacer(minLength: 0)
            if chevron { Image(systemName: "chevron.right").nkFont(13, .semibold).foregroundStyle(.white.opacity(0.4)) }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading).nkGlass(22)
        .accessibilityElement(children: .combine)
    }
}
