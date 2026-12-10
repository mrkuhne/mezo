#if DEBUG
import SwiftUI
import BoopCore
import BoopDesign

// THROWAWAY SPIKE (mezo-r36n9.340) — the redesigned daily check-in, for the owner's look-and-feel OK only.
// Launch: `xcrun simctl launch <sim> io.mrkuhne.boop -checkinSpike kerdes|osszegzo|naplo`.
// Invented data, no network, nothing saved. Deleted when the real build starts.

struct CheckinSpikeRoot: View {
    let screen: String
    @State private var stage: Stage

    enum Stage { case question, summary, naplo }

    init(screen: String) {
        self.screen = screen
        _stage = State(initialValue: screen == "osszegzo" ? .summary : screen == "naplo" ? .naplo : .question)
    }

    var body: some View {
        switch stage {
        case .question: SpikeQuestionFlow { withAnimation(.easeInOut(duration: 0.5)) { stage = .summary } }
        case .summary: SpikeSummary { withAnimation { stage = .naplo } }
        case .naplo: SpikeNaplo { withAnimation { stage = .question } }
        }
    }
}

// MARK: - Items

struct SpikeItem: Identifiable {
    let id: String
    let label: String
    let question: String
    let low: String
    let high: String
    let a: Color      // light end of the hue pair
    let b: Color      // strong end
    let c: Color      // deep tone for the mesh
    let figure: SpikeFigure.Kind
    var start: Int
}

enum SpikeItems {
    static let all: [SpikeItem] = [
        SpikeItem(id: "energy", label: "Energia", question: "Mennyi energia van benned most?", low: "Üres", high: "Tele",
                  a: Color(red: 1.0, green: 0.80, blue: 0.35), b: Color(red: 0.98, green: 0.52, blue: 0.13),
                  c: Color(red: 0.55, green: 0.20, blue: 0.10), figure: .battery, start: 6),
        SpikeItem(id: "mood", label: "Hangulat", question: "Milyen a hangulatod?", low: "Nagyon rossz", high: "Nagyon jó",
                  a: Color(red: 1.0, green: 0.74, blue: 0.82), b: Color(red: 0.95, green: 0.38, blue: 0.62),
                  c: Color(red: 0.40, green: 0.14, blue: 0.40), figure: .cloud, start: 5),
        SpikeItem(id: "stress", label: "Feszültség", question: "Mennyire vagy feszült?", low: "Nyugodt", high: "Túlfeszült",
                  a: Color(red: 0.70, green: 0.84, blue: 1.0), b: Color(red: 0.36, green: 0.56, blue: 0.98),
                  c: Color(red: 0.12, green: 0.18, blue: 0.45), figure: .spring, start: 6),
        SpikeItem(id: "body", label: "Fizikai fáradtság", question: "Mennyire friss a tested?", low: "Fáradt, nehéz", high: "Friss",
                  a: Color(red: 0.55, green: 0.92, blue: 0.70), b: Color(red: 0.13, green: 0.72, blue: 0.50),
                  c: Color(red: 0.04, green: 0.30, blue: 0.24), figure: .battery, start: 6),
        SpikeItem(id: "hunger", label: "Éhség", question: "Mennyire vagy éhes most?", low: "Egyáltalán nem", high: "Nagyon",
                  a: Color(red: 0.80, green: 0.95, blue: 0.45), b: Color(red: 0.50, green: 0.78, blue: 0.20),
                  c: Color(red: 0.18, green: 0.32, blue: 0.08), figure: .cloud, start: 4),
    ]
}

// MARK: - Animated gradient ground

