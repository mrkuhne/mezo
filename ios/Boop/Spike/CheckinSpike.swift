#if DEBUG
import SwiftUI
import BoopCore
import BoopDesign

// THROWAWAY SPIKE (mezo-r36n9.340) — the redesigned daily check-in, for the owner's look-and-feel OK only.
// Launch: `xcrun simctl launch <sim> io.mrkuhne.boop -checkinSpike kerdes|osszegzo|naplo`
//   `-spikeItem N` starts the questions at item N · `-spikeMood <SpikeMood>` · `-spikeBottom YES` · `-spikeChart <id>`.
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
        if screen == "figurak" { SpikeFigureGallery() } else { flow }
    }

    @ViewBuilder private var flow: some View {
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
    /// Today's sample answers by hour (for the chart carousel).
    var today: [(Double, Int)] = []
    var weekAvg: Double = 5
}

enum SpikeItems {
    static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

    static let all: [SpikeItem] = [
        SpikeItem(id: "energy", label: "Energia", question: "Mennyi energia van benned most?", low: "Üres", high: "Tele",
                  a: rgb(1, 0.80, 0.35), b: rgb(0.98, 0.52, 0.13), c: rgb(0.55, 0.20, 0.10), figure: .battery, start: 6,
                  today: [(7.6, 5), (12.66, 7)], weekAvg: 5.4),
        SpikeItem(id: "mood", label: "Hangulat", question: "Milyen a hangulatod?", low: "Nagyon rossz", high: "Nagyon jó",
                  a: rgb(1, 0.74, 0.82), b: rgb(0.95, 0.38, 0.62), c: rgb(0.40, 0.14, 0.40), figure: .cloud, start: 6,
                  today: [(7.6, 6), (12.66, 7)], weekAvg: 6.1),
        SpikeItem(id: "stress", label: "Feszültség", question: "Mennyire vagy feszült?", low: "Nyugodt", high: "Túlfeszült",
                  a: rgb(0.70, 0.84, 1), b: rgb(0.36, 0.56, 0.98), c: rgb(0.12, 0.18, 0.45), figure: .spring, start: 4,
                  today: [(7.6, 5), (12.66, 3)], weekAvg: 5),
        SpikeItem(id: "body", label: "Fizikai fáradtság", question: "Mennyire fáradt a tested?", low: "Nagyon fáradt", high: "Egyáltalán nem",
                  a: rgb(0.55, 0.92, 0.70), b: rgb(0.13, 0.72, 0.50), c: rgb(0.04, 0.30, 0.24), figure: .body, start: 6,
                  today: [(7.6, 5), (12.66, 6)], weekAvg: 5.8),
        SpikeItem(id: "mental", label: "Fejtisztaság", question: "Mennyire tiszta a fejed?", low: "Köd", high: "Éles",
                  a: rgb(0.78, 0.72, 1), b: rgb(0.43, 0.36, 0.95), c: rgb(0.16, 0.12, 0.42), figure: .bulb, start: 6,
                  today: [(7.6, 6), (12.66, 7)], weekAvg: 6),
        SpikeItem(id: "motivation", label: "Motiváció", question: "Mennyi kedved van a mai dolgaidhoz?", low: "Semmi", high: "Tele vagyok vele",
                  a: rgb(0.86, 0.62, 1), b: rgb(0.58, 0.30, 0.90), c: rgb(0.20, 0.08, 0.38), figure: .bolt, start: 7,
                  today: [(7.6, 6), (12.66, 8)], weekAvg: 6.2),
        SpikeItem(id: "hunger", label: "Éhség", question: "Mennyire vagy éhes most?", low: "Egyáltalán nem", high: "Nagyon",
                  a: rgb(0.80, 0.95, 0.45), b: rgb(0.50, 0.78, 0.20), c: rgb(0.18, 0.32, 0.08), figure: .plate, start: 4,
                  today: [(7.6, 7), (12.66, 4)], weekAvg: 5),
        SpikeItem(id: "craving", label: "Sóvárgás", question: "Kívánsz most valamit?", low: "Nem", high: "Nagyon",
                  a: rgb(1, 0.82, 0.62), b: rgb(0.86, 0.52, 0.26), c: rgb(0.38, 0.18, 0.08), figure: .cookie, start: 3,
                  today: [(7.6, 2), (12.66, 3)], weekAvg: 4),
        SpikeItem(id: "rested", label: "Kipihentség", question: "Mennyire pihented ki magad éjjel?", low: "Egyáltalán nem", high: "Teljesen",
                  a: rgb(0.75, 0.80, 1), b: rgb(0.40, 0.46, 0.85), c: rgb(0.10, 0.12, 0.32), figure: .moon, start: 6),
        SpikeItem(id: "soreness", label: "Izomláz", question: "Mennyire van izomlázad?", low: "Nincs", high: "Nagyon erős",
                  a: rgb(0.74, 0.78, 0.88), b: rgb(0.40, 0.45, 0.58), c: rgb(0.12, 0.14, 0.22), figure: .dumbbell, start: 3),
        SpikeItem(id: "pain", label: "Fájdalom", question: "Fáj valami?", low: "Alig", high: "Nagyon",
                  a: rgb(1, 0.66, 0.72), b: rgb(0.90, 0.30, 0.42), c: rgb(0.36, 0.08, 0.16), figure: .pain, start: 2),
        SpikeItem(id: "digestion", label: "Emésztés", question: "Hogy érzi magát most a gyomrod?", low: "Nehéz, puffadt", high: "Könnyű, rendben",
                  a: rgb(0.70, 0.95, 0.78), b: rgb(0.30, 0.74, 0.50), c: rgb(0.06, 0.28, 0.18), figure: .stomach, start: 7),
        SpikeItem(id: "connection", label: "Kapcsolódás", question: "Mennyire érezted magad ma kapcsolódva másokhoz?", low: "Egyedül", high: "Nagyon",
                  a: rgb(0.62, 0.92, 0.95), b: rgb(0.16, 0.66, 0.78), c: rgb(0.04, 0.24, 0.30), figure: .connect, start: 6),
        SpikeItem(id: "day", label: "A nap mérlege", question: "Milyen volt a napod összességében?", low: "Nagyon rossz", high: "Nagyon jó",
                  a: rgb(0.60, 0.90, 0.95), b: rgb(0.15, 0.55, 0.70), c: rgb(0.04, 0.20, 0.28), figure: .scale, start: 7),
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

// MARK: - Question flow

struct SpikeQuestionFlow: View {
    let onDone: () -> Void
    @State private var items = SpikeItems.all
    @State private var index: Int
    @State private var value: Int
    @State private var dragBase: Int?
    @State private var painYes = false
    @State private var picked: [String] = []
    /// Answers so far, so stepping back shows what was given.
    @State private var answers: [Int: (value: Int, painYes: Bool, picked: [String])] = [:]

    static let cravingKinds = [("EDES", "Édes"), ("SOS", "Sós"), ("ZSIROS", "Zsíros"), ("BARMIT", "Bármit")]
    static let painRegions = [("FEJ", "Fej"), ("NYAK", "Nyak"), ("VALL", "Váll"), ("KONYOK", "Könyök"), ("CSUKLO_KEZ", "Csukló, kéz"),
                              ("FELSO_HAT", "Felső hát"), ("DEREK", "Derék"), ("CSIPO", "Csípő"), ("HAS", "Has"), ("TERD", "Térd"),
                              ("BOKA_LABFEJ", "Boka, lábfej"), ("EGYEB", "Egyéb")]
    private var painGate: Bool { item.id == "pain" && !painYes }
    private var chips: [(String, String)] {
        switch item.id {
        case "craving": Self.cravingKinds
        case "pain" where painYes: Self.painRegions
        default: []
        }
    }

    init(onDone: @escaping () -> Void) {
        self.onDone = onDone
        let start = min(SpikeItems.all.count - 1, max(0, UserDefaults.standard.integer(forKey: "spikeItem")))
        _index = State(initialValue: start)
        _value = State(initialValue: SpikeItems.all[start].start)
    }

    private var item: SpikeItem { items[index] }

    var body: some View {
        GeometryReader { geo in
            let dial = min(geo.size.width * 0.62, 290)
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
                    .padding(.horizontal, 28).padding(.top, 16)
                    .id(index).transition(.opacity)
                    SpikeFigure(kind: item.figure, value: painGate ? 1 : value, hue: item.b, variant: picked.last)
                        .padding(.top, 8)
                        .id("fig\(index)").transition(.scale(scale: 0.8).combined(with: .opacity))
                    Spacer(minLength: 0)
                    if painGate {
                        HStack(spacing: 12) {
                            VKButton("Nem", primary: false) { advance() }
                            VKButton("Igen") { withAnimation(.easeInOut(duration: 0.35)) { painYes = true } }
                        }
                        .padding(.horizontal, 28)
                        Spacer(minLength: 8)
                        VKButton("Kihagyom", primary: false) { advance() }.frame(width: 160).padding(.bottom, 12)
                    } else {
                        if !chips.isEmpty {
                            ChipFlow(spacing: 8) {
                                ForEach(chips, id: \.0) { chip in
                                    VKChip(chip.1, on: picked.contains(chip.0)) {
                                        withAnimation(.spring(response: 0.3)) {
                                            if let i = picked.firstIndex(of: chip.0) { picked.remove(at: i) } else { picked.append(chip.0) }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 20).padding(.bottom, 6)
                            if item.id == "pain" {
                                Text("Hol fáj? Aztán: mennyire?").font(.footnote).foregroundStyle(.white.opacity(0.7))
                            }
                        }
                        dialView(size: chips.isEmpty ? dial : dial * 0.72)
                        HStack {
                            Text(item.low); Spacer(); Text(item.high)
                        }
                        .font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.75))
                        .padding(.horizontal, 40).padding(.top, -6)
                        Spacer(minLength: 8)
                        HStack(spacing: 10) {
                            VKButton("Kihagyom", primary: false) { advance() }.frame(width: 140)
                            VKButton(index == items.count - 1 ? "Kész" : "Tovább") { advance() }
                        }
                        .padding(.horizontal, 20).padding(.bottom, 12)
                    }
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .overlay(alignment: .leading) {
            // a swipe to the right from the screen's left edge = back (as everywhere on iPhone)
            Color.clear.frame(width: 24).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 20).onEnded { g in if g.translation.width > 60 { back() } })
        }
    }

    private var topBar: some View {
        HStack {
            if index > 0 {
                VKCloseButton(symbol: "chevron.left", label: "Vissza az előző kérdésre") { back() }
            } else {
                VKCloseButton(symbol: "chevron.down", label: "Bezárom") {}
            }
            Spacer()
            HStack(spacing: 5) {
                ForEach(items.indices, id: \.self) { k in
                    Capsule().fill(k <= index ? Color.white : Color.white.opacity(0.35)).frame(width: k == index ? 16 : 5, height: 5)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: index)
            Spacer()
            Text("Most csak ennyi")
                .font(.footnote.weight(.semibold)).foregroundStyle(.white)
                .padding(.horizontal, 12).frame(minHeight: 36).glassEffect(.regular.interactive(), in: .capsule)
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
                    if abs(g.translation.height) < 4 && abs(g.translation.width) < 4 { dragBase = value; return }
                    let base = dragBase ?? value
                    let next = min(10, max(1, base - Int((g.translation.height / 26).rounded())))
                    if next != value { withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { value = next } }
                }
                .onEnded { g in
                    defer { dragBase = nil }
                    guard abs(g.translation.height) < 4 && abs(g.translation.width) < 4 else { return }
                    let c = CGPoint(x: size * 0.55, y: size * 0.525)
                    var deg = atan2(g.location.y - c.y, g.location.x - c.x) * 180 / .pi
                    if deg < 0 { deg += 360 }
                    var rel = deg - 135
                    if rel < 0 { rel += 360 }
                    if rel > 270 { rel = rel > 315 ? 0 : 270 }
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { value = 1 + Int((rel / 270 * 9).rounded()) }
                }
        )
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.45), trigger: value)
    }

