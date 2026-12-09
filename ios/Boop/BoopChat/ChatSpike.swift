#if DEBUG
import SwiftUI
import BoopDesign

// THROWAWAY simulator spike (mezo-r36n9.18): the chat of "Az egy AI", slice 1. Invented content only; nothing here
// talks to the server and nothing ships. Open with `-previewChatSpike YES`, plus:
//   -chatSpike empty|chat|open|stream|drawer|plus|mode|settings     which state to show (default chat)
//   -chatAvatar a|b|c                                                which face Boop wears (default a)

// MARK: - Boop's face (three candidates)

enum SpikeAvatar: String, CaseIterable {
    case a, b, c
    static var picked: SpikeAvatar { SpikeAvatar(rawValue: UserDefaults.standard.string(forKey: "chatAvatar") ?? "a") ?? .a }
    var name: String { switch self { case .a: "Napszem"; case .b: "Csepp"; case .c: "Aura" } }
}

struct SpikeFace: View {
    var kind: SpikeAvatar = .picked
    var size: CGFloat
    var thinking = false
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var still

    private var warm: RadialGradient {
        RadialGradient(colors: [Color(red: 1, green: 0.93, blue: 0.76), VK.terheles2, VK.terheles],
                       center: .init(x: 0.32, y: 0.26), startRadius: 1, endRadius: size * 0.8)
    }

    var body: some View {
        ZStack {
            Circle().fill(VK.terheles.opacity(0.32)).blur(radius: size * 0.28).frame(width: size * 1.35, height: size * 1.35)
            switch kind {
            case .a:
                Circle().fill(warm).frame(width: size, height: size)
                eyes(gap: 0.2, w: 0.12, h: 0.2, y: 0.02)
            case .b:
                RoundedRectangle(cornerRadius: size * 0.42, style: .continuous).fill(warm)
                    .frame(width: size * 0.94, height: size)
                    .overlay(alignment: .top) {
                        Ellipse().fill(.white.opacity(0.35)).frame(width: size * 0.5, height: size * 0.16).blur(radius: size * 0.05).offset(y: size * 0.08)
                    }
                eyes(gap: 0.22, w: 0.15, h: 0.15, y: 0.0)
                Capsule().fill(VK.onHue.opacity(0.75)).frame(width: size * 0.16, height: max(1.5, size * 0.035)).offset(y: size * 0.2)
            case .c:
                Circle().strokeBorder(AngularGradient(colors: [VK.terheles, VK.terheles2, VK.regen2, VK.alvas2, VK.terheles], center: .center),
                                      lineWidth: size * 0.16).frame(width: size, height: size)
                Circle().fill(warm).frame(width: size * 0.42, height: size * 0.42)
            }
        }
        .scaleEffect(breathe ? 1.04 : 1)
        .onAppear { if !still { withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { breathe = true } } }
        .accessibilityHidden(true)
    }

    private func eyes(gap: CGFloat, w: CGFloat, h: CGFloat, y: CGFloat) -> some View {
        HStack(spacing: size * gap) {
            Capsule().fill(VK.onHue.opacity(0.85)).frame(width: size * w, height: size * h)
            Capsule().fill(VK.onHue.opacity(0.85)).frame(width: size * w, height: size * h)
        }
        .offset(x: thinking ? size * 0.07 : 0, y: size * y - (thinking ? size * 0.05 : 0))
    }
}