struct SpikeMeshGround: View {
    let a: Color, b: Color, c: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { t in
            let s = reduceMotion ? 0 : t.date.timeIntervalSinceReferenceDate
            let dx = Float(sin(s * 0.35) * 0.12), dy = Float(cos(s * 0.28) * 0.10)
            MeshGradient(width: 3, height: 3, points: [
                [0, 0], [0.5, 0], [1, 0],
                [0, 0.5], [0.55 + dx, 0.42 + dy], [1, 0.5],
                [0, 1], [0.5, 1], [1, 1],
            ], colors: [
                b, a, b.opacity(0.9),
                c, b, a.opacity(0.85),
                VK.ground, c, VK.ground,
            ])
        }
        .ignoresSafeArea()
    }
}

// MARK: - Figures (spike stand-ins for the 3D icon set; the real ones are SVGs drawn to the icon brief)

struct SpikeFigure: View {
    enum Kind { case battery, cloud, spring }
    let kind: Kind
    let value: Int          // 1–10
    let hue: Color
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var f: CGFloat { CGFloat(value - 1) / 9 }

    var body: some View {
        ZStack {
            Ellipse().fill(RadialGradient(colors: [.black.opacity(0.35), .clear], center: .center, startRadius: 0, endRadius: 50))
                .frame(width: 96, height: 16).offset(y: 58)
            Group {
                switch kind {
                case .battery: battery
                case .cloud: cloud
                case .spring: spring
                }
            }
            .scaleEffect(breathe ? 1.035 : 1.0)
        }
        .frame(width: 130, height: 130)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: value)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { breathe = true }
        }
        .accessibilityHidden(true)
    }

    private var gloss: some View {
        Ellipse().fill(LinearGradient(colors: [.white.opacity(0.85), .white.opacity(0)], startPoint: .top, endPoint: .bottom))
    }

    private var battery: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 18).fill(LinearGradient(colors: [Color(white: 0.96), Color(white: 0.78)],
                                                                    startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 70, height: 104)
                .overlay(alignment: .top) { RoundedRectangle(cornerRadius: 5).fill(Color(white: 0.82)).frame(width: 28, height: 12).offset(y: -9) }
            RoundedRectangle(cornerRadius: 12)
                .fill(LinearGradient(colors: [hue.opacity(0.75), hue], startPoint: .top, endPoint: .bottom))
                .frame(width: 56, height: max(10, 88 * f))
                .padding(.bottom, 8)
                .shadow(color: hue.opacity(0.6), radius: 8 * f)
            gloss.frame(width: 30, height: 60).offset(x: -14, y: -30).opacity(0.5)
        }
        .frame(width: 70, height: 104)
        .rotationEffect(.degrees(-6))
    }

    private var cloud: some View {
        ZStack {
            // the sun comes out as the value rises
            Circle().fill(RadialGradient(colors: [Color(red: 1, green: 0.92, blue: 0.5), Color(red: 1, green: 0.62, blue: 0.15)],
                                         center: .topLeading, startRadius: 2, endRadius: 50))
                .frame(width: 66, height: 66)
                .offset(x: 18 + 10 * f, y: -18 - 12 * f)
                .shadow(color: .orange.opacity(0.5 * f), radius: 14)
                .opacity(0.25 + 0.75 * f)
            ZStack {
                Circle().frame(width: 56, height: 56).offset(x: -22, y: 6)
                Circle().frame(width: 70, height: 70).offset(x: 6, y: -6)
                Capsule().frame(width: 110, height: 44).offset(y: 18)
            }
            .foregroundStyle(LinearGradient(colors: [Color(white: 1 - 0.35 * (1 - f)), Color(white: 0.74 - 0.3 * (1 - f))],
                                            startPoint: .top, endPoint: .bottom))
            .offset(x: -6 * f, y: 6 + 10 * f)
            gloss.frame(width: 40, height: 18).offset(x: -10, y: -14).opacity(0.6)
        }
    }

    private var spring: some View {
        // tight coil when tense, relaxed and taller when calm (stress: higher = worse)
        let coils = 6
        let height: CGFloat = 40 + 56 * (1 - f)
        return ZStack {
            Path { p in
                for k in 0...(coils * 12) {
                    let t = CGFloat(k) / CGFloat(coils * 12)
                    let x = 40 * cos(t * .pi * 2 * CGFloat(coils))
                    let y = height / 2 - t * height
                    if k == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            .stroke(LinearGradient(colors: [hue.opacity(0.7), hue, Color(white: 0.3)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    style: StrokeStyle(lineWidth: 9, lineCap: .round))
            .offset(x: 65, y: 65)
            .frame(width: 130, height: 130)
            RoundedRectangle(cornerRadius: 6).fill(Color(white: 0.85)).frame(width: 96, height: 12).offset(y: -height / 2 - 8)
            RoundedRectangle(cornerRadius: 6).fill(Color(white: 0.7)).frame(width: 96, height: 12).offset(y: height / 2 + 8)
        }
        .rotationEffect(.degrees(f > 0.7 ? sin(Double(value)) * 3 : 0))
    }
}

// MARK: - Question flow

struct SpikeQuestionFlow: View {
    let onDone: () -> Void
    @State private var items = SpikeItems.all
    @State private var index = 0
    @State private var value = SpikeItems.all[0].start
    @State private var dragBase: Int?

    private var item: SpikeItem { items[index] }

    var body: some View {
        GeometryReader { geo in
            let dial = min(geo.size.width * 0.66, 300)
            ZStack {
                SpikeMeshGround(a: item.a, b: item.b, c: item.c)
                    .animation(.easeInOut(duration: 0.6), value: index)
                VStack(spacing: 0) {
                    topBar
                    VStack(spacing: 8) {
                        Text(item.label.uppercased()).font(.subheadline.weight(.semibold)).tracking(1.2).foregroundStyle(.white.opacity(0.8))
                        Text(item.question).font(.title.weight(.bold)).foregroundStyle(.white).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 28).padding(.top, 18)
                    .id(index).transition(.opacity)
                    SpikeFigure(kind: item.figure, value: value, hue: item.b)
                        .padding(.top, 14)
                        .id("fig\(index)").transition(.scale(scale: 0.8).combined(with: .opacity))
                    Spacer(minLength: 0)
                    dialView(size: dial)
                    HStack {
                        Text(item.low); Spacer(); Text(item.high)
                    }
                    .font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.75))
                    .padding(.horizontal, 40).padding(.top, -6)
                    Text("Húzd vagy koppints a gyűrűre").font(.footnote).foregroundStyle(.white.opacity(0.55)).padding(.top, 8)
                    Spacer(minLength: 8)
                    HStack(spacing: 10) {
                        VKButton("Kihagyom", primary: false) { advance() }.frame(width: 140)
                        VKButton(index == items.count - 1 ? "Kész" : "Tovább") { advance() }
                    }
                    .padding(.horizontal, 20).padding(.bottom, 12)
                }
            }
        }
        .environment(\.colorScheme, .dark)
    }

    private var topBar: some View {
        HStack {
            VKCloseButton(symbol: "chevron.down", label: "Bezárom") {}
            Spacer()
            HStack(spacing: 6) {
                ForEach(items.indices, id: \.self) { k in
                    Capsule().fill(k <= index ? Color.white : Color.white.opacity(0.35)).frame(width: k == index ? 22 : 7, height: 7)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: index)
            Spacer()
            Text(index == 0 ? "Délben · 12:40" : "Most csak ennyi")
                .font(.footnote.weight(.semibold)).foregroundStyle(.white)
                .padding(.horizontal, 12).frame(minHeight: 36).glassEffect(.regular.interactive(), in: .capsule)
                .frame(width: 130, alignment: .trailing)
        }
        .padding(.horizontal, 16).padding(.top, 8)
    }

    private func dialView(size: CGFloat) -> some View {
        let hue = VKHue(strong: item.b, light: item.a)
        return ZStack {
            VKDialRing(value: Double(value), max: 10, word: "a 10-ből", hue: hue, size: size, endLabels: false, accessibilityName: item.label)
                .allowsHitTesting(false)
        }
        .frame(width: size * 1.1, height: size * 1.05)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { g in
                    if abs(g.translation.height) < 4 && abs(g.translation.width) < 4 {
                        dragBase = value
                        return
                    }
                    let base = dragBase ?? value
                    let next = min(10, max(1, base - Int((g.translation.height / 26).rounded())))
                    if next != value { withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { value = next } }
                }
                .onEnded { g in
                    defer { dragBase = nil }
                    // a tap (no travel): jump to the value under the finger on the ring
                    guard abs(g.translation.height) < 4 && abs(g.translation.width) < 4 else { return }
                    let c = CGPoint(x: size * 0.55, y: size * 0.525)
                    var deg = atan2(g.location.y - c.y, g.location.x - c.x) * 180 / .pi
                    if deg < 0 { deg += 360 }
                    var rel = deg - 135
                    if rel < 0 { rel += 360 }
                    if rel > 270 { rel = rel > 315 ? 0 : 270 }
                    let v = 1 + Int((rel / 270 * 9).rounded())
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { value = v }
                }
        )
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.45), trigger: value)
    }

    private func advance() {
        if index == items.count - 1 { onDone(); return }
        withAnimation(.easeInOut(duration: 0.45)) {
            index += 1
            value = items[index].start
        }
    }
}