    private func advance() {
        answers[index] = (value, painYes, picked)
        if index == items.count - 1 { onDone(); return }
        withAnimation(.easeInOut(duration: 0.45)) {
            index += 1
            restore()
        }
    }

    private func back() {
        guard index > 0 else { return }
        answers[index] = (value, painYes, picked)
        withAnimation(.easeInOut(duration: 0.45)) {
            index -= 1
            restore()
        }
    }

    private func restore() {
        let a = answers[index]
        value = a?.value ?? items[index].start
        painYes = a?.painYes ?? false
        picked = a?.picked ?? []
    }
}

// MARK: - Summary

struct SpikeSummary: View {
    let onDone: () -> Void
    @State private var mood: SpikeMood
    @State private var chartId: String? = UserDefaults.standard.string(forKey: "spikeChart") ?? "energy"
    @State private var infoId: Int? = 0
    @State private var dotIn = false

    private static let chartIds = ["mood", "stress", "energy", "mental", "body", "motivation", "hunger", "craving"]
    private var chartItems: [SpikeItem] { Self.chartIds.compactMap { id in SpikeItems.all.first { $0.id == id } } }

    init(onDone: @escaping () -> Void) {
        self.onDone = onDone
        let sample = ["energy": 7, "mood": 7, "stress": 3, "body": 6, "mental": 7, "motivation": 8, "hunger": 4, "craving": 3]
        let forced = UserDefaults.standard.string(forKey: "spikeMood").flatMap(SpikeMood.init(rawValue:))
        _mood = State(initialValue: forced ?? SpikeMood.pick(sample, moment: "delben"))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                hero
                chartCarousel
                infoCarousel
                VKVoiceRecorderRow(phase: .idle, prompt: "Mondj hozzá egy mondatot", onMic: {}, onTyped: { _ in })
                    .padding(18).frame(maxWidth: .infinity, alignment: .leading).background { VKCardBackground() }
                    .padding(.horizontal, 16)
                VKButton("Kész", action: onDone).frame(maxWidth: 220).padding(.bottom, 30)
            }
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(UserDefaults.standard.bool(forKey: "spikeBottom") ? .bottom : .top)
        .background(VK.ground.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .onAppear { withAnimation(.spring(response: 0.55, dampingFraction: 0.55).delay(0.6)) { dotIn = true } }
    }

