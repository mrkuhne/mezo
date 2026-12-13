import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// Atlas · Zúzmara — the check-in family's small private pieces (mezo-r36n9.439, slices 2–3): the winter window with
// its veil, the step dots, the frost tick dial, the segmented control, boxed numbers, the frost track, the voice row.
// A parallel agent builds kit versions of some of these; we consolidate later — hence the `ZMCheckin` prefix.

// MARK: - the window

/// A winter window for a full-screen check-in page: the drawn scene with the given weather, a scrim at the top (so the
/// bar's white marks read over snow) and a slate veil at the bottom (so the words read), bottom corners rounded. It
/// reaches under the status bar: `height` includes the top inset, and `content` is laid over the whole of it.
struct ZMCheckinWindow<Content: View>: View {
    let scene: ZMScene
    let weather: ZMWeather
    let height: CGFloat
    var veil: Double = 0.66
    @ViewBuilder let content: Content

    var body: some View {
        ZStack(alignment: .bottom) {
            ZMWindowArt(scene: scene, weather: weather)
                .frame(maxWidth: .infinity).frame(height: height).clipped()
            LinearGradient(colors: [zmCheckinSlate(0.40), .clear], startPoint: .top, endPoint: .init(x: 0.5, y: 0.30))
                .allowsHitTesting(false)
            LinearGradient(stops: [.init(color: .clear, location: 0.30),
                                   .init(color: zmCheckinSlate(veil * 0.45), location: 0.62),
                                   .init(color: zmCheckinSlate(veil), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .allowsHitTesting(false)
            content.foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity).frame(height: height)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30, style: .continuous))
        .overlay {
            UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 1)
        }
        .shadow(color: ZM.milkShade, radius: 10, y: 4)
    }
}

/// A frosted capsule for white words on a window (the weather word, a time, „Most csak ennyi").
struct ZMCheckinGlassCapsule<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        content
            .padding(.horizontal, 12).frame(minHeight: 34)
            .background(Capsule().fill(zmCheckinSlate(0.34)))
            .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1))
            .foregroundStyle(.white)
    }
}

// MARK: - step dots

/// The reference's dotted step bar: a dot per question, the current one a short capsule, the done ones filled.
struct ZMCheckinSteps: View {
    let count: Int
    let index: Int
    var onWindow = true
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<max(1, count), id: \.self) { k in
                Capsule()
                    .fill(k == index ? Color.white : (k < index ? Color.white.opacity(0.85) : Color.white.opacity(0.32)))
                    .frame(width: k == index ? 16 : 6, height: 6)
            }
        }
        .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: index)
        .accessibilityElement()
        .accessibilityLabel("\(index + 1). kérdés a \(count)-ból")
    }
}

// MARK: - buttons

/// A wide capsule button of the check-in pages: primary (glacier) or quiet (outline).
struct ZMCheckinButton: View {
    let title: String
    var primary = true
    var width: CGFloat? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(primary ? ZM.onSlate : ZM.ink)
                .frame(maxWidth: width == nil ? .infinity : width).frame(minHeight: 50)
                .background {
                    if primary { Capsule().fill(ZM.glacier) }
                    else { Capsule().strokeBorder(ZM.frost, lineWidth: 1).background(Capsule().fill(ZM.milk.opacity(0.6))) }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(ZMPressStyle())
    }
}

// MARK: - the segmented control

/// The reference's segment button: a sunk track, the chosen segment a glacier pill that slides.
struct ZMCheckinSegment: View {
    let options: [(id: String, label: String)]
    let selection: String?
    let onPick: (String) -> Void
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.id) { o in
                let on = selection == o.id
                Button { withAnimation(ZMMotion.resolve(ZMMotion.component, reduce: reduce)) { onPick(o.id) } } label: {
                    Text(o.label).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(on ? ZM.onSlate : ZM.ink2)
                        .frame(maxWidth: .infinity).frame(minHeight: 40)
                        .background {
                            if on { Capsule().fill(ZM.glacier).matchedGeometryEffect(id: "seg", in: ns) }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(3)
        .background(Capsule().fill(ZM.sunk))
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - boxed number, frost track

/// A figure in a thin-framed box (the reference's boxed list).
struct ZMCheckinBoxed: View {
    let text: String
    var tint: Color? = nil
    var body: some View {
        Text(text)
            .font(.system(.title3, weight: .light).monospacedDigit())
            .foregroundStyle(tint ?? ZM.ink)
            .lineLimit(1).minimumScaleFactor(0.6)
            .padding(.horizontal, 10).frame(minWidth: 56, minHeight: 42)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(ZM.sunk.opacity(0.5)))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(ZM.frost, lineWidth: 1))
    }
}

/// A ten-step frost track: ten ticks, lit to `value` (nil = none). Decorative, the number beside it is the answer.
struct ZMCheckinTrack: View {
    let value: Int?
    var height: CGFloat = 22
    var lit: Color = ZM.glacier
    var dim: Color = ZM.frost
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...10, id: \.self) { k in
                let on = (value ?? 0) >= k
                let here = value == k
                Capsule().fill(on ? lit : dim)
                    .frame(width: 3, height: here ? height : height * 0.66)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: height)
        .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: value)
        .accessibilityHidden(true)
    }
}

