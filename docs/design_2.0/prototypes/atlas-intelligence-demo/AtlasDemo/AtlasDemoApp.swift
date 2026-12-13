import SwiftUI
import BoopDesign

// Atlas Intelligencia — bemutató (mezo-r36n9.448). A throwaway showcase on the shared design kit (BoopDesign, read-only):
// every capability of the Atlas Intelligence program (mezo-r36n9.420) and the final-review fixes, in several states,
// with invented example data. No server, no account, nothing saved.
//
// Launch flags for screenshots: `-demo <DemoScreen rawValue>` opens a screen, `-demoState <state rawValue>` picks its
// state, `-boop.appearance light` opens the light look, `-demoScroll <anchor>` scrolls a screen to a named anchor.

@main
struct AtlasDemoApp: App {
    var body: some Scene {
        WindowGroup { DemoRoot().vkAppearanceRoot() }
    }
}

struct DemoRoot: View {
    @State private var path: [DemoScreen] = []

    var body: some View {
        NavigationStack(path: $path) {
            HubView { screen, state in
                DemoNav.pending = state
                path.append(screen)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: DemoScreen.self) { screen in
                screen.page.toolbar(.hidden, for: .navigationBar)
            }
        }
        .task {
            if let raw = UserDefaults.standard.string(forKey: "demo"), let s = DemoScreen(rawValue: raw) { path = [s] }
        }
    }
}

/// The state a screen opens in: set by the hub's fix links, or by the `-demoState` launch flag for the first screen.
@MainActor enum DemoNav {
    static var pending: String? = UserDefaults.standard.string(forKey: "demoState")
    static func take() -> String? { defer { pending = nil }; return pending }
}
