import SwiftUI
import BoopDesign
import BoopCore

// THROWAWAY SPIKE (mezo-r36n9.380) — the Szokások look for the owner's OK. Fixtures only, nothing is sent.
// Launch: `-previewSzokasok ma|szoba|szokas|varazslo` (+ `-szokasStep N` for the wizard).

#if DEBUG

// MARK: - Fixtures

struct SZHabit: Identifiable {
    let id = UUID()
    let title: String
    let art: String
    var done: Bool
    var auto: Bool = false
    var anchored: Bool = true
    var strength: Double
    var hint: String? = nil
}

struct SZChain {
    let name: String
    let hue: Color
    let art: String
    var habits: [SZHabit]
    let streak: Int
    let best: Int
    /// This week, Monday first: 1 = done, 0 = missed, 2 = forgiven, -1 = still ahead.
    let week: [Int]
    var done: Int { habits.filter(\.done).count }
    var next: SZHabit? { habits.first { !$0.done && $0.hint == nil } }
}

@MainActor enum SZFix {
    static let morning = SZChain(name: "Reggeli lánc", hue: VK.terheles, art: "ikon-morning", habits: [
        SZHabit(title: "Ébredés időben", art: "ikon-sleep-time", done: true, auto: true, strength: 0.82),
        SZHabit(title: "Pohár víz", art: "ikon-recovery", done: true, strength: 0.64),
        SZHabit(title: "Mérlegelés", art: "ikon-weight", done: true, auto: true, strength: 0.71),
        SZHabit(title: "Fehérjés reggeli", art: "ikon-facts", done: false, auto: true, strength: 0.48),
        SZHabit(title: "5 perc fény", art: "ikon-morning", done: false, strength: 0.22),
    ], streak: 12, best: 19, week: [1, 1, 2, 1, -1, -1, -1])
    static let evening = SZChain(name: "Esti lánc", hue: VK.alvas, art: "ikon-evening", habits: [
        SZHabit(title: "Koffein-határ 14:00", art: "ikon-caffeine", done: false, auto: true, strength: 0.77, hint: "este dől el"),
        SZHabit(title: "Konyha zárva 20:00", art: "ikon-facts", done: false, auto: true, strength: 0.40, hint: "este dől el"),
        SZHabit(title: "Képernyő le", art: "ikon-journal", done: false, strength: 0.18),
        SZHabit(title: "Lefekvés időben", art: "ikon-bed", done: false, auto: true, strength: 0.55, hint: "holnap reggel derül ki"),
    ], streak: 4, best: 9, week: [1, 0, 1, 1, -1, -1, -1])
}

// MARK: - Shared drawings

/// The chain's filling ring: one segment per habit, done ones lit.
struct SZRing: View {
    let total: Int, done: Int, hue: Color
    var size: CGFloat = 56, line: CGFloat = 7
    var label: String? = nil
    @State private var shown = 0
    var body: some View {
        ZStack {
            ForEach(0..<max(total, 1), id: \.self) { i in
                let gap = 0.035, seg = 1.0 / Double(max(total, 1))
                Circle().trim(from: Double(i) * seg + gap / 2, to: Double(i + 1) * seg - gap / 2)
                    .stroke(i < shown ? hue : VK.track, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: i < shown ? hue.opacity(0.45) : .clear, radius: 5)
            }
            Text(label ?? "\(done)/\(total)").font(.system(size: size * 0.27, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(.spring(duration: 0.9).delay(0.3)) { shown = done } }
        .onChange(of: done) { _, d in withAnimation(.spring(duration: 0.5, bounce: 0.3)) { shown = d } }
        .accessibilityElement().accessibilityLabel("\(done) kész a \(total)-ból")
    }
}

/// The forgiving streak: the count and this week's seven days (forgiven = hollow ring).
struct SZStreak: View {
    let days: Int, week: [Int], hue: Color
    var compact = false
    var body: some View {
        VStack(alignment: compact ? .leading : .center, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(days)").font(.system(size: compact ? 17 : 26, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                Text("nap").font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            }
            HStack(spacing: compact ? 3 : 5) {
                ForEach(Array(week.enumerated()), id: \.offset) { _, s in
                    let d: CGFloat = compact ? 6 : 9
                    switch s {
                    case 1: Circle().fill(hue).frame(width: d, height: d)
                    case 2: Circle().strokeBorder(hue, lineWidth: 1.5).frame(width: d, height: d)
                    case 0: Circle().fill(VK.worse.opacity(0.55)).frame(width: d, height: d)
                    default: Circle().fill(VK.track).frame(width: d, height: d)
                    }
                }
            }
        }
        .accessibilityElement().accessibilityLabel("\(days) napos sorozat")
    }
}

// MARK: - 1 · The Ma card

struct SZMaCard: View {
    @State var morning: SZChain
    @State var evening: SZChain
    @State private var celebrate = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Szokások").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                Spacer()
                Image(systemName: "chevron.right").font(.subheadline).foregroundStyle(VK.ink3)
            }
            HStack(spacing: 12) {
                half(morning)
                Rectangle().fill(VK.hairline).frame(width: 1, height: 70)
                half(evening)
            }
            if let n = morning.next {
                HStack(spacing: 12) {
                    VKGlossIcon(symbol: "circle", hue: morning.hue, size: 15, art: n.art).frame(width: 38, height: 38)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Most jön").font(.caption.weight(.semibold)).foregroundStyle(VKHue.terheles.text)
                        Text(n.title).font(.headline).foregroundStyle(VK.ink)
                        if n.auto { Text("az étkezés rögzítéséből pipálódik").font(.caption).foregroundStyle(VK.ink2) }
                    }
                    Spacer()
                    Button(n.auto ? "Rögzítem" : "Megvan") { tick() }
                        .font(.subheadline.weight(.bold)).foregroundStyle(VK.onHue)
                        .padding(.horizontal, 16).padding(.vertical, 10).background(Capsule().fill(morning.hue))
                        .buttonStyle(.plain)
                }
                .padding(12).background(RoundedRectangle(cornerRadius: 18).fill(VK.track))
            } else {
                HStack(spacing: 10) {
                    RTTick(color: morning.hue, size: 26)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Tökéletes reggel").font(.headline).foregroundStyle(VK.ink)
                        Text("Ünneplésül: „Igen!” — ma a 13. nap.").font(.footnote).foregroundStyle(VK.ink2)
                    }
                }
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18).fill(morning.hue.opacity(0.18)))
                .scaleEffect(celebrate ? 1 : 0.96).opacity(celebrate ? 1 : 0.6)
                .onAppear { withAnimation(.spring(duration: 0.6, bounce: 0.4)) { celebrate = true } }
            }
        }
        .padding(16).background { VKGlass() }.vkTint(morning.hue, strength: 0.12)
        .sensoryFeedback(.success, trigger: morning.done)
    }
    func half(_ c: SZChain) -> some View {
        HStack(spacing: 10) {
            SZRing(total: c.habits.count, done: c.done, hue: c.hue)
            VStack(alignment: .leading, spacing: 4) {
                Text(c.name).font(.subheadline.weight(.bold)).foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.8)
                SZStreak(days: c.streak, week: c.week, hue: c.hue, compact: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }
    func tick() {
        guard let i = morning.habits.firstIndex(where: { !$0.done && $0.hint == nil }) else { return }
        withAnimation(.spring(duration: 0.5)) { morning.habits[i].done = true }
    }
}

/// The empty state: no chains yet.
struct SZMaEmpty: View {
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                SZRing(total: 3, done: 0, hue: VK.terheles, size: 52, line: 6, label: "")
                VKGlossIcon(symbol: "circle", hue: VK.terheles, size: 14, art: "ikon-morning").frame(width: 30, height: 30)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Szokások").font(.caption.weight(.semibold)).foregroundStyle(VKHue.terheles.text)
                Text("Építsd fel a reggeli láncod").font(.headline).foregroundStyle(VK.ink)
                Text("3 pici lépés, egymásra fűzve. Kb. 3 perc.").font(.footnote).foregroundStyle(VK.ink2)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.subheadline).foregroundStyle(VK.ink3)
        }
        .padding(16).background { VKGlass() }.vkTint(VK.terheles, strength: 0.14)
    }
}

