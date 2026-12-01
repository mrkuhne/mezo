import SwiftUI
import Observation
import BoopDesign

// The ceremony's one pass and its stage: sky, rays, orb and star arc (mezo-r36n9.240.6, look approved in #157).

// MARK: - The pass

/// One pass from start to settled. It owns the clock's start, the end and the single haptic; what is on screen is a
/// function of `time(at:)`. The meal sheet uses it too.
@MainActor @Observable
final class CeremonyPass {
    private(set) var settled: Bool
    /// Goes to 1 when the haptic plays, and never further.
    private(set) var hapticCount = 0

    private let total: TimeInterval
    private let hapticAt: TimeInterval
    /// No haptic at all: the review, or a result without stars.
    private let silent: Bool
    @ObservationIgnored private var start: Date?
    /// DEBUG stills and slow motion (`CeremonyPreview`).
    private let slow: Double
    let frozenAt: Double?

    /// `still`: the final state at once (Reduce Motion, review).
    init(total: TimeInterval, hapticAt: TimeInterval, still: Bool, silent: Bool,
         slow: Double = 1, frozenAt: Double? = nil) {
        self.total = total; self.hapticAt = hapticAt; self.silent = silent
        self.slow = max(slow, 0.01); self.frozenAt = frozenAt
        settled = still && frozenAt == nil
    }

    /// Whether the frame clock may rest.
    var paused: Bool { settled || frozenAt != nil }

    func time(at date: Date) -> Double {
        if let frozenAt { return frozenAt }
        if settled { return total }
        guard let start else { return 0 }
        return min(total, max(0, date.timeIntervalSince(start) / slow))
    }

    /// Only the first call starts it: coming back to the page never replays it.
    func begin(at date: Date) {
        guard start == nil else { return }
        start = date
        if settled { play() }
    }

    /// A tap during the pass only finishes it.
    func skip() {
        guard !settled, frozenAt == nil else { return }
        play()
        settled = true
    }

    /// The pass has come to second `t`.
    func reached(_ t: Double) {
        guard !settled else { return }
        if t >= hapticAt { play() }
        if t >= total { settled = true }
    }

    /// Runs the pass: waits for the haptic's beat, then for the moment the frame clock stops.
    func run() async {
        begin(at: Date())
        guard frozenAt == nil else { return }
        for moment in [hapticAt, total] where !settled {
            let left = (moment - time(at: Date())) * slow
            if left > 0 { try? await Task.sleep(for: .seconds(left)) }
            guard !Task.isCancelled else { return }
            reached(moment)
        }
    }

    private func play() {
        guard !silent, hapticCount == 0 else { return }
        hapticCount = 1
    }
}

/// A part that arrives with the pass. Only its opacity, size and place follow the frames: the content itself is
/// built once, so its text and buttons stay the same views during the whole pass.
struct CeremonyArrival: ViewModifier {
    let pass: CeremonyPass
    let from: Double, length: Double
    /// The fade may be quicker than the movement.
    var fade: Double?
    var rise: CGFloat = 0
    var grow: CGFloat = 0
    /// A warm glow that settles in with the part.
    var glow: Color?
    /// A fully clear view is left out of VoiceOver, and every value must be readable from the start. With VoiceOver on
    /// the part therefore stays just above UIKit's 0.01 limit; otherwise nothing of the result shows before its moment.
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    func body(content: Content) -> some View {
        TimelineView(.animation(paused: pass.paused)) { timeline in
            let t = pass.time(at: timeline.date)
            let p = CeremonyClock.ramp(t, from: from, length: length)
            content
                .shadow(color: glow?.opacity(p) ?? .clear, radius: glow == nil ? 0 : 20)
                .opacity(max(voiceOver ? 0.011 : 0, CeremonyClock.ramp(t, from: from, length: fade ?? length)))
                .scaleEffect(1 - grow * (1 - p))
                .offset(y: (1 - p) * rise)
        }
    }
}

// MARK: - The stage

/// Where the orb and the stars are, in points from the stage's top.
struct CeremonyStage {
    let k: CGFloat
    let hasStars: Bool
    /// Star sizes and their angle on the arc, left to right.
    static let sizes: [CGFloat] = [48, 62, 86, 62, 48]
    static let angles: [Double] = [-63, -33, 0, 33, 63]

    var orb: CGFloat { 150 * k }
    var radius: CGFloat { 152 * k }
    var orbY: CGFloat { hasStars ? 43 * k + radius : orb / 2 + 64 }
    var height: CGFloat { orbY + orb / 2 + 14 }

    func star(_ i: Int) -> CGPoint {
        let a = Self.angles[i] * .pi / 180
        return CGPoint(x: sin(a) * radius, y: orbY - cos(a) * radius)
    }
}

/// The painted stage. It is the only part of the page that is redrawn on every frame, and it stops with the pass.
struct CeremonyStageView: View {
    let stage: CeremonyStage
    let ratio: Double?, stars: Double?
    let hue: Hue
    let pass: CeremonyPass
    let width: CGFloat, top: CGFloat

