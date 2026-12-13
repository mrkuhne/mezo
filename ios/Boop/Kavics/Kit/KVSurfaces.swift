import SwiftUI
import BoopDesign

/// Relief is the affordance (spec §2, signature 2): **raised** = it can be pressed, **well** = it holds a value,
/// **flat** = it is read. These three are the only surfaces of the look.

/// The raised surface: paper lifted off the ground, lit from the top left.
struct KVRaisedShape: View {
    var radius: CGFloat = KV.rCard
    /// A hue tint instead of the neutral paper (tinted tiles).
    var tint: Color? = nil
    /// 1 = a card, 0.5 = a small control.
    var lift: CGFloat = 1

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape
            .fill(tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(LinearGradient(
                colors: [KV.surfaceHi, KV.surfaceLo], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(shape.strokeBorder(
                LinearGradient(colors: [KV.rimHi, KV.rimLo], startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 1))
            .shadow(color: KV.liftLight, radius: 5 * lift, x: -3 * lift, y: -3 * lift)
            .shadow(color: KV.liftShade, radius: 11 * lift, x: 4 * lift, y: 7 * lift)
    }
}

/// The well: a groove pressed into the paper (tracks, inputs, the selected tab).
struct KVWellShape: View {
    var radius: CGFloat = KV.rControl
    var tint: Color? = nil

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill((tint ?? KV.well)
                .shadow(.inner(color: KV.wellShade, radius: 3, x: 2, y: 2))
                .shadow(.inner(color: KV.wellLight, radius: 2, x: -1.5, y: -1.5)))
    }
}

extension View {
    /// A raised card behind the content.
    func kvRaised(radius: CGFloat = KV.rCard, tint: Color? = nil, lift: CGFloat = 1) -> some View {
        background { KVRaisedShape(radius: radius, tint: tint, lift: lift) }
    }

    /// A pressed-in well behind the content.
    func kvWell(radius: CGFloat = KV.rControl, tint: Color? = nil) -> some View {
        background { KVWellShape(radius: radius, tint: tint) }
    }

    /// A flat, read-only tinted panel: no lift, so it does not promise a tap.
    func kvFlat(radius: CGFloat = KV.rTile, tint: Color) -> some View {
        background { RoundedRectangle(cornerRadius: radius, style: .continuous).fill(tint) }
    }

    /// The page ground.
    func kvGround() -> some View { background { KV.ground.ignoresSafeArea() } }
}

/// The press feel of every raised control: it sinks a little and ticks.
struct KVPressStyle: ButtonStyle {
    var tick = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.965 : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(KVMotion.micro, value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, now in now && tick }
    }
}

extension ButtonStyle where Self == KVPressStyle {
    static var kvPress: KVPressStyle { KVPressStyle() }
}

/// A raised card that is one button (the whole card opens something).
struct KVCardButton<Label: View>: View {
    var radius: CGFloat = KV.rCard
    var tint: Color? = nil
    let action: () -> Void
    @ViewBuilder var label: () -> Label

    var body: some View {
        Button(action: action) {
            label().frame(maxWidth: .infinity, alignment: .leading).kvRaised(radius: radius, tint: tint)
                .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
        .buttonStyle(.kvPress)
    }
}

/// Items of a section arrive one after another, once (spec §3, `stagger`); still under Reduce Motion.
struct KVArrive: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 10)
            .onAppear {
                guard !shown else { return }
                withAnimation(KVMotion.pick(KVMotion.nav, reduce: reduceMotion)
                    .delay(Double(min(index, 6)) * KVMotion.stagger)) { shown = true }
            }
    }
}

extension View {
    func kvArrive(_ index: Int) -> some View { modifier(KVArrive(index: index)) }
}
