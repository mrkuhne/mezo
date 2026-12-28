#if DEBUG
import SwiftUI
import BoopDesign

/// SPIKE (mezo-r36n9.565): every state of the woven dial on one page, `-previewRings YES`.
struct PRingSpike: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 26) {
                HStack(spacing: 24) { PCAtlasMark(size: 72); PCDial(value: 100, hue: .action, size: 110); PCDial(value: 58, hue: .action, size: 110) }
                row { ForEach([0, 8, 21, 40], id: \.self) { PCDial(value: Double($0), hue: .recovery, size: 80) } }
                row { ForEach([62, 85, 99, 100], id: \.self) { PCDial(value: Double($0), hue: .sleep, size: 80) } }
                row { ForEach([0, 1, 3, 5], id: \.self) { PCDial(value: Double($0), max: 5, hue: .food, size: 80, valueText: "\($0)/5", parts: 5) } }
                row { ForEach([1, 2, 7, 8], id: \.self) { PCDial(value: Double($0 - $0 / 3), max: Double($0), hue: .sky, size: 80, valueText: "\($0 - $0 / 3)/\($0)", parts: $0) } }
                row {
                    PCDial(value: nil, hue: .load, size: 80); PCDial(value: 130, hue: .load, over: true)
                    PCShareRing(first: 0.97, second: 0, colors: [PC.sleep, PC.carbs, PC.fat], line: 11).frame(width: 80, height: 80)
                    PCDial(value: 72, hue: .load, band: 55...85, size: 100)
                }
                row { PCDial(value: 3, max: 4, hue: .recovery, size: 40, valueText: "", parts: 4); PCDial(value: 4, max: 6, hue: .sky, size: 44, valueText: "4/6", parts: 6)
                    PCDial(value: 2, max: 3, hue: .recovery, size: 48, valueText: "2/3", parts: 3); PCDial(value: 66, hue: .food, size: 62); PCDial(value: 7, max: 9, hue: .load, size: 64, valueText: "7/9", parts: 9) }
            }.padding(20).padding(.top, 50)
        }.background(PC.ground.ignoresSafeArea())
    }
    private func row<C: View>(@ViewBuilder _ c: () -> C) -> some View { HStack(spacing: 12) { c() } }
}
#endif
