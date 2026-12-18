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

/// A round glass button of a page's top corner, 44 pt to the finger.
public struct VKRoundButton: View {
    let symbol: String
    let label: String
    let action: () -> Void
    public init(_ symbol: String, label: String, action: @escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            PCSymbol(symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink)
                .frame(width: 44, height: 44).contentShape(Circle())
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A pushed page's title block: the name beside the back button, one quiet line under it. It scrolls with the page;
/// the buttons around it are pinned by `vkPageBar`.
public struct VKPageHead: View {
    let title: String
    let line: String?
    /// The character's picture at the right of the title, left of the bar's button; nil = words only.
    let scene: String?
    public init(_ title: String, line: String? = nil, scene: String? = nil) { self.title = title; self.line = line; self.scene = PCLook.scene(scene) }
    public var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)
                if let line { Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true) }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            if let scene { PCHeadFigure(scene, height: 112, maxWidth: 124, melts: true) }
        }
        .padding(.horizontal, 56)
    }
}

public extension View {
    /// Pins a pushed page's back button (and its optional right-hand button) to the top corners.
    /// `onBack` nil: the page was not pushed, so there is no way back to draw.
    func vkPageBar<T: View>(onBack: (() -> Void)?, @ViewBuilder trailing: () -> T) -> some View {
        overlay(alignment: .top) {
            HStack {
                if let onBack { VKRoundButton("chevron.left", label: "Vissza", action: onBack) }
                Spacer()
                trailing()
            }
            .padding(.horizontal, 16).padding(.top, 6)
        }
    }
    func vkPageBar(onBack: (() -> Void)?) -> some View { vkPageBar(onBack: onBack) { EmptyView() } }
}