// MARK: - Summary

struct SpikeSummary: View {
    let onDone: () -> Void
    @State private var filled = false
    @State private var dotIn = false
    @State private var page = 0
    @State private var selected: UUID?

    private let energy = (a: Color(red: 1.0, green: 0.80, blue: 0.35), b: Color(red: 0.98, green: 0.52, blue: 0.13),
                          c: Color(red: 0.55, green: 0.20, blue: 0.10))
    private static let morningId = UUID()
    private static let nowId = UUID()

    private var predicted: [Double] {
        (6...24).map { h in   // 06:00 … 24:00, 0…1 levels
            let x = Double(h)
            return max(0.15, min(0.9, 0.35 + 0.35 * exp(-pow((x - 10.5) / 3.2, 2)) + 0.22 * exp(-pow((x - 17) / 2.6, 2)) - (x > 21 ? 0.15 : 0)))
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                hero
                curve
                boopLine
                carousel
                VStack(alignment: .leading, spacing: 10) {
                    VKVoiceRecorderRow(phase: .idle, prompt: "Mondj hozzá egy mondatot", onMic: {}, onTyped: { _ in })
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading).background { VKCardBackground() }
                .padding(.horizontal, 16)
                VKButton("Kész", action: onDone).frame(maxWidth: 220).padding(.bottom, 30)
            }
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(UserDefaults.standard.bool(forKey: "spikeBottom") ? .bottom : .top)
        .background(VK.ground.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .onAppear {
            withAnimation(.easeOut(duration: 1.1).delay(0.3)) { filled = true }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.55).delay(0.9)) { dotIn = true }
        }
    }

    private var hero: some View {
        VStack(spacing: 14) {
            HStack {
                Spacer()
                VKCloseButton(symbol: "chevron.down", label: "Bezárom", action: onDone)
            }
            SpikeFourRing(done: [true, filled, false, false], current: 1)
                .frame(width: 150, height: 150)
            Text("DÉLBEN · 12:40").font(.footnote.weight(.semibold)).tracking(1.4).foregroundStyle(.white.opacity(0.75))
            Text("7-es energia —\njobb, mint vártuk").font(.largeTitle.weight(.bold)).foregroundStyle(.white)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Text("2 / 4 bejelentkezés kész ma").font(.subheadline).foregroundStyle(.white.opacity(0.8))
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 30)
        .frame(maxWidth: .infinity)
        .background {
            SpikeMeshGround(a: energy.a, b: energy.b, c: energy.c)
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40))
                .ignoresSafeArea(edges: .top)
        }
    }

    private var curve: some View {
        let dots = [EnergyCurveDot(id: Self.morningId, hour: 7.6, energy: 5, pending: false)]
            + (dotIn ? [EnergyCurveDot(id: Self.nowId, hour: 12.66, energy: 7, pending: false)] : [])
        return VKEnergyCurveCard(title: "AZ ENERGIÁD MA", trailing: "előrejelzés + a te pontjaid", predicted: predicted, dots: dots,
                                 now: 12.66, hue: VK.terheles, selected: $selected, height: 230)
            .padding(.horizontal, 16)
    }

    private var boopLine: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VKBoopDot(size: 24)
                Text("Boop").font(.headline).foregroundStyle(VK.ink)
            }
            Text("Tegnap ilyenkor 4-es voltál, ma 7 — a korábbi lefekvés látszik. A feszültséged is a heti átlagod alatt van.")
                .font(.body).lineSpacing(3).foregroundStyle(VK.ink.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading).background { VKCardBackground() }
        .vkTint(VK.terheles, strength: 0.16)
        .padding(.horizontal, 16)
    }

    private var carousel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(["Amit most kiszámoltunk", "Boop tanul rólad", "Javaslat"][page].uppercased())
                .font(.footnote.weight(.semibold)).tracking(1.2).foregroundStyle(VK.ink2).padding(.horizontal, 20)
                .animation(.none, value: page)
            TabView(selection: $page) {
                computedCard.tag(0)
                learnCard.tag(1)
                proposalCard.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 250)
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { k in
                    Capsule().fill(k == page ? VK.ink : VK.ink3).frame(width: k == page ? 20 : 7, height: 7)
                }
            }
            .frame(maxWidth: .infinity)
            .animation(.easeInOut(duration: 0.25), value: page)
        }
    }

    private func carouselCard<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        content()
            .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { VKCardBackground() }
            .padding(.horizontal, 16)
    }

    private var computedCard: some View {
        carouselCard {
            VStack(alignment: .leading, spacing: 14) {
                statRow(color: VK.regen, title: "Regeneráció", value: "68", note: "a reggeli bejelentkezésed +4 pontot adott")
                statRow(color: VK.terheles, title: "Mai terhelés-keret", value: "40–70", note: "eddig 22 · bőven van még hely")
                statRow(color: VK.fat, title: "Feszültség", value: "3", note: "3 napja csökken · heti átlag 5")
            }
        }
    }

    private func statRow(color: Color, title: String, value: String, note: String) -> some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 4).fill(color).frame(width: 6, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(note).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Text(value).font(.system(.title, design: .rounded).weight(.bold)).foregroundStyle(color)
        }
    }

    private var learnCard: some View {
        carouselCard {
            VStack(alignment: .leading, spacing: 14) {
                Text("Hat-e az ebéd a délutáni energiádra?").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 8) {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(VK.track)
                            Capsule().fill(LinearGradient(colors: [VK.alvas2, VK.alvas], startPoint: .leading, endPoint: .trailing))
                                .frame(width: g.size.width * (filled ? 5.0 / 8 : 4.0 / 8))
                        }
                    }
                    .frame(height: 12)
                    HStack {
                        Text("5 / 8 délután").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        Spacer()
                        Text("+1 ma").font(.subheadline.weight(.semibold)).foregroundStyle(VK.better)
                    }
                }
                Text("Még 3 délután, és megmondom. Utána ezt is figyelem: rövid alvás és emésztés.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var proposalCard: some View {
        carouselCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Könnyebb edzés ma").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                Text("Reggel 3-as izomlázat és 4-es kipihentséget jeleztél. A mai felsőtest-napot két sorozattal rövidebbre venném.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                Text("miért?").font(.subheadline.weight(.semibold)).foregroundStyle(VK.alvas2)
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    VKButton("Marad", primary: false) {}.frame(width: 120)
                    VKButton("Kérem") {}
                }
            }
        }
    }
}

