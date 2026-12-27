import SwiftUI

// The daily loop's pieces in the new look (S6, `mezo-r36n9.288.10`): `EnergyCurveCard`, `CheckInDetail`,
// `LevelRow`, `OfflineChip` and `VoiceRecorderRow` with the same behaviour, in §11 dress (system type, card
// background, SF Symbols). The NK originals stay for the screens not repainted yet.

/// An old NK glyph name as the new look's SF Symbol.
public func vkSymbol(_ glyph: String) -> String {
    let base = glyph.split(separator: "-").first.map(String.init) ?? glyph
    switch base {
    case "heart": return "heart.fill"
    case "spark": return "sparkles"
    case "shoe": return "figure.walk"
    case "moon": return "moon.fill"
    case "offline": return "icloud.slash"
    case "mic": return "mic.fill"
    case "bowl": return "fork.knife"
    case "dumbbell": return "dumbbell.fill"
    case "ball": return "sportscourt.fill"
    case "pen": return "pencil"
    case "check": return "checkmark"
    case "clock": return "clock"
    case "sun": return "sun.max.fill"
    case "drop": return "drop.fill"
    case "scale": return "scalemass.fill"
    case "book": return "book.fill"
    case "cup": return "cup.and.saucer.fill"
    case "star": return "star.fill"
    case "bed": return "bed.double.fill"
    default: return "circle.fill"
    }
}

/// „AZ ÓRÁD EKKOR" → „Az órád ekkor": the old mono labels as sentence case.
public func vkSentence(_ s: String) -> String {
    let lower = s.lowercased(with: Locale(identifier: "hu_HU"))
    return lower.prefix(1).uppercased(with: Locale(identifier: "hu_HU")) + lower.dropFirst()
}

public struct VKEnergyCurveCard: View {
    let title: String, trailing: String?, predicted: [Double], dots: [EnergyCurveDot], now: Double?, hue: Color, height: CGFloat
    let events: [EnergyCurveEvent]
    @Binding var selected: UUID?
    @State private var pin: String?

    /// `trailing`: a small mono note at the title's right (Ma: "2 / 3 kitöltés").
    public init(title: String, trailing: String? = nil, predicted: [Double], dots: [EnergyCurveDot], now: Double?, hue: Color = VK.terheles,
                selected: Binding<UUID?>, height: CGFloat = 150, events: [EnergyCurveEvent] = []) {
        self.title = title; self.trailing = trailing; self.predicted = predicted; self.dots = dots; self.now = now; self.hue = hue
        self._selected = selected; self.height = height; self.events = events
    }

