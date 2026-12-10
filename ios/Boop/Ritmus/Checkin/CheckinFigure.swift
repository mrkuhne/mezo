import SwiftUI
import BoopDesign

/// One drawn, moving figure per check-in item (mezo-r36n9.340 spec §5.7, from the approved spike): the value (1–10)
/// changes its state, a time loop keeps it gently alive. Reduce Motion → the value state only. Decorative: hidden from
/// VoiceOver (the dial says the value).

struct CheckinFigure: View {
    enum Kind: CaseIterable {
        case battery, cloud, spring, body, lens, bolt, plate, cookie, moon, muscle, pain, stomach, connect, scale, bulb, dumbbell
    }
    let kind: Kind
    let value: Int          // 1–10
    let hue: Color
    /// Craving kind (EDES/SOS/ZSIROS/BARMIT) or pain region id; nil = default look.
    var variant: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var f: CGFloat { CGFloat(value - 1) / 9 }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate
            ZStack {
                Ellipse().fill(RadialGradient(colors: [.black.opacity(0.32), .clear], center: .center, startRadius: 0, endRadius: 50))
                    .frame(width: 100, height: 16).offset(y: 60)
                figure(t: t)
            }
            .frame(width: 140, height: 140)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: value)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func figure(t: Double) -> some View {
        switch kind {
        case .battery: battery(t)
        case .cloud: cloud(t)
        case .spring: spring(t)
        case .body: bodyFigure(t)
        case .lens: lens(t)
        case .bolt: bolt(t)
        case .plate: plate(t)
        case .cookie: craving(t)
        case .moon: moon(t)
        case .muscle: muscle(t)
        case .pain: pain(t)
        case .stomach: stomach(t)
        case .connect: connect(t)
        case .scale: scale(t)
        case .bulb: bulb(t)
        case .dumbbell: dumbbell(t)
        }
    }

    // MARK: shared bits

    private func gloss(_ w: CGFloat, _ h: CGFloat) -> some View {
        Ellipse().fill(LinearGradient(colors: [.white.opacity(0.85), .white.opacity(0)], startPoint: .top, endPoint: .bottom))
            .frame(width: w, height: h)
    }

    private func shell(_ top: Color, _ bottom: Color) -> LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var silver: LinearGradient { shell(Color(white: 0.97), Color(white: 0.76)) }

    // MARK: energia — battery filling, bubbles rising, a bolt glowing when full

    private func battery(_ t: Double) -> some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 18).fill(silver).frame(width: 70, height: 104)
                .overlay(alignment: .top) { RoundedRectangle(cornerRadius: 5).fill(Color(white: 0.84)).frame(width: 28, height: 12).offset(y: -9) }
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 12).fill(shell(hue.opacity(0.8), hue))
                ForEach(0..<4, id: \.self) { k in
                    let phase = (t * 0.5 + Double(k) * 0.27).truncatingRemainder(dividingBy: 1)
                    Circle().fill(.white.opacity(0.55 * (1 - phase))).frame(width: 7, height: 7)
                        .offset(x: CGFloat(k * 11 - 16), y: -CGFloat(phase) * max(10, 84 * f))
                }
            }
            .frame(width: 56, height: max(10, 88 * f)).clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.bottom, 8)
            .shadow(color: hue.opacity(0.6), radius: 8 * f)
            BoltShape().fill(.white.opacity(f > 0.7 ? 0.65 + 0.3 * sin(t * 4) : 0)).frame(width: 24, height: 38).offset(y: -32)
            gloss(28, 58).offset(x: -15, y: -36).opacity(0.5)
        }
        .frame(width: 70, height: 104)
        .rotationEffect(.degrees(-6 + sin(t * 1.2) * 2))
    }

    // MARK: hangulat — a cloud that clears to sun; rays turn, the cloud drifts

    private func cloud(_ t: Double) -> some View {
        ZStack {
            ZStack {
                ForEach(0..<8, id: \.self) { k in
                    Capsule().fill(Color(red: 1, green: 0.8, blue: 0.3)).frame(width: 5, height: 14).offset(y: -46)
                        .rotationEffect(.degrees(Double(k) * 45 + t * 20))
                }
                .opacity(Double(f))
                Circle().fill(RadialGradient(colors: [Color(red: 1, green: 0.94, blue: 0.55), Color(red: 1, green: 0.62, blue: 0.15)],
                                             center: .topLeading, startRadius: 2, endRadius: 50))
                    .frame(width: 64, height: 64)
                    .shadow(color: .orange.opacity(0.5 * f), radius: 14)
            }
            .offset(x: 16 + 10 * f, y: -18 - 12 * f)
            .opacity(0.3 + 0.7 * f)
            ZStack {
                Circle().frame(width: 54, height: 54).offset(x: -22, y: 6)
                Circle().frame(width: 68, height: 68).offset(x: 6, y: -6)
                Capsule().frame(width: 108, height: 42).offset(y: 18)
            }
            .foregroundStyle(LinearGradient(colors: [Color(white: 1 - 0.35 * (1 - f)), Color(white: 0.74 - 0.3 * (1 - f))],
                                            startPoint: .top, endPoint: .bottom))
            .offset(x: -8 * f + sin(t * 0.8) * 5, y: 8 + 12 * f)
            // a rain drop or two when low
            ForEach(0..<3, id: \.self) { k in
                let phase = (t * 0.9 + Double(k) * 0.33).truncatingRemainder(dividingBy: 1)
                Capsule().fill(Color(red: 0.55, green: 0.7, blue: 1)).frame(width: 4, height: 10)
                    .offset(x: CGFloat(k * 20 - 20), y: 46 + CGFloat(phase) * 20).opacity(f < 0.35 ? (1 - phase) : 0)
            }
        }
    }

    // MARK: feszültség — a coil: tight and trembling when tense, tall and slowly bouncing when calm

    private func spring(_ t: Double) -> some View {
        let tense = f
        let height: CGFloat = 40 + 56 * (1 - tense) + CGFloat(sin(t * (tense > 0.6 ? 18 : 2))) * (tense > 0.6 ? 1.5 : 5)
        let coils = 6
        let step = height / CGFloat(coils)
        return ZStack {
            ForEach(0..<coils, id: \.self) { k in
                Ellipse().stroke(shell(hue.opacity(0.75), hue), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .frame(width: 78, height: 20)
                    .offset(y: -height / 2 + step * (CGFloat(k) + 0.5))
            }
            RoundedRectangle(cornerRadius: 6).fill(silver).frame(width: 96, height: 12).offset(y: -height / 2 - 8)
            RoundedRectangle(cornerRadius: 6).fill(Color(white: 0.7)).frame(width: 96, height: 12).offset(y: height / 2 + 8)
        }
        .offset(x: tense > 0.6 ? CGFloat(sin(t * 23)) * 1.5 : 0)
    }

    // MARK: fizikai fáradtság — a little figure, slumped when tired, upright and swaying when fresh

    private func bodyFigure(_ t: Double) -> some View {
        let slump = (1 - f) * 28
        return ZStack {
            Capsule().fill(silver).frame(width: 46, height: 70).offset(y: 18)
            Circle().fill(shell(Color(white: 1), Color(white: 0.82))).frame(width: 40, height: 40).offset(y: -34 + (1 - f) * 10)
            // arms
            Capsule().fill(Color(white: 0.9)).frame(width: 12, height: 44).rotationEffect(.degrees(f > 0.6 ? -40 - sin(t * 3) * 10 : 8))
                .offset(x: -28, y: f > 0.6 ? -2 : 18)
            Capsule().fill(Color(white: 0.9)).frame(width: 12, height: 44).rotationEffect(.degrees(f > 0.6 ? 40 + sin(t * 3) * 10 : -8))
                .offset(x: 28, y: f > 0.6 ? -2 : 18)
            gloss(16, 30).offset(x: -10, y: 4).opacity(0.5)
        }
        .rotationEffect(.degrees(slump + sin(t * 1.4) * (2 + 4 * f)), anchor: .bottom)
    }

    // MARK: fejtisztaság — a lens; fog drifts across it and clears as the head clears

    private func lens(_ t: Double) -> some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [hue.opacity(0.35), hue.opacity(0.85)], center: .topLeading, startRadius: 4, endRadius: 70))
                .frame(width: 92, height: 92)
            ForEach(0..<4, id: \.self) { k in
                Circle().fill(.white).frame(width: 46, height: 46).blur(radius: 10)
                    .offset(x: CGFloat(sin(t * 0.6 + Double(k) * 1.7)) * 26, y: CGFloat(cos(t * 0.5 + Double(k))) * 18)
                    .opacity(0.8 * (1 - f))
            }
            .mask(Circle().frame(width: 92, height: 92))
            Circle().strokeBorder(silver, lineWidth: 9).frame(width: 100, height: 100)
            Capsule().fill(silver).frame(width: 14, height: 42).rotationEffect(.degrees(-45)).offset(x: 46, y: 46)
            // sparkle when clear
            Sparkle().fill(.white).frame(width: 18, height: 18)
                .offset(x: -22, y: -24).opacity(f > 0.7 ? 0.6 + 0.4 * sin(t * 3) : 0)
            gloss(34, 18).offset(x: -16, y: -26).opacity(0.6)
        }
    }

    // MARK: motiváció — a lightning bolt, brighter and flickering with charge

    private func bolt(_ t: Double) -> some View {
        ZStack {
            BoltShape().fill(shell(Color(red: 1, green: 0.97, blue: 0.6).opacity(0.55 + 0.45 * f), Color(red: 1, green: 0.72, blue: 0.1)))
                .frame(width: 70, height: 110)
                .shadow(color: Color(red: 1, green: 0.85, blue: 0.3).opacity(0.9 * f), radius: 6 + 16 * f * CGFloat(0.8 + 0.2 * sin(t * 9)))
            gloss(16, 40).offset(x: -6, y: -22).opacity(0.5)
            ForEach(0..<3, id: \.self) { k in
                Capsule().fill(.white.opacity(f > 0.5 ? 0.7 : 0)).frame(width: 4, height: 14)
                    .offset(y: -66).rotationEffect(.degrees(Double(k - 1) * 35))
                    .scaleEffect(1 + 0.15 * sin(t * 6 + Double(k)))
            }
        }
        .scaleEffect(0.75 + 0.25 * f)
    }

    // MARK: éhség — a plate that empties as hunger rises, steam rising, the fork tapping when very hungry

    private func plate(_ t: Double) -> some View {
        ZStack {
            Ellipse().fill(silver).frame(width: 118, height: 44).offset(y: 22)
            Ellipse().fill(Color(white: 0.9)).frame(width: 84, height: 28).offset(y: 20)
            // food mound shrinking as hunger grows
            Ellipse().fill(shell(Color(red: 1, green: 0.78, blue: 0.4), Color(red: 0.86, green: 0.45, blue: 0.2)))
                .frame(width: 70 * (1 - f) + 6, height: 34 * (1 - f) + 4).offset(y: 12 - 6 * (1 - f))
            ForEach(0..<3, id: \.self) { k in
                let phase = (t * 0.45 + Double(k) * 0.33).truncatingRemainder(dividingBy: 1)
                Capsule().fill(.white.opacity(0.6 * (1 - phase) * (1 - f))).frame(width: 5, height: 18)
                    .offset(x: CGFloat(k * 16 - 16) + CGFloat(sin(t * 2 + Double(k))) * 4, y: -10 - CGFloat(phase) * 36)
            }
            Capsule().fill(silver).frame(width: 8, height: 70).rotationEffect(.degrees(18))
                .offset(x: 52, y: -10 + (f > 0.7 ? CGFloat(abs(sin(t * 7))) * -8 : 0))
        }
    }

    // MARK: sóvárgás — a cookie that wiggles harder and sparkles the more you want it

    private func cookie(_ t: Double) -> some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [Color(red: 0.95, green: 0.75, blue: 0.45), Color(red: 0.72, green: 0.45, blue: 0.2)],
                                         center: .topLeading, startRadius: 4, endRadius: 70))
                .frame(width: 92, height: 92)
            ForEach(0..<6, id: \.self) { k in
                Circle().fill(Color(red: 0.32, green: 0.18, blue: 0.1))
                    .frame(width: 11, height: 11)
                    .offset(x: CGFloat(cos(Double(k) * 1.1)) * 26, y: CGFloat(sin(Double(k) * 1.7)) * 24)
            }
            gloss(30, 16).offset(x: -16, y: -26).opacity(0.5)
            ForEach(0..<3, id: \.self) { k in
                Sparkle().fill(.white).frame(width: 14, height: 14)
                    .offset(x: CGFloat(k * 34 - 34), y: -58).opacity(f > 0.5 ? 0.4 + 0.6 * abs(sin(t * 3 + Double(k))) : 0)
            }
        }
        .rotationEffect(.degrees(sin(t * (2 + 6 * f)) * Double(4 + 12 * f)))
        .scaleEffect(0.85 + 0.15 * f)
    }

    // MARK: kipihentség — moon (with twinkling stars) that turns into a rising sun

    private func moon(_ t: Double) -> some View {
        ZStack {
            ForEach(0..<5, id: \.self) { k in
                Sparkle().fill(.white).frame(width: 10 + CGFloat(k % 2) * 6, height: 10 + CGFloat(k % 2) * 6)
                    .offset(x: CGFloat([-50, 44, -30, 54, 10][k]), y: CGFloat([-40, -50, 30, 10, -62][k]))
                    .opacity((1 - f) * (0.4 + 0.6 * abs(sin(t * 1.5 + Double(k)))))
            }
            Circle().fill(RadialGradient(colors: [Color(red: 1, green: 0.95 - 0.1 * (1 - f), blue: 0.6 + 0.3 * (1 - f)),
                                                  Color(red: 0.6 + 0.4 * f, green: 0.62 + 0.0 * f, blue: 0.85 - 0.6 * f)],
                                         center: .topLeading, startRadius: 4, endRadius: 70))
                .frame(width: 84, height: 84)
                .shadow(color: Color.orange.opacity(0.6 * f), radius: 18 * f)
                .overlay {
                    // the moon's bite closes as it becomes a sun
                    Circle().fill(Color(red: 0.2, green: 0.22, blue: 0.35)).frame(width: 70, height: 70)
                        .offset(x: 26 + 40 * f, y: -18 - 30 * f).opacity(Double(1 - f))
                }
                .clipShape(Circle())
                .offset(y: 10 - 22 * f + CGFloat(sin(t * 0.8)) * 3)
        }
    }

    // MARK: izomláz — a flexed arm; the warm glow grows and pulses with soreness

    private func muscle(_ t: Double) -> some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [Color(red: 1, green: 0.35, blue: 0.25).opacity(0.75 * f), .clear],
                                         center: .center, startRadius: 0, endRadius: 50))
                .frame(width: 100, height: 100).offset(x: 6, y: -14)
                .scaleEffect(1 + 0.12 * f * CGFloat(sin(t * 3)))
            Capsule().fill(shell(Color(red: 1, green: 0.82, blue: 0.68), Color(red: 0.86, green: 0.58, blue: 0.45)))
                .frame(width: 36, height: 74).rotationEffect(.degrees(70)).offset(x: -14, y: 26)
            Capsule().fill(shell(Color(red: 1, green: 0.82, blue: 0.68), Color(red: 0.86, green: 0.58, blue: 0.45)))
                .frame(width: 34, height: 66).rotationEffect(.degrees(-10 - 6 * sin(t * 1.5))).offset(x: 22, y: -12)
            Ellipse().fill(shell(Color(red: 1, green: 0.86, blue: 0.74), Color(red: 0.9, green: 0.6, blue: 0.48)))
                .frame(width: 42, height: 34).offset(x: 6, y: 4)
            gloss(18, 10).offset(x: 0, y: -4).opacity(0.6)
        }
    }

    // MARK: fájdalom — a body outline with a soft pulse at the sore spot

    private func pain(_ t: Double) -> some View {
        ZStack {
            Circle().fill(silver).frame(width: 30, height: 30).offset(y: -48)
            Capsule().fill(silver).frame(width: 50, height: 74).offset(y: 6)
            Capsule().fill(Color(white: 0.84)).frame(width: 13, height: 52).rotationEffect(.degrees(14)).offset(x: -34, y: 6)
            Capsule().fill(Color(white: 0.84)).frame(width: 13, height: 52).rotationEffect(.degrees(-14)).offset(x: 34, y: 6)
            let phase = (t * 0.9).truncatingRemainder(dividingBy: 1)
            let spot = Self.painSpot(variant)
            Circle().stroke(Color(red: 1, green: 0.3, blue: 0.35).opacity(0.9 * (1 - phase)), lineWidth: 3)
                .frame(width: 14 + CGFloat(phase) * 46 * (0.5 + f)).offset(x: spot.x, y: spot.y)
            Circle().fill(Color(red: 1, green: 0.3, blue: 0.35)).frame(width: 10 + 8 * f, height: 10 + 8 * f)
                .offset(x: spot.x, y: spot.y).shadow(color: .red, radius: 8 * f)
        }
    }

    // MARK: emésztés — a tummy: calm and green when fine, bubbly and yellowish when not

    private func stomach(_ t: Double) -> some View {
        let calm = f
        return ZStack {
            Ellipse().fill(shell(Color(red: 0.95 - 0.35 * calm, green: 0.85, blue: 0.45 + 0.2 * calm),
                                 Color(red: 0.75 - 0.5 * calm, green: 0.6 + 0.1 * calm, blue: 0.3 + 0.2 * calm)))
                .frame(width: 104, height: 78).rotationEffect(.degrees(-14))
                .scaleEffect(x: 1 + (1 - calm) * 0.05 * CGFloat(sin(t * 5)), y: 1)
            ForEach(0..<4, id: \.self) { k in
                let phase = (t * 0.7 + Double(k) * 0.25).truncatingRemainder(dividingBy: 1)
                Circle().stroke(.white.opacity(0.8 * (1 - phase) * (1 - calm)), lineWidth: 2)
                    .frame(width: 8 + CGFloat(k % 2) * 6).offset(x: CGFloat(k * 16 - 24), y: 14 - CGFloat(phase) * 30)
            }
            Path { p in
                p.move(to: CGPoint(x: -16, y: 4)); p.addQuadCurve(to: CGPoint(x: 16, y: 4), control: CGPoint(x: 0, y: 4 + 14 * (calm - 0.5)))
            }
            .stroke(Color(white: 0.2).opacity(0.7), style: StrokeStyle(lineWidth: 3, lineCap: .round)).offset(x: 70, y: 74)
            .frame(width: 140, height: 140)
            gloss(34, 16).offset(x: -18, y: -18).opacity(0.55)
        }
    }

    // MARK: kapcsolódás — two dots orbiting each other, drawing closer as connection grows

    private func connect(_ t: Double) -> some View {
        let r = 12 + 34 * (1 - f)
        let a = t * (0.6 + 0.6 * f)
        return ZStack {
            Circle().stroke(hue.opacity(0.25), style: StrokeStyle(lineWidth: 2, dash: [3, 5])).frame(width: r * 2, height: r * 2)
            Circle().fill(shell(hue.opacity(0.75), hue)).frame(width: 40, height: 40)
                .offset(x: CGFloat(cos(a)) * r, y: CGFloat(sin(a)) * r * 0.6)
            Circle().fill(shell(Color(red: 1, green: 0.85, blue: 0.55), Color(red: 0.98, green: 0.6, blue: 0.2))).frame(width: 40, height: 40)
                .offset(x: -CGFloat(cos(a)) * r, y: -CGFloat(sin(a)) * r * 0.6)
            Circle().fill(.white.opacity(f > 0.75 ? 0.5 + 0.3 * sin(t * 3) : 0)).frame(width: 14, height: 14).blur(radius: 4)
        }
    }

    // MARK: a nap mérlege — a balance tipping toward the good side, wobbling softly

    private func scale(_ t: Double) -> some View {
        let tilt = (0.5 - f) * 36 + sin(t * 1.6) * 2
        return ZStack {
            Capsule().fill(silver).frame(width: 10, height: 74).offset(y: 18)
            Ellipse().fill(Color(white: 0.75)).frame(width: 60, height: 14).offset(y: 56)
            ZStack {
                Capsule().fill(silver).frame(width: 116, height: 8)
                Ellipse().fill(shell(Color(red: 0.6, green: 0.6, blue: 0.68), Color(red: 0.4, green: 0.4, blue: 0.5)))
                    .frame(width: 40, height: 14).offset(x: -52, y: 22)
                Ellipse().fill(shell(Color(red: 1, green: 0.88, blue: 0.45), Color(red: 0.95, green: 0.6, blue: 0.12))).frame(width: 40, height: 14).offset(x: 52, y: 22)
            }
            .rotationEffect(.degrees(tilt)).offset(y: -18)
            Circle().fill(silver).frame(width: 16, height: 16).offset(y: -18)
        }
    }

    static func painSpot(_ region: String?) -> CGPoint {
        switch region {
        case "FEJ": CGPoint(x: 0, y: -48)
        case "NYAK": CGPoint(x: 0, y: -32)
        case "VALL": CGPoint(x: 20, y: -26)
        case "KONYOK": CGPoint(x: 37, y: 6)
        case "CSUKLO_KEZ": CGPoint(x: 40, y: 28)
        case "FELSO_HAT": CGPoint(x: -8, y: -14)
        case "DEREK": CGPoint(x: 0, y: 26)
        case "CSIPO": CGPoint(x: 16, y: 36)
        case "HAS": CGPoint(x: 0, y: 12)
        case "TERD": CGPoint(x: -14, y: 52)
        case "BOKA_LABFEJ": CGPoint(x: 14, y: 60)
        default: CGPoint(x: 10, y: 18)
        }
    }

    // MARK: fejtisztaság — a light bulb: dark when foggy, lit and glinting when clear

    private func bulb(_ t: Double) -> some View {
        let lit = f
        return ZStack {
            Circle().fill(RadialGradient(colors: [Color(red: 1, green: 0.92, blue: 0.5).opacity(0.85 * lit), .clear],
                                         center: .center, startRadius: 0, endRadius: 70))
                .frame(width: 150, height: 150).offset(y: -12)
                .scaleEffect(1 + 0.05 * lit * CGFloat(sin(t * 2.4)))
            ForEach(0..<8, id: \.self) { k in
                Capsule().fill(Color(red: 1, green: 0.9, blue: 0.5)).frame(width: 4, height: 12).offset(y: -66)
                    .rotationEffect(.degrees(Double(k) * 45 + sin(t) * 4)).offset(y: -12)
                    .opacity(lit > 0.55 ? Double(lit) : 0)
            }
            Circle().fill(RadialGradient(colors: [Color(red: 1, green: 1, blue: 0.85).opacity(0.25 + 0.75 * lit),
                                                  Color(red: 0.98, green: 0.82, blue: 0.3).opacity(0.15 + 0.85 * lit),
                                                  Color(white: 0.25).opacity(1 - lit)],
                                         center: .init(x: 0.4, y: 0.35), startRadius: 2, endRadius: 50))
                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 2))
                .frame(width: 72, height: 72).offset(y: -14)
            Path { p in
                p.move(to: CGPoint(x: -10, y: 4)); p.addLine(to: CGPoint(x: -4, y: -8)); p.addLine(to: CGPoint(x: 4, y: 4)); p.addLine(to: CGPoint(x: 10, y: -8))
            }
            .stroke(Color(red: 1, green: 0.6, blue: 0.1).opacity(0.3 + 0.7 * lit), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            .offset(x: 70, y: 70).frame(width: 140, height: 140).offset(y: -12)
            VStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { _ in RoundedRectangle(cornerRadius: 3).fill(silver).frame(width: 34, height: 7) }
                Capsule().fill(Color(white: 0.55)).frame(width: 16, height: 6)
            }
            .offset(y: 38)
            Sparkle().fill(.white).frame(width: 18, height: 18).offset(x: -26, y: -40)
                .opacity(lit > 0.7 ? 0.5 + 0.5 * abs(sin(t * 3)) : 0)
            Ellipse().fill(.white.opacity(0.6)).frame(width: 18, height: 10).offset(x: -14, y: -32).opacity(0.3 + 0.5 * lit)
        }
    }

    // MARK: izomláz — a heavy dumbbell that sinks; a red ache glows around it, stronger with soreness

    private func dumbbell(_ t: Double) -> some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [Color(red: 1, green: 0.25, blue: 0.2).opacity(0.9 * f), .clear],
                                         center: .center, startRadius: 0, endRadius: 64))
                .frame(width: 136, height: 136)
                .scaleEffect(1 + 0.14 * f * CGFloat(sin(t * 3)))
            ZStack {
                Capsule().fill(silver).frame(width: 96, height: 10)
                ForEach([-1.0, 1.0], id: \.self) { side in
                    RoundedRectangle(cornerRadius: 6).fill(shell(Color(white: 0.45), Color(white: 0.18)))
                        .frame(width: 18, height: 52).offset(x: CGFloat(side) * 36)
                    RoundedRectangle(cornerRadius: 5).fill(shell(Color(white: 0.4), Color(white: 0.15)))
                        .frame(width: 12, height: 38).offset(x: CGFloat(side) * 50)
                }
                Ellipse().fill(.white.opacity(0.35)).frame(width: 30, height: 4).offset(y: -2)
            }
            .rotationEffect(.degrees(-8 * f + sin(t * 1.2) * (2 + 4 * f)))
            .offset(y: 6 + 12 * f + CGFloat(sin(t * 1.6)) * 2)
        }
    }

    // MARK: sóvárgás — the treat follows the chosen kind: sweet cookie, salty pretzel, fatty fries, anything = cookie

    @ViewBuilder private func craving(_ t: Double) -> some View {
        switch variant {
        case "SOS": pretzel(t)
        case "ZSIROS": fries(t)
        default: cookie(t)
        }
    }

    private func pretzel(_ t: Double) -> some View {
        ZStack {
            ForEach([-1.0, 1.0], id: \.self) { side in
                Circle().stroke(shell(Color(red: 0.85, green: 0.52, blue: 0.22), Color(red: 0.55, green: 0.3, blue: 0.1)), lineWidth: 14)
                    .frame(width: 52, height: 52).offset(x: CGFloat(side) * 20, y: -6)
            }
            Path { p in p.move(to: CGPoint(x: -38, y: 34)); p.addQuadCurve(to: CGPoint(x: 38, y: 34), control: CGPoint(x: 0, y: -40)) }
                .stroke(Color(red: 0.7, green: 0.42, blue: 0.16), style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .offset(x: 70, y: 70).frame(width: 140, height: 140)
            ForEach(0..<7, id: \.self) { k in
                RoundedRectangle(cornerRadius: 1).fill(.white).frame(width: 4, height: 4)
                    .offset(x: CGFloat(cos(Double(k) * 1.3)) * 34, y: CGFloat(sin(Double(k) * 1.9)) * 22 - 6)
            }
        }
        .rotationEffect(.degrees(sin(t * (2 + 6 * f)) * Double(4 + 12 * f)))
        .scaleEffect(0.85 + 0.15 * f)
    }

    private func fries(_ t: Double) -> some View {
        ZStack {
            ForEach(0..<6, id: \.self) { k in
                RoundedRectangle(cornerRadius: 3).fill(shell(Color(red: 1, green: 0.88, blue: 0.4), Color(red: 0.95, green: 0.68, blue: 0.18)))
                    .frame(width: 11, height: 64)
                    .rotationEffect(.degrees(Double(k - 3) * 7))
                    .offset(x: CGFloat(k - 3) * 11 + 5, y: -24 - CGFloat(abs(sin(t * 2 + Double(k)))) * 4 * f)
            }
            Path { p in
                p.move(to: CGPoint(x: -38, y: -6)); p.addLine(to: CGPoint(x: 38, y: -6))
                p.addLine(to: CGPoint(x: 28, y: 52)); p.addLine(to: CGPoint(x: -28, y: 52)); p.closeSubpath()
            }
            .fill(shell(Color(red: 1, green: 0.35, blue: 0.3), Color(red: 0.78, green: 0.12, blue: 0.14)))
            .offset(x: 70, y: 70).frame(width: 140, height: 140)
            gloss(14, 30).offset(x: -16, y: 18).opacity(0.4)
        }
        .rotationEffect(.degrees(sin(t * (2 + 6 * f)) * Double(3 + 8 * f)))
    }
}

struct BoltShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.width * 0.62, y: 0))
        p.addLine(to: CGPoint(x: r.width * 0.08, y: r.height * 0.56))
        p.addLine(to: CGPoint(x: r.width * 0.46, y: r.height * 0.56))
        p.addLine(to: CGPoint(x: r.width * 0.34, y: r.height))
        p.addLine(to: CGPoint(x: r.width * 0.92, y: r.height * 0.40))
        p.addLine(to: CGPoint(x: r.width * 0.54, y: r.height * 0.40))
        p.closeSubpath()
        return p
    }
}
