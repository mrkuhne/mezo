import SwiftUI

// The one page head and the one press feel of Boop (mezo-r36n9.405, spec 2026-12-12-boop-egyseges-design.md).
//
// A pushed page: `VKPageHead` is the first thing in its scroll content, `.vkPageBar` sits on the scroll view, and the
// navigation destination says `.vkPage()`. The loading look is in VKSkeleton.swift.

/// Boop's motion words. Every page uses these instead of its own curves.
public enum VKMotion {
    /// A button sinking under the finger and coming back.
    public static let press = Animation.snappy(duration: 0.22)
    /// A value or a state changing in place.
    public static let change = Animation.smooth(duration: 0.3)
    /// Loaded content taking the skeleton's place.
    public static let reveal = Animation.smooth(duration: 0.35)
}

/// The press feel of every full button: it sinks, dims a touch and ticks under the finger. Reduce Motion: only dims.
public struct VKPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let tick: Bool
    /// `tick` false for a control that gives its own haptic (a choice ticks when it changes).
    public init(tick: Bool = true) { self.tick = tick }
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(VKMotion.press, value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, now in now && tick }
    }
}

public extension View {
}