/// A tappable ten-step frost track (the evening's energy): tap a tick, VoiceOver adjustable.
struct ZMCheckinPickTrack: View {
    let value: Int?
    let label: String
    let onPick: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...10, id: \.self) { k in
                let on = (value ?? 0) >= k
                VStack(spacing: 4) {
                    Capsule().fill(on ? ZM.glacier : ZM.frost).frame(width: 3, height: value == k ? 26 : 18)
                    Text("\(k)").font(.caption2.weight(value == k ? .semibold : .regular)).monospacedDigit()
                        .foregroundStyle(value == k ? ZM.ink : ZM.ink3)
                }
                .frame(maxWidth: .infinity).frame(minHeight: 44)
                .contentShape(Rectangle())
                .onTapGesture { onPick(k) }
            }
        }
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(value.map { "\($0) a 10-ből" } ?? "még nincs megadva")
        .accessibilityAdjustableAction { dir in
            let v = value ?? 5
            switch dir {
            case .increment: onPick(min(10, v + 1))
            case .decrement: onPick(max(1, v - 1))
            @unknown default: break
            }
        }
    }
}

// MARK: - the frost tick dial

/// Ticks along the 270° arc that starts at 135° (bottom-left), `count` + 1 of them, every fifth long; lit up to
/// `fraction` (animatable). `onlyLit` draws just the lit ones.
struct ZMCheckinArcTicks: Shape {
    static let count = 45
    var fraction: Double
    var onlyLit: Bool
    var animatableData: Double { get { fraction } set { fraction = newValue } }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let lastLit = Int((fraction * Double(Self.count)).rounded())
        for i in 0...Self.count {
            if onlyLit && i > lastLit { break }
            let a = (135 + 270 * Double(i) / Double(Self.count)) * .pi / 180
            let long = i % 5 == 0
            let r0 = r - (long ? 13 : 8)
            p.move(to: CGPoint(x: c.x + cos(a) * r0, y: c.y + sin(a) * r0))
            p.addLine(to: CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r))
        }
        return p
    }
}

