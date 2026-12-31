import SwiftUI
import BoopDesign

/// A throwaway showcase of the Atlas Intelligence capabilities in the app's own look (Atlas · Porcelán, dark glass).
/// Invented data only: no server, nothing is saved. Launch flags: `-demo <screen> -demoState <state>`,
/// `-demoAudit YES` opens the audit sheet, `-pcScrollY 0.6` opens a page scrolled.
@main
struct AtlasDemoApp: App {
    var body: some Scene {
        WindowGroup {
            DemoRoot()
                .environment(PCChromeState())
                .environment(\.pcFigureSex, UserDefaults.standard.string(forKey: "demoSex") ?? "M")
                .pcWidePage()
                .preferredColorScheme(.dark)
        }
    }
}

struct DemoRoot: View {
    @State private var toast: String?
    @State private var path: [DemoScreen] = {
        if let s = UserDefaults.standard.string(forKey: "demo"), let screen = DemoScreen(rawValue: s) { return [screen] }
        return []
    }()

    var body: some View {
        NavigationStack(path: $path) {
            HubView { screen, state in
                DemoNav.pending = state
                path.append(screen)
            }
            .navigationDestination(for: DemoScreen.self) { $0.page }
        }
        .environment(\.demoOpen, DemoOpen { toast = "Itt nyílna: \($0)" })
        .modifier(PCToast(text: $toast))
    }
}

/// The state the next screen opens in: the hub's fix link, else the launch flag once.
@MainActor
enum DemoNav {
    static var pending: String? = UserDefaults.standard.string(forKey: "demoState")
    static func take() -> String? { defer { pending = nil }; return pending }
}
