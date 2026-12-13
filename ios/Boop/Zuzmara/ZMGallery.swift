#if DEBUG
import SwiftUI
import BoopDesign

/// Simulator review only (`-zmGallery YES`): the five window scenes and the kit's instruments on one board.
struct ZMGallery: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZM.gap) {
                Text("Ablakok").font(.title2.weight(.light)).foregroundStyle(ZM.ink).padding(.top, 60)
                ForEach([ZMScene.ma, .etel, .naplo, .edzes, .test], id: \.self) { s in
                    ZMWindow(s, height: 150) {
                        Text(s.rawValue).font(.system(.title3, design: .serif)).italic().foregroundStyle(.white)
                    }
                }
                ZMPair {
                    ZMTile(.slate) { HStack { ZMDial(value: 72, size: 90); ZMCoin("7", label: "nap", progress: 0.6) } }
                } b: {
                    ZMTile(.milk) { VStack(alignment: .leading) { ZMNumeral("1 820", unit: "kcal", size: 34); ZMTicks(0.6).frame(height: 14) } }
                }
                ZMTile(.milk) { ZMSpark([3, 4, 3.5, 5, 4.2, nil, 4.8], band: 3.5...4.6).frame(height: 70) }
            }
            .padding(.horizontal, ZM.margin).padding(.bottom, 140)
        }
        .background(ZMGround())
    }
}
#endif
