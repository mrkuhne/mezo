import Foundation

/// Simulator review switches (debug builds only; ios/README.md).
enum ReviewSwitch {
    /// `-holdLoading YES`: Ma, Kaja and Testadatok stay in their first-load state, so the skeletons can be looked at.
    static var holdLoading: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "holdLoading")
        #else
        false
        #endif
    }
}
