import SwiftUI
import BoopCore
import BoopDesign

/// The heart section of a block (Aznapi mozgás S3): the curve over the five zone floors, the zones from 5 to 1
/// (the longest bar full width) and the one-minute recovery. The chart is one VoiceOver element.
struct NapiMozgasHeartSection: View {
    let heart: MovementBlock.Heart
    let start: Date?
    let end: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var drawn: CGFloat = 0

    static let zoneFloors: [Double] = [0.5, 0.6, 0.7, 0.8, 0.9]
    static let zoneNames = ["bemelegítés", "könnyű", "tempó", "kemény", "csúcs"]

    /// „Pulzus: átlag N, csúcs M, a legtöbb idő a 3-as zónában”.
    static func chartLabel(_ heart: MovementBlock.Heart) -> String {
        let bpm = heart.points.map(\.bpm)
        guard !bpm.isEmpty else { return "Pulzus" }
        let avg = Int((Double(bpm.reduce(0, +)) / Double(bpm.count)).rounded())
        var out = "Pulzus: átlag \(avg), csúcs \(bpm.max() ?? 0)"
        if let top = heart.zones.filter({ $0.seconds > 0 }).max(by: { $0.seconds < $1.seconds }) {
            out += ", a legtöbb idő a \(zoneOrdinal(top.zone)) zónában"
        }
        return out
    }

    /// „1-es”, „2-es”, „3-as”, „4-es”, „5-ös”.
    static func zoneOrdinal(_ zone: Int) -> String {
        "\(zone)-" + (zone == 3 ? "as" : zone == 5 ? "ös" : "es")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if heart.points.count >= 2 { chart }
            zones
            if let r = heart.recovery1min { recovery(r) }
        }
    }

    private var chart: some View {
        let bpm = heart.points.map { Double($0.bpm) }
        let floors = Self.zoneFloors.map { $0 * Double(heart.maxHr) }
        let lo = min(bpm.min() ?? 0, floors.first ?? 0) - 6
        let hi = max(bpm.max() ?? 0, floors.last ?? 0) + 6
        return VStack(alignment: .leading, spacing: 8) {
            Text("PULZUS").font(.caption.weight(.bold)).foregroundStyle(VK.ink3)
            GeometryReader { g in
                let y = { (v: Double) in g.size.height * (1 - (v - lo) / (hi - lo)) }
                ZStack {
                    ForEach(floors, id: \.self) { z in
                        Path { p in p.move(to: .init(x: 0, y: y(z))); p.addLine(to: .init(x: g.size.width, y: y(z))) }
                            .stroke(VK.fg.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    }
                    Path { p in
                        for (i, v) in bpm.enumerated() {
                            let pt = CGPoint(x: g.size.width * Double(i) / Double(bpm.count - 1), y: y(v))
                            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                        }
                    }
                    .trim(from: 0, to: drawn)
                    .stroke(LinearGradient(colors: [VK.alvas, VK.terheles, VK.worse], startPoint: .bottom, endPoint: .top),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .shadow(color: VK.terheles.opacity(0.5), radius: 6)
                }
            }
            .frame(height: 120)
            HStack {
                Text(clock(start ?? heart.points.first?.at)); Spacer()
                Text(clock(mid)); Spacer()
                Text(clock(end ?? heart.points.last?.at))
            }
            .font(.caption2).foregroundStyle(VK.ink3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.chartLabel(heart))
        .onAppear {
            if reduceMotion { drawn = 1 } else { withAnimation(.easeOut(duration: 0.9)) { drawn = 1 } }
        }
    }

    private var mid: Date? {
        guard let a = start ?? heart.points.first?.at, let b = end ?? heart.points.last?.at else { return nil }
        return a.addingTimeInterval(b.timeIntervalSince(a) / 2)
    }

    private func clock(_ d: Date?) -> String { d.map { clockFormat.string(from: $0) } ?? "" }

    private var zones: some View {
        let rows = heart.zones.sorted { $0.zone > $1.zone }
        let top = Double(max(1, rows.map(\.seconds).max() ?? 1))
        return VStack(alignment: .leading, spacing: 8) {
            Text("PULZUSZÓNÁK").font(.caption.weight(.bold)).foregroundStyle(VK.ink3)
            ForEach(rows, id: \.zone) { z in
                let name = "\(z.zone) · \(Self.zoneNames[max(0, min(4, z.zone - 1))])"
                let time = MovementCopy.duration(minutes: Int((Double(z.seconds) / 60).rounded()))
                Group {
                    if typeSize.isAccessibilitySize {
                        // Large text: name and time on one line, the bar full width under them.
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(name).font(.caption).foregroundStyle(VK.ink2)
                                Spacer(minLength: 8)
                                Text(time).font(.caption).monospacedDigit().foregroundStyle(VK.ink)
                            }
                            bar(z, top: top)
                        }
                    } else {
                        HStack(spacing: 10) {
                            Text(name).font(.caption).foregroundStyle(VK.ink2).frame(width: 104, alignment: .leading)
                            bar(z, top: top)
                            Text(time).font(.caption).monospacedDigit().foregroundStyle(VK.ink).fixedSize()
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(Self.zoneOrdinal(z.zone)) zóna, \(Self.zoneNames[max(0, min(4, z.zone - 1))]): "
                                    + MovementCopy.duration(minutes: Int((Double(z.seconds) / 60).rounded())))
            }
        }
    }

    private func bar(_ z: MovementBlock.Heart.Zone, top: Double) -> some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(VK.track)
                if z.seconds > 0 {
                    Capsule().fill(color(z.zone)).frame(width: max(6, g.size.width * Double(z.seconds) / top))
                }
            }
        }
        .frame(height: 8)
    }

    private func color(_ zone: Int) -> Color {
        switch zone {
        case 5: VK.worse
        case 4: VK.terheles
        case 3: VK.terheles2
        case 2: VK.better
        default: VK.alvas2
        }
    }

    private func recovery(_ bpm: Int) -> some View {
        let line = MovementCopy.recoveryLine(bpm)
        return HStack(spacing: 14) {
            edzesIcon("heart.fill", hue: VK.worse, size: 22).frame(width: 30, height: 30).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(line.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(line.text).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
