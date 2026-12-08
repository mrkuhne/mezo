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
                        Image(systemName: vkSymbol(e.glyph)).font(.system(size: (15) * 0.85, weight: .semibold)).foregroundStyle(hue).frame(width: 15, height: 15)
                        Text(e.detail.isEmpty ? e.label : e.detail).font(.footnote).foregroundStyle(.white.opacity(0.82))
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
                Rectangle().fill(.white.opacity(0.35)).frame(width: 1, height: h).offset(x: x(now))
                Text("most").font(.caption).fontWeight(.semibold).foregroundStyle(VK.ink2)
                    .offset(x: x(now) + 4, y: 0)
            }
            ForEach(dots) { d in
                let on = selected == d.id
                ZStack {
                    Circle().fill(.white).frame(width: on ? 30 : 24)
                    Text("\(d.energy)").font(.system(.footnote, design: .rounded)).fontWeight(.semibold).foregroundStyle(VK.ground)
                }
                .overlay {
                    if d.pending {
                        Circle().stroke(.white.opacity(0.7), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2])).frame(width: (on ? 30 : 24) + 12, height: (on ? 30 : 24) + 12)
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
                        Image(systemName: vkSymbol(e.glyph)).font(.system(size: (open ? 14 : 12) * 0.85, weight: .semibold)).foregroundStyle(.white).frame(width: open ? 14 : 12, height: open ? 14 : 12)
                    }
                    .frame(width: open ? 32 : 26, height: open ? 32 : 26)
                    .shadow(color: open ? hue.opacity(0.7) : .black.opacity(0.35), radius: open ? 9 : 4)
                    if room {
                        Text(e.label).font(.caption).foregroundStyle(.white.opacity(0.7))
                            .fixedSize().shadow(color: .black.opacity(0.5), radius: 3)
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
                Text(String(format: "%02d", hr % 24)).font(.caption).foregroundStyle(.white.opacity(0.4))
                    .position(x: min(w - 8, max(8, x(Double(hr)))), y: h + 12)
                    .accessibilityHidden(true)
            }
        }
    }

    private func legend(dashed: Bool, _ text: String) -> some View {
        HStack(spacing: 6) {
            Path { p in p.move(to: CGPoint(x: 0, y: 4)); p.addLine(to: CGPoint(x: 18, y: 4)) }
                .stroke(.white.opacity(dashed ? 0.5 : 1), style: StrokeStyle(lineWidth: dashed ? 1.5 : 2, dash: dashed ? [3, 3] : []))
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
                    Image(systemName: vkSymbol("offline")).font(.system(size: (14) * 0.85, weight: .semibold)).foregroundStyle(VK.ink2).frame(width: 14, height: 14)
                    Text("még a telefonon").font(.footnote).foregroundStyle(VK.ink2)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), alignment: .leading, spacing: 10) {
                ForEach(answers.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(answers[i].value ?? "—").font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(.white)
                        Text(answers[i].label).font(.footnote).foregroundStyle(VK.ink3).lineLimit(1).minimumScaleFactor(0.8)
                        if let detail = answers[i].detail {
                            Text(detail).font(.footnote).foregroundStyle(.white.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if let note, !note.isEmpty {
                Text("„\(note)”").font(.body).foregroundStyle(.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Rectangle().fill(.white.opacity(0.08)).frame(height: 0.5)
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
                Image(systemName: vkSymbol(glyph)).font(.system(size: (13) * 0.85, weight: .semibold)).foregroundStyle(.white.opacity(0.8)).frame(width: 13, height: 13)
                Text(value).font(.body).fontWeight(.medium).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
            }
            Text(label).font(.caption).foregroundStyle(VK.ink3).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - One tap = one answer

/// Ten level dots with their numbers, lit up to the answer in the hue; a tap picks one (the evening's energy, the
/// day's rating).
public struct VKLevelRow: View {
    let hue: Color, value: Int?, count: Int, size: CGFloat, onPick: (Int) -> Void

    public init(hue: Color, value: Int?, count: Int = 10, size: CGFloat = 26, onPick: @escaping (Int) -> Void) {
        self.hue = hue; self.value = value; self.count = count; self.size = size; self.onPick = onPick
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(1...max(1, count), id: \.self) { k in
                let on = value.map { k <= $0 } ?? false
                VStack(spacing: 5) {
                    Circle().fill(on ? AnyShapeStyle(hue.opacity(0.35 + 0.65 * Double(k) / Double(count))) : AnyShapeStyle(VK.track))
                        .frame(width: size, height: size)
                        .overlay(Circle().strokeBorder(.white.opacity(value == k ? 0.9 : 0), lineWidth: 1.5))
                        .shadow(color: on ? hue.opacity(0.5) : .clear, radius: value == k ? 8 : 4)
                        .scaleEffect(value == k ? 1.15 : 1)
                    Text("\(k)").font(.system(.footnote, design: .rounded)).fontWeight(value == k ? .semibold : .regular)
                        .foregroundStyle(value == k ? VK.ink : VK.ink3)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { onPick(k) }
                .accessibilityElement()
                .accessibilityLabel("\(k)")
                .accessibilityAddTraits(value == k ? [.isButton, .isSelected] : .isButton)
            }
        }
        .sensoryFeedback(.selection, trigger: value)
    }
}

// MARK: - Offline

/// "Saved on the phone, sent when there is net" — one quiet line, never a blocker.
public struct VKOfflineChip: View {
    let text: String
    public init(_ text: String = "Nincs net · a telefonon van, elküldöm, amint lesz") { self.text = text }
    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: vkSymbol("offline")).font(.system(size: (16) * 0.85, weight: .semibold)).foregroundStyle(.white.opacity(0.8)).frame(width: 16, height: 16)
            Text(text).font(.footnote).fontWeight(.medium).foregroundStyle(.white.opacity(0.8)).lineLimit(2).multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 34)
        .background(Capsule().fill(.white.opacity(0.08)))
        .overlay(Capsule().stroke(.white.opacity(0.12)))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Voice or type

/// One tap to talk, one to stop — or type it in the "Vagy írd be…" field under the mic (spec §5.4); typed text needs no
/// transcription. The row only shows the phase; the app owns the recording.
public struct VKVoiceRecorderRow: View {
    let phase: VoiceRowPhase, prompt: String, micEnabled: Bool, onMic: () -> Void, onTyped: (String) -> Void
    @State private var draft = ""
    @FocusState private var typing: Bool

    public init(phase: VoiceRowPhase, prompt: String, micEnabled: Bool = true, onMic: @escaping () -> Void,
                onTyped: @escaping (String) -> Void) {
        self.phase = phase; self.prompt = prompt; self.micEnabled = micEnabled; self.onMic = onMic; self.onTyped = onTyped
    }

    private var recording: Bool { if case .recording = phase { true } else { false } }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Button {
                    typing = false
                    onMic()
                } label: {
                    ZStack {
                        Circle().fill(recording ? .white : .white.opacity(0.1))
                        Circle().stroke(.white.opacity(0.25))
                        if recording { RoundedRectangle(cornerRadius: 4).fill(VK.ground).frame(width: 18, height: 18) }
                        else { Image(systemName: vkSymbol("mic")).font(.system(size: (26) * 0.85, weight: .semibold)).foregroundStyle(.white).frame(width: 26, height: 26) }
                    }
                    .frame(width: 62, height: 62)
                }
                .buttonStyle(.plain)
                .disabled(!micEnabled || !(phase == .idle || recording))
                .opacity(micEnabled ? 1 : 0.45)
                .accessibilityLabel(recording ? "Felvétel leállítása" : "Felvétel indítása")
                VStack(alignment: .leading, spacing: 4) { caption }
                Spacer(minLength: 0)
            }
            if phase == .idle {
                HStack(spacing: 10) {
                    TextField("", text: $draft, prompt: Text("Vagy írd be…").foregroundStyle(VK.ink3), axis: .vertical)
                        .lineLimit(1...5).font(.subheadline).foregroundStyle(.white).tint(.white)
                        .focused($typing).submitLabel(.done)
                        .onSubmit(commitTyped)
                    if !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button(action: commitTyped) {
                            Image(systemName: "arrow.up").font(.system(size: 14, weight: .bold)).foregroundStyle(VK.ground)
                                .frame(width: 32, height: 32).background(Circle().fill(.white))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Elküldöm")
                    }
                }
                .padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 8)
                .frame(minHeight: 46)
                .background(RoundedRectangle(cornerRadius: 23, style: .continuous).fill(.white.opacity(0.08)))
                .transition(.opacity)
            }
            if case .saved(let text?, _) = phase {
                Text("„\(text)”").font(.body).lineSpacing(3).foregroundStyle(.white.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: phase)
    }

    @ViewBuilder private var caption: some View {
        switch phase {
        case .recording(let seconds):
            VKVoiceWave().frame(height: 26)
            Text(String(format: "%d:%02d · koppints, ha kész", seconds / 60, seconds % 60))
                .font(.footnote).foregroundStyle(VK.ink2)
        case .transcribing:
            Text("Leírom…").font(.subheadline).fontWeight(.medium).foregroundStyle(.white)
        case .saved(let text, let typed):
            Text(typed ? "Elmentve" : (text == nil ? "Felvétel elmentve" : "Leírtam")).font(.subheadline).fontWeight(.medium).foregroundStyle(.white)
            Text(text == nil ? "szöveggé alakítom, amint lesz net" : "a nap mellé kerül").font(.footnote).foregroundStyle(VK.ink3)
        case .idle:
            Text(prompt).font(.body).fontWeight(.medium).foregroundStyle(.white)
            Text("ha van kedved · mondd be vagy írd le").font(.footnote).foregroundStyle(VK.ink3)
        }
    }

    private func commitTyped() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        typing = false
        draft = ""
        onTyped(text)
    }
}


/// The recording's moving bars (still under reduced motion).
struct VKVoiceWave: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { tl in
            let t = reduceMotion ? 1.0 : tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 3) {
                ForEach(0..<26, id: \.self) { i in
                    let v = 0.25 + 0.75 * abs(sin(t * 5 + Double(i) * 0.7) * cos(t * 2.3 + Double(i) * 0.31))
                    Capsule().fill(VK.ink.opacity(0.85)).frame(width: 3, height: 26 * v)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
