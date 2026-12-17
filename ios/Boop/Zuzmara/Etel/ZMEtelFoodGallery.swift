#if DEBUG
import SwiftUI
import BoopDesign

/// Simulator review only (`-zmFoodGallery YES` on the Étel tab): every drawn food of the kit with its name, on milk tiles.
struct ZMEtelFoodGallery: View {
    var body: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(ZMFood.allCases, id: \.self) { f in
                    VStack(spacing: 4) {
                        ZMFoodView(f, size: 92)
                        Text(f.rawValue).font(.caption).foregroundStyle(ZM.ink2)
                    }
                    .padding(8).frame(maxWidth: .infinity)
                    .background { ZMSurface(.milk, radius: ZM.radiusSmall) }
                }
            }
            .padding(.horizontal, ZM.margin).padding(.top, 60).padding(.bottom, 140)
        }
        .background(ZMGround())
    }
}
#endif