    var body: some View {
        TimelineView(.animation(paused: pass.paused)) { timeline in
            scene(pass.time(at: timeline.date))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func scene(_ t: Double) -> some View {
        let ratio = ratio ?? 0
        let rise = CeremonyClock.ease(t / CeremonyClock.starsEnd)
        let warm = stars == nil ? 0.45 : 0.55 + 0.45 * ratio
        let skyHeight = (top + stage.orbY + stage.orb * 0.2) / 0.62
        let orbY = top + stage.orbY + (1 - rise) * 120 * stage.k
        let center = width / 2
        return ZStack(alignment: .top) {
            CeremonyLand(hue: hue).equatable().padding(.horizontal, -30).frame(width: width, height: skyHeight)
            // Night over the sky: it thins as the orb comes up. The top stays deep, so the gold has something to
            // shine against.
            LinearGradient(colors: [Color(hex: 0x0B1030), Color(hex: 0x1B1638), Color(hex: 0x0D1218)],
                           startPoint: .top, endPoint: .bottom)
                .opacity(0.94 - 0.94 * rise * warm)
                .frame(height: skyHeight)
            LinearGradient(stops: [.init(color: Color(hex: 0x0D1136).opacity(0.86), location: 0),
                                   .init(color: Color(hex: 0x1E1B48).opacity(0.62), location: 0.36),
                                   .init(color: .clear, location: 0.62)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: skyHeight)
            // The sun's own light, behind the orb.
            CeremonyRays().equatable()
                .frame(width: 540 * stage.k, height: 540 * stage.k)
                .scaleEffect(0.6 + 0.4 * rise)
                .rotationEffect(.degrees(-8 + 8 * rise))
                .opacity(rise * warm * 0.9)
                .position(x: center, y: orbY)
                .frame(height: skyHeight)
            StillOrb(palette: hue.orb, size: stage.orb, level: stars == nil ? 0 : ratio * rise)
                .saturation(stars == nil ? 0.45 : 1.15)
                .brightness(stars == nil ? 0 : 0.07 * rise)
                .background {
                    Circle().fill(RadialGradient(colors: [Color(hex: 0xFFD98C).opacity(0.8 * warm), hue.glow.opacity(0.3), .clear],
                                                 center: .center, startRadius: stage.orb * 0.3, endRadius: stage.orb * 0.9))
                        .frame(width: stage.orb * 1.8, height: stage.orb * 1.8)
                        .opacity(rise)
                }
                .position(x: center, y: orbY)
                .frame(height: skyHeight)
            // The near hills again, softly masked, in front of the orb: it comes up out of them.
            CeremonyLand(hue: hue).equatable().padding(.horizontal, -30).frame(width: width, height: skyHeight)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0.66), .init(color: .black, location: 0.76)],
                                     startPoint: .top, endPoint: .bottom))
            LinearGradient(stops: [.init(color: .clear, location: 0.56),
                                   .init(color: NK.ground.opacity(0.55), location: 0.68),
                                   .init(color: NK.ground, location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: skyHeight)
            if let stars {
                starArc(stars: stars, t: t, center: center).frame(height: skyHeight)
            }
        }
        .frame(width: width, height: skyHeight, alignment: .top)
        .clipped()
    }

    private func starArc(stars: Double, t: Double, center: CGFloat) -> some View {
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                let p = stage.star(i)
                IgnitingStar(target: StarFill.of(stars, at: i), size: CeremonyStage.sizes[i] * stage.k,
                             age: CeremonyClock.workoutLights(i, stars: stars).map { t - $0 })
                    .rotationEffect(.degrees(CeremonyStage.angles[i] * 0.3))
                    .position(x: center + p.x, y: top + p.y)
            }
            if t < CeremonyClock.workoutTotal { StarSparks(bursts: bursts(stars: stars, t: t, center: center)) }
        }
    }

    private func bursts(stars: Double, t: Double, center: CGFloat) -> [(at: CGPoint, age: Double, power: Double)] {
        let spots = (0..<5).map { i in
            let p = stage.star(i)
            return CGPoint(x: center + p.x, y: top + p.y)
        }
        var out = (0..<5).compactMap { i -> (at: CGPoint, age: Double, power: Double)? in
            guard let lit = CeremonyClock.workoutLights(i, stars: stars), t > lit else { return nil }
            return (spots[i], t - lit, Double(CeremonyStage.sizes[i] / 62 * stage.k))
        }
        // Five out of five: the whole arc throws one more shower together.
        if stars == 5, t > CeremonyClock.fiveStarBurst {
            out += spots.map { ($0, t - CeremonyClock.fiveStarBurst, Double(1.7 * stage.k)) }
        }
        return out
    }
}

/// The painted land, drawn once: its inputs never change during the pass.
struct CeremonyLand: View, Equatable {
    let hue: Hue
    nonisolated static func == (a: CeremonyLand, b: CeremonyLand) -> Bool { a.hue == b.hue }
    var body: some View { PaintedLandscape(hue: hue) }
}

private struct CeremonyRays: View, Equatable {
    nonisolated static func == (a: CeremonyRays, b: CeremonyRays) -> Bool { true }
    var body: some View {
        Canvas { ctx, s in
            let c = CGPoint(x: s.width / 2, y: s.height / 2), r = s.width / 2
            ctx.blendMode = .plusLighter
            ctx.addFilter(.blur(radius: 7))
            for i in 0..<18 {
                let a = Double(i) / 18 * 2 * .pi, half = 0.045 + 0.04 * abs(sin(Double(i) * 2.4))
                let reach = r * (0.72 + 0.28 * abs(cos(Double(i) * 1.7)))
                var p = Path()
                p.move(to: c)
                p.addLine(to: CGPoint(x: c.x + cos(a - half) * reach, y: c.y + sin(a - half) * reach))
                p.addLine(to: CGPoint(x: c.x + cos(a + half) * reach, y: c.y + sin(a + half) * reach))
                p.closeSubpath()
                ctx.fill(p, with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE2A0).opacity(0.42), Color(hex: 0xFFC070).opacity(0)]),
                                                  center: c, startRadius: r * 0.2, endRadius: reach))
            }
        }
    }
}
