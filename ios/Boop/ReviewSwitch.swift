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

    /// `-previewMaState offline|failed|empty`: Ma shows its "could not refresh" card, or its card for a day with no
    /// brief yet, so both can be looked at without breaking the network (mezo-r36n9.415).
    static var maState: String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "previewMaState")
        #else
        nil
        #endif
    }
}
