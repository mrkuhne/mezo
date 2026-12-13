// Ma oldal — öt terv. Throwaway spike: `-terv 1…5` picks the design, `-scroll <points>` the start position,
// `-valto NO` hides the switcher, `-allapot offline` shows the "not refreshed" card.
import SwiftUI

@main
struct MaOtTervApp: App {
    var body: some Scene {
        WindowGroup { Gyoker().preferredColorScheme(.light) }
    }
}

struct Gyoker: View {
    @State private var terv: Int = {
        let t = UserDefaults.standard.integer(forKey: "terv")
        return (1 ... 5).contains(t) ? t : 1
    }()

    private let gorget = CGFloat(UserDefaults.standard.double(forKey: "scroll"))
    private let valto = UserDefaults.standard.object(forKey: "valto") == nil || UserDefaults.standard.bool(forKey: "valto")
    private let nevek = ["Nyitókép", "Csempék", "A nap útja", "Lapozó", "Napív"]

    var body: some View {
        Group {
            switch terv {
            case 2: Terv2(gorget: gorget)
            case 3: Terv3(gorget: gorget)
            case 4: Terv4(gorget: gorget)
            case 5: Terv5(gorget: gorget)
            default: Terv1(gorget: gorget)
            }
        }
        .id(terv)
        .overlay(alignment: .topTrailing) {
            if valto {
                Menu {
                    ForEach(1 ... 5, id: \.self) { i in
                        Button("\(i) · \(nevek[i - 1])") { terv = i }
                    }
                } label: {
                    Text("\(terv) / 5").font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(P.cream)
                        .padding(.horizontal, 10).padding(.vertical, 6).background(P.ink.opacity(0.78), in: Capsule())
                }
                .padding(.trailing, 70).padding(.top, 6)
            }
        }
    }
}
