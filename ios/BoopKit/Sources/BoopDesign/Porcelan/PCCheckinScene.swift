import SwiftUI

/// The check-in's pictures: the character acts the answer out. Each question has a low and a high end („ci-energy-1",
/// „ci-energy-3"); the middle has its own picture where there is one and a neutral neighbour's where there is none.
public enum PCCheckinScene {
    private static let middles: [String: String] = ["energy": "energy", "mood": "mood", "stress": "stress", "body": "body", "soreness": "body",
                                                    "pain": "stress", "digestion": "mood", "connection": "mood", "day": "mood", "craving": "mood"]

    /// 1…3 low, 4…7 middle, 8…10 high.
    public static func scene(_ key: String, value: Int) -> String {
        switch value {
        case ...3: "ci-\(key)-1"
        case 8...: "ci-\(key)-3"
        default: "ci-\(middles[key] ?? "energy")-2"
        }
    }

    /// The finished check-in's mood word (`CheckinMood.rawValue`) as a picture; nil for a word without one.
    public static func mood(_ raw: String) -> String? {
        ["fajos": "ci-pain-3", "feszult": "ci-stress-3", "kimerult": "ci-energy-1", "kodos": "ci-mental-1", "lehangolt": "ci-mood-1",
         "ehes": "ci-hunger-3", "sovargo": "ci-craving-3", "izomlazas": "ci-soreness-3", "almos": "ci-rested-1", "ragyogo": "ci-energy-3",
         "lenduletes": "ci-motivation-3", "nyugodt": "ci-stress-1", "elegedett": "ci-day-3", "kapcsolodo": "ci-connection-3",
         "kiegyensulyozott": "ci-energy-2"][raw]
    }
}

/// The character on a check-in question: the picture changes softly when the answer crosses into another third. Its lower
/// edge melts into the ground (there is no card to cut it). `fallback` is the question's own drawn figure, shown when the
/// profile gives no sex or a picture is missing.
public struct PCCheckinFigure<Fallback: View>: View {
    let scene: String
    let height: CGFloat
    let fallback: Fallback
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(_ scene: String, height: CGFloat, @ViewBuilder fallback: () -> Fallback) {
        self.scene = scene; self.height = height; self.fallback = fallback()
    }
    public var body: some View {
        if let n = PCFigure.name(scene, sex: sex) {
            ZStack {
                Image(n, bundle: .main).resizable().scaledToFit().frame(height: height)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.80), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    .id(n)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: .bottom)))
            }
            .frame(height: height)
            .animation(.easeInOut(duration: 0.28), value: n)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        } else { fallback }
    }
}
