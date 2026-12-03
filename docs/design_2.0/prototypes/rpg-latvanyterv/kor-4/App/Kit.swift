// Throwaway prototype kit (mezo-r36n9.247.1): pixel art for the world, crisp type and glass for the interface.
import SwiftUI
import UIKit

// MARK: - Colour and type

extension Color {
    init(_ hex: UInt32) {
        self.init(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

enum C {
    static let ground = Color(0x0A080D), amber = Color(0xFFB868), cream = Color(0xFFE6C4), ember = Color(0xD9602F)
    static let plum = Color(0x6C4A94), good = Color(0x8FD6A6), under = Color(0xF29A86), gold = Color(0xFFD56B)
    static let soft = Color.white.opacity(0.68), faint = Color.white.opacity(0.56)
}

private struct Typo: ViewModifier {
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    let size: CGFloat, weight: Font.Weight, cap: CGFloat
    func body(content: Content) -> some View {
        content.font(.system(size: size * min(unit, cap), weight: weight))
    }
}

extension View {
    /// System type that follows Dynamic Type up to `cap` times its size.
    func ty(_ size: CGFloat, _ weight: Font.Weight = .regular, cap: CGFloat = 1.7) -> some View {
        modifier(Typo(size: size, weight: weight, cap: cap))
    }
    func title(_ size: CGFloat = 34) -> some View { ty(size, .light, cap: 1.25).foregroundStyle(.white) }
}

/// Small spaced capitals over a block.
struct Cap: View {
    let text: String; var color: Color = C.faint
    init(_ text: String, _ color: Color = C.faint) { self.text = text; self.color = color }
    var body: some View {
        Text(text.uppercased()).ty(11.5, .medium, cap: 1.5).tracking(1.5).foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Pixel art

/// Pixel art, blown up by a whole number first and only then fitted, so every art pixel stays a clean square.
struct Pixel: View {
    let name: String
    init(_ name: String) { self.name = name }
    @MainActor private static var cache: [String: UIImage] = [:]
    @MainActor static func image(_ name: String) -> UIImage? {
        if let hit = cache[name] { return hit }
        guard let path = Bundle.main.path(forResource: name, ofType: "png"), let src = UIImage(contentsOfFile: path),
              let cg = src.cgImage else { return nil }
        let k = cg.width > 120 ? 6 : 8
        let size = CGSize(width: cg.width * k, height: cg.height * k)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let out = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            ctx.cgContext.interpolationQuality = .none
            src.draw(in: CGRect(origin: .zero, size: size))
        }
        cache[name] = out
        return out
    }
    var body: some View {
        if let ui = Self.image(name) { Image(uiImage: ui).resizable().interpolation(.high) }
    }
}

/// A character's portrait on its own soft light.
struct Portrait: View {
    let who: Who; var size: CGFloat = 64
    var body: some View {
        ZStack(alignment: .bottom) {
            Circle().fill(RadialGradient(colors: [who.color.opacity(0.55), who.color.opacity(0.1)], center: .center,
                                         startRadius: 0, endRadius: size * 0.6))
            Pixel(who.portrait).aspectRatio(who.id == .boop ? 1 : 80 / 88, contentMode: .fit)
                .frame(width: size * (who.id == .boop ? 0.6 : 0.82))
                .offset(y: who.id == .boop ? -size * 0.2 : size * 0.06)
        }
        .frame(width: size, height: size).clipShape(Circle())
        .overlay(Circle().strokeBorder(.white.opacity(0.2), lineWidth: 1))
        .accessibilityHidden(true)
    }
}

/// The large portrait, its shoulders melting into the dark.
struct Bust: View {
    let who: Who; let height: CGFloat
    var body: some View {
        Pixel(who.portrait).aspectRatio(contentMode: .fit).frame(height: height)
            .mask(LinearGradient(stops: [.init(color: .black, location: who.id == .boop ? 1 : 0.8), .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .shadow(color: who.color.opacity(0.8), radius: 30).accessibilityHidden(true)
    }
}

/// Boop, floating. Still when motion is reduced.
struct FloatingBoop: View {
    var size: CGFloat = 52
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var up = false
    var body: some View {
        Pixel("boop_s").frame(width: size, height: size)
            .shadow(color: C.amber.opacity(0.75), radius: 18)
            .offset(y: up ? -4 : 4)
            .onAppear {
                guard !still else { return }
                withAnimation(.easeInOut(duration: 1.7).repeatForever(autoreverses: true)) { up = true }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Own line icons (24-unit grid; M, L, C, Z, plus O = circle and R = rounded rectangle)

enum Glyph: String {
    case valley = "M 3 19 L 9 8 L 13 14 L 16 10 L 21 19 Z"
    case people = "O 9 8 3.2 M 3 20 C 3 15 6 13.5 9 13.5 C 12 13.5 15 15 15 20 M 16 5.2 C 18.6 5.6 19 9.6 16.3 10.6 M 17 13.8 C 19.8 14.5 21 16.8 21 20"
    case book = "M 5 18 L 5 6 C 5 4.8 5.8 4 7 4 L 19 4 L 19 16 L 7 16 C 5.8 16 5 16.8 5 18 C 5 19.2 5.8 20 7 20 L 19 20 M 9 8 L 15 8"
    case me = "O 12 8 4 M 4.5 21 C 4.5 16 8 14.5 12 14.5 C 16 14.5 19.5 16 19.5 21"
    case plus = "M 12 5 L 12 19 M 5 12 L 19 12"
    case minus = "M 5 12 L 19 12"
    case close = "M 6 6 L 18 18 M 18 6 L 6 18"
    case tune = "M 4 8 L 10 8 M 15 8 L 20 8 O 12.5 8 2.5 M 4 16 L 7 16 M 12 16 L 20 16 O 9.5 16 2.5"
    case check = "M 5 12.5 L 10 17.5 L 19 7"
    case dots = "O 6 12 0.9 O 12 12 0.9 O 18 12 0.9"
    case chat = "M 6 5 L 18 5 C 20 5 21 6 21 8 L 21 14 C 21 16 20 17 18 17 L 11 17 L 6 21 L 6 17 C 4 17 3 16 3 14 L 3 8 C 3 6 4 5 6 5 Z"
    case moon = "M 20 14.5 C 18.4 15.4 16.4 15.6 14.5 15 C 10.4 13.8 8 10 8.8 6 C 9 5 9.4 4.2 10 3.5 C 6 4.3 3.2 8 3.6 12.5 C 4 17.5 8.5 21 13.2 20.4 C 16.2 20 18.9 17.8 20 14.5 Z"
    case dumbbell = "M 8 12 L 16 12 M 7 6.5 L 7 17.5 M 3.8 9.5 L 3.8 14.5 M 17 6.5 L 17 17.5 M 20.2 9.5 L 20.2 14.5"
    case bowl = "M 3 11 L 21 11 C 21 16 17.5 20 12 20 C 6.5 20 3 16 3 11 Z M 9 3 C 8 4.5 10 5.5 9 7.5 M 14 3 C 13 4.5 15 5.5 14 7.5"
    case drop = "M 12 3 C 15 7 18 10 18 14 C 18 18 15.3 20.5 12 20.5 C 8.7 20.5 6 18 6 14 C 6 10 9 7 12 3 Z"
    case leaf = "M 6 18 C 4 11 9 5 20 4 C 20 14 14 20 7.5 18 M 4.5 21 C 7 15 10 12 14 10"
    case ball = "O 12 12 8.5 M 12 3.5 C 10 8 12 13 19.5 15.8 M 11 11 C 8 11 5 12.5 4 15"
    case scale = "R 4 5 16 15 4 M 8.5 11 C 10 8.4 14 8.4 15.5 11 M 12 11 L 13.5 9"
    case spark = "M 12 3 L 13.8 10.2 L 21 12 L 13.8 13.8 L 12 21 L 10.2 13.8 L 3 12 L 10.2 10.2 Z"
    case coin = "O 12 12 8.5 O 12 12 4.5"
    case bell = "M 6 17 L 6 11 C 6 7 8.5 4.5 12 4.5 C 15.5 4.5 18 7 18 11 L 18 17 M 4 17 L 20 17 M 10.5 20 L 13.5 20"
    case camera = "R 3 7 18 13 4 O 12 13.5 3.5 M 8.5 7 L 10 4.5 L 14 4.5 L 15.5 7"
    case pen = "M 4 20 L 5 15.5 L 15.5 5 L 19 8.5 L 8.5 19 Z M 13 7.5 L 16.5 11"
    case code = "M 4 6 L 4 18 M 7.2 6 L 7.2 18 M 10.4 6 L 10.4 18 M 13.6 6 L 13.6 18 M 16.8 6 L 16.8 18 M 20 6 L 20 18"
    case cup = "M 5 8 L 17 8 L 16 18 C 15.8 19.3 15 20 14 20 L 8 20 C 7 20 6.2 19.3 6 18 Z M 17 10 C 20.5 10 20.5 15 16.6 15"
    case pantry = "R 5 3.5 14 17 3 M 5 12 L 19 12 M 11 8 L 13 8 M 11 16 L 13 16"
    case swap = "M 5 11 C 5 8 7 6.5 10 6.5 L 19 6.5 M 16 3.5 L 19 6.5 L 16 9.5 M 19 13 C 19 16 17 17.5 14 17.5 L 5 17.5 M 8 14.5 L 5 17.5 L 8 20.5"
    case medal = "O 12 15 5.5 M 9 10 L 6 3 L 11 3 L 13 9.5 M 15 10 L 18 3 L 14 3"
    case bolt = "M 13 3 L 6 13.5 L 11.5 13.5 L 10.5 21 L 18 10 L 12.5 10 Z"
    case clock = "O 12 12 8.5 M 12 7 L 12 12 L 15.5 14"
    case skip = "M 6 5.5 L 14 12 L 6 18.5 Z M 18 5.5 L 18 18.5"
    case flag = "M 6 21 L 6 4 L 18 5.5 L 15 9 L 18 12.5 L 6 13"
    case chart = "M 4 20 L 20 20 M 5 15.5 L 10 10.5 L 13.5 13.5 L 19 6"
    case heart = "M 12 20 C 5 15 3.5 11.5 4 8.5 C 4.6 5 9.5 4 12 8 C 14.5 4 19.4 5 20 8.5 C 20.5 11.5 19 15 12 20 Z"
    case scope = "O 10.5 10.5 6 M 15 15 L 20.5 20.5"
}

struct GlyphShape: Shape {
    let glyph: Glyph
    func path(in rect: CGRect) -> Path {
        let k = min(rect.width, rect.height) / 24
        var p = Path(), t = glyph.rawValue.split(separator: " ").map(String.init)[...]
        func n() -> CGFloat { CGFloat(Double(t.popFirst() ?? "0") ?? 0) * k }
        func pt() -> CGPoint { let x = n(); return CGPoint(x: x, y: n()) }
        while let op = t.popFirst() {
            switch op {
            case "M": p.move(to: pt())
            case "L": p.addLine(to: pt())
            case "C": let a = pt(), b = pt(); p.addCurve(to: pt(), control1: a, control2: b)
            case "Z": p.closeSubpath()
            case "O": let c = pt(), r = n(); p.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            case "R":
                let o = pt(), s = pt(), r = n()
                p.addRoundedRect(in: CGRect(x: o.x, y: o.y, width: s.x, height: s.y), cornerSize: .init(width: r, height: r))
            default: break
            }
        }
        return p
    }
}

struct Icon: View {
    let glyph: Glyph; var size: CGFloat = 22; var color: Color = .white
    init(_ glyph: Glyph, _ size: CGFloat = 22, _ color: Color = .white) { self.glyph = glyph; self.size = size; self.color = color }
    var body: some View {
        GlyphShape(glyph: glyph)
            .stroke(color, style: .init(lineWidth: max(1.4, size / 15), lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size).accessibilityHidden(true)
    }
}

// MARK: - Surfaces

extension View {
    /// The quiet card: a thin outline on an almost empty fill.
    func card(_ radius: CGFloat = 28, pad: CGFloat = 18, tint: Color = .white) -> some View {
        padding(pad).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(LinearGradient(colors: [tint.opacity(0.085), .white.opacity(0.03)], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
    }
    /// Real glass for what floats over a scene.
    func glass(_ radius: CGFloat = 28, dark: Double = 0.42) -> some View {
        glassEffect(.regular.tint(C.ground.opacity(dark)), in: .rect(cornerRadius: radius, style: .continuous))
    }
    func pressable() -> some View { buttonStyle(Press()) }
    /// Side neighbours of a row lose focus, like the wheel's values.
    func neighbourBlur() -> some View { modifier(NeighbourBlur()) }
}

private struct NeighbourBlur: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content.scrollTransition(.interactive, axis: .horizontal) { [still] v, phase in
            v.blur(radius: phase.isIdentity ? 0 : 5)
                .opacity(phase.isIdentity ? 1 : 0.6)
                .scaleEffect(phase.isIdentity || still ? 1 : 0.95)
        }
    }
}

struct Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1).contentShape(Rectangle())
    }
}

struct RoundButton: View {
    let glyph: Glyph?; let label: String; let action: () -> Void
    var body: some View {
        Button(action: action) {
            Group {
                if let glyph { Icon(glyph, 20) } else { Image(systemName: "chevron.left").font(.system(size: 17, weight: .medium)) }
            }
            .foregroundStyle(.white).frame(width: 46, height: 46)
        }
        .buttonStyle(.plain).glassEffect(.regular.tint(C.ground.opacity(0.4)).interactive(), in: .circle)
        .accessibilityLabel(label)
    }
}

/// The one main action: a dark pill whose edge glows with the colour of the place.
struct MainPill: View {
    let label: String; var glyph: Glyph? = nil; var tint: Color = C.amber; let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let glyph { Icon(glyph, 19, C.ground) }
                Text(label).ty(17, .semibold, cap: 1.4).multilineTextAlignment(.center)
            }
            .foregroundStyle(C.ground).padding(.horizontal, 20).padding(.vertical, 12).frame(maxWidth: .infinity, minHeight: 56)
            .background(Capsule().fill(LinearGradient(colors: [C.cream, tint], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .background(Capsule().fill(tint).blur(radius: 18).opacity(0.4).padding(6))
        }
        .pressable()
    }
}

struct QuietPill: View {
    let label: String; var glyph: Glyph? = nil; let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let glyph { Icon(glyph, 18) }
                Text(label).ty(15.5, .medium, cap: 1.4).multilineTextAlignment(.center)
            }
            .foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: .infinity, minHeight: 52)
            .background(Capsule().fill(.white.opacity(0.06)))
            .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 1))
        }
        .pressable()
    }
}

/// Capsule tabs, the selected one in a lighter capsule. Scrolls sideways when the words need more room.
struct Segments: View {
    let items: [String]; @Binding var selection: Int
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(fill: true)
            ScrollView(.horizontal) { row(fill: false) }.scrollIndicators(.hidden)
        }
        .padding(5)
        .background(Capsule().fill(.ultraThinMaterial))
        .background(Capsule().fill(C.ground.opacity(0.35)))
        .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 1))
        .clipShape(Capsule())
    }
    private func row(fill: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { i in
                Button { withAnimation(still ? nil : .snappy(duration: 0.3)) { selection = i } } label: {
                    Text(items[i]).ty(14.5, i == selection ? .medium : .regular, cap: 1.5).lineLimit(1).fixedSize()
                        .foregroundStyle(i == selection ? .white : C.soft)
                        .padding(.horizontal, 12).frame(maxWidth: fill ? .infinity : nil, minHeight: 44)
                        .background { if i == selection { Capsule().fill(.white.opacity(0.18)).matchedGeometryEffect(id: "seg", in: ns) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain).accessibilityAddTraits(i == selection ? .isSelected : [])
            }
        }
    }
}