    // MARK: hero — Boop acts out the state; tap him to see the other states (spike only)

    private var hero: some View {
        VStack(spacing: 6) {
            HStack {
                SpikeFourPills(done: [true, true, false, false])
                Text("DÉLBEN · 12:40").font(.caption.weight(.semibold)).tracking(1.2).foregroundStyle(.white.opacity(0.8))
                Spacer()
                VKCloseButton(symbol: "chevron.down", label: "Bezárom", action: onDone)
            }
            SpikeBoopMood(mood: mood, size: 104)
                .frame(height: 160)
                .contentShape(Rectangle())
                .onTapGesture {
                    let all = SpikeMood.allCases
                    mood = all[(all.firstIndex(of: mood)! + 1) % all.count]
                }
            Text(mood.title).font(.title.weight(.bold)).foregroundStyle(.white)
                .contentTransition(.opacity).id(mood.title)
            Text(mood.why).font(.subheadline).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 24)
                .id(mood.why)
            Text("Koppints Boopra a többi hangulatáért · \(SpikeMood.allCases.firstIndex(of: mood)! + 1)/\(SpikeMood.allCases.count)")
                .font(.caption2).foregroundStyle(.white.opacity(0.5)).padding(.top, 4)
        }
        .animation(.easeInOut(duration: 0.3), value: mood)
        .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 22)
        .frame(maxWidth: .infinity)
        .background { VKHeroPanel(tone: heroTone).animation(.easeInOut(duration: 0.6), value: mood) }
    }

    private var heroTone: VKHeroTone {
        switch mood {
        case .ragyogo, .lendületes, .elegedett, .izomlazas: .terheles
        case .nyugodt, .kapcsolodo, .kiegyensulyozott: .regeneracio
        case .kimerult, .almos, .kodos, .lehangolt: .alvas
        case .feszult, .fajos: .naplo
        case .ehes, .sovargo: .kaja
        }
    }

    // MARK: charts — screen-to-screen pages, neighbours peeking faintly, opens on Energia

    private var chartCarousel: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(chartItems) { item in
                        SpikeChartPage(item: item, isEnergy: item.id == "energy", dotIn: dotIn)
                            .containerRelativeFrame(.horizontal) { w, _ in w * 0.84 }
                            .scrollTransition(.interactive, axis: .horizontal) { c, phase in
                                c.opacity(phase.isIdentity ? 1 : 0.32).scaleEffect(phase.isIdentity ? 1 : 0.9)
                            }
                            .id(item.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 32, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $chartId)
            .scrollIndicators(.hidden)
            .frame(height: 300)
            // the page names as a strip, the current one lit
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 18) {
                        ForEach(chartItems) { item in
                            Text(item.label).font(.footnote.weight(item.id == chartId ? .bold : .medium))
                                .foregroundStyle(item.id == chartId ? item.b : VK.ink3)
                                .id(item.id)
                                .onTapGesture { withAnimation { chartId = item.id } }
                        }
                    }
                    .padding(.horizontal, 40)
                }
                .scrollIndicators(.hidden)
                .onChange(of: chartId) { _, id in withAnimation { proxy.scrollTo(id, anchor: .center) } }
                .onAppear { proxy.scrollTo(chartId, anchor: .center) }
            }
        }
    }

    // MARK: info — the same peeking pager

    private var infoCarousel: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 12) {
                    ForEach(0..<3, id: \.self) { k in
                        Group {
                            switch k {
                            case 0: computedCard
                            case 1: learnCard
                            default: proposalCard
                            }
                        }
                        .containerRelativeFrame(.horizontal) { w, _ in w * 0.84 }
                        .scrollTransition(.interactive, axis: .horizontal) { c, phase in
                            c.opacity(phase.isIdentity ? 1 : 0.4).scaleEffect(phase.isIdentity ? 1 : 0.94)
                        }
                        .id(k)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 32, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $infoId)
            .scrollIndicators(.hidden)
            .frame(height: 250)
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { k in
                    Capsule().fill(k == (infoId ?? 0) ? VK.ink : VK.ink3).frame(width: k == (infoId ?? 0) ? 20 : 7, height: 7)
                }
            }
            .frame(maxWidth: .infinity)
            .animation(.easeInOut(duration: 0.25), value: infoId)
        }
    }

    private func infoCard<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased()).font(.caption.weight(.semibold)).tracking(1.2).foregroundStyle(VK.ink2)
            content()
        }
        .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { VKCardBackground() }
    }

    private var computedCard: some View {
        infoCard("Amit most kiszámoltunk") {
            statRow(color: VK.regen, title: "Regeneráció", value: "68", note: "a reggeli bejelentkezésed +4 pontot adott")
            statRow(color: VK.terheles, title: "Mai terhelés-keret", value: "40–70", note: "eddig 22 · bőven van még hely")
            statRow(color: VK.fat, title: "Feszültség", value: "3", note: "3 napja csökken · heti átlag 5")
        }
    }

    private func statRow(color: Color, title: String, value: String, note: String) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 5, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(note).font(.caption).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Text(value).font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(color)
        }
    }

    private var learnCard: some View {
        infoCard("Boop tanul rólad") {
            Text("Hat-e az ebéd a délutáni energiádra?").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    Capsule().fill(LinearGradient(colors: [VK.alvas2, VK.alvas], startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * (dotIn ? 5.0 / 8 : 4.0 / 8))
                }
            }
            .frame(height: 12)
            HStack {
                Text("5 / 8 délután").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Spacer()
                Text("+1 ma").font(.subheadline.weight(.semibold)).foregroundStyle(VK.better)
            }
            Text("Még 3 délután, és megmondom.").font(.subheadline).foregroundStyle(VK.ink2)
        }
    }

    private var proposalCard: some View {
        infoCard("Javaslat") {
            Text("Könnyebb edzés ma").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
            Text("Reggel 3-as izomlázat és 4-es kipihentséget jeleztél: a felsőtest-napot két sorozattal rövidebbre venném.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                VKButton("Marad", primary: false) {}.frame(width: 110)
                VKButton("Kérem") {}
            }
        }
    }
}

