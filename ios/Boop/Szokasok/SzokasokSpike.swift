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

// MARK: - 4 · The habit wizard

struct SZWizard: View {
    @State var step: Int
    @State private var anchor = 2
    @State private var act = "kiiszom egy pohár vizet"
    @State private var effort = [0, 0, 0, 0]
    @State private var how = 0
    @State private var cheer = 1
    @State private var chainPick = 0
    @State private var vowed = false
    let count = 7
    let anchors = ["kész az ébredés", "kész a mérlegelés", "felkeltem", "megittam a kávét", "Saját szavakkal…"]
    let cheers = ["ökölrázás", "„Igen!”", "mosoly a tükörbe", "mély levegő", "Saját szavakkal…"]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var meta: (String, String, String) {
        switch step {
        case 1: ("Lánc", "Melyik láncba kerül?", "A reggeli a nap indítása, az esti a jó alvás előszobája.")
        case 2: ("Horgony", "Mihez kötöd?", "Valami, ami minden nap megtörténik, és tudod, mikor ér véget.")
        case 3: ("Pici tett", "Mi a pici tett?", "Olyan pici legyen, hogy ne lehessen kihagyni. A többi jön magától.")
        case 4: ("Mennyibe kerül", "Mennyibe kerül neked?", "Négy kérdés. Ha nehéz, segítek picivé tenni.")
        case 5: ("Pipálás", "Honnan tudjuk, hogy megvolt?", "Ha az adataidból látszik, magától kipipálódik.")
        case 6: ("Ünneplés", "Hogyan ünnepled?", "Rögtön utána. Ettől rögzül — nem vicc.")
        default: ("Vállalom", "Így néz ki a szokásod", "A pipa egy ígéret, nem beállítás.")
        }
    }
    var body: some View {
        let m = meta
        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 0) {
                    HStack {
                        VKCloseButton(symbol: "chevron.left", label: "Vissza") { go(-1) }
                        Spacer()
                        Text("Új szokás · \(step) / \(count)").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
                        Spacer()
                        VKCloseButton(label: "Félbehagyom") {}
                    }.padding(.horizontal, 16).padding(.top, 8)
                    progress.padding(.horizontal, 24).padding(.top, 10)
                    VStack(spacing: 8) {
                        Text(m.0).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        Text(m.1).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                        Text(m.2).font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                    }.padding(.horizontal, 24).padding(.top, 22)
                    sentence.padding(.horizontal, 20).padding(.top, 18)
                }
                .padding(.bottom, 26).frame(maxWidth: .infinity)
                .background { RTLivingHero(tone: .terheles) }
                VStack(spacing: 22) { content }.padding(.horizontal, 20)
                Color.clear.frame(height: 20)
            }
            .id(step)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
        }
        .animation(.spring(duration: 0.5, bounce: 0.18), value: step)
        .scrollIndicators(.hidden).background(VK.ground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            VKButton(step == count ? "Vállalom" : "Tovább") { go(1) }
                .disabled(step == count && !vowed)
                .padding(.horizontal, 20).padding(.bottom, 8)
                .background(LinearGradient(colors: [VK.ground.opacity(0), VK.ground], startPoint: .top, endPoint: .center).ignoresSafeArea())
        }
        .vkScheme()
    }
    func go(_ d: Int) { step = min(max(step + d, 1), count) }
    var progress: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(VK.track)
                Capsule().fill(LinearGradient(colors: [VK.terheles, VK.terheles2], startPoint: .leading, endPoint: .trailing))
                    .frame(width: g.size.width * Double(step) / Double(count))
            }
        }.frame(height: 6)
    }
    /// The recipe sentence filling up live; unfilled slots dashed.
    var sentence: some View {
        let a = step >= 2 ? anchors[anchor].replacingOccurrences(of: "kész az ", with: "megvolt az ").replacingOccurrences(of: "kész a ", with: "megvolt a ") : nil
        let t = step >= 3 ? act : nil
        let c = step >= 6 ? cheers[cheer] : nil
        return VStack(spacing: 10) {
            HStack(spacing: 2) {
                slot("Miután", a); Text(",").font(.headline).foregroundStyle(VK.ink2)
            }
            slot(nil, t)
            HStack(spacing: 6) { Text("Ünneplésül:").font(.headline).foregroundStyle(VK.ink2); slot(nil, c) }
        }
        .padding(16).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(VK.track))
        .animation(.spring(duration: 0.4), value: step)
    }
    func slot(_ lead: String?, _ v: String?) -> some View {
        HStack(spacing: 6) {
            if let lead { Text(lead).font(.headline).foregroundStyle(VK.ink2) }
            if let v { Text(v).font(.headline).foregroundStyle(VK.ink).padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(VK.terheles.opacity(0.25))).transition(.scale.combined(with: .opacity)) }
            else { Capsule().strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).frame(width: 110, height: 30) }
        }
    }
    @ViewBuilder var content: some View {
        switch step {
        case 1:
            RTChoice(title: "Reggeli lánc", line: "Most 5 szokás · a végére kerül", art: "ikon-morning", hue: VK.terheles, on: chainPick == 0) { chainPick = 0 }
            RTChoice(title: "Esti lánc", line: "Most 4 szokás · a végére kerül", art: "ikon-evening", hue: VK.alvas, on: chainPick == 1) { chainPick = 1 }
            RTInfo(title: "Boop", line: "A reggeli láncban 5 szokás van, ez a felső határ. Ha ezt hozzáteszed, egyet pihentetünk — kiválaszthatod a végén.")
        case 2:
            RTSection(title: "A láncod szokásai után") {
                RTFlow(items: Array(anchors.prefix(2))) { i in chip(anchors[i], anchor == i) { anchor = i } }
            }
            RTSection(title: "Mindennapi pillanatok") {
                RTFlow(items: Array(anchors.suffix(3))) { i in chip(anchors[i + 2], anchor == i + 2) { anchor = i + 2 } }
            }
        case 3:
            RTCard(tint: VK.terheles) {
                Text("A tett").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                TextField("pl. kiiszom egy pohár vizet", text: $act).font(.title3).foregroundStyle(VK.ink)
                HStack(spacing: 8) { Image(systemName: "mic.fill").foregroundStyle(VK.ink2); Text("Mondd el, leírom").font(.footnote).foregroundStyle(VK.ink2) }
            }
            RTInfo(title: "Boop", line: "Tipp: ne „edzek”, hanem „felveszem a cipőt”. Ne „meditálok”, hanem „egy mély levegő”.")
        case 4:
            effortRow(0, "Idő", ["2 perc alatt", "2–15 perc", "15 perc fölött"])
            effortRow(1, "Fizikai", ["alig", "érezhetően", "sokat"])
            effortRow(2, "Fejben", ["magától megy", "kell figyelem", "komoly erőfeszítés"])
            effortRow(3, "Belefér a napodba", ["már belefér", "át kell rendezni", "teljesen új"])
            RTInfo(title: "Boop", line: effort.reduce(0, +) <= 2 ? "Könnyű — pont ilyennel érdemes kezdeni." : "Ez már erős. Mi lenne, ha az első két hétben csak a felét csinálnád?")
        case 5:
            RTChoice(title: "Én pipálom", line: "Egy koppintás a Ma oldalon", art: "ikon-checkin", hue: VK.terheles, on: how == 0) { how = 0 }
            RTChoice(title: "Az adataimból", line: "Pl. mérlegelés, edzés, fehérjés reggeli, lefekvés", art: "ikon-trend", hue: VK.regen, on: how == 1) { how = 1 }
        case 6:
            RTFlow(items: cheers) { i in chip(cheers[i], cheer == i) { cheer = i } }
            RTInfo(title: "Boop", line: "Az ünneplés a pipánál is megjelenik, a te szavaiddal.")
        default:
            RTSection(title: "A Reggeli láncod így néz ki") {
                RTGroup {
                    ForEach(Array(["Ébredés időben", "Pohár víz", "Mérlegelés", "Fehérjés reggeli"].enumerated()), id: \.offset) { i, t in
                        HStack {
                            Text("\(i + 1).").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink3)
                            Text(t).font(.subheadline).foregroundStyle(VK.ink)
                            Spacer()
                        }.padding(.horizontal, 16).padding(.vertical, 10)
                        RTLine()
                    }
                    HStack {
                        Text("–").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink3)
                        Text("5 perc fény").font(.subheadline).strikethrough().foregroundStyle(VK.ink3)
                        Spacer()
                        Text("pihen").font(.caption.weight(.bold)).foregroundStyle(VK.ink2).padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(VK.track))
                    }.padding(.horizontal, 16).padding(.vertical, 10)
                    RTLine()
                    HStack {
                        Text("5.").font(.subheadline.weight(.bold)).foregroundStyle(VKHue.terheles.text)
                        Text(act).font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                        Spacer()
                        Text("új").font(.caption.weight(.bold)).foregroundStyle(VK.onHue).padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(VK.terheles))
                    }.padding(.horizontal, 16).padding(.vertical, 10)
                }
            }
            Button { withAnimation(.spring(duration: 0.4, bounce: 0.4)) { vowed.toggle() } } label: {
                HStack(spacing: 12) {
                    RTTick(color: VK.terheles, size: 30, filled: vowed)
                    Text("Vállalom: holnaptól a láncom része").font(.headline).foregroundStyle(VK.ink)
                    Spacer()
                }.padding(16).background { VKGlass() }
            }.buttonStyle(.plain).sensoryFeedback(.success, trigger: vowed)
        }
    }
    func chip(_ t: String, _ on: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(t).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).padding(.vertical, 9)
                .foregroundStyle(on ? VK.onHue : VK.ink).background(Capsule().fill(on ? VK.terheles : VK.track))
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
    func effortRow(_ k: Int, _ title: String, _ grades: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            RTPills(items: grades, on: Binding(get: { effort[k] }, set: { effort[k] = $0 }), hue: VK.terheles)
        }.frame(maxWidth: .infinity, alignment: .leading)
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
