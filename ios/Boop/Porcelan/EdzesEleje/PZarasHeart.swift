import SwiftUI
import BoopCore
import BoopDesign

/// The heart of a block in the new look (`NapiMozgasHeartSection`'s content), Átépítés 19: the curve over the zone floors in one
/// colour, the zones 5 to 1 as bars, the one-minute recovery. The chart is one VoiceOver element.
struct PZarasHeart: View {
    let heart: MovementBlock.Heart
    let start: Date?
    let end: Date?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if heart.points.count >= 2 { chart }
            zones
            if let r = heart.recovery1min {
                let line = MovementCopy.recoveryLine(r)
                HStack(spacing: 12) {
                    PCSymbol("heart.fill", size: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Text(line.text).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var chart: some View {
        let bpm = heart.points.map { Double($0.bpm) }
        let floors = NapiMozgasHeartSection.zoneFloors.map { $0 * Double(heart.maxHr) }
        let lo = min(bpm.min() ?? 0, floors.first ?? 0) - 6
        let hi = max(bpm.max() ?? 0, floors.last ?? 0) + 6
        return VStack(alignment: .leading, spacing: 8) {
            GeometryReader { g in
                let y = { (v: Double) in g.size.height * (1 - (v - lo) / (hi - lo)) }
                ZStack {
                    ForEach(floors, id: \.self) { z in
                        Path { p in p.move(to: .init(x: 0, y: y(z))); p.addLine(to: .init(x: g.size.width, y: y(z))) }
                            .stroke(PC.hairline, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    }
                    Path { p in
                        for (i, v) in bpm.enumerated() {
                            let pt = CGPoint(x: g.size.width * Double(i) / Double(bpm.count - 1), y: y(v))
                            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                        }
                    }
                    .stroke(PEleje.hue.strong, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }
            }
            .frame(height: 110)
            .padding(12)
            .background { PCPressed(radius: PC.wellRadius) }
            HStack {
                Text(clock(start ?? heart.points.first?.at)); Spacer()
                Text(clock(end ?? heart.points.last?.at))
            }
            .font(.caption2).foregroundStyle(PC.ink3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(NapiMozgasHeartSection.chartLabel(heart))
    }

    private func clock(_ d: Date?) -> String { d.map { clockFormat.string(from: $0) } ?? "" }

    private var zones: some View {
        let rows = heart.zones.sorted { $0.zone > $1.zone }
        let top = Double(max(1, rows.map(\.seconds).max() ?? 1))
        return Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
            ForEach(rows, id: \.zone) { z in
                let word = NapiMozgasHeartSection.zoneNames[max(0, min(4, z.zone - 1))]
                let time = MovementCopy.duration(minutes: Int((Double(z.seconds) / 60).rounded()))
                let spoken = "\(NapiMozgasHeartSection.zoneOrdinal(z.zone)) zóna, \(word): \(time)"
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(z.zone) · \(word), \(time)").font(PCFont.footnote).foregroundStyle(PC.ink)
                        PCBar(fraction: Double(z.seconds) / top, hue: PEleje.hue, height: 8)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken)
                } else {
                    GridRow {
                        Text("\(z.zone) · \(word)").font(PCFont.footnote).foregroundStyle(PC.ink).fixedSize()
                            // A modifier on a GridRow goes to every cell: said once, by the name.
                            .accessibilityLabel(spoken)
                        PCBar(fraction: Double(z.seconds) / top, hue: PEleje.hue, height: 8).accessibilityHidden(true)
                        Text(time).font(PCFont.footnote).monospacedDigit().foregroundStyle(PC.ink2).fixedSize()
                            .gridColumnAlignment(.trailing).accessibilityHidden(true)
                    }
                }
            }
        }
    }
}