struct SZMaPreview: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                Text("A Ma oldalon — futó reggel").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3).padding(.top, 70)
                SZMaCard(morning: SZFix.morning, evening: SZFix.evening)
                Text("Kész a reggeli lánc").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                SZMaCard(morning: { var m = SZFix.morning; for i in m.habits.indices { m.habits[i].done = true }; return m }(), evening: SZFix.evening)
                Text("Még nincs láncod").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                SZMaEmpty()
            }
            .padding(.horizontal, 16).padding(.bottom, 60)
        }
        .scrollIndicators(.hidden).background(VK.ground.ignoresSafeArea()).vkScheme()
    }
}

// MARK: - 2 · The Szokások room

struct SZRoom: View {
    @State private var morningOn = true
    @State private var eveningOn = true
    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                hero
                VStack(spacing: VK.gap) {
                    chain(SZFix.morning)
                    chain(SZFix.evening)
                    VKSectionTitle("Építs újat")
                    HStack(spacing: 12) {
                        build("Új szokás", "a varázslóval, 3 perc", "ikon-target", VK.regen)
                        build("Boop javasol", "a céljaidhoz illőt", "ikon-chat", VK.alvas)
                    }
                    VKSectionTitle("Emlékeztetők")
                    RTGroup {
                        reminder("Reggeli lánc", "6:40 · ébredés után 10 perccel", morningOn) { morningOn.toggle() }
                        RTLine()
                        reminder("Esti lánc", "21:30 · lefekvés előtt egy órával", eveningOn) { eveningOn.toggle() }
                    }
                    Text("Csak akkor szól, ha a láncban van még teendő.").font(.footnote).foregroundStyle(VK.ink3)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                }.padding(.horizontal, 16)
            }.padding(.bottom, 60)
        }
        .scrollIndicators(.hidden).background(VK.ground.ignoresSafeArea()).ignoresSafeArea(edges: .top)
        .overlay(alignment: .topLeading) { VKCloseButton(symbol: "chevron.left", label: "Vissza") {}.padding(.leading, 16).padding(.top, 8) }
        .vkScheme()
    }
    var hero: some View {
        VStack(spacing: 12) {
            Spacer().frame(height: 64)
            Text("Szokások").font(.largeTitle.weight(.bold)).foregroundStyle(.white)
            Text("Pici lépések, egymásra fűzve").font(.subheadline).foregroundStyle(.white.opacity(0.85))
            HStack(spacing: 28) {
                heroChain(SZFix.morning)
                heroChain(SZFix.evening)
            }.padding(.top, 6)
        }
        .padding(.horizontal, 16).padding(.bottom, 26).frame(maxWidth: .infinity)
        .background { RTLivingHero(tone: .ma) }
    }
    func heroChain(_ c: SZChain) -> some View {
        VStack(spacing: 8) {
            SZRing(total: c.habits.count, done: c.done, hue: c.hue, size: 104, line: 11)
            Text(c.name).font(.subheadline.weight(.bold)).foregroundStyle(.white)
            HStack(spacing: 4) {
                Text("\(c.streak) nap").font(.footnote.weight(.bold))
                Text("· legjobb \(c.best)").font(.footnote)
            }.foregroundStyle(.white.opacity(0.9))
        }
    }
    func chain(_ c: SZChain) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VKGlossIcon(symbol: "circle", hue: c.hue, size: 15, art: c.art).frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(c.name).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    Text("\(c.done) / \(c.habits.count) ma").font(.footnote).foregroundStyle(VK.ink2)
                }
                Spacer()
                SZStreak(days: c.streak, week: c.week, hue: c.hue)
            }
            VStack(spacing: 0) {
                ForEach(Array(c.habits.enumerated()), id: \.element.id) { i, h in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 0) {
                            ZStack {
                                if h.done { RTTick(color: c.hue, size: 30) }
                                else { Circle().fill(VK.track).frame(width: 30, height: 30)
                                       Text("\(i + 1)").font(.caption.weight(.bold)).foregroundStyle(VK.ink2) }
                            }
                            if i < c.habits.count - 1 {
                                Rectangle().fill(c.habits[i + 1].anchored ? c.hue.opacity(0.55) : VK.track)
                                    .frame(width: 3, height: 30)
                            }
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(h.title).font(.headline).foregroundStyle(VK.ink)
                            HStack(spacing: 6) {
                                if h.auto { Text("adatból").font(.caption2.weight(.bold)).foregroundStyle(c.hue)
                                    .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(c.hue.opacity(0.15))) }
                                Text(h.hint ?? (i == 0 ? "a lánc eleje" : "miután: \(c.habits[i - 1].title.lowercased())"))
                                    .font(.caption).foregroundStyle(VK.ink2)
                            }
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 3) {
                            Text("\(Int(h.strength * 100))%").font(.caption.weight(.bold)).foregroundStyle(VK.ink2)
                            RTFillLine(fraction: h.strength, color: c.hue, delay: 0.4 + Double(i) * 0.05).frame(width: 44)
                        }
                    }
                }
            }
            HStack {
                Text("Lánc szerkesztése").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Spacer()
                Text("+ szokás").font(.subheadline.weight(.semibold)).foregroundStyle(c.hue)
            }.padding(.top, 4)
        }
        .padding(16).background { VKGlass() }.vkTint(c.hue, strength: 0.10)
    }
    func build(_ t: String, _ l: String, _ art: String, _ hue: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VKGlossIcon(symbol: "circle", hue: hue, size: 16, art: art).frame(width: 40, height: 40)
            Text(t).font(.headline).foregroundStyle(VK.ink)
            Text(l).font(.footnote).foregroundStyle(VK.ink2)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).background { VKGlass() }.vkTint(hue, strength: 0.12)
    }
    func reminder(_ t: String, _ l: String, _ on: Bool, _ flip: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.headline).foregroundStyle(VK.ink)
                Text(l).font(.footnote).foregroundStyle(VK.ink2)
            }
            Spacer()
            RTSwitch(label: t, on: on, flip: flip)
        }.padding(.horizontal, 16).padding(.vertical, 10)
    }
}