/// Hand-drawn reaction: a round face whose mouth says good / neutral / bad. No text.
struct ReactionFace: View {
    let kind: Int
    var on = false
    private var hue: Color { [VK.better, VK.terheles2, VK.worse][kind] }
    var body: some View {
        Canvas { ctx, size in
            let d = min(size.width, size.height) - 10, o = CGPoint(x: (size.width - d) / 2, y: (size.height - d) / 2)
            let ink = on ? VK.onHue : VK.ink2
            let face = Path(ellipseIn: CGRect(origin: o, size: CGSize(width: d, height: d)))
            if on { ctx.fill(face, with: .color(hue)) } else { ctx.stroke(face, with: .color(ink), lineWidth: 1.6) }
            for x in [0.34, 0.66] {
                ctx.fill(Path(ellipseIn: CGRect(x: o.x + d * x - 1.6, y: o.y + d * 0.36, width: 3.2, height: 4.2)), with: .color(ink))
            }
            var mouth = Path()
            let l = CGPoint(x: o.x + d * 0.32, y: o.y + d * 0.66), r = CGPoint(x: o.x + d * 0.68, y: o.y + d * 0.66)
            mouth.move(to: l)
            let bend: CGFloat = kind == 0 ? 0.16 : kind == 2 ? -0.16 : 0
            mouth.addQuadCurve(to: r, control: CGPoint(x: o.x + d * 0.5, y: o.y + d * (0.66 + bend * 1.6)))
            ctx.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        }
    }
}

// MARK: - Invented content

private struct SpikeSource: Identifiable { let id = UUID(); let icon: String; let hue: Color; let title: String; let why: String; let got: String }
private struct SpikeMemory: Identifiable { let id = UUID(); let icon: String; let label: String; let when: String; let gist: String; let match: Int }

private enum Sample {
    static let question = "Miért voltam tegnap ilyen fáradt az edzés után?"
    static let answer = "Tegnap 5 óra 40 percet aludtál, és ebéd után alig ettél szénhidrátot. A naptáradban hat megbeszélés volt délelőtt, a napod így már az edzés előtt nehéz volt. Múlt kedden ugyanez történt: rövid éjszaka, sűrű délelőtt, és az esti edzésen két sorozattal kevesebbet bírtál."
    static let sources = [
        SpikeSource(icon: "moon.fill", hue: VK.alvas2, title: "Alvás · elmúlt 7 éjszaka", why: "Mennyit aludtál az edzés előtti éjjel", got: "Tegnap 5 ó 40 p, a heti átlag 7 ó 05 p"),
        SpikeSource(icon: "dumbbell.fill", hue: VK.terheles, title: "Edzésnapló · tegnap", why: "Hogy ment maga az edzés", got: "Hát és váll, 14 sorozat a tervezett 16-ból"),
        SpikeSource(icon: "fork.knife", hue: VKHue.kaja.strong, title: "Étkezés · tegnap", why: "Volt-e elég energia az edzéshez", got: "Szénhidrát 142 g, a cél 260 g"),
        SpikeSource(icon: "calendar", hue: VK.regen, title: "Naptár és napi terhelés · tegnap", why: "Mennyire volt sűrű a napod", got: "6 megbeszélés délelőtt, a nap „szoros”"),
    ]
    static let memories = [
        SpikeMemory(icon: "sun.max.fill", label: "Napi összefoglaló", when: "dec. 1., kedd", gist: "Rövid éjszaka után sűrű délelőtt, az esti edzésen korábban abbahagytad. Este azt írtad, hogy „teljesen üres voltam”.", match: 86),
        SpikeMemory(icon: "book.fill", label: "Naplóbejegyzés", when: "nov. 24., kedd", gist: "Azt írtad, hogy ha délután nem eszel rendesen, az edzés végére elfogy az erőd.", match: 78),
    ]
    static let facts = ["Hetente négyszer edzel, este hat után", "Kevés alvás után gyengébb az esti edzésed", "A megbeszélések napján ritkán ebédelsz időben", "A cél: izomtömeg megtartása fogyás közben"]
    static let followUps = ["Mit egyek ma edzés előtt?", "Hogyan néz ki a holnapi napom?", "Mutasd a múlt keddet"]
    static let suggestions = ["Hogyan aludtam a héten?", "Mennyire lesz nehéz a mai napom?", "Mit egyek edzés előtt?"]
    static let days = [("Ma", "Miért voltam tegnap ilyen fáradt…"), ("Tegnap", "Mit egyek a meccs előtt?"), ("dec. 7., hétfő", "Heti áttekintés"), ("dec. 6., vasárnap", "Pihenőnap, alvás")]
    static let threads = [("Edzésterv tavaszra", "dec. 4."), ("Hiányzó óraadatok", "dec. 2."), ("Fogyás üteme", "nov. 28.")]
}

