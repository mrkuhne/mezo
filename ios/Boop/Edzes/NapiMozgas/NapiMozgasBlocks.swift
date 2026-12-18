import BoopCore
import BoopDesign
import SwiftUI

private let gold = Color(red: 1, green: 0.75, blue: 0.3)

let clockFormat: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    f.timeZone = EdzesFulBuild.calendar.timeZone
    return f
}()

/// „20:31–21:57”, or nil when the block carries no clock time.
func movementSpan(_ b: MovementBlock) -> String? {
    guard let s = b.startAt else { return nil }
    guard let e = b.endAt else { return clockFormat.string(from: s) }
    return "\(clockFormat.string(from: s))–\(clockFormat.string(from: e))"
}

private func eyebrow(_ kind: String, _ b: MovementBlock) -> String {
    [kind.uppercased(), movementSpan(b)].compactMap { $0 }.joined(separator: " · ")
}

private func grid(_ items: [(String, String)]) -> some View {
    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
        ForEach(items, id: \.1) { v, t in
            VStack(alignment: .leading, spacing: 2) {
                Text(v).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.5)
                Text(t).font(.caption).foregroundStyle(VK.ink3)
            }
            // One element per cell, units spoken in full.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(v.replacingOccurrences(of: "kcal", with: "kilokalória") + ", " + t)
        }
    }
    .padding(14)
    .background(RoundedRectangle(cornerRadius: 18).fill(VK.fg.opacity(0.06)))
}

private func sectionTitle(_ t: String) -> some View {
    Text(t).font(.caption.weight(.bold)).foregroundStyle(VK.ink3)
}

