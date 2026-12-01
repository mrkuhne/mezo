import SwiftUI
import BoopDesign

// THROWAWAY SPIKE BRANCH (mezo-r36n9.234): the real app never starts here. No session, no app delegate, no stores, no
// network to Boop's server — only the technique-video screens. Never merge this file to main.
@main
struct BoopApp: App {
    init() { Lagy.registerFonts() }
    var body: some Scene { WindowGroup { TechnikaSpikeRoot() } }
}