/// A chip that can be on or off.
struct Chip: View {
    let text: String; var on = false; var glyph: Glyph? = nil; let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let glyph { Icon(glyph, 16, on ? C.ground : .white) }
                Text(text).ty(14.5, .medium, cap: 1.5).lineLimit(1)
            }
            .foregroundStyle(on ? C.ground : .white).padding(.horizontal, 15).padding(.vertical, 8).frame(minHeight: 44)
            .background(Capsule().fill(on ? AnyShapeStyle(C.cream) : AnyShapeStyle(.white.opacity(0.05))))
            .overlay(Capsule().strokeBorder(.white.opacity(on ? 0 : 0.2), lineWidth: 1))
        }
        .pressable().accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Chips that wrap onto new lines.
struct Flow: Layout {
    var gap: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        return CGSize(width: w, height: place(w, subviews).1)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (s, p) in zip(subviews, place(b.width, subviews).0) {
            s.place(at: CGPoint(x: b.minX + p.x, y: b.minY + p.y), proposal: ProposedViewSize(width: min(b.width, s.sizeThatFits(.unspecified).width), height: nil))
        }
    }
    private func place(_ w: CGFloat, _ subviews: Subviews) -> ([CGPoint], CGFloat) {
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, out: [CGPoint] = []
        for s in subviews {
            let z = s.sizeThatFits(ProposedViewSize(width: w, height: nil))
            if x > 0, x + z.width > w { x = 0; y += row + gap; row = 0 }
            out.append(CGPoint(x: x, y: y)); x += z.width + gap; row = max(row, z.height)
        }
        return (out, y + row)
    }
}