/// The check-in's answer dial in the Zúzmara look: a ring of frost ticks lit up to the answer, a bright notch at the
/// value, the item's own figure small in the middle (white and glacier blue), the value as a thin numeral in the
/// ring's open gap. The touch maths are `CheckinDial`'s, line for line: drag up/down (26 pt a step) or tap a point of
/// the arc (`CheckinDial.tapValue`), a firm haptic click each step, VoiceOver adjustable ±1.
struct ZMCheckinTickDial: View {
    let value: Int
    let label: String
    /// The ring's diameter; the touch area is `size × 1.1` by `size × 1.05` around it, as in `CheckinDial`.
    let size: CGFloat
    var low: String? = nil
    var high: String? = nil
    /// False while nothing is picked yet (the evening balance): no tick is lit, VoiceOver hears „még nincs megadva".
    var chosen = true
    var figure: CheckinFigure.Kind? = nil
    var variant: String? = nil
    var showsNumeral = true
    let onChange: (Int) -> Void
    @State private var dragBase: Int?
    @State private var click = UIImpactFeedbackGenerator(style: .rigid)
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.colorScheme) private var scheme

    private var fraction: Double { chosen ? Double(value - 1) / 9 : 0 }

    private func set(_ next: Int) {
        guard next != value else { return }
        click.impactOccurred(intensity: 1.0)
        click.prepare()
        onChange(next)
    }

    var body: some View {
        ZStack {
            ring
            if let figure {
                let k = size * 0.50 / 140
                CheckinFigure(kind: figure, value: chosen ? value : 5, hue: ZM.glacier, variant: variant)
                    .saturation(0.18).brightness(scheme == .dark ? 0.02 : -0.10).contrast(1)
                    .scaleEffect(k)
                    .frame(width: 140 * k, height: 140 * k)
                    .offset(y: -size * 0.03)
                    .opacity(chosen ? 1 : 0.7)
            }
            if showsNumeral {
                ZMNumeral(chosen ? "\(value)" : "–", size: max(26, size * 0.17))
                    .offset(y: size * 0.38)
            }
        }
        .frame(width: size * 1.1, height: size * 1.05)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { g in
                    if abs(g.translation.height) < 4 && abs(g.translation.width) < 4 { if dragBase == nil { click.prepare() }; dragBase = value; return }
                    let base = dragBase ?? value
                    let next = min(10, max(1, base - Int((g.translation.height / 26).rounded())))
                    if next != value { withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { set(next) } }
                }
                .onEnded { g in
                    defer { dragBase = nil }
                    guard abs(g.translation.height) < 4 && abs(g.translation.width) < 4 else { return }
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { set(CheckinDial.tapValue(g.location, size: size)) }
                }
        )
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(CheckinDial.spokenValue(value, chosen: chosen))
        .accessibilityHint(low.flatMap { l in high.map { CheckinDial.anchorsHint(low: l, high: $0) } } ?? "")
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: set(min(10, value + 1))
            case .decrement: set(max(1, value - 1))
            @unknown default: break
            }
        }
    }

    private var ring: some View {
        ZStack {
            ZMCheckinArcTicks(fraction: 1, onlyLit: false)
                .stroke(ZM.frost, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            ZMCheckinArcTicks(fraction: fraction, onlyLit: true)
                .stroke(ZM.glacier, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                .shadow(color: ZM.glacier.opacity(0.35), radius: 3)
            if chosen { notch }
        }
        .frame(width: size, height: size)
        .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: fraction)
    }

    /// The bright dot just outside the last lit tick.
    private var notch: some View {
        let a = (135 + 270 * fraction) * .pi / 180
        let r = size / 2 + 7
        return Circle().fill(ZM.glacier)
            .frame(width: 7, height: 7)
            .shadow(color: ZM.glacier.opacity(0.6), radius: 4)
            .offset(x: cos(a) * r, y: sin(a) * r)
    }
}

// MARK: - the voice row

/// One tap to talk, one to stop — or type it in the field under the mic; typed text needs no transcription. The row
/// only shows the phase (`VoiceRowPhase`); the screen owns the recording. `VKVoiceRecorderRow`'s behaviour in the
/// Zúzmara look.
struct ZMCheckinVoiceRow: View {
    let phase: VoiceRowPhase
    let prompt: String
    var hint = "ha van kedved · mondd be vagy írd le"
    let micEnabled: Bool
    let onMic: () -> Void
    let onTyped: (String) -> Void
    @State private var draft = ""
    @FocusState private var typing: Bool