/// One chart page: no card — the item's own glow on the ground, the value big, today's answers over the day,
/// the week's average as a dashed line (energy also shows Boop's prediction).
struct SpikeChartPage: View {
    let item: SpikeItem
    let isEnergy: Bool
    let dotIn: Bool

    private var points: [(Double, Int)] { dotIn ? item.today : Array(item.today.dropLast()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.label.uppercased()).font(.caption.weight(.semibold)).tracking(1.2).foregroundStyle(item.b)
                    Text(trend).font(.subheadline).foregroundStyle(VK.ink2)
                }
                Spacer()
                Text("\(item.today.last?.1 ?? 0)").font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                    .contentTransition(.numericText())
            }
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                let x = { (hour: Double) in CGFloat((hour - 6) / 18) * w }
                let y = { (v: Double) in h - CGFloat((v - 1) / 9) * h }
                ZStack(alignment: .topLeading) {
                    ForEach([1.0, 5.5, 10.0], id: \.self) { v in
                        Path { p in p.move(to: CGPoint(x: 0, y: y(v))); p.addLine(to: CGPoint(x: w, y: y(v))) }
                            .stroke(VK.hairline, lineWidth: 1)
                    }
                    if isEnergy {
                        Path { p in
                            for k in 0...36 {
                                let hour = 6 + Double(k) / 2
                                let v = 1 + 9 * (0.35 + 0.35 * exp(-pow((hour - 10.5) / 3.2, 2)) + 0.22 * exp(-pow((hour - 17) / 2.6, 2)) - (hour > 21 ? 0.15 : 0))
                                let pt = CGPoint(x: x(hour), y: y(v))
                                if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                            }
                        }
                        .stroke(item.b.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
                    }
                    Path { p in p.move(to: CGPoint(x: 0, y: y(item.weekAvg))); p.addLine(to: CGPoint(x: w, y: y(item.weekAvg))) }
                        .stroke(VK.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [2, 4]))
                    Text("heti átlag \(String(format: "%.1f", item.weekAvg))").font(.caption2).foregroundStyle(VK.ink3)
                        .offset(x: w - 80, y: y(item.weekAvg) - 16)
                    Path { p in
                        for (k, pt) in points.enumerated() {
                            let c = CGPoint(x: x(pt.0), y: y(Double(pt.1)))
                            if k == 0 { p.move(to: c) } else { p.addLine(to: c) }
                        }
                    }
                    .stroke(LinearGradient(colors: [item.a, item.b], startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    ForEach(Array(points.enumerated()), id: \.offset) { _, pt in
                        ZStack {
                            Circle().fill(item.b).frame(width: 30, height: 30).shadow(color: item.b.opacity(0.7), radius: 8)
                            Text("\(pt.1)").font(.footnote.weight(.bold)).foregroundStyle(.white)
                        }
                        .position(x: x(pt.0), y: y(Double(pt.1)))
                    }
                }
            }
            .frame(height: 170)
            HStack {
                ForEach(["06", "10", "14", "18", "22"], id: \.self) { Text($0); if $0 != "22" { Spacer() } }
            }
            .font(.caption2).foregroundStyle(VK.ink3)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background {
            RadialGradient(colors: [item.b.opacity(0.22), .clear], center: .top, startRadius: 0, endRadius: 220)
                .blur(radius: 6)
        }
    }

    private var trend: String {
        guard let last = item.today.last?.1 else { return "ma még nincs" }
        let d = Double(last) - item.weekAvg
        if abs(d) < 0.6 { return "a szokásos sávodban" }
        return d > 0 ? "a heti átlagod felett" : "a heti átlagod alatt"
    }
}

/// The four moments as tiny pills next to the time.
struct SpikeFourPills: View {
    let done: [Bool]
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<4, id: \.self) { k in
                Capsule().fill(done[k] ? Color.white : Color.white.opacity(0.3)).frame(width: 14, height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(done.filter { $0 }.count) bejelentkezés kész a négyből")
    }
}

/// All 14 figures side by side, low and high (review aid, `-checkinSpike figurak`).
struct SpikeFigureGallery: View {
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                ForEach(SpikeItems.all) { item in
                    VStack(spacing: 0) {
                        HStack(spacing: -40) {
                            SpikeFigure(kind: item.figure, value: 2, hue: item.b).scaleEffect(0.5).frame(width: 70, height: 74)
                            SpikeFigure(kind: item.figure, value: 9, hue: item.b).scaleEffect(0.5).frame(width: 70, height: 74)
                        }
                        Text(item.label).font(.caption2.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .padding(.vertical, 6).frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 16).fill(LinearGradient(colors: [item.b.opacity(0.55), item.c.opacity(0.6)],
                                                                                    startPoint: .top, endPoint: .bottom)))
                }
            }
            .padding(12).padding(.top, 40)
        }
        .background(VK.ground.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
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
