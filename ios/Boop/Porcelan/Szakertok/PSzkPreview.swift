import Foundation

/// DEBUG stills of row 4: `-pSzkState failed|offline|loading` forces the page's load state over the fixture
/// (`-preview shell -szakertok rich|pageempty|…`, `-szakertokPage YES`, `-szakertokSub kiserletek|joslatok|velemenyek`, `-szakertokInfo YES`).
enum PSzkPreview {
    static var state: String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "pSzkState")
        #else
        nil
        #endif
    }
}
