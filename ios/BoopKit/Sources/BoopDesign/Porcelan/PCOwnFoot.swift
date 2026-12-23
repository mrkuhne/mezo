import SwiftUI

// A page inside a tab that carries its own foot of buttons (an answer deck, a page with its main action down there).
// The shell's floating bar would lie on them, so it steps aside for as long as such a page is up, as it does on the
// pages the shell itself pushes. Each page holds its own mark: when one opens over another, the first one's leaving
// never brings the bar back over the second.

public extension View {
    /// The page has its own buttons at the bottom: the shell's bar steps aside while it is on screen.
    func pcOwnFoot(_ on: Bool = true) -> some View { modifier(PCOwnFoot(on: on)) }
}

private struct PCOwnFoot: ViewModifier {
    let on: Bool
    @State private var id = UUID()
    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    func body(content: Content) -> some View {
        content
            .onAppear { if on { chrome?.footed.insert(id) } }
            .onDisappear { chrome?.footed.remove(id) }
            .onChange(of: on) { _, now in if now { chrome?.footed.insert(id) } else { chrome?.footed.remove(id) } }
    }
}
