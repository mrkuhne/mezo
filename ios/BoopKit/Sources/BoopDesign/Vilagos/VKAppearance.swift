import SwiftUI

// The app is always dark (owner, 2026-12-27, mezo-r36n9.548; the light look and its setting are gone). What stays here:
// the dark pin every sheet and cover wears, and the two-answer colour helper the kit's tokens are still written with.

extension EnvironmentValues {
    /// The look sheets and covers pin: always dark.
    @Entry public var vkScheme: ColorScheme = .dark
}

extension View {
    /// Pins a sheet, cover or page to the app's dark look.
    public func vkScheme() -> some View { modifier(VKSchemeModifier()) }

    /// The app root: dark, whatever the phone is set to and whatever an earlier version stored.
    public func vkAppearanceRoot() -> some View { modifier(VKAppearanceRoot()) }
}

private struct VKSchemeModifier: ViewModifier {
    @Environment(\.vkScheme) private var scheme
    func body(content: Content) -> some View { content.preferredColorScheme(scheme) }
}

private struct VKAppearanceRoot: ViewModifier {
    func body(content: Content) -> some View {
        content.environment(\.vkScheme, .dark).preferredColorScheme(.dark)
    }
}

extension Color {
    /// The kit's tokens are still written with a dark and a light answer; the app and its widgets are always dark, so the
    /// dark one is the colour, also where the system draws in the phone's own light setting (the widgets' process).
    public static func vk(_ dark: Color, light: Color) -> Color { dark }
}