private func blockHeader(symbol: String, hue: Color, eyebrowHue: Color, eyebrow: String, title: String,
                         open: Binding<Bool>, reduceMotion: Bool) -> some View {
    Button {
        if reduceMotion { open.wrappedValue.toggle() } else { withAnimation(.snappy) { open.wrappedValue.toggle() } }
    } label: {
        HStack(spacing: 12) {
            edzesIcon(symbol, hue: hue, size: 26).frame(width: 40, height: 40).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(eyebrow).font(.caption.weight(.bold)).foregroundStyle(eyebrowHue)
                Text(title).font(.title3.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.leading)
            }
            Spacer()
            Image(systemName: open.wrappedValue ? "chevron.up" : "chevron.down").foregroundStyle(VK.ink3)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("\(title), \(eyebrow)")
    .accessibilityHint(open.wrappedValue ? "Részletek becsukása" : "Részletek kinyitása")
}

private func energyItem(_ b: MovementBlock) -> (String, String)? {
    b.energy.map { ("\($0.source == .estimate ? "kb. " : "")\($0.kcal) kcal", MovementCopy.energyLabel($0, device: b.device)) }
}

// MARK: - Edzőterem

struct NapiMozgasGymBlock: View {
    let block: MovementBlock
    /// Off on the ceremony's local block, which has no heart data yet either way.
    var heartNote = true
    @State private var open: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Off on the ceremony, whose head already shows the stars and the sentence.
    var starsRow = true

    init(block: MovementBlock, startsOpen: Bool, heartNote: Bool = true, starsRow: Bool = true) {
        self.block = block
        self.heartNote = heartNote
        self.starsRow = starsRow
        _open = State(initialValue: startsOpen)
    }

    var body: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 16) {
                blockHeader(symbol: "dumbbell.fill", hue: VK.terheles, eyebrowHue: VK.terheles2,
                            eyebrow: eyebrow("Edzőterem", block), title: block.title ?? "Edzés",
                            open: $open, reduceMotion: reduceMotion)
                if starsRow, let stars = block.stars {
                    HStack {
                        StarRow(stars: stars, size: 22)
                        Spacer()
                        if let v = block.verdict { Text(v).font(.footnote).foregroundStyle(VK.ink2) }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(stars.formatted()) csillag" + (block.verdict.map { ", \($0)" } ?? ""))
                }
                grid(items)
                if open {
                    if !block.records.isEmpty { records }
                    if let c = block.comparison { comparison(c) }
                    if let e = block.effort { effort(e) }
                    if !block.exercises.isEmpty { exercises }
                    if let heart = block.heart {
                        NapiMozgasHeartSection(heart: heart, start: block.startAt, end: block.endAt)
                    } else if heartNote {
                        Label(MovementCopy.heartMissing(block.device), systemImage: "heart.slash")
                            .font(.caption).foregroundStyle(VK.ink3)
                    }
                }
            }
        }
    }

    private var items: [(String, String)] {
        var out: [(String, String)] = []
        if let s = block.activeSeconds, s > 0 { out.append((MovementCopy.clock(seconds: s), "aktív idő")) }
        if let s = block.startAt, let e = block.endAt {
            out.append((MovementCopy.clock(seconds: Int(e.timeIntervalSince(s))), "teljes idő"))
        } else if block.activeSeconds == nil {
            out.append((MovementCopy.duration(minutes: block.minutes), "időtartam"))
        }
        if let e = energyItem(block) { out.append(e) }
        if let kg = block.volumeKg, kg > 0 { out.append((NapiMozgasPage.weight(kg), "megmozgatott súly")) }
        return out
    }

    private var records: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("ÚJ CSÚCSOK")
            FlowChips(items: block.records.map { r in
                (r.exerciseName, recordValue(r))
            })
        }
        .accessibilityElement(children: .combine)
    }

    private func recordValue(_ r: MovementBlock.Record) -> String {
        let v = r.value.formatted(.number.precision(.fractionLength(0...1)))
        switch r.unit.uppercased() {
        case "KG": return "\(v) kg"
        case "REPS": return "\(v) ismétlés"
        default: return v
        }
    }

    private func comparison(_ c: MovementBlock.Comparison) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("A LEGUTÓBBI \((block.title ?? "edzés").uppercased()) ÓTA (\(shortDate(c.date)))")
            HStack(spacing: 18) {
                if let p = c.volumePct { delta("Súly", "\(p >= 0 ? "+" : "−")\(abs(p))%", up: p >= 0) }
                delta("Ismétlés", "\(c.repsDelta >= 0 ? "+" : "−")\(abs(c.repsDelta))", up: c.repsDelta >= 0)
                if let m = c.minutesDelta { delta("Idő", "\(m > 0 ? "+" : m < 0 ? "−" : "")\(abs(m)) p", up: m <= 0) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func shortDate(_ ymd: String) -> String {
        let parts = EdzesFulBuild.dateLine(ymd).split(separator: ",")
        return parts.first.map(String.init) ?? ymd
    }

    private func delta(_ t: String, _ v: String, up: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).font(.headline).foregroundStyle(up ? VK.better : VK.worse)
            Text(t).font(.caption).foregroundStyle(VK.ink3)
        }
    }

    private func effort(_ e: MovementBlock.Effort) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(VK.track, lineWidth: 6)
                Circle().trim(from: 0, to: Double(e.score) / 10)
                    .stroke(VK.terheles, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(e.score)").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
            }
            .frame(width: 54, height: 54)
            VStack(alignment: .leading, spacing: 2) {
                Text("Mennyire volt kemény: \(e.score) / 10").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(effortLine(e)).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func effortLine(_ e: MovementBlock.Effort) -> String {
        let rir = e.meanRir.formatted(.number.precision(.fractionLength(0...1)))
        let base = "A hagyott ismétlésekből (átlag \(rir))"
        switch e.nudge {
        case 1: return base + ", és a visszajelzéseid szerint sok volt."
        case -1: return base + ", és a visszajelzéseid szerint kevés volt."
        default: return base + "."
        }
    }

    private var exercises: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("GYAKORLATOK")
            ForEach(Array(block.exercises.enumerated()), id: \.offset) { _, ex in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(ex.name).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                        if ex.record {
                            Image(systemName: "trophy.fill").font(.caption2).foregroundStyle(gold)
                                .accessibilityLabel("új csúcs")
                        }
                    }
                    FlowCapsules(items: ex.sets.map(setText))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func setText(_ s: MovementBlock.Exercise.Set) -> String {
        guard let w = s.weightKg, w > 0 else { return "\(s.reps) ism." }
        return "\(w.formatted(.number.precision(.fractionLength(0...1)))) kg × \(s.reps)"
    }
}