    private var recording: Bool { if case .recording = phase { true } else { false } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Button {
                    typing = false
                    onMic()
                } label: {
                    ZStack {
                        Circle().fill(recording ? ZM.glacier : ZM.sunk)
                        Circle().strokeBorder(recording ? ZM.glacier : ZM.frost, lineWidth: 1)
                        if recording { RoundedRectangle(cornerRadius: 3).fill(ZM.onSlate).frame(width: 16, height: 16) }
                        else { ZMGlyphView(.mic, size: 24, weight: 1.6).foregroundStyle(ZM.glacier) }
                    }
                    .frame(width: 56, height: 56)
                }
                .buttonStyle(ZMPressStyle())
                .disabled(!micEnabled || !(phase == .idle || recording))
                .opacity(micEnabled ? 1 : 0.45)
                .accessibilityLabel(recording ? "Felvétel leállítása" : "Felvétel indítása")
                VStack(alignment: .leading, spacing: 4) { caption }
                Spacer(minLength: 0)
            }
            if phase == .idle {
                HStack(spacing: 10) {
                    TextField("", text: $draft, prompt: Text("Vagy írd be…").foregroundStyle(ZM.ink3), axis: .vertical)
                        .lineLimit(1...5).font(.subheadline).foregroundStyle(ZM.ink).tint(ZM.glacier)
                        .focused($typing).submitLabel(.done)
                        .onSubmit(commitTyped)
                        .accessibilityLabel("Írd be a mondatot")
                    if !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button(action: commitTyped) {
                            ZMGlyphView(.check, size: 16, weight: 2).foregroundStyle(ZM.onSlate)
                                .frame(width: 32, height: 32).background(Circle().fill(ZM.glacier))
                                .frame(width: 44, height: 44).contentShape(Circle())
                        }
                        .buttonStyle(ZMPressStyle())
                        .accessibilityLabel("Elküldöm")
                    }
                }
                .padding(.leading, 16).padding(.trailing, 4).padding(.vertical, 4)
                .frame(minHeight: 46)
                .background(RoundedRectangle(cornerRadius: 23, style: .continuous).fill(ZM.sunk))
                .transition(.opacity)
            }
            if case .saved(let text?, _) = phase {
                Text("„\(text)”").font(.zmVoice).foregroundStyle(ZM.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: phase)
    }

    @ViewBuilder private var caption: some View {
        switch phase {
        case .recording(let seconds):
            ZMCheckinWave().frame(height: 24)
            Text(String(format: "%d:%02d · koppints, ha kész", seconds / 60, seconds % 60))
                .font(.footnote).foregroundStyle(ZM.ink2)
        case .transcribing:
            Text("Leírom…").font(.subheadline.weight(.medium)).foregroundStyle(ZM.ink)
        case .saved(let text, let typed):
            Text(typed ? "Elmentve" : (text == nil ? "Felvétel elmentve" : "Leírtam")).font(.subheadline.weight(.medium))
                .foregroundStyle(ZM.ink)
            Text(text == nil ? "szöveggé alakítom, amint lesz net" : "a nap mellé kerül").font(.footnote).foregroundStyle(ZM.ink3)
        case .idle:
            Text(prompt).font(.body.weight(.medium)).foregroundStyle(ZM.ink)
            Text(hint).font(.footnote).foregroundStyle(ZM.ink3)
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

/// The recording's moving bars (still under Reduce Motion).
private struct ZMCheckinWave: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { tl in
            let t = reduceMotion ? 1.0 : tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 3) {
                ForEach(0..<26, id: \.self) { i in
                    let v = 0.25 + 0.75 * abs(sin(t * 5 + Double(i) * 0.7) * cos(t * 2.3 + Double(i) * 0.31))
                    Capsule().fill(ZM.glacier).frame(width: 3, height: 24 * v)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - quiet rows

/// „Nincs net · a telefonon van" — one quiet line, never a blocker.
struct ZMCheckinOfflineChip: View {
    var text = "Nincs net · a telefonon van, elküldöm, amint lesz"
    var onWindow = false
    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(ZM.watch).frame(width: 7, height: 7)
            Text(text).font(.footnote.weight(.medium)).lineLimit(2).multilineTextAlignment(.leading)
        }
        .foregroundStyle(onWindow ? Color.white : ZM.ink2)
        .padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 34)
        .background(Capsule().fill(onWindow ? zmCheckinSlate(0.34) : ZM.sunk))
        .overlay(Capsule().strokeBorder(onWindow ? Color.white.opacity(0.22) : ZM.frost, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// The quiet row for a write the server did not take: „nem sikerült elküldeni" and *Újra* (`RefusedRow`'s look).
struct ZMCheckinRefusedRow: View {
    var text = "Nem sikerült elküldeni"
    let onRetry: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Text(text).font(.subheadline).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button(action: onRetry) {
                Text("Újra").font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                    .padding(.horizontal, 16).frame(minHeight: 44)
                    .background(Capsule().fill(ZM.sunk))
                    .overlay(Capsule().strokeBorder(ZM.frost, lineWidth: 1))
                    .contentShape(Capsule())
            }
            .buttonStyle(ZMPressStyle())
            .accessibilityLabel("Újra küldöm")
        }
        .accessibilityElement(children: .contain)
    }
}

/// The deep slate of the windows' veils (the kit's `0B1A28`) at an opacity.
func zmCheckinSlate(_ opacity: Double) -> Color {
    Color(.sRGB, red: 11.0 / 255, green: 26.0 / 255, blue: 40.0 / 255, opacity: opacity)
}
