import SwiftUI
import BoopCore
import BoopDesign

/// The two pages App Review asks to be one tap from the purchase. The privacy page is the owner's to publish
/// (plan Task 12); Apple's standard licence stands in for the terms.
enum StoreLinks {
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacy = URL(string: "https://46.225.112.172.sslip.io/adatkezeles")!
}
