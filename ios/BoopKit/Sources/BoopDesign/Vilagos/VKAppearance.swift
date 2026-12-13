import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Light mode (mezo-r36n9.288.27): the user's choice of look — Sötét, Világos or Rendszer szerint — and the colour
// helper every kit token is built on, so one token answers in both looks.

/// The user's appearance choice. Stored under `VKAppearance.storageKey` in the standard defaults.
public enum VKAppearance: String, CaseIterable, Sendable, Identifiable {
    case dark, light, system
    public static let storageKey = "boop.appearance"
    /// Dark stays the default: nothing changes until he picks another look.
    public static let fallback: VKAppearance = .dark
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .dark: "Sötét"
        case .light: "Világos"
        case .system: "Rendszer szerint"
        }
    }
    /// The scheme to force at the root; `nil` follows the phone.
    public var scheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}

extension EnvironmentValues {
    /// The resolved look (never `nil`), set once at the root so sheets and covers can pin the same one —
    /// a presentation given `nil` does not reliably follow the phone.
    @Entry public var vkScheme: ColorScheme = .dark
}

extension View {
    /// Pins a sheet, cover or page to the user's look (replaces the old hard `.preferredColorScheme(.dark)`).
    public func vkScheme() -> some View { modifier(VKSchemeModifier()) }

    /// The app root: applies the stored choice and hands the resolved look down to every presentation.
    public func vkAppearanceRoot() -> some View { modifier(VKAppearanceRoot()) }
}

private struct VKSchemeModifier: ViewModifier {
    @Environment(\.vkScheme) private var scheme
    func body(content: Content) -> some View { content.preferredColorScheme(scheme) }
}

private struct VKAppearanceRoot: ViewModifier {
    @AppStorage(VKAppearance.storageKey) private var raw = VKAppearance.fallback.rawValue
    func body(content: Content) -> some View {
        let choice = VKAppearance(rawValue: raw) ?? .fallback
        SystemSchemeReader(following: choice == .system) { system in
            // Pára experiment (mezo-r36n9.431): „Világos" is day mist, „Sötét" is night mist. The system scheme stays
            // dark in both, so system glass, keyboards and not-yet-redesigned pages keep white ink on the mist.
            PRRoot(day: (choice.scheme ?? system) == .light) {
                content
                    .environment(\.vkScheme, .dark)
                    .preferredColorScheme(.dark)
            }
            .animation(.easeInOut(duration: 0.35), value: raw)
        }
    }
}

/// Reads the phone's own look, which the root override hides from every view and scene trait. The screen's traits
/// stay the phone's, but UIKit offers no change callback for them, so while "Rendszer szerint" is chosen the reader
/// looks once a second (one property read) and on every return to the app.
private struct SystemSchemeReader<Content: View>: View {
    var following: Bool
    @ViewBuilder var content: (ColorScheme) -> Content
    @State private var system: ColorScheme = Self.current()
    var body: some View {
        content(system)
            .onAppear { refresh() }
            .task(id: following) {
                while following && !Task.isCancelled {
                    refresh()
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        #if canImport(UIKit)
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                refresh()
            }
        #endif
    }
    private func refresh() {
        let now = Self.current()
        if now != system { system = now }
    }
    static func current() -> ColorScheme {
        #if canImport(UIKit)
        return UIScreen.main.traitCollection.userInterfaceStyle == .light ? .light : .dark
        #else
        return .dark
        #endif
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