// MARK: - 3 · One habit's page

struct SZHabitPage: View {
    let auto = 0.48
    let stages = ["még tudatos", "épül", "kezd magától menni", "magától megy"]
    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                VStack(spacing: 12) {
                    Spacer().frame(height: 64)
                    Text("Reggeli lánc · 4.").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                    Text("Fehérjés reggeli").font(.largeTitle.weight(.bold)).foregroundStyle(.white)
                    recipe.padding(.top, 4)
                }
                .padding(.horizontal, 20).padding(.bottom, 26).frame(maxWidth: .infinity)
                .background { RTLivingHero(tone: .terheles) }
                VStack(spacing: VK.gap) {
                    RTCard(tint: VK.terheles) {
                        HStack {
                            Text("Mennyire megy már magától").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                            Spacer()
                            Text("épül").font(.subheadline.weight(.bold)).foregroundStyle(VKHue.terheles.text)
                        }
                        vessel
                        Text("Még nagyjából 3–6 hét, amíg magától megy. Egy kihagyás nem nulláz, csak lassít.")
                            .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    RTCard(tint: VK.terheles) {
                        Text("Az elmúlt 8 hét").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        grid
                        HStack(spacing: 14) {
                            legend(VK.terheles, "megvolt"); legend(VK.worse.opacity(0.55), "kimaradt"); legend(VK.track, "nem volt napja")
                        }
                    }
                    RTCard(tint: VK.terheles) {
                        Text("Ami segít neki").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        context("Azonos napszak", 0.8); context("Horgony: mérlegelés után", 0.7); context("Ritmus", 0.55)
                    }
                    VKButton("Szerkesztés") {}
                    VKButton("Szüneteltetem", primary: false) {}
                }.padding(.horizontal, 16)
            }.padding(.bottom, 60)
        }
        .scrollIndicators(.hidden).background(VK.ground.ignoresSafeArea()).ignoresSafeArea(edges: .top)
        .overlay(alignment: .topLeading) { VKCloseButton(symbol: "chevron.left", label: "Vissza") {}.padding(.leading, 16).padding(.top, 8) }
        .vkScheme()
    }
    var recipe: some View {
        (Text("Miután ").foregroundStyle(.white.opacity(0.8))
         + Text("megmértem magam").bold().foregroundStyle(.white)
         + Text(", ").foregroundStyle(.white.opacity(0.8))
         + Text("30 g fehérjét eszem reggelire").bold().foregroundStyle(.white)
         + Text(". Ünneplésül: ").foregroundStyle(.white.opacity(0.8))
         + Text("„Igen!”").bold().foregroundStyle(.white))
            .font(.title3).multilineTextAlignment(.center)
            .padding(16).background(RoundedRectangle(cornerRadius: 20).fill(.white.opacity(0.14)))
    }
    var vessel: some View {
        VStack(spacing: 8) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    Capsule().fill(LinearGradient(colors: [VK.terheles2, VK.terheles], startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * auto)
                    ForEach([0.25, 0.6, 0.85], id: \.self) { m in
                        Rectangle().fill(VK.ground.opacity(0.6)).frame(width: 2).offset(x: g.size.width * m)
                    }
                }
            }.frame(height: 18)
            HStack {
                ForEach(Array(stages.enumerated()), id: \.offset) { i, s in
                    Text(s).font(.caption2.weight(i == 1 ? .bold : .regular)).foregroundStyle(i == 1 ? VK.ink : VK.ink3)
                    if i < stages.count - 1 { Spacer(minLength: 2) }
                }
            }
        }
    }
    var grid: some View {
        let pattern: [Int] = (0..<56).map { i in i > 52 ? -1 : (i % 9 == 4 ? 0 : (i < 12 && i % 3 == 0 ? 0 : (i % 17 == 8 ? 2 : 1))) }
        return VStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { d in
                HStack(spacing: 4) {
                    ForEach(0..<8, id: \.self) { w in
                        let s = pattern[w * 7 + d]
                        RoundedRectangle(cornerRadius: 4)
                            .fill(s == 1 ? VK.terheles : s == 0 ? VK.worse.opacity(0.55) : VK.track)
                            .frame(height: 16)
                    }
                }
            }
        }
    }
    func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 12, height: 12); Text(t).font(.caption).foregroundStyle(VK.ink2) }
    }
    func context(_ t: String, _ f: Double) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(t).font(.subheadline).foregroundStyle(VK.ink)
            RTFillLine(fraction: f, color: VK.terheles, delay: 0.4)
        }
    }
}

// MARK: - 4 · The habit wizard (round 2: icon tiles, motion, colour, a "miért?" on every pick)

struct SZOption {
    let title: String
    var line: String? = nil
    let art: String
    let why: String
    var tag: String? = nil
}