// MARK: - The blurred wheel

/// Values on a vertical wheel: the one in the middle is sharp, the rest blur and dim with distance.
struct WheelFace: View, Animatable {
    var pos: Double
    let count: Int, row: CGFloat, size: CGFloat, spread: Int
    let text: (Int) -> String
    var animatableData: Double { get { pos } set { pos = newValue } }
    var body: some View {
        let mid = Int(pos.rounded())
        ZStack {
            ForEach(Array(max(0, mid - spread)...max(0, min(count - 1, mid + spread))), id: \.self) { i in
                let d = abs(Double(i) - pos)
                Text(text(i)).font(.system(size: size, weight: d < 0.5 ? .regular : .light)).monospacedDigit().lineLimit(1)
                    .minimumScaleFactor(0.5).foregroundStyle(.white)
                    .scaleEffect(1 - min(d, 3) * 0.16)
                    .blur(radius: min(d, 3) * 2.6)
                    .opacity(max(0, 1 - d * 0.36))
                    .offset(y: CGFloat(Double(i) - pos) * row * (1 - min(d, 3) * 0.05))
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// `WheelFace` you can drag; it snaps to a value, types on tap, and VoiceOver can step it.
struct BlurWheel: View {
    let label: String
    let count: Int
    @Binding var index: Int
    var row: CGFloat = 46, size: CGFloat = 42, spread = 1, height: CGFloat = 138
    var typed: ((String) -> Int?)? = nil
    var onTouch: () -> Void = {}
    let text: (Int) -> String

    @State private var pos: Double = 0
    @State private var start: Double?
    @State private var editing = false
    @State private var entry = ""
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            WheelFace(pos: pos, count: count, row: row, size: size, spread: spread, text: text).opacity(editing ? 0 : 1)
            if editing {
                TextField("", text: $entry).keyboardType(.decimalPad).focused($focused).multilineTextAlignment(.center)
                    .font(.system(size: size)).foregroundStyle(.white).tint(C.amber)
                    .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Kész") { focused = false } } }
            }
        }
        .frame(maxWidth: .infinity).frame(height: height).clipped().contentShape(Rectangle())
        .highPriorityGesture(drag)
        .onTapGesture { if typed != nil { entry = text(index); editing = true; focused = true; onTouch() } }
        .onChange(of: focused) { _, on in
            if !on, editing { if let i = typed?(entry) { index = min(max(0, i), count - 1) }; editing = false }
        }
        .onAppear { pos = Double(index) }
        .onChange(of: index) { _, new in
            guard start == nil else { return }
            withAnimation(still ? nil : .smooth(duration: 0.45)) { pos = Double(new) }
        }
        .sensoryFeedback(.selection, trigger: index)
        .accessibilityElement(children: .ignore).accessibilityLabel(label).accessibilityValue(text(index))
        .accessibilityAdjustableAction { way in
            onTouch()
            index = min(max(0, index + (way == .increment ? 1 : -1)), count - 1)
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { g in
                if start == nil { start = pos; onTouch() }
                pos = min(max(-0.4, (start ?? pos) - g.translation.height / row), Double(count - 1) + 0.4)
                index = min(max(0, Int(pos.rounded())), count - 1)
            }
            .onEnded { g in
                let from = start ?? pos
                let end = still ? pos : from - g.predictedEndTranslation.height / row
                let target = min(max(0, Int(end.rounded())), count - 1)
                withAnimation(still ? nil : .smooth(duration: 0.6)) { pos = Double(target) }
                index = target
                start = nil
            }
    }
}

// MARK: - Pages

/// `-atEnd YES` starts every page at its bottom, to check what a first screenshot cannot show.
let atEnd = UserDefaults.standard.bool(forKey: "atEnd")

/// Near black with two soft lights in the colours of the place.
struct Ground: View {
    let glow: [Color]
    var body: some View {
        ZStack {
            C.ground
            RadialGradient(colors: [glow[0].opacity(0.34), .clear], center: .init(x: 0.95, y: 0.42), startRadius: 0, endRadius: 420)
            RadialGradient(colors: [glow[1].opacity(0.30), .clear], center: .init(x: 0.02, y: 0.85), startRadius: 0, endRadius: 440)
        }
        .ignoresSafeArea()
    }
}

/// The meeting of the two styles: a pixel scene as the page head that melts into the dark page and loses focus as
/// the page scrolls over it.
struct ScenePage<Head: View, Content: View>: View {
    let scene: String
    var lift: CGFloat = 0          // art pixels cut off the top
    var head: CGFloat = 340        // where the page's own content starts, from the top of the screen
    var depth: CGFloat = 470       // where the scene has fully faded
    var pinned = false             // the overlay is glued to the scene, so both move together
    var solid: CGFloat = 0.62      // how much of it stays at full strength
    var glow: [Color] = [C.ember, C.plum]
    var title: String
    var root = false
    var bottom: CGFloat = 120
    var living: ((_ scroll: CGFloat) -> AnyView)? = nil   // a moving scene instead of the picture
    @ViewBuilder let overlay: (_ scale: CGFloat) -> Head
    @ViewBuilder let content: () -> Content
    @State private var y: CGFloat = 0
    @Environment(Nav.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing
            let scale = w / 220
            ZStack(alignment: .top) {
                Ground(glow: glow)
                picture(w, scale)
                    .frame(width: w, height: depth, alignment: .top).clipped()
                    .blur(radius: pinned ? min(10, max(0, y - 160) / 30) : min(16, max(0, y) / 16))
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: solid),
                                                 .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    .offset(y: still || pinned ? -y : -max(0, y) * 0.4)
                    .opacity(living != nil || LivingID(rawValue: String(scene.dropFirst(2))) != nil ? 1 - min(1, max(0, y) / head) : 1 - min(0.75, max(0, y) / 520))
                    .accessibilityHidden(true).allowsHitTesting(false)
                ScrollView {
                    VStack(spacing: 0) {
                        Color.clear.frame(height: head).overlay(alignment: .topLeading) { overlay(scale) }
                        content().padding(.horizontal, 18).padding(.bottom, bottom)
                    }
                }
                .scrollIndicators(.hidden).ignoresSafeArea().defaultScrollAnchor(atEnd ? .bottom : .top)
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, v in y = v }
                topBar(geo.safeAreaInsets.top)
            }
            .ignoresSafeArea()
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder private func picture(_ w: CGFloat, _ scale: CGFloat) -> some View {
        if let living { living(y) } else if let id = LivingID(rawValue: String(scene.dropFirst(2))) {
            LivingScene(state: nav.world, id: id, top: 5, scroll: y, hidden: y > head)
        } else {
            Pixel(scene).scaledToFill().frame(width: w).fixedSize(horizontal: false, vertical: true).offset(y: -lift * scale)
        }
    }

    /// Back, and the page's name once its own title has scrolled away, over a band that blurs what passes under it.
    private func topBar(_ inset: CGFloat) -> some View {
        let shown = min(1, max(0, (y - head + 130) / 50))
        return ZStack(alignment: .top) {
            Rectangle().fill(.ultraThinMaterial)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.55), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                .frame(height: inset + 76).opacity(shown).allowsHitTesting(false)
            HStack {
                if root { Color.clear.frame(width: 46, height: 46) } else { RoundButton(glyph: nil, label: "Vissza") { nav.back() } }
                Text(title).ty(17, .medium, cap: 1.3).foregroundStyle(.white).opacity(shown).lineLimit(1)
                    .frame(maxWidth: .infinity).accessibilityHidden(true)
                Color.clear.frame(width: 46, height: 46)
            }
            .padding(.horizontal, 16).padding(.top, inset + 4)
        }
    }
}

extension ScenePage where Head == EmptyView {
    init(scene: String, lift: CGFloat = 0, head: CGFloat = 340, depth: CGFloat = 470, solid: CGFloat = 0.62, glow: [Color] = [C.ember, C.plum],
         title: String, root: Bool = false, bottom: CGFloat = 120, @ViewBuilder content: @escaping () -> Content) {
        self.init(scene: scene, lift: lift, head: head, depth: depth, solid: solid, glow: glow, title: title, root: root, bottom: bottom,
                  overlay: { _ in EmptyView() }, content: content)
    }
}

/// A plain sheet in the same language: the scene blurs behind it, the actions stay at the bottom.
struct SheetFrame<Content: View, Foot: View>: View {
    let eyebrow: String, title: String
    @ViewBuilder let content: () -> Content
    @ViewBuilder let foot: () -> Foot
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    Cap(eyebrow)
                    Text(title).title(30).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                }
                .padding(.top, 30)
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.bottom, 24)
        }
        .scrollIndicators(.hidden).defaultScrollAnchor(atEnd ? .bottom : .top)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if Foot.self != EmptyView.self {
                foot().padding(.horizontal, 20).padding(.top, 26).padding(.bottom, 8)
                    .background(LinearGradient(colors: [.clear, Color(0x1A1622)], startPoint: .top, endPoint: .init(x: 0.5, y: 0.25)).ignoresSafeArea())
            }
        }
        .presentationBackground { Rectangle().fill(.ultraThinMaterial).overlay(Color(0x14101A).opacity(0.72)) }
        .presentationCornerRadius(40).presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }
}

