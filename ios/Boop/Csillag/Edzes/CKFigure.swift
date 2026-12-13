import SwiftUI
import BoopCore
import BoopDesign

/// The training as a constellation figure (generated art, `docs/design_2.0/prototypes/atlas-csillagkep/assets/`):
/// a band over today's gym session. The variant follows the profile's sex (`F` / `M`); no answer → nothing (the
/// neutral fallback is the session's own orbit). Night: the plate glows through (screen blend). Day: the same plate
/// inverted into grey ink on the printed chart (multiply). Decoration only — hidden from VoiceOver.
struct CKFigurePlate: View {
    let sex: String?
    @Environment(\.colorScheme) private var scheme

    private var asset: String? {
        switch sex {
        case "F": "ck-figure-lift-f"
        case "M": "ck-figure-lift-m"
        default: nil
        }
    }

    var body: some View {
        if let asset {
            Group {
                if scheme == .dark {
                    Image(asset).resizable().scaledToFill()
                } else {
                    Image(asset).resizable().scaledToFill().colorInvert().saturation(0).contrast(1.15).opacity(0.6)
                }
            }
            .frame(height: 176)
            .frame(maxWidth: .infinity)
            .clipped()
            .mask {
                // dissolve into the sky on every side
                EllipticalGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.5),
                                           .init(color: .clear, location: 1)], center: .center)
            }
            .blendMode(scheme == .dark ? .screen : .multiply)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        }
    }
}
