import UIKit
import RpgCore

/// The RPG app's delegate (mezo-r36n9.247.2). Boop's delegate registered Health observers that upload in the
/// background and the APNs token; the RPG app does neither: Boop stays the only Health uploader (spec §5.6, the
/// `.249` path) and remote push is not registered (spec §4.4: the free team cannot receive it, and it would double
/// Boop's pushes once the account is connected).
final class BoopAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        true
    }
}
