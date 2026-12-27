import SwiftUI
import BoopCore
import BoopDesign

// The list page that lived here became the Mezociklusaim home (`MezoHomePage`, mezo-r36n9.288.28); what stays are the
// hero card and the hero title the other Mezociklus pages still use.

/// The hero card of a Mezociklus sub-page (Edzés redesign, spec 2026-11-27 §5.4, mezo-r36n9.197.4): the page's one
/// point, a card with a quiet head (glyph, label, an optional trailing slot — a „…" menu, an age).
struct MezoPageHero<Content: View>: View {
    let label: String
    let hue: Hue
    var glyph: String? = nil
    var trailing: AnyView? = nil
    @ViewBuilder let content: () -> Content

    static func symbol(_ glyph: String?) -> String {
        switch glyph?.split(separator: "-").first {
        case "cycle": "arrow.triangle.2.circlepath"
        case "chart": "chart.bar.fill"
        case "medal": "medal.fill"
        case let g?: vkSymbol(String(g))
        case nil: "dumbbell.fill"
        }
    }

    var body: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                VKMezoHead(icon: Self.symbol(glyph), title: vkSentence(label)) {
                    if let trailing { trailing }
                }
                content()
            }
        }
    }
}

