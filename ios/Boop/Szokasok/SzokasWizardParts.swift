import SwiftUI
import BoopCore
import BoopDesign

/// One picture choice of the wizard.
struct SzOption: Identifiable {
    var id: String { key }
    let key: String
    let title: String
    var line: String? = nil
    let art: String
    var why: String = ""
    var tag: String? = nil
}

/// A floating glossy icon with a soft halo that breathes.
struct SzFloatIcon: View {
    let art: String, hue: Color
    var size: CGFloat = 34
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate
            ZStack {
                Circle().fill(RadialGradient(colors: [hue.opacity(0.55), hue.opacity(0)], center: .center, startRadius: 0, endRadius: size * 1.9))
                    .frame(width: size * 3.6, height: size * 3.6).scaleEffect(1 + 0.06 * sin(t * 1.6))
                if !reduceMotion {
                    Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1.5)
                        .frame(width: size * 2.6, height: size * 2.6).scaleEffect(1 + 0.12 * ((t * 0.5).truncatingRemainder(dividingBy: 1)))
                        .opacity(1 - (t * 0.5).truncatingRemainder(dividingBy: 1))
                }
                VKGlossIcon(symbol: "circle", hue: hue, size: size, art: art)
                    .offset(y: 5 * sin(t * 1.3)).rotationEffect(.degrees(4 * sin(t * 0.9)))
            }
        }
        .frame(height: size * 2.9).accessibilityHidden(true)
    }
}

/// A sparkle burst fired by a counter.
struct SzBurst: View {
    let trigger: Int, hue: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        ZStack {
            if !reduceMotion {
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
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// One picture tile: glossy icon, title, quiet line, a tag; picked = hue wash, rim, corner tick, a wiggle.
struct SzTile: View {
    let o: SzOption, hue: Color, on: Bool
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
            .overlay { SzBurst(trigger: pop, hue: hue) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.spring(duration: 0.45, bounce: 0.45), value: on)
        .sensoryFeedback(.selection, trigger: pop)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

/// Boop's "why" bubble: the tallest reason reserves the height, so swapping never pushes the page.
struct SzWhy: View {
    let title: String, line: String, hue: Color
    var reserve: [String] = []
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VKGlossIcon(symbol: "circle", hue: hue, size: 15, art: "ikon-chat").frame(width: 34, height: 34)
                .accessibilityHidden(true)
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

/// The wizard's fixed choices: moments of the day, small-act ideas and celebrations, per chain.
enum SzChoices {
    static func moments(_ hue: SzHue) -> [SzOption] {
        hue == .morning ? [
            SzOption(key: "m-up", title: "Felkeltem", line: "minden reggel", art: "ikon-morning",
                     why: "Biztosan megtörténik, de nincs éles vége. Működik, csak kicsit lazább jel, mint egy konkrét mozdulat."),
            SzOption(key: "m-coffee", title: "Megittam a kávét", line: "minden reggel", art: "ikon-caffeine",
                     why: "Erős jel, mert pontosan érzed, mikor ér véget. Hétvégén is iszol kávét? Ha nem, válassz mást."),
            SzOption(key: "m-teeth", title: "Fogat mostam", line: "minden reggel", art: "ikon-recovery",
                     why: "Ugyanott, ugyanúgy, minden nap — ennél megbízhatóbb jel kevés van."),
        ] : [
            SzOption(key: "e-dinner", title: "Megvacsoráztam", line: "minden este", art: "meal-breakfast",
                     why: "A vacsora vége jól érezhető pont: innen indulhat a lassulás."),
            SzOption(key: "e-teeth", title: "Fogat mostam", line: "minden este", art: "ikon-recovery",
                     why: "Ugyanott, ugyanúgy, minden este — ennél megbízhatóbb jel kevés van."),
            SzOption(key: "e-bed", title: "Ágyba bújtam", line: "minden este", art: "ikon-bed",
                     why: "Az utolsó pont a napban. Ide pici, nyugodt tett illik."),
        ]
    }

    static let ownWhy = "Bármi jó, ami naponta egyszer, ugyanott és ugyanúgy történik — és tudod, mikor van vége."

    static func ideas(_ hue: SzHue) -> [SzOption] {
        hue == .morning ? [
            SzOption(key: "i1", title: "kiiszom egy pohár vizet", art: "water"),
            SzOption(key: "i2", title: "veszek egy mély levegőt", art: "ikon-yoga"),
            SzOption(key: "i3", title: "kimegyek 5 percre a fényre", art: "ikon-morning"),
            SzOption(key: "i4", title: "elolvasok egy oldalt", art: "ikon-journal"),
        ] : [
            SzOption(key: "i1", title: "leteszem a telefont a nappaliba", art: "ikon-journal"),
            SzOption(key: "i2", title: "veszek három mély levegőt", art: "ikon-yoga"),
            SzOption(key: "i3", title: "előkészítem a holnapi ruhát", art: "ikon-target"),
            SzOption(key: "i4", title: "elolvasok egy oldalt", art: "ikon-journal"),
        ]
    }

    static let cheers: [SzOption] = [
        SzOption(key: "Ökölrázás", title: "Ökölrázás", art: "ikon-react-good",
                 why: "Egy mozdulat a testeddel: ezt nem lehet csak fejben letudni, ezért működik a legjobban."),
        SzOption(key: "„Igen!”", title: "„Igen!”", art: "ikon-chat",
                 why: "Egy kimondott szó azonnal jó érzést ad — az agyad ezt a tetthez köti, és legközelebb könnyebb lesz."),
        SzOption(key: "Mosoly a tükörbe", title: "Mosoly a tükörbe", art: "ikon-react-neutral",
                 why: "Csendes, de igazi: a mosoly önmagában is jó érzést indít el. Reggel a fürdőben tökéletes."),
        SzOption(key: "Mély levegő", title: "Mély levegő", art: "ikon-yoga",
                 why: "Megnyugtat és lezár. Az esti láncban különösen jó, mert segít lelassulni."),
    ]
    static let cheerOwnWhy = "Bármi lehet, ami rögtön jó érzést ad. A lényeg: pár másodpercen belül jöjjön a tett után."

    static let effortQuestions: [(title: String, art: String, grades: [String])] = [
        ("Mennyi idő?", "ikon-sleep-time", ["2 perc alatt", "2–15 perc", "több"]),
        ("Mennyire fárasztó?", "ikon-load", ["alig", "érezhetően", "nagyon"]),
        ("Mennyi figyelem kell?", "ikon-memory", ["magától megy", "oda kell figyelni", "sok"]),
        ("Belefér a napodba?", "ikon-target", ["már belefér", "át kell rendezni", "teljesen új"]),
    ]
    static let effortWhy = [
        "Könnyű — pont ilyennel érdemes kezdeni. Az első hetekben a rendszeresség számít, nem a méret.",
        "Közepes. Megy, de a fáradt napokon ez fog először kimaradni. Kezdhetnénk a felével?",
        "Ez most nehéz. Javaslom, az első két hétben csak az első lépést csináld — utána én szólok, mikor jöhet több.",
    ]
}