// MARK: - Sport / Health

struct NapiMozgasSportBlock: View {
    let block: MovementBlock

    var body: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    edzesIcon(symbol, hue: VK.alvas, size: 26).frame(width: 40, height: 40).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(eyebrow(block.kind == .health ? "Órával mérve" : "Sport", block))
                            .font(.caption.weight(.bold)).foregroundStyle(VK.alvas2)
                        Text(MovementCopy.activityName(block.activity)).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    }
                    Spacer()
                }
                .accessibilityElement(children: .combine)
                grid(items)
                    .accessibilityElement(children: .combine)
                if let heart = block.heart {
                    NapiMozgasHeartSection(heart: heart, start: block.startAt, end: block.endAt)
                } else if block.avgHr == nil, block.device != nil {
                    Label(MovementCopy.heartMissing(block.device), systemImage: "heart.slash")
                        .font(.caption).foregroundStyle(VK.ink3)
                }
            }
        }
    }

    private var symbol: String {
        switch block.activity?.lowercased() {
        case "running": "figure.run"
        case "walking", "hike": "figure.walk"
        case "cycling", "bike": "figure.outdoor.cycle"
        case "swimming", "swim": "figure.pool.swim"
        case "volleyball": "figure.volleyball"
        case "yoga": "figure.yoga"
        default: "figure.mixed.cardio"
        }
    }

    private var items: [(String, String)] {
        var out: [(String, String)] = []
        if let m = block.distanceM, m > 0 {
            out.append((String(format: "%.1f km", Double(m) / 1000).replacingOccurrences(of: ".", with: ","), "táv"))
            if block.minutes > 0 {
                let secPerKm = Int(Double(block.minutes * 60) / (Double(m) / 1000))
                out.append(("\(secPerKm / 60):\(String(format: "%02d", secPerKm % 60)) /km", "tempó"))
            }
        }
        out.append((MovementCopy.duration(minutes: block.minutes), "időtartam"))
        if let e = energyItem(block) { out.append(e) }
        if let avg = block.avgHr {
            out.append((block.maxHr.map { "\(avg) / \($0)" } ?? "\(avg)", block.maxHr == nil ? "átlagpulzus" : "átlag / csúcspulzus"))
        }
        return out
    }
}

// MARK: - Small flows

private struct FlowChips: View {
    let items: [(String, String)]
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { chips }
            VStack(alignment: .leading, spacing: 8) { chips }
        }
    }
    @ViewBuilder private var chips: some View {
        ForEach(Array(items.enumerated()), id: \.offset) { _, it in
            HStack(spacing: 6) {
                Image(systemName: "trophy.fill").font(.caption).foregroundStyle(gold).accessibilityHidden(true)
                Text(it.0).font(.footnote.weight(.medium)).foregroundStyle(VK.ink)
                Text(it.1).font(.footnote).foregroundStyle(VK.ink2)
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(Capsule().fill(gold.opacity(0.14)))
        }
    }
}

private struct FlowCapsules: View {
    let items: [String]
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { capsules }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 6, alignment: .leading)], alignment: .leading,
                      spacing: 6) { capsules }
        }
    }
    @ViewBuilder private var capsules: some View {
        ForEach(Array(items.enumerated()), id: \.offset) { _, s in
            Text(s).font(.caption).monospacedDigit().foregroundStyle(VK.ink2)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Capsule().fill(VK.fg.opacity(0.07)))
        }
    }
}