/// The day's four check-ins as a ring of four arcs; `current` fills with the animation.
struct SpikeFourRing: View {
    let done: [Bool]
    let current: Int
    private let names = ["Reggel", "Délben", "Délután", "Este"]

    var body: some View {
        ZStack {
            ForEach(0..<4, id: \.self) { k in
                let from = Double(k) * 0.25 + 0.012, to = Double(k + 1) * 0.25 - 0.012
                Circle().trim(from: from, to: to)
                    .stroke(Color.white.opacity(0.22), style: StrokeStyle(lineWidth: 14, lineCap: .round))
                Circle().trim(from: from, to: done[k] ? to : from)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .shadow(color: .white.opacity(k == current ? 0.7 : 0), radius: 10)
            }
            .rotationEffect(.degrees(-90))
            VStack(spacing: 2) {
                Text("\(done.filter { $0 }.count)").font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    .contentTransition(.numericText())
                Text("a 4-ből").font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
            }
        }
        .padding(8)
        .accessibilityElement()
        .accessibilityLabel("\(done.filter { $0 }.count) bejelentkezés kész a négyből")
    }
}

// MARK: - Napló strip

struct SpikeNaplo: View {
    let onRestart: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Napló").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).padding(.horizontal, 20).padding(.top, 20)
                Text("CSÜTÖRTÖK · DECEMBER 10.").font(.footnote.weight(.semibold)).tracking(1.2).foregroundStyle(VK.ink2)
                    .padding(.horizontal, 20)
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Mai négy").font(.headline).foregroundStyle(VK.ink)
                        Spacer()
                        Text("2 / 4 kész").font(.subheadline.weight(.semibold)).foregroundStyle(VK.regen)
                    }
                    HStack(alignment: .top, spacing: 8) {
                        column(name: "Reggel", state: .done(time: "7:40", energy: 5), hue: Color(red: 1.0, green: 0.80, blue: 0.35))
                        column(name: "Délben", state: .done(time: "12:40", energy: 7), hue: VK.terheles)
                        column(name: "Délután", state: .missed, hue: VK.fat)
                        column(name: "Este", state: .upcoming("20:00-tól"), hue: VK.alvas)
                    }
                    Text("Koppints egy kész bejelentkezésre a válaszaidért.").font(.footnote).foregroundStyle(VK.ink3)
                }
                .padding(18).background { VKCardBackground() }
                .vkTint(VK.regen, strength: 0.12)
                .padding(.horizontal, 16)
                VKButton("Újra a kérdésektől", primary: false, action: onRestart).frame(maxWidth: 260).frame(maxWidth: .infinity)
            }
        }
        .background(VK.ground.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
    }

    enum ColState { case done(time: String, energy: Int), missed, upcoming(String) }

    private func column(name: String, state: ColState, hue: Color) -> some View {
        VStack(spacing: 8) {
            Text(name.uppercased()).font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(VK.ink2).lineLimit(1).minimumScaleFactor(0.7)
            ZStack {
                Circle().fill(VK.track)
                switch state {
                case .done(_, let energy):
                    Circle().trim(from: 0, to: CGFloat(energy) / 10).stroke(hue, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(energy)").font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
                case .missed:
                    Circle().strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                    Image(systemName: "arrow.uturn.backward").font(.body.weight(.semibold)).foregroundStyle(VK.ink2)
                case .upcoming:
                    Circle().strokeBorder(VK.hairline, lineWidth: 2)
                }
            }
            .frame(width: 54, height: 54)
            switch state {
            case .done(let time, _):
                Text(time).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
                Text("energia").font(.caption2).foregroundStyle(VK.ink3)
            case .missed:
                Text("kimaradt").font(.footnote).foregroundStyle(VK.ink2)
                Text("Pótlom").font(.caption.weight(.bold)).foregroundStyle(VK.onHue)
                    .padding(.horizontal, 10).padding(.vertical, 5).background(Capsule().fill(Color.white))
            case .upcoming(let when):
                Text(when).font(.footnote).foregroundStyle(VK.ink3).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
#endif