extension SheetFrame where Foot == EmptyView {
    init(eyebrow: String, title: String, @ViewBuilder content: @escaping () -> Content) {
        self.init(eyebrow: eyebrow, title: title, content: content, foot: { EmptyView() })
    }
}

/// Heading of a block on a page.
struct Section<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Cap(title).padding(.leading, 4).accessibilityAddTraits(.isHeader)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Swipeable cards whose neighbours are out of focus, dots under them, never inside a card.
struct Cards<Item: Identifiable, Card: View>: View {
    let items: [Item]
    @ViewBuilder let card: (Item) -> Card
    @State private var at: Item.ID?
    var body: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 12) {
                    ForEach(items) { card($0).containerRelativeFrame(.horizontal).neighbourBlur() }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned).scrollPosition(id: $at).scrollIndicators(.hidden)
            .contentMargins(.horizontal, 34, for: .scrollContent).padding(.horizontal, -18).scrollClipDisabled()
            HStack(spacing: 7) {
                ForEach(items) { i in
                    Capsule().fill(.white.opacity(i.id == (at ?? items.first?.id) ? 0.9 : 0.25))
                        .frame(width: i.id == (at ?? items.first?.id) ? 18 : 6, height: 6)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

struct Ring: View {
    let value: Double; var width: CGFloat = 5
    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.16), lineWidth: 1)
            Circle().trim(from: 0, to: value)
                .stroke(AngularGradient(colors: [C.ember, C.amber, C.cream, .white], center: .center,
                                        startAngle: .zero, endAngle: .degrees(360 * value)),
                        style: .init(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90)).shadow(color: C.amber.opacity(0.5), radius: 8)
        }
    }
}

/// Swipe back keeps working without the system's bar.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() { super.viewDidLoad(); interactivePopGestureRecognizer?.delegate = self }
    public func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { viewControllers.count > 1 }
}