/// A floating glossy icon with a soft halo that breathes.
struct SZFloatIcon: View {
    let art: String, hue: Color
    var size: CGFloat = 34
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            ZStack {
                Circle().fill(RadialGradient(colors: [hue.opacity(0.55), hue.opacity(0)], center: .center, startRadius: 0, endRadius: size * 1.9))
                    .frame(width: size * 3.6, height: size * 3.6).scaleEffect(1 + 0.06 * sin(t * 1.6))
                Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1.5)
                    .frame(width: size * 2.6, height: size * 2.6).scaleEffect(1 + 0.12 * ((t * 0.5).truncatingRemainder(dividingBy: 1)))
                    .opacity(1 - (t * 0.5).truncatingRemainder(dividingBy: 1))
                VKGlossIcon(symbol: "circle", hue: hue, size: size, art: art)
                    .offset(y: 5 * sin(t * 1.3)).rotationEffect(.degrees(4 * sin(t * 0.9)))
            }
        }
        .frame(height: size * 2.9).accessibilityHidden(true)
    }
}

/// A sparkle burst fired by a counter.
struct SZBurst: View {
    let trigger: Int, hue: Color
    var body: some View {
        ZStack {
            ForEach(0..<14, id: \.self) { i in
                let a = Double(i) / 14 * 2 * .pi
                RoundedRectangle(cornerRadius: 2).fill([hue, VK.regen, VK.alvas, VK.terheles2][i % 4])
                    .frame(width: i.isMultiple(of: 2) ? 7 : 5, height: i.isMultiple(of: 2) ? 7 : 12)
                    .keyframeAnimator(initialValue: 1.0, trigger: trigger) { v, p in
                        v.rotationEffect(.degrees(p * 220)).offset(x: cos(a) * p * 70, y: sin(a) * p * 70 + p * p * 18)
                            .opacity(p >= 1 ? 0 : 1 - p * 0.9).scaleEffect(1.1 - p * 0.5)
                    } keyframes: { _ in
                        LinearKeyframe(0.0, duration: 0.001)
                        CubicKeyframe(1.0, duration: 0.75)
                    }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// One picture tile: glossy icon, title, quiet line, a tag; picked = hue wash, rim, corner tick, a wiggle.
struct SZTile: View {
    let o: SZOption, hue: Color, on: Bool
    let tap: () -> Void
    @State private var pop = 0
    var body: some View {
        Button { pop += 1; tap() } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VKGlossIcon(symbol: "circle", hue: hue, size: 19, art: o.art).frame(width: 44, height: 44)
                        .keyframeAnimator(initialValue: 0.0, trigger: pop) { v, k in
                            v.scaleEffect(1 + 0.25 * sin(k * .pi)).rotationEffect(.degrees(12 * sin(k * 3 * .pi)))
                        } keyframes: { _ in LinearKeyframe(0.0, duration: 0.001); CubicKeyframe(1.0, duration: 0.5) }
                    Spacer(minLength: 4)
                    if let tag = o.tag {
                        Text(tag).font(.caption2.weight(.bold)).foregroundStyle(on ? VK.onHue : hue)
                            .padding(.horizontal, 7).padding(.vertical, 3).background(Capsule().fill(on ? hue : hue.opacity(0.16)))
                    }
                }
                Text(o.title).font(.headline).foregroundStyle(VK.ink).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let line = o.line {
                    Text(line).font(.footnote).foregroundStyle(VK.ink2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(14).frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(LinearGradient(colors: [hue.opacity(on ? 0.30 : 0.07), hue.opacity(on ? 0.12 : 0.03)], startPoint: .topLeading, endPoint: .bottomTrailing))
                RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(on ? hue : VK.hairline, lineWidth: on ? 2 : 1)
            }
            .overlay(alignment: .bottomTrailing) {
                RTTick(color: hue, size: 24).padding(10).scaleEffect(on ? 1 : 0.01).opacity(on ? 1 : 0)
            }
            .overlay { SZBurst(trigger: pop, hue: hue) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.spring(duration: 0.45, bounce: 0.45), value: on)
        .sensoryFeedback(.selection, trigger: pop)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

/// Boop's "why" bubble: swaps in with a little lift whenever the reason changes.
struct SZWhy: View {
    let title: String, line: String, hue: Color
    /// Every line this bubble may show: the tallest one sets the height, so swapping never pushes the page.
    var reserve: [String] = []
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VKGlossIcon(symbol: "circle", hue: hue, size: 15, art: "ikon-chat").frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                ZStack(alignment: .topLeading) {
                    ForEach(reserve, id: \.self) { Text($0).font(.subheadline).fixedSize(horizontal: false, vertical: true).hidden() }
                    Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        .id(line).transition(.opacity)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(hue.opacity(0.13))
            RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(hue.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .animation(.easeInOut(duration: 0.25), value: line)
        .accessibilityElement(children: .combine)
    }
}

struct SZWizard: View {
    @State var step: Int
    @State private var chainPick = 0
    @State private var anchor = 1
    @State private var act = "kiiszom egy pohár vizet"
    @State private var effort = [0, 0, 1, 0]
    @State private var how = 0
    @State private var cheer = 1
    @State private var vowed = false
    @State private var vowBurst = 0
    @State private var landed = false
    @State private var scrolling = UserDefaults.standard.bool(forKey: "szokasScroll")
    let count = 7
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var hue: Color { chainPick == 0 ? VK.terheles : VK.alvas }
    var hue2: Color { chainPick == 0 ? VK.terheles2 : VK.regen }

    let anchors: [SZOption] = [
        SZOption(title: "Kész az ébredés", line: "a lánc 1. szeme", art: "ikon-sleep-time", why: "A lánc előző szeme a legjobb horgony: az ébredés már 82%-ban magától megy, rá lehet építeni.", tag: "láncból"),
        SZOption(title: "Kész a mérlegelés", line: "a lánc 3. szeme", art: "ikon-weight", why: "Pont utána jön, ugyanott állsz. Tegyél egy poharat a mérleg mellé, és a jel magától ott lesz.", tag: "láncból"),
        SZOption(title: "Felkeltem", line: "minden reggel", art: "ikon-morning", why: "Biztosan megtörténik, de nincs éles vége. Működik, csak kicsit lazább jel, mint egy konkrét mozdulat."),
        SZOption(title: "Megittam a kávét", line: "minden reggel", art: "ikon-caffeine", why: "Erős jel, mert pontosan érzed, mikor ér véget. Csak hétvégén is iszol kávét? Ha nem, válassz mást."),
        SZOption(title: "Saját szavakkal", line: "bármi, ami naponta megvan", art: "ikon-text", why: "Bármi jó, ami naponta egyszer, ugyanott és ugyanúgy történik — és tudod, mikor van vége."),
    ]
    let ideas: [SZOption] = [
        SZOption(title: "kiiszom egy pohár vizet", art: "water", why: ""),
        SZOption(title: "veszek egy mély levegőt", art: "ikon-yoga", why: ""),
        SZOption(title: "felveszem a cipőm", art: "ikon-steps", why: ""),
        SZOption(title: "elolvasok egy oldalt", art: "ikon-journal", why: ""),
    ]
    let cheers: [SZOption] = [
        SZOption(title: "Ökölrázás", art: "ikon-react-good", why: "Egy mozdulat a testeddel: ezt nem lehet csak fejben letudni, ezért működik a legjobban."),
        SZOption(title: "„Igen!”", art: "ikon-chat", why: "Egy kimondott szó azonnal jó érzést ad — az agyad ezt a tetthez köti, és legközelebb könnyebb lesz."),
        SZOption(title: "Mosoly a tükörbe", art: "ikon-react-neutral", why: "Csendes, de igazi: a mosoly önmagában is jó érzést indít el. Reggel a fürdőben tökéletes."),
        SZOption(title: "Mély levegő", art: "ikon-yoga", why: "Megnyugtat és lezár. Az esti láncban különösen jó, mert segít lelassulni."),
        SZOption(title: "Saját szavakkal", art: "ikon-text", why: "Bármi lehet, ami rögtön jó érzést ad. A lényeg: pár másodpercen belül jöjjön a tett után."),
    ]

    var meta: (eyebrow: String, title: String, line: String, art: String) {
        switch step {
        case 1: ("Lánc", "Melyik láncba kerül?", "A reggeli elindítja a napot, az esti előkészíti az alvást.", chainPick == 0 ? "ikon-morning" : "ikon-evening")
        case 2: ("Horgony", "Mi után jön?", "Egy szokás akkor ragad, ha egy biztos pillanathoz kötöd.", "ikon-bell")
        case 3: ("Pici tett", "Mi a pici tett?", "Olyan pici legyen, hogy a legrosszabb napon is megcsináld.", "ikon-steps")
        case 4: ("Mennyibe kerül", "Mennyire nehéz?", "Négy gyors kérdés. Ha sok, segítek kisebbre venni.", "ikon-load")
        case 5: ("Pipálás", "Honnan tudjuk, hogy megvolt?", "Ha az adataidból látszik, nem kell pipálnod.", "ikon-checkin")
        case 6: ("Ünneplés", "Hogyan ünnepled?", "Rögtön utána. Ettől rögzül — tényleg.", "ikon-react-good")
        default: ("Vállalom", "Ilyen lesz a láncod", "Egy ígéret magadnak, nem egy beállítás.", "ikon-target")
        }
    }

    var body: some View {
        let m = meta
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 0) {
                    HStack {
                        VKCloseButton(symbol: "chevron.left", label: "Vissza") { go(-1) }
                        Spacer()
                        Text("Új szokás").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        Spacer()
                        VKCloseButton(label: "Félbehagyom") {}
                    }.padding(.horizontal, 16).padding(.top, 8)
                    dots.padding(.top, 12)
                    SZFloatIcon(art: m.art, hue: hue).padding(.top, 8).id("icon\(step)\(chainPick)")
                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                    VStack(spacing: 6) {
                        Text(m.eyebrow.uppercased()).font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(VK.ink2)
                        Text(m.title).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                        Text(m.line).font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                    }.padding(.horizontal, 24)
                    sentence.padding(.horizontal, 20).padding(.top, 18)
                }
                .padding(.bottom, 24).frame(maxWidth: .infinity)
                .background { RTLivingHero(tone: chainPick == 0 ? .terheles : .alvas).animation(.easeInOut(duration: 0.6), value: chainPick) }
                VStack(spacing: 16) { content }.padding(.horizontal, 20)
                    .id(step)
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
                Color.clear.frame(height: 24)
            }
        }
        .onScrollPhaseChange { _, phase in scrolling = phase.isScrolling || UserDefaults.standard.bool(forKey: "szokasScroll") }
        .animation(.spring(duration: 0.5, bounce: 0.2), value: step)
        .animation(.spring(duration: 0.45, bounce: 0.3), value: chainPick)
        .scrollIndicators(.hidden).background(VK.ground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if step == 4 { floatingGauge.transition(.move(edge: .bottom).combined(with: .opacity)) }
                VKButton(step == count ? "Vállalom" : "Tovább") { go(1) }
                    .disabled(step == count && !vowed)
            }
                .padding(.horizontal, 20).padding(.bottom, 8).padding(.top, 12)
                .background(LinearGradient(colors: [VK.ground.opacity(0), VK.ground], startPoint: .top, endPoint: .center).ignoresSafeArea())
        }
        .vkScheme()
    }
    func go(_ d: Int) { step = min(max(step + d, 1), count) }

    /// Seven beads: done ones filled, the current one stretched and glowing.
    var dots: some View {
        HStack(spacing: 6) {
            ForEach(1...count, id: \.self) { i in
                Capsule().fill(i <= step ? AnyShapeStyle(LinearGradient(colors: [hue, hue2], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(VK.track))
                    .frame(width: i == step ? 30 : 9, height: 9)
                    .shadow(color: i == step ? hue.opacity(0.6) : .clear, radius: 6)
            }
        }
        .animation(.spring(duration: 0.5, bounce: 0.4), value: step)
        .accessibilityElement().accessibilityLabel("\(step). lépés a \(count)-ból")
    }

    /// The recipe sentence filling up live; each filled slot pops in with its picture.
    var sentence: some View {
        let a: SZOption? = step >= 2 ? anchors[anchor] : nil
        let aText = a.map { $0.title.replacingOccurrences(of: "Kész az ", with: "megvolt az ").replacingOccurrences(of: "Kész a ", with: "megvolt a ").lowercased() }
        return VStack(spacing: 10) {
            HStack(spacing: 6) { Text("Miután").font(.headline).foregroundStyle(VK.ink2); slot(aText, a?.art) }
            slot(step >= 3 ? act : nil, ideas.first { $0.title == act }?.art ?? "ikon-steps")
            HStack(spacing: 6) { Text("Ünneplésül:").font(.headline).foregroundStyle(VK.ink2); slot(step >= 6 ? cheers[cheer].title : nil, cheers[cheer].art) }
        }
        .padding(16).frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
        }
        .animation(.spring(duration: 0.5, bounce: 0.45), value: step)
        .animation(.spring(duration: 0.5, bounce: 0.45), value: anchor)
        .animation(.spring(duration: 0.5, bounce: 0.45), value: cheer)
        .accessibilityElement(children: .combine)
    }
    @ViewBuilder func slot(_ v: String?, _ art: String?) -> some View {
        if let v {
            HStack(spacing: 6) {
                if let art { VKGlossIcon(symbol: "circle", hue: hue, size: 9, art: art).frame(width: 20, height: 20) }
                Text(v).font(.headline).foregroundStyle(VK.ink).lineLimit(2)
            }
            .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 5)
            .background(Capsule().fill(LinearGradient(colors: [hue.opacity(0.35), hue2.opacity(0.22)], startPoint: .leading, endPoint: .trailing)))
            .transition(.scale(scale: 0.4).combined(with: .opacity))
        } else {
            Capsule().strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).frame(width: 120, height: 30)
                .transition(.opacity)
        }
    }

    let grid = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    @ViewBuilder var content: some View {
        switch step {
        case 1: chainStep
        case 2:
            SZWhy(title: "Miért jó ez horgonynak?", line: anchors[anchor].why, hue: hue, reserve: anchors.map(\.why))
                .animation(.spring(duration: 0.45), value: anchor)
            LazyVGrid(columns: grid, spacing: 12) {
                ForEach(anchors.indices, id: \.self) { i in SZTile(o: anchors[i], hue: hue, on: anchor == i) { anchor = i } }
            }
        case 3: actStep
        case 4: effortStep
        case 5: howStep
        case 6:
            SZWhy(title: "Miért ünnepelj?", line: cheers[cheer].why, hue: hue, reserve: cheers.map(\.why))
                .animation(.spring(duration: 0.45), value: cheer)
            LazyVGrid(columns: grid, spacing: 12) {
                ForEach(cheers.indices, id: \.self) { i in SZTile(o: cheers[i], hue: hue, on: cheer == i) { cheer = i } }
            }
        default: vowStep
        }
    }

    // Step 1 — two lanes in their own colours, each showing its beads and the empty seat for the new one.
    var chainStep: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                lane(0, "Reggeli lánc", "ikon-morning", VK.terheles, VK.terheles2, filled: 5)
                lane(1, "Esti lánc", "ikon-evening", VK.alvas, VK.regen, filled: 4)
            }
            SZWhy(title: chainPick == 0 ? "Miért reggel?" : "Miért este?",
                  line: chainPick == 0 ? "Reggel még tiszta a fejed, és kevesebb dolog szól közbe. A reggeli láncban már 5 szokás van, ez a határ — ha ezt hozzáteszed, egyet pihentetünk."
                                       : "Az esti lánc a jó alvást készíti elő: ami este rendben van, az reggel energiaként jön vissza. Itt még van hely.",
                  hue: hue)
                .animation(.spring(duration: 0.45), value: chainPick)
        }
    }
    func lane(_ i: Int, _ name: String, _ art: String, _ c1: Color, _ c2: Color, filled: Int) -> some View {
        let on = chainPick == i
        return Button { chainPick = i } label: {
            VStack(spacing: 10) {
                VKGlossIcon(symbol: "circle", hue: c1, size: 26, art: art).frame(width: 60, height: 60)
                    .scaleEffect(on ? 1.15 : 0.95).rotationEffect(.degrees(on ? -8 : 0))
                Text(name).font(.headline).foregroundStyle(VK.ink)
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { k in
                        Circle().fill(k < filled ? c1 : .clear).frame(width: 9, height: 9)
                            .overlay(Circle().strokeBorder(c1, lineWidth: 1.5))
                    }
                    Circle().strokeBorder(on ? c1 : VK.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2])).frame(width: 12, height: 12)
                        .overlay { if on { Text("+").font(.caption2.weight(.heavy)).foregroundStyle(c1) } }
                }
                Text(filled >= 5 ? "tele · egy pihen" : "van hely").font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
            }
            .padding(.vertical, 18).frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(LinearGradient(colors: [c1.opacity(on ? 0.40 : 0.10), c2.opacity(on ? 0.18 : 0.04)], startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(on ? c1 : VK.hairline, lineWidth: on ? 2 : 1)
            }
            .shadow(color: on ? c1.opacity(0.35) : .clear, radius: 14, y: 6)
            .scaleEffect(on ? 1 : 0.96)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    // Step 3 — the field, a size meter that reacts to the words, and tappable ideas.
    var actStep: some View {
        let words = act.split(separator: " ").count
        let small = words <= 5
        return VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("A tett").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { k in
                            Capsule().fill(k < min(3, max(1, (words + 2) / 3)) ? (small ? VK.regen : VK.worse) : VK.track).frame(width: 14, height: 6)
                        }
                        Text(small ? "pici — jó" : "lehetne kisebb").font(.caption.weight(.bold)).foregroundStyle(small ? VK.regen : VK.worse)
                            .contentTransition(.interpolate)
                    }.animation(.spring(duration: 0.4), value: words)
                }
                TextField("pl. kiiszom egy pohár vizet", text: $act).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                HStack(spacing: 8) {
                    VKGlossIcon(symbol: "circle", hue: hue, size: 9, art: "ikon-mic").frame(width: 22, height: 22)
                    Text("Mondd el, leírom").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                }
            }
            .padding(16).background { VKGlass() }
            VStack(alignment: .leading, spacing: 10) {
                Text("Ötletek egy koppintásra").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                LazyVGrid(columns: grid, spacing: 10) {
                    ForEach(ideas.indices, id: \.self) { i in
                        let on = act == ideas[i].title
                        Button { withAnimation(.spring(duration: 0.4, bounce: 0.4)) { act = ideas[i].title } } label: {
                            HStack(spacing: 8) {
                                VKGlossIcon(symbol: "circle", hue: hue, size: 12, art: ideas[i].art).frame(width: 28, height: 28)
                                    .scaleEffect(on ? 1.15 : 1)
                                Text(ideas[i].title).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink).multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(10).frame(maxWidth: .infinity, minHeight: 58)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(hue.opacity(on ? 0.25 : 0.07)))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(on ? hue : .clear, lineWidth: 1.5))
                        }.buttonStyle(.plain).sensoryFeedback(.selection, trigger: on)
                    }
                }
            }
            SZWhy(title: "Miért ilyen pici?", line: small
                  ? "A pici tettet a legrosszabb napon is megcsinálod — így nem szakad meg a sorozat. Ha kedved van, csinálj többet; a pipához ennyi elég."
                  : "Ez már egy egész feladat. Vedd ki belőle az első mozdulatot: ne „edzek”, hanem „felveszem a cipőm”.", hue: small ? VK.regen : VK.worse)
                .animation(.spring(duration: 0.45), value: small)
        }
    }

    // Step 4 — four picture questions with bar-meter answers, and a gauge that swings with the total.
    var effortStep: some View {
        let total = effort.reduce(0, +)
        let level = total <= 2 ? 0 : (total <= 5 ? 1 : 2)
        let gaugeHue = [VK.regen, VK.terheles, VK.worse][level]
        return VStack(spacing: 14) {
            VStack(spacing: 0) {
                effortCard(0, "Mennyi idő?", "ikon-sleep-time", ["2 perc alatt", "2–15 perc", "több"])
                RTLine()
                effortCard(1, "Mennyire fárasztó?", "ikon-load", ["alig", "érezhetően", "nagyon"])
                RTLine()
                effortCard(2, "Mennyi figyelem kell?", "ikon-memory", ["magától megy", "oda kell figyelni", "sok"])
                RTLine()
                effortCard(3, "Belefér a reggeledbe?", "ikon-target", ["már belefér", "át kell rendezni", "teljesen új"])
            }
            .background { VKGlass() }
            SZWhy(title: "Miért kérdezem?", line: [
                "Könnyű — pont ilyennel érdemes kezdeni. Az első hetekben a rendszeresség számít, nem a méret.",
                "Közepes. Megy, de a fáradt napokon ez fog először kimaradni. Kezdhetnénk a felével?",
                "Ez most nehéz. Javaslom, az első két hétben csak az első lépést csináld — utána én szólok, mikor jöhet több.",
            ][level], hue: gaugeHue, reserve: [
                "Könnyű — pont ilyennel érdemes kezdeni. Az első hetekben a rendszeresség számít, nem a méret.",
                "Közepes. Megy, de a fáradt napokon ez fog először kimaradni. Kezdhetnénk a felével?",
                "Ez most nehéz. Javaslom, az első két hétben csak az első lépést csináld — utána én szólok, mikor jöhet több.",
            ])
        }
    }
    /// The floating meter above "Tovább": big while the page rests, a slim pill while it scrolls.
    var floatingGauge: some View {
        let total = effort.reduce(0, +)
        let level = total <= 2 ? 0 : (total <= 5 ? 1 : 2)
        let color = [VK.regen, VK.terheles, VK.worse][level]
        let label = ["Könnyű", "Közepes", "Nehéz"][level]
        let f = Double(total) / 8
        let d: CGFloat = scrolling ? 34 : 92
        let lw: CGFloat = scrolling ? 6 : 11
        return HStack(spacing: scrolling ? 10 : 16) {
            ZStack {
                Circle().trim(from: 0.5, to: 1).stroke(VK.track, style: StrokeStyle(lineWidth: lw, lineCap: .round))
                Circle().trim(from: 0.5, to: 0.5 + 0.5 * max(0.04, f))
                    .stroke(AngularGradient(colors: [VK.regen, VK.terheles, VK.worse], center: .center, startAngle: .degrees(180), endAngle: .degrees(360)),
                            style: StrokeStyle(lineWidth: lw, lineCap: .round))
                Capsule().fill(VK.ink).frame(width: scrolling ? 2.5 : 3.5, height: d * 0.36).offset(y: -d * 0.18)
                    .rotationEffect(.degrees(-90 + 180 * f))
                Circle().fill(VK.ink).frame(width: scrolling ? 6 : 10)
            }
            .frame(width: d, height: d).frame(height: d * 0.58, alignment: .top).offset(y: d * 0.08)
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(scrolling ? .headline : .title2.weight(.bold)).foregroundStyle(color).contentTransition(.interpolate)
                if !scrolling {
                    Text("ennyibe kerül most a szokás").font(.caption).foregroundStyle(VK.ink2).transition(.opacity)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, scrolling ? 14 : 18).padding(.vertical, scrolling ? 8 : 14)
        .background {
            RoundedRectangle(cornerRadius: scrolling ? 22 : 28, style: .continuous).fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: scrolling ? 22 : 28, style: .continuous).fill(color.opacity(0.14))
            RoundedRectangle(cornerRadius: scrolling ? 22 : 28, style: .continuous).strokeBorder(color.opacity(0.5), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.3), radius: 16, y: 6)
        .frame(maxWidth: scrolling ? 220 : .infinity)
        .animation(.spring(duration: 0.45, bounce: 0.3), value: scrolling)
        .animation(.spring(duration: 0.6, bounce: 0.35), value: total)
        .accessibilityElement().accessibilityLabel("Nehézség: \(label)")
    }
    func effortCard(_ k: Int, _ title: String, _ art: String, _ grades: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VKGlossIcon(symbol: "circle", hue: hue, size: 12, art: art).frame(width: 28, height: 28)
                Text(title).font(.headline).foregroundStyle(VK.ink)
            }
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { g in
                    let on = effort[k] == g
                    let c = [VK.regen, VK.terheles, VK.worse][g]
                    Button { withAnimation(.spring(duration: 0.4, bounce: 0.45)) { effort[k] = g } } label: {
                        VStack(spacing: 6) {
                            HStack(alignment: .bottom, spacing: 3) {
                                ForEach(0..<3, id: \.self) { b in
                                    Capsule().fill(b <= g ? (on ? c : VK.ink3) : VK.track).frame(width: 6, height: CGFloat(8 + b * 6))
                                }
                            }.frame(height: 22, alignment: .bottom)
                            Text(grades[g]).font(.caption.weight(.semibold)).foregroundStyle(on ? VK.ink : VK.ink2)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 10).padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 70)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(on ? c.opacity(0.22) : VK.track.opacity(0.5)))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(on ? c : .clear, lineWidth: 1.5))
                        .scaleEffect(on ? 1.04 : 1)
                    }
                    .buttonStyle(.plain).sensoryFeedback(.selection, trigger: on)
                    .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                }
            }
        }
        .padding(14)
    }

    // Step 5 — two tall tiles, each acting out how the tick will happen.
    var howStep: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                howTile(0, "Én pipálom", "Egy koppintás a Ma oldalon", hue)
                howTile(1, "Az adataimból", "Magától kipipálódik", VK.regen)
            }
            SZWhy(title: how == 0 ? "Miért pipálj te?" : "Honnan látom?", line: how == 0
                  ? "A pohár vizet nem látja a telefon. A koppintás egyben a pillanat is, amikor megünnepled."
                  : "Ha a tett nyomot hagy — mérlegelés, edzés, fehérjés reggeli, lefekvés —, a pipa magától jön, neked csak csinálnod kell.",
                  hue: how == 0 ? hue : VK.regen)
                .animation(.spring(duration: 0.45), value: how)
        }
    }
    func howTile(_ i: Int, _ title: String, _ line: String, _ c: Color) -> some View {
        let on = how == i
        return Button { how = i } label: {
            VStack(spacing: 12) {
                TimelineView(.animation(minimumInterval: 1.2, paused: reduceMotion || !on)) { ctx in
                    let beat = Int(ctx.date.timeIntervalSinceReferenceDate / 1.2) % 2 == 0
                    ZStack {
                        Circle().fill(c.opacity(0.15)).frame(width: 74, height: 74)
                        if i == 0 {
                            RTTick(color: c, size: 44, filled: !on || beat)
                                .scaleEffect(on && beat ? 1.1 : 1)
                        } else {
                            VStack(spacing: 4) {
                                VKGlossIcon(symbol: "circle", hue: c, size: 14, art: "ikon-trend").frame(width: 32, height: 32)
                                Text("adatból").font(.caption2.weight(.bold)).foregroundStyle(VK.onHue)
                                    .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(c))
                                    .opacity(!on || beat ? 1 : 0.35)
                            }
                        }
                    }
                    .animation(.spring(duration: 0.5, bounce: 0.5), value: beat)
                }
                Text(title).font(.headline).foregroundStyle(VK.ink)
                Text(line).font(.footnote).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
            }
            .padding(.vertical, 18).padding(.horizontal, 10).frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(c.opacity(on ? 0.22 : 0.06))
                RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(on ? c : VK.hairline, lineWidth: on ? 2 : 1)
            }
            .scaleEffect(on ? 1 : 0.96)
        }
        .buttonStyle(.plain)
        .animation(.spring(duration: 0.45, bounce: 0.4), value: on)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    // Step 7 — the chain as beads on a rope; the new bead drops into its seat, the resting one greys out.
    var vowStep: some View {
        let beads: [(String, String)] = [("Ébredés időben", "ikon-sleep-time"), ("Pohár víz", "water"), ("Mérlegelés", "ikon-weight"), ("Fehérjés reggeli", "meal-breakfast")]
        return VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(beads.enumerated()), id: \.offset) { i, b in bead(b.0, b.1, state: 0, last: false) }
                bead("5 perc fény", "ikon-morning", state: 1, last: false)
                bead(act, ideas.first { $0.title == act }?.art ?? "ikon-steps", state: 2, last: true)
                    .offset(y: landed || reduceMotion ? 0 : -40).opacity(landed || reduceMotion ? 1 : 0).scaleEffect(landed || reduceMotion ? 1 : 0.6, anchor: .leading)
            }
            .padding(16).background { VKGlass() }
            .onAppear { withAnimation(.spring(duration: 0.7, bounce: 0.5).delay(0.35)) { landed = true } }
            Button {
                withAnimation(.spring(duration: 0.4, bounce: 0.5)) { vowed.toggle() }
                if vowed { vowBurst += 1 }
            } label: {
                HStack(spacing: 12) {
                    RTTick(color: hue, size: 32, filled: vowed).scaleEffect(vowed ? 1.1 : 1)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Vállalom").font(.headline).foregroundStyle(VK.ink)
                        Text("Holnap reggeltől a láncom része").font(.footnote).foregroundStyle(VK.ink2)
                    }
                    Spacer()
                }
                .padding(16)
                .background {
                    RoundedRectangle(cornerRadius: 24, style: .continuous).fill(LinearGradient(colors: [hue.opacity(vowed ? 0.32 : 0.08), hue2.opacity(vowed ? 0.18 : 0.03)], startPoint: .leading, endPoint: .trailing))
                    RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(vowed ? hue : VK.hairline, lineWidth: vowed ? 2 : 1)
                }
                .overlay(alignment: .leading) { SZBurst(trigger: vowBurst, hue: hue).padding(.leading, 32) }
            }
            .buttonStyle(.plain).sensoryFeedback(.success, trigger: vowBurst)
            SZWhy(title: "Mi történik ezután?", line: "Holnap reggel a Ma oldalon az 5. helyen vár. Az első 5 pipa után megmutatom, mennyire megy már magától — és szólok, ha a horgony nem működik.", hue: hue)
        }
    }
    /// state: 0 = in the chain, 1 = resting, 2 = the new one.
    func bead(_ title: String, _ art: String, state: Int, last: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                if !last { Rectangle().fill(state == 1 ? VK.track : hue.opacity(0.45)).frame(width: 3).offset(y: 26) }
                Circle().fill(state == 2 ? AnyShapeStyle(LinearGradient(colors: [hue, hue2], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(state == 1 ? VK.track : hue.opacity(0.18)))
                    .frame(width: 40, height: 40)
                    .shadow(color: state == 2 ? hue.opacity(0.55) : .clear, radius: 10)
                VKGlossIcon(symbol: "circle", hue: hue, size: 11, art: art).frame(width: 26, height: 26)
                    .saturation(state == 1 ? 0 : 1).opacity(state == 1 ? 0.5 : 1)
            }
            .frame(width: 40, height: 52)
            Text(title).font(state == 2 ? .headline : .subheadline).foregroundStyle(state == 1 ? VK.ink3 : VK.ink)
                .strikethrough(state == 1)
            Spacer()
            if state > 0 {
                Text(state == 1 ? "pihen" : "új").font(.caption.weight(.bold)).foregroundStyle(state == 1 ? VK.ink2 : VK.onHue)
                    .padding(.horizontal, 9).padding(.vertical, 4).background(Capsule().fill(state == 1 ? VK.track : hue))
            }
        }
    }
}

// MARK: - Root

struct SzokasokPreviewRoot: View {
    let mode = UserDefaults.standard.string(forKey: "previewSzokasok") ?? "ma"
    var body: some View {
        switch mode {
        case "szoba": SZRoom()
        case "szokas": SZHabitPage()
        case "varazslo": SZWizard(step: max(1, UserDefaults.standard.integer(forKey: "szokasStep")))
        default: SZMaPreview()
        }
    }
}
#endif