// MARK: - The page

struct ChatSpikeRoot: View {
    private let state = UserDefaults.standard.string(forKey: "chatSpike") ?? "chat"
    @State private var drawer = false
    @State private var plus = false
    @State private var modeOpen = false
    @State private var settings = false
    @State private var mode = 0
    @State private var open: Set<String> = []
    @State private var remembered: Bool?
    @State private var input = ""
    @State private var personality = 1
    @State private var showSteps = true
    @State private var followUps = true
    @State private var bubble: String?
    @State private var reaction: Int?

    private static let modes = [("Magától vált", "A kérdéshez igazodik", "wand.and.stars"), ("Alapos", "Tovább gondolkodik, többnek néz utána", "brain"), ("Gyors", "Rövid, azonnali válasz", "bolt.fill")]
    private static let personalities = [("Támogató", "Biztat, a jót is észreveszi"), ("Tárgyszerű", "Röviden, kertelés nélkül"), ("Adatmániás", "Számokkal és összefüggésekkel"), ("Szigorú edző", "Számon kér, nem enged el")]

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if state == "empty" { empty } else { conversation }
                    Color.clear.frame(height: 300)
                }
                .padding(.horizontal, 16).padding(.top, 76)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .background(VK.ground.ignoresSafeArea())
            .overlay(alignment: .top) { topBar }
            composer
            if modeOpen { modeMenu }
            if drawer { drawerPanel.transition(.move(edge: .leading)) }
        }
        .sheet(isPresented: $plus) { plusSheet.presentationDetents([.height(320)]).presentationBackground(VK.ground) }
        .sheet(isPresented: $settings) { settingsSheet.presentationBackground(VK.ground) }
        .onAppear {
            switch state {
            case "open": bubble = "src"
            case "memory": bubble = "mem"
            case "facts": bubble = "fact"
            case "drawer": drawer = true
            case "plus": plus = true
            case "mode": modeOpen = true
            case "settings": settings = true
            default: break
            }
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack {
            roundButton("line.3.horizontal", "Beszélgetések") { withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { drawer = true } }
            Spacer()
            HStack(spacing: 9) {
                if state != "empty" { SpikeFace(size: 28, thinking: state == "stream") }
                VStack(alignment: .leading, spacing: 1) {
                    Text(state == "empty" ? "Új beszélgetés" : "Ma").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Text("dec. 9., szerda").font(.caption2).foregroundStyle(VK.ink3)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            Spacer()
            roundButton("square.and.pencil", "Új beszélgetés") {}
        }
        .padding(.horizontal, 16).padding(.top, 6)
    }

    private func roundButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(VK.fg)
                .frame(width: 44, height: 44).glassEffect(.regular, in: .circle)
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }

    // MARK: Empty

    private var empty: some View {
        VStack(spacing: 10) {
            SpikeFace(size: 96).padding(.top, 30).padding(.bottom, 8)
            Text("Jó reggelt!").font(.title.weight(.bold)).foregroundStyle(VK.ink)
            Text("Megvannak a tegnapi számaid. Miről beszéljünk?").font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
            VStack(spacing: 10) {
                ForEach(Sample.suggestions, id: \.self) { q in
                    HStack {
                        Text(q).font(.body.weight(.medium)).foregroundStyle(VK.ink)
                        Spacer()
                        Image(systemName: "arrow.up").font(.system(size: 13, weight: .semibold)).foregroundStyle(VK.ink2)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 52)
                    .background { VKCardBackground(radius: 18) }
                    .vkTint(VK.terheles, at: .leading, strength: 0.12, radius: 18)
                }
            }
            .padding(.top, 22)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Conversation

    private var conversation: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Spacer(minLength: 50)
                Text(Sample.question).font(.body).foregroundStyle(VK.ink).padding(14)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(VK.fg.opacity(0.12)))
            }
            VStack(alignment: .leading, spacing: 12) {
                if state == "stream" { streaming } else { answered }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var streaming: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).tint(VK.ink2)
                Text("Utánanéz: alvás, edzésnapló, naptár…").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background { VKCardBackground(radius: 14) }
            (Text("Tegnap 5 óra 40 percet aludtál, és ebéd után alig ettél").foregroundStyle(VK.ink)
                + Text(" ▍").foregroundStyle(VK.terheles)).font(.body).lineSpacing(4)
        }
    }

    private var answered: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Sample.answer).font(.body).lineSpacing(4).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                infoIcon("src", icon: "search", hue: VK.terheles, count: Sample.sources.count, label: "Utánanézett") { sourcesBubble }
                infoIcon("mem", icon: "memory", hue: VK.alvas2, count: Sample.memories.count, label: "Emlékek") { memoriesBubble }
                infoIcon("fact", icon: "facts", hue: VK.regen, count: Sample.facts.count, label: "Tudom rólad") { factsBubble }
                Spacer()
                ForEach(0..<3, id: \.self) { i in
                    Button { withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { reaction = reaction == i ? nil : i } } label: {
                        Image("kaja-ikon-" + ["react-good", "react-neutral", "react-bad"][i]).resizable().scaledToFit()
                            .frame(width: 30, height: 30)
                            .saturation(reaction == nil || reaction == i ? 1 : 0.15)
                            .opacity(reaction == nil ? 0.8 : reaction == i ? 1 : 0.45)
                            .scaleEffect(reaction == i ? 1.22 : 1)
                            .frame(width: 38, height: 38)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(["Jó válasz", "Semleges", "Rossz válasz"][i])
                }
            }
            learnChip
        }
    }

    private func infoIcon<Body: View>(_ key: String, icon: String, hue: Color, count: Int, label: String, @ViewBuilder content: @escaping () -> Body) -> some View {
        Button { bubble = bubble == key ? nil : key } label: {
            HStack(spacing: 5) {
                Image("kaja-ikon-" + icon).resizable().scaledToFit().frame(width: 26, height: 26)
                Text("\(count)").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            }
            .padding(.leading, 7).padding(.trailing, 12).frame(height: 38)
            .background(Capsule().fill(bubble == key ? hue.opacity(0.22) : VK.track))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label), \(count)")
        .popover(isPresented: Binding(get: { bubble == key }, set: { if !$0, bubble == key { bubble = nil } }), arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 12) {
                Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                content()
            }
            .padding(16).frame(width: 320, alignment: .leading)
            .presentationCompactAdaptation(.popover)
        }
    }

    @ViewBuilder private var sourcesBubble: some View {
        ForEach(Sample.sources) { s in
            HStack(alignment: .top, spacing: 10) {
                VKGlyphDisc(icon: s.icon, hue: s.hue, size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Text(s.why).font(.caption).foregroundStyle(VK.ink3)
                    Text(s.got).font(.footnote).foregroundStyle(VK.ink2)
                }
            }
        }
    }

    @ViewBuilder private var memoriesBubble: some View {
        ForEach(Sample.memories) { m in
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: m.icon).font(.footnote).foregroundStyle(VK.alvas2)
                    Text(m.label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Spacer()
                    Text(m.when).font(.caption).foregroundStyle(VK.ink3)
                }
                Text(m.gist).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Text("\(m.match)% egyezés").font(.caption2.weight(.medium)).foregroundStyle(VK.ink3)
                    Spacer()
                    Text("Nem ide illik").font(.caption.weight(.medium)).foregroundStyle(VK.ink2)
                        .padding(.horizontal, 10).padding(.vertical, 5).background(Capsule().fill(VK.track))
                }
            }
            .padding(12).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VK.track))
        }
    }

    @ViewBuilder private var factsBubble: some View {
        ForEach(Sample.facts, id: \.self) { f in
            HStack(alignment: .top, spacing: 8) {
                Circle().fill(VK.regen).frame(width: 5, height: 5).padding(.top, 7)
                Text(f).font(.footnote).foregroundStyle(VK.ink2)
            }
        }
    }

    private var learnChip: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: remembered == true ? "checkmark.circle.fill" : "lightbulb.fill").font(.footnote).foregroundStyle(VK.terheles2)
                Text(remembered == true ? "Megjegyeztem" : "Megjegyezném").font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
            }
            Text("A megbeszélésekkel teli napokon gyengébb az esti edzésed.").font(.footnote).foregroundStyle(VK.ink)
            HStack(spacing: 8) {
                if remembered == true {
                    pill("Visszavonom", strong: false) { remembered = nil }
                } else {
                    pill("Igen", strong: true) { remembered = true }
                    pill("Ne", strong: false) { remembered = false }
                }
            }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(VK.terheles2.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
    }

    private func pill(_ title: String, strong: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(strong ? VK.ground : VK.ink)
                .padding(.horizontal, 16).frame(minHeight: 34)
                .background(Capsule().fill(strong ? VK.fg : VK.track))
        }
        .buttonStyle(.plain)
    }

    // MARK: Composer

    private var composer: some View {
        VStack(alignment: .trailing, spacing: 8) {
            if followUps && state != "empty" && state != "stream" {
                ForEach(Sample.followUps, id: \.self) { q in
                    HStack(spacing: 8) {
                        Text(q).font(.footnote.weight(.medium)).foregroundStyle(VK.ink)
                        Image(systemName: "arrow.up").font(.caption2.weight(.bold)).foregroundStyle(VK.ink2)
                    }
                    .padding(.horizontal, 14).frame(minHeight: 36)
                    .glassEffect(.regular, in: .capsule)
                }
            }
            composerField
        }
        .padding(.horizontal, 12).padding(.bottom, 8)
    }

    private var composerField: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("", text: $input, prompt: Text("Kérdezd Boopot…").foregroundStyle(VK.fg.opacity(0.45)))
                .font(.body).foregroundStyle(VK.ink)
            HStack(spacing: 10) {
                Button { plus = true } label: {
                    Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink)
                        .frame(width: 36, height: 36).background(Circle().fill(VK.track))
                }
                .buttonStyle(.plain).accessibilityLabel("Kép vagy fájl csatolása")
                Button { withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { modeOpen.toggle() } } label: {
                    HStack(spacing: 6) {
                        Image(systemName: Self.modes[mode].2).font(.footnote.weight(.semibold))
                        Text(Self.modes[mode].0).font(.footnote.weight(.semibold))
                        Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(VK.ink3)
                    }
                    .foregroundStyle(VK.ink).padding(.horizontal, 12).frame(height: 36).background(Capsule().fill(VK.track))
                }
                .buttonStyle(.plain).accessibilityLabel("Válaszmód: \(Self.modes[mode].0)")
                Spacer()
                Image(systemName: "mic.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink2).frame(width: 36, height: 36)
                Image(systemName: "arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(VK.ground)
                    .frame(width: 36, height: 36).background(Circle().fill(VK.fg))
            }
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 12)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }

    private var modeMenu: some View {
        ZStack(alignment: .bottomLeading) {
            Color.black.opacity(0.001).ignoresSafeArea().onTapGesture { modeOpen = false }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(Self.modes.enumerated()), id: \.offset) { i, m in
                    Button { mode = i; modeOpen = false } label: {
                        HStack(spacing: 12) {
                            Image(systemName: i == mode ? "checkmark" : m.2).font(.subheadline.weight(.semibold)).foregroundStyle(i == mode ? VK.terheles : VK.ink2).frame(width: 22)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.0).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                                Text(m.1).font(.caption).foregroundStyle(VK.ink2)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(width: 290)
            .glassEffect(.regular, in: .rect(cornerRadius: 24))
            .padding(.leading, 28).padding(.bottom, 76)
        }
    }

    // MARK: Drawer

    private var drawerPanel: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.35).ignoresSafeArea().onTapGesture { withAnimation { drawer = false } }
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(VK.ink3)
                        Text("Keresés").foregroundStyle(VK.ink3)
                        Spacer()
                    }
                    .font(.body).padding(.horizontal, 14).frame(height: 44).background(Capsule().fill(VK.track))
                    Image(systemName: "square.and.pencil").font(.system(size: 16, weight: .semibold)).foregroundStyle(VK.ink)
                        .frame(width: 44, height: 44).background(Circle().fill(VK.track))
                }
                section("Napok")
                ForEach(Array(Sample.days.enumerated()), id: \.offset) { i, d in
                    HStack(spacing: 12) {
                        Circle().fill(i == 0 ? VK.terheles : VK.track).frame(width: 8, height: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(d.0).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                            Text(d.1).font(.footnote).foregroundStyle(VK.ink2).lineLimit(1)
                        }
                    }
                }
                section("Külön beszélgetések")
                ForEach(Sample.threads, id: \.0) { t in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t.0).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                        Text(t.1).font(.footnote).foregroundStyle(VK.ink3)
                    }
                }
                Spacer()
                HStack(spacing: 12) {
                    SpikeFace(size: 26)
                    Text("Boop beállításai").font(.body.weight(.medium)).foregroundStyle(VK.ink)
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                }
            }
            .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 18)
            .frame(width: 320).frame(maxHeight: .infinity, alignment: .top)
            .background(VK.ground.ignoresSafeArea())
        }
    }

    private func section(_ title: String) -> some View {
        Text(title).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3).padding(.top, 6)
    }

    // MARK: Sheets

    private var plusSheet: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Mit küldenél Boopnak?").font(.headline).foregroundStyle(VK.ink).padding(.bottom, 10)
            sheetRow("ikon-photo", "Fotó készítése")
            sheetRow("ikon-gallery", "Kép a galériából")
            sheetRow("ikon-file", "Fájl csatolása")
            sheetRow("meal-main", "Étel rögzítése")
        }
        .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func sheetRow(_ art: String, _ title: String) -> some View {
        HStack(spacing: 14) {
            Image("kaja-" + art).resizable().scaledToFit().frame(width: 38, height: 38)
            Text(title).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
            Spacer()
        }
        .frame(minHeight: 56)
    }

    private var settingsSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 8) {
                    SpikeFace(size: 72).padding(.top, 10)
                    Text("Boop").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                    Text("A társad, aki ismeri a napjaidat.").font(.subheadline).foregroundStyle(VK.ink2)
                }
                .frame(maxWidth: .infinity)
                section("Személyiség")
                VStack(spacing: 0) {
                    ForEach(Array(Self.personalities.enumerated()), id: \.offset) { i, p in
                        Button { personality = i } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.0).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                                    Text(p.1).font(.footnote).foregroundStyle(VK.ink2)
                                }
                                Spacer()
                                if i == personality { Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(VK.terheles) }
                            }
                            .padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background { VKCardBackground(radius: 20) }
                section("A válaszok")
                VStack(spacing: 0) {
                    toggleRow("Lépések kinyitva", "Alapból látszik, minek nézett utána", $showSteps)
                    toggleRow("Javasolt folytatások", "Rövid kérdések a válasz után", $followUps)
                }
                .background { VKCardBackground(radius: 20) }
                section("Amit Boop lát")
                VStack(spacing: 0) {
                    infoRow("calendar", VK.regen, "Naptár", "Az iPhone naptáraiból · 3 naptár")
                    infoRow("heart.fill", VK.worse, "Apple Health", "Alvás, pulzus, lépések, edzések")
                    infoRow("person.text.rectangle", VK.terheles, "Mit tud rólam Boop", "Tények, emlékek, minták")
                }
                .background { VKCardBackground(radius: 20) }
            }
            .padding(20)
        }
    }

    private func toggleRow(_ title: String, _ sub: String, _ on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                Text(sub).font(.footnote).foregroundStyle(VK.ink2)
            }
        }
        .tint(VK.regen).padding(.horizontal, 16).padding(.vertical, 12)
    }

    private func infoRow(_ icon: String, _ hue: Color, _ title: String, _ sub: String) -> some View {
        HStack(spacing: 12) {
            VKGlyphDisc(icon: icon, hue: hue, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                Text(sub).font(.footnote).foregroundStyle(VK.ink2)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
    }
}
#endif