    /// The pin the owner tapped, while it is still on the list.
    private var openPin: EnergyCurveEvent? { events.first { $0.id == pin } }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // A surface that already names the block (the day page's "Mai nap") passes an empty title: the card
            // does not say the same thing twice.
            if !title.isEmpty || trailing != nil {
                HStack {
                    if !title.isEmpty { Text(vkSentence(title)).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2) }
                    Spacer(minLength: 8)
                    if let trailing {
                        Text(trailing).font(.caption).foregroundStyle(VK.ink3)
                    }
                }
            }
            VStack(spacing: 10) {
                GeometryReader { g in plot(width: g.size.width, plotHeight: g.size.height - 18) }
                    .frame(height: height)
                if let e = openPin {
                    HStack(spacing: 9) {
                        PCSymbol(vkSymbol(e.glyph)).font(.system(size: (15) * 0.85, weight: .semibold)).foregroundStyle(hue).frame(width: 15, height: 15)
                        Text(e.detail.isEmpty ? e.label : e.detail).font(.footnote).foregroundStyle(VK.fg.opacity(0.82))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .transition(.opacity)
                }
                HStack(spacing: 14) {
                    legend(dashed: true, "Boop jóslata")
                    legend(dashed: false, "amit te mondtál")
                    Spacer(minLength: 0)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: pin)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { VKCardBackground() }
        .vkTint(hue, at: .topLeading, strength: 0.18)
    }

    @ViewBuilder private func plot(width w: CGFloat, plotHeight h: CGFloat) -> some View {
        let x = { (t: Double) in EnergyCurveGeometry.x(hour: t, width: w) }
        let y = { (l: Double) in EnergyCurveGeometry.y(level: l, height: h) }
        ZStack(alignment: .topLeading) {
            if !predicted.isEmpty {
                let line = Path { p in
                    for k in 0...72 {
                        let t = EnergyCurveGeometry.startHour + Double(k) * 0.25
                        let pt = CGPoint(x: x(t), y: y(EnergyCurveGeometry.predicted(predicted, at: t) ?? 0))
                        if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                    }
                }
                Path { p in p.addPath(line); p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: 0, y: h)); p.closeSubpath() }
                    .fill(LinearGradient(colors: [hue.opacity(0.28), hue.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                line.stroke(VK.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            }
            let pts = dots.map { CGPoint(x: x($0.hour), y: y(Double($0.energy) / 10)) }
            if pts.count > 1 {
                Path { p in p.move(to: pts[0]); for q in pts.dropFirst() { p.addLine(to: q) } }
                    .stroke(.white, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .shadow(color: hue.opacity(0.9), radius: 6)
            }
            if let now, (EnergyCurveGeometry.startHour...EnergyCurveGeometry.endHour).contains(now) {
                Rectangle().fill(VK.fg.opacity(0.35)).frame(width: 1, height: h).offset(x: x(now))
                Text("most").font(.caption).fontWeight(.semibold).foregroundStyle(VK.ink2)
                    .offset(x: x(now) + 4, y: 0)
            }
            ForEach(dots) { d in
                let on = selected == d.id
                ZStack {
                    Circle().fill(VK.fg).frame(width: on ? 30 : 24)
                    Text("\(d.energy)").font(.system(.footnote, design: .rounded)).fontWeight(.semibold).foregroundStyle(VK.ground)
                }
                .overlay {
                    if d.pending {
                        Circle().stroke(VK.fg.opacity(0.7), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2])).frame(width: (on ? 30 : 24) + 12, height: (on ? 30 : 24) + 12)
                    }
                }
                .shadow(color: hue.opacity(0.8), radius: on ? 10 : 6)
                .frame(width: 44, height: 44).contentShape(Circle())
                .position(x: x(d.hour), y: y(Double(d.energy) / 10))
                .onTapGesture { withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { selected = on ? nil : d.id } }
                .accessibilityElement()
                .accessibilityLabel("energia \(d.energy)\(d.pending ? ", még a telefonon" : "")")
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
            // The day's own moments, as pins on the curve. Every other one is lifted so neighbours do not touch,
            // and a label is dropped where the pin before it is closer than 5 % of the width.
            ForEach(Array(events.enumerated()), id: \.element.id) { i, e in
                let open = pin == e.id
                // Room is measured in points, not in hours: the same two moments fit on a big phone and collide
                // on a small one, and a label that collides is worse than no label (the pin still opens).
                // Neighbours alternate between two rows, so a label only has to clear the pin TWO along; what it
                // must clear is measured in points, because the same two moments fit on a big phone and collide
                // on a small one.
                let before = i < 2 || x(e.hour) - x(events[i - 2].hour) > 80
                let after = i >= events.count - 2 || x(events[i + 2].hour) - x(e.hour) > 80
                let room = before && after
                // Two clearly separate rows, so a label only has to clear the pin two along, not its neighbour.
                let lift: CGFloat = (i % 2 == 0) ? 0 : 34
                let level = predicted.isEmpty ? 0.5 : (EnergyCurveGeometry.predicted(predicted, at: e.hour) ?? 0.5)
                VStack(spacing: 3) {
                    ZStack {
                        Circle().fill(VK.ground.opacity(0.92))
                        Circle().stroke(hue.opacity(open ? 1 : 0.85), lineWidth: open ? 2.2 : 1.4)
                        PCSymbol(vkSymbol(e.glyph)).font(.system(size: (open ? 14 : 12) * 0.85, weight: .semibold)).foregroundStyle(VK.fg).frame(width: open ? 14 : 12, height: open ? 14 : 12)
                    }
                    .frame(width: open ? 32 : 26, height: open ? 32 : 26)
                    .shadow(color: open ? hue.opacity(0.7) : .black.opacity(0.35), radius: open ? 9 : 4)
                    if room {
                        Text(e.label).font(.caption).foregroundStyle(VK.fg.opacity(0.7))
                            .fixedSize().shadow(color: VK.shade(0.5), radius: 3)
                    }
                }
                .position(x: min(w - 24, max(24, x(e.hour))), y: max(20, y(level) - 26 - lift))
                .contentShape(Rectangle())
                .onTapGesture { pin = open ? nil : e.id }
                .animation(.spring(response: 0.28, dampingFraction: 0.8), value: open)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(e.label)\(e.detail.isEmpty ? "" : ", \(e.detail)")")
                .accessibilityAddTraits(.isButton)
            }
            ForEach([6, 9, 12, 15, 18, 21, 24], id: \.self) { hr in
                Text(String(format: "%02d", hr % 24)).font(.caption).foregroundStyle(VK.fg.opacity(0.4))
                    .position(x: min(w - 8, max(8, x(Double(hr)))), y: h + 12)
                    .accessibilityHidden(true)
            }
        }
    }

    private func legend(dashed: Bool, _ text: String) -> some View {
        HStack(spacing: 6) {
            Path { p in p.move(to: CGPoint(x: 0, y: 4)); p.addLine(to: CGPoint(x: 18, y: 4)) }
                .stroke(VK.fg.opacity(dashed ? 0.5 : 1), style: StrokeStyle(lineWidth: dashed ? 1.5 : 2, dash: dashed ? [3, 3] : []))
                .frame(width: 18, height: 8)
            Text(text).font(.footnote).foregroundStyle(VK.ink2)
        }
    }
}

/// The detail of one check-in (spec §5.2): its answers in three columns, the optional sentence, then "AZ ÓRÁD EKKOR":
/// pulzus · HRV (with "lejjebb") · lépés · alvás.
public struct VKCheckInDetail: View {
    let heading: String, pending: Bool, answers: [CheckInDetailAnswer], note: String?, snapshot: CheckInSnapshotFigures

    public init(heading: String, pending: Bool, answers: [CheckInDetailAnswer], note: String?, snapshot: CheckInSnapshotFigures) {
        self.heading = heading; self.pending = pending; self.answers = answers; self.note = note; self.snapshot = snapshot
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text(vkSentence(heading)).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                Spacer(minLength: 0)
                if pending {
                    PCSymbol(vkSymbol("offline")).font(.system(size: (14) * 0.85, weight: .semibold)).foregroundStyle(VK.ink2).frame(width: 14, height: 14)
                    Text("még a telefonon").font(.footnote).foregroundStyle(VK.ink2)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), alignment: .leading, spacing: 10) {
                ForEach(answers.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(answers[i].value ?? "—").font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.fg)
                        Text(answers[i].label).font(.footnote).foregroundStyle(VK.ink3).lineLimit(1).minimumScaleFactor(0.8)
                        if let detail = answers[i].detail {
                            Text(detail).font(.footnote).foregroundStyle(VK.fg.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if let note, !note.isEmpty {
                Text("„\(note)”").font(.body).foregroundStyle(VK.fg.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Rectangle().fill(VK.fg.opacity(0.08)).frame(height: 0.5)
            Text(vkSentence("AZ ÓRÁD EKKOR")).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            HStack(spacing: 0) {
                cell("heart-cream", snapshot.hr.map(String.init) ?? "—", "pulzus")
                cell("spark-cream", snapshot.hrv.map { String(Int($0.rounded())) } ?? "—",
                     snapshotHrvLabel(hrv: snapshot.hrv, usual: snapshot.hrvUsual))
                cell("shoe-cream", snapshot.steps ?? "—", "lépés")
                cell("moon-cream", snapshotSleep(minutes: snapshot.sleepMinutes), "alvás")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { VKCardBackground() }
        .vkTint(VK.regen, at: .topLeading, strength: 0.16)
    }

    private func cell(_ glyph: String, _ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                PCSymbol(vkSymbol(glyph)).font(.system(size: (13) * 0.85, weight: .semibold)).foregroundStyle(VK.fg.opacity(0.8)).frame(width: 13, height: 13)
                Text(value).font(.body).fontWeight(.medium).foregroundStyle(VK.fg).lineLimit(1).minimumScaleFactor(0.7)
            }
            Text(label).font(.caption).foregroundStyle(VK.ink3).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

