import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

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
    /// One colour with a dark and a light answer, resolved by the view's own look.
    public static func vk(_ dark: Color, light: Color) -> Color {
        #if canImport(UIKit)
        // resolved against the same traits, so a token built from another dynamic token never falls back to the phone's look
        return Color(uiColor: UIColor { t in (t.userInterfaceStyle == .light ? UIColor(light) : UIColor(dark)).resolvedColor(with: t) })
        #else
        return dark
        #endif
    }
}
