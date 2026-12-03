// Canteen, food sheet and draft, quick log, check-in. Labels and order follow EtelRoom/EtelMa, Composer, CaptureSheet
// and CheckinView in ios/Boop.
import SwiftUI

// MARK: - 10. The canteen

struct Canteen: View {
    @Environment(Nav.self) private var nav
    @State private var tab = 0
    @State private var taken = false
    @State private var dinner = 0
    private let beni = Who.of(.beni)
    struct Page: Identifiable { let id: Int }

    var body: some View { page.areaBar(["Ma", "Receptek", "Kamra", "Hét"], badges: [0, 2, 0, 0], ask: .beni, tab: $tab) }
    @ViewBuilder private var page: some View {
        let head = 272 * S, depth = 320 * S
        ScenePage(scene: "s_kantin", lift: 18, head: head, depth: depth, solid: 0.7, glow: [Color(0xC9652E), Color(0x7A3350)], title: "Kantin",
                  living: { y in AnyView(LivingScene(state: nav.world, top: 5, scroll: y, hidden: y > head)) }) { scale in
            ZStack(alignment: .bottomLeading) {
                LivingTouch(state: nav.world, scale: scale, height: head)
                VStack(alignment: .leading, spacing: 3) {
                    Cap("Étel", .white.opacity(0.9))
                    Text("Kantin").title(38).accessibilityAddTraits(.isHeader)
                }
                .shadow(color: C.ground.opacity(0.9), radius: 8)
                .padding(.horizontal, 22).padding(.bottom, 14).allowsHitTesting(false)
            }
        } content: {
            VStack(spacing: 26) {
                if tab == 0 { today } else { Text("Ez a fül a próbában nincs megrajzolva.").ty(16).foregroundStyle(C.soft).card() }
            }
        }
        .overlay(alignment: .topTrailing) {
            RoundButton(glyph: .tune, label: "Próbapanel: óra és időjárás") { nav.world.panel.toggle() }
                .padding(.horizontal, 16).padding(.top, 4)
        }
        .overlay(alignment: .bottom) { if nav.world.panel { LivingPanel(state: nav.world).padding(.bottom, 96) } }
    }

    @ViewBuilder private var today: some View {
        Button { nav.go(.chat(.beni, nil)) } label: {
            HStack(spacing: 14) {
                Portrait(who: beni, size: 60)
                VStack(alignment: .leading, spacing: 2) {
                    Cap("Most: uzsonna")
                    Text("A leves még meleg. Vacsorára csirkés rizs van a terven.").ty(16.5).foregroundStyle(.white)
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .pressable().accessibilityHint("Beszélek Bénivel")
        Cards(items: [Page(id: 0), Page(id: 1)]) { p in if p.id == 0 { budget } else { course } }
        HStack(spacing: 10) {
            door(.camera, "Fotó"); door(.pen, "Leírom"); door(.swap, "Szokásos")
        }
        Section(title: "Ablakok") {
            VStack(spacing: 10) {
                meal("i_oat", "Reggeli · 7:10", "Zabkása dióval", "520 kcal")
                meal("i_soup", "Ebéd · 12:30", "Leves és sült csirke", "860 kcal")
                meal("i_coffee", "Uzsonna · 15:40", "Joghurt és tejeskávé", "240 kcal")
                VStack(spacing: 14) {
                    HStack(spacing: 14) {
                        Pixel("i_chick").frame(width: 64, height: 64)
                        VStack(alignment: .leading, spacing: 3) {
                            Cap("Vacsora · 19:00", C.amber)
                            Text("Csirkés rizs").ty(18, .medium).foregroundStyle(.white)
                            Text("740 kcal · 48 g fehérje").ty(14.5).foregroundStyle(C.soft)
                        }
                        Spacer(minLength: 0)
                    }
                    if dinner == 0 {
                        HStack(spacing: 10) {
                            QuietPill(label: "Kihagyom") { dinner = 2 }
                            QuietPill(label: "Megeszem", glyph: .check) { nav.sheet = .food }
                        }
                    } else {
                        HStack {
                            Text("Ma kihagyod, rendben.").ty(15).foregroundStyle(C.soft)
                            Spacer()
                            Button("Mégsem") { dinner = 0 }.ty(15).frame(minHeight: 44)
                        }
                    }
                }
                .card(26, tint: beni.color)
            }
        }
        Section(title: "Víz") {
            HStack(spacing: 16) {
                Text(num1(nav.water) + " l").title(32).contentTransition(.numericText())
                Spacer()
                Chip(text: "+250", glyph: .drop) { withAnimation { nav.water += 0.25 } }
                Chip(text: "+500") { withAnimation { nav.water += 0.5 } }
            }
            .card(26)
        }
        Section(title: "Kiegészítők") {
            HStack {
                Icon(.leaf, 24, C.good)
                Text("D-vitamin").ty(17).foregroundStyle(.white)
                Spacer()
                Chip(text: taken ? "Bevéve" : "Bevettem", on: taken) { taken.toggle() }
            }
            .card(26, pad: 14)
        }
        QuietPill(label: "Kérdezd meg Bénit az étkezésedről", glyph: .chat) { nav.go(.chat(.beni, nil)) }
    }

    private func num1(_ v: Double) -> String { String(format: "%.2f", v).replacingOccurrences(of: ".", with: ",") }

    private var budget: some View {
        HStack(spacing: 20) {
            ZStack {
                Ring(value: 1620 / 2400)
                VStack(spacing: 0) {
                    Text("1620").title(31).monospacedDigit()
                    Text("megetted").ty(13, cap: 1.2).foregroundStyle(C.soft)
                }
            }
            .frame(width: 128, height: 128).accessibilityElement(children: .combine).accessibilityLabel("1620 kcal a 2400-ból")
            VStack(spacing: 12) { macro("Fehérje", 118, 170); macro("Szénhidrát", 172, 250); macro("Zsír", 51, 75) }
        }
        .frame(minHeight: 150).card(32, pad: 18, tint: beni.color)
    }
    private func macro(_ n: String, _ v: Int, _ of: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(n).ty(13, cap: 1.2).foregroundStyle(C.soft).lineLimit(1)
            Text("\(v) / \(of) g").ty(14.5, .medium, cap: 1.2).foregroundStyle(.white).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
            GeometryReader { g in
                Capsule().fill(.white.opacity(0.14)).overlay(alignment: .leading) { Capsule().fill(C.cream).frame(width: g.size.width * Double(v) / Double(of)) }
            }
            .frame(height: 4)
        }
        .accessibilityElement(children: .combine)
    }
    private var course: some View {
        VStack(alignment: .leading, spacing: 10) {
            Cap("A nap menete")
            HStack(alignment: .bottom, spacing: 18) {
                ForEach([("7:10", 520.0, true), ("12:30", 860, true), ("15:40", 240, true), ("19:00", 740, false)], id: \.0) { t, v, eaten in
                    VStack(spacing: 5) {
                        Text("\(Int(v))").ty(13, cap: 1.2).monospacedDigit().foregroundStyle(.white)
                        UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
                            .fill(eaten ? AnyShapeStyle(C.amber) : AnyShapeStyle(.white.opacity(0.14))).frame(width: 22, height: v / 12)
                        Text(t).ty(13, cap: 1.2).foregroundStyle(C.soft)
                    }
                    .frame(maxWidth: .infinity).accessibilityElement(children: .combine)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(minHeight: 150).card(32, pad: 18)
    }
    private func door(_ g: Glyph, _ t: String) -> some View {
        Button { nav.sheet = .food } label: {
            VStack(spacing: 8) { Icon(g, 26, C.cream); Text(t).ty(14.5, .medium, cap: 1.4).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7) }
                .frame(maxWidth: .infinity).card(26, pad: 14)
        }
        .pressable()
    }
    private func meal(_ art: String, _ when: String, _ what: String, _ kcal: String) -> some View {
        HStack(spacing: 14) {
            Pixel(art).frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Cap(when)
                Text(what).ty(16.5).foregroundStyle(.white)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Text(kcal).ty(14.5).monospacedDigit().foregroundStyle(C.soft)
        }
        .card(26, pad: 12)
    }
}

// MARK: - 11–12. Food sheet and draft

struct FoodSheet: View {
    @Environment(Nav.self) private var nav
    @ScaledMetric private var cell: CGFloat = 84
    @State private var draft = false
    @State private var when = 0
    @State private var text = ""
    @State private var photo = false
    @State private var more = ""
    @State private var detent: PresentationDetent = .medium
    @State private var items = [
        Item(id: "i_chick", name: "Sült csirkemell", source: "becslés", amount: 150, kcal: 1.65, p: 0.31, c: 0, f: 0.036),
        Item(id: "i_rice", name: "Főtt rizs", source: "kamra", amount: 180, kcal: 1.3, p: 0.027, c: 0.28, f: 0.003),
        Item(id: "i_oil", name: "Olívaolaj", source: "becslés · nézd át", amount: 10, kcal: 8.8, p: 0, c: 0, f: 1)]
    struct Item: Identifiable { let id: String; var name: String; let source: String; var amount, kcal, p, c, f: Double }
    private let times = ["Most", "fél órája", "1 órája", "2 órája", "Tegnap", "Más időpont"]
    private let shown = ["ma 17:20", "ma 16:50", "ma 16:20", "ma 15:20", "tegnap 17:20", "ma 17:20"]

    var body: some View {
        Group { if draft { draftView } else { entry } }
            .presentationDetents([.medium, .large], selection: $detent)
            .onAppear { if UserDefaults.standard.integer(forKey: "screen") == 12 { toDraft() } }
    }
    private func toDraft() { draft = true; detent = .large }

    private var entry: some View {
        SheetFrame(eyebrow: "Rögzítés · Uzsonna · 17:20", title: "Mit ettél?") {
            VStack(alignment: .leading, spacing: 10) {
                HStack { Cap("Mikor etted"); Spacer(); Text("Uzsonna · \(shown[when])").ty(14.5, .medium).foregroundStyle(.white) }
                ScrollView(.horizontal) {
                    HStack(spacing: 8) { ForEach(times.indices, id: \.self) { i in Chip(text: times[i], on: when == i) { when = i } } }.padding(.horizontal, 20)
                }
                .scrollIndicators(.hidden).padding(.horizontal, -20)
            }
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    if photo { Pixel("i_soup").frame(width: 64, height: 64) } else { Icon(.camera, 34, C.cream) }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Fotózd le a tányért").ty(18, .medium).foregroundStyle(.white)
                        Text("Boop felismeri, mi van rajta és mennyi").ty(14.5).foregroundStyle(C.soft)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 10) {
                    if photo { QuietPill(label: "Másik kép") {}; QuietPill(label: "Törlöm") { photo = false } }
                    else { QuietPill(label: "Fotózok") { photo = true }; QuietPill(label: "Képtárból") { photo = true } }
                }
            }
            .card(28, tint: C.amber)
            VStack(alignment: .leading, spacing: 10) {
                Cap("Vagy írd le")
                TextField("", text: $text, prompt: Text("pl. vacsora: csirke rizzsel és salátával").foregroundStyle(C.faint), axis: .vertical)
                    .ty(16.5).foregroundStyle(.white).lineLimit(2...5).padding(16)
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.2)))
            }
            let ready = photo || !text.trimmingCharacters(in: .whitespaces).isEmpty
            MainPill(label: photo && !text.isEmpty ? "Kiszámolom a fotóból és a leírásból" : photo ? "Kiszámolom a fotóból" : "Kiszámolom") { toDraft() }
                .opacity(ready ? 1 : 0.4).disabled(!ready)
            VStack(alignment: .leading, spacing: 10) {
                Cap("Vagy leírás nélkül")
                Entrances(items: [(.book, "Recept"), (.pantry, "Kamra"), (.code, "Vonalkód"), (.swap, "Szokásos")]) { toDraft() }
                Text("A vázlathoz utána is hozzátehetsz még receptet, kamra-tételt, fotót vagy szöveget.").ty(14).foregroundStyle(C.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var draftView: some View {
        SheetFrame(eyebrow: "Rögzítés · Uzsonna · 17:20", title: "Ezt látom") {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    Pixel("i_chick").frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 3) {
                        Cap("Mikor etted")
                        Text("Uzsonna · \(shown[when])").ty(16, .medium).foregroundStyle(.white)
                    }
                }
                Cap("Összesen")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: cell), alignment: .leading)], alignment: .leading, spacing: 12) {
                    total(sum(\.kcal), "kcal", "energia"); total(sum(\.p), "g", "fehérje")
                    total(sum(\.c), "g", "szénhidrát"); total(sum(\.f), "g", "zsír")
                }
            }
            .card(28, tint: C.amber)
            HStack { Cap("A tányéron"); Spacer(); Text("\(items.count) tétel").ty(14).foregroundStyle(C.soft) }
            VStack(spacing: 12) { ForEach($items) { $item in row($item) } }
            VStack(alignment: .leading, spacing: 10) {
                Cap("Hozzáteszek még")
                Entrances(items: [(.camera, "Fotó"), (.book, "Recept"), (.pantry, "Kamra"), (.code, "Vonalkód")]) {}
                HStack(spacing: 8) {
                    TextField("", text: $more, prompt: Text("…vagy írd le, mi volt még").foregroundStyle(C.faint), axis: .vertical)
                        .ty(16).foregroundStyle(.white).padding(.leading, 18).padding(.vertical, 14)
                    Button { more = "" } label: { Icon(.plus, 20, C.ground).frame(width: 44, height: 44).background(Circle().fill(C.cream)) }
                        .pressable().padding(.trailing, 6).accessibilityLabel("Hozzáadom a leírtakat")
                }
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.2)))
                Text("Semmi nem mentődik el, amíg át nem nézted.").ty(14).foregroundStyle(C.soft)
            }
        } foot: {
            HStack(spacing: 10) {
                QuietPill(label: "Mégsem") { nav.sheet = nil }
                MainPill(label: "Mentem", glyph: .check) { let k = sum(\.kcal); nav.sheet = nil; nav.say("Elmentve · \(k) kcal") }
            }
        }
    }
    private func sum(_ k: KeyPath<Item, Double>) -> Int { Int(items.reduce(0) { $0 + $1[keyPath: k] * $1.amount }.rounded()) }
    private func total(_ v: Int, _ unit: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(v)").title(27).monospacedDigit().lineLimit(1).fixedSize().contentTransition(.numericText())
                Text(unit).ty(13, cap: 1.1).foregroundStyle(C.soft).lineLimit(1)
            }
            Text(l).ty(13).foregroundStyle(C.soft).lineLimit(1).minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
    private func row(_ i: Binding<Item>) -> some View {
        let v = i.wrappedValue
        func g(_ x: Double) -> Int { Int((x * v.amount).rounded()) }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Pixel(v.id).frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 4) {
                    TextField("Tétel neve", text: i.name, axis: .vertical).ty(17, .medium).foregroundStyle(.white)
                    Text(v.source).ty(13).foregroundStyle(v.source.contains("nézd át") ? C.amber : C.soft)
                }
                Spacer(minLength: 4)
                Text("\(g(v.kcal)) kcal").ty(15).monospacedDigit().foregroundStyle(.white)
            }
            HStack(spacing: 8) {
                Text("Mennyiség").ty(14, cap: 1.3).foregroundStyle(C.soft).frame(maxWidth: .infinity, alignment: .leading)
                small(.minus, "\(v.name) kevesebb") { i.wrappedValue.amount = max(10, v.amount - 10) }
                Text("\(num(v.amount)) g").ty(17, cap: 1.3).monospacedDigit().foregroundStyle(.white).frame(minWidth: 64)
                small(.plus, "\(v.name) több") { i.wrappedValue.amount += 10 }
            }
            HStack {
                Text("F \(g(v.p))  ·  Sz \(g(v.c))  ·  Zs \(g(v.f))").ty(14).monospacedDigit().foregroundStyle(C.soft)
                Spacer()
                Button("Leveszem") { withAnimation { items.removeAll { $0.id == v.id } } }.ty(14.5, .medium).foregroundStyle(C.soft).frame(minHeight: 44).pressable()
            }
            .padding(.bottom, -8)
        }
        .card(26, pad: 16)
    }
    private func small(_ g: Glyph, _ l: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Icon(g, 17).frame(width: 44, height: 44).background(Circle().fill(.white.opacity(0.09))) }.pressable().accessibilityLabel(l)
    }
}

struct Entrances: View {
    let items: [(Glyph, String)]; let act: () -> Void
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(items, id: \.1) { g, t in
                Button(action: act) {
                    VStack(spacing: 8) { Icon(g, 24, C.cream); Text(t).ty(13, .medium, cap: 1.15).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.65) }
                        .frame(maxWidth: .infinity).card(24, pad: 10)
                }
                .pressable()
            }
        }
    }
}

// MARK: - 13. Quick log

struct QuickLog: View {
    @Environment(Nav.self) private var nav
    @Environment(\.dynamicTypeSize) private var dts
    @State private var text = ""
    private let doors: [(Glyph, String, String)] = [
        (.drop, "Víz", "egy koppintás"), (.leaf, "Kiegészítők", "bevettem"), (.dumbbell, "Edzés indítása", "a mai terv szerint"),
        (.ball, "Sport", "röpi, futás, bármi"), (.scale, "Súly", "mérés felvétele"), (.spark, "Check-in", "fél perc"),
        (.book, "Napló", "egy sor, bármikor"), (.moon, "Alvás", "éjszaka kézzel"), (.coin, "Kiadás", "készpénz"), (.bell, "Emlékeztető", "bármire")]

    var body: some View {
        SheetFrame(eyebrow: "Rögzítés", title: "Mit rögzítesz?") {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Pixel("i_soup").frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Étkezés").ty(18, .medium).foregroundStyle(.white)
                        Text("Boop kiszámolja, és megmondja, belefér-e").ty(14).foregroundStyle(C.soft)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                Flow {
                    ForEach([(Glyph.camera, "Fotó"), (.pen, "Szöveg"), (.code, "Vonalkód"), (.book, "Recept"), (.pantry, "Kamra"), (.cup, "Ital")], id: \.1) { g, t in
                        Chip(text: t, glyph: g) { nav.sheet = .food }
                    }
                }
            }
            .card(28, tint: C.amber)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: dts.isAccessibilitySize ? 2 : 3), spacing: 10) {
                ForEach(doors, id: \.1) { g, t, s in
                    Button { tap(t) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Icon(g, 26, C.cream).padding(.bottom, 6)
                            Text(t).ty(14.5, .medium, cap: 1.5).foregroundStyle(.white)
                            Text(s).ty(13, cap: 1.5).foregroundStyle(C.soft)
                            Spacer(minLength: 0)
                        }
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading).card(24, pad: 12)
                    }
                    .pressable().accessibilityElement(children: .combine)
                }
            }
        } foot: {
            HStack(spacing: 8) {
                TextField("", text: $text, prompt: Text("Mondd vagy írd: ebéd, csirke rizzsel…").foregroundStyle(C.faint))
                    .ty(16, cap: 1.3).foregroundStyle(.white).padding(.leading, 18).frame(minHeight: 56)
                Button { nav.sheet = .food } label: {
                    Image(systemName: "arrow.up").font(.system(size: 17, weight: .semibold)).foregroundStyle(C.ground)
                        .frame(width: 44, height: 44).background(Circle().fill(C.cream.opacity(text.isEmpty ? 0.4 : 1)))
                }
                .pressable().disabled(text.isEmpty).padding(.trailing, 6).accessibilityLabel("Tovább")
            }
            .background(Capsule().fill(.white.opacity(0.07))).overlay(Capsule().strokeBorder(.white.opacity(0.22)))
        }
    }
    private func tap(_ t: String) {
        nav.sheet = nil
        switch t {
        case "Víz": nav.water += 0.25; nav.say("+250 ml víz")
        case "Edzés indítása": nav.tab = 0; nav.paths[0] = [.place(.vaskoho)]
        case "Check-in": Task { try? await Task.sleep(for: .seconds(0.5)); nav.cover = .checkin }
        default: nav.say("\(t): ez a lap a próbában nincs megrajzolva")
        }
    }
}

// MARK: - 14. Check-in

struct CheckIn: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(Nav.self) private var nav
    @State private var at = 0
    @State private var values = [4, 4, 4, 4, 4]
    private let qs = [("Energia", "Mennyi energia van benned most?", 6), ("Hangulat", "Milyen a hangulatod?", 7), ("Feszültség", "Mennyire vagy feszült?", 4),
                      ("Test", "Hogy érzed a tested?", 6), ("Fejtisztaság", "Mennyire tiszta a fejed?", 7)]
    private let low = UIScreen.main.bounds.height < 740

    var body: some View {
        ZStack {
            Ground(glow: [Color(0xB65A97), Color(0x3F7A55)])
            VStack { Pixel("s_kert").scaledToFill().frame(width: 220 * S, height: 520, alignment: .top).clipped()
                .blur(radius: 9).opacity(0.6)
                .mask(LinearGradient(colors: [.black, .clear], startPoint: .center, endPoint: .bottom)); Spacer() }
                .ignoresSafeArea().accessibilityHidden(true)
            VStack(spacing: low ? 6 : 14) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.down").font(.system(size: 17, weight: .medium)).foregroundStyle(.white).frame(width: 46, height: 46)
                    }
                    .buttonStyle(.plain).glassEffect(.regular.interactive(), in: .circle).accessibilityLabel("Bezárom")
                    Spacer()
                    Group {
                        if at > 0 {
                            Button { finish() } label: {
                                Text("Most csak ennyi").ty(14, .medium, cap: 1.2).foregroundStyle(.white).padding(.horizontal, 14).frame(minHeight: 46)
                            }
                            .buttonStyle(.plain).glassEffect(.regular.interactive(), in: .capsule)
                        } else { Text("Délután · 17:20").ty(14, cap: 1.2).foregroundStyle(.white.opacity(0.85)) }
                    }
                    .lineLimit(1)
                }
                .overlay {
                    HStack(spacing: 5) { ForEach(qs.indices, id: \.self) { i in
                        Capsule().fill(.white.opacity(i <= at ? 0.95 : 0.3)).frame(width: i == at ? 20 : 7, height: 7)
                    } }
                    .accessibilityElement().accessibilityLabel("\(at + 1). kérdés az ötből")
                }
                Pixel("bloom_\(min(4, at))").aspectRatio(64 / 72, contentMode: .fit).frame(height: low ? 84 : 144)
                    .shadow(color: Color(0xD673B4).opacity(0.7), radius: 24).accessibilityHidden(true)
                Cap(qs[at].0, .white.opacity(0.85))
                Text(qs[at].1).title(29).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                BlurWheel(label: "\(qs[at].0), a 10-ből", count: 10, index: $values[at], row: low ? 72 : 92, size: low ? 78 : 100, spread: 2,
                          height: low ? 220 : 330) { "\($0 + 1)" }
                    .id(at)
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.2),
                                                 .init(color: .black, location: 0.8), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    .overlay(alignment: .center) {
                        Text("a 10-ből").ty(14.5, cap: 1.2).foregroundStyle(C.soft).offset(x: 116).allowsHitTesting(false).accessibilityHidden(true)
                    }
                Text("Húzd fel vagy le · legutóbb \(qs[at].2) volt").ty(14.5).foregroundStyle(C.soft).multilineTextAlignment(.center)
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    QuietPill(label: "Kihagyom") { next() }
                    MainPill(label: at == qs.count - 1 ? "Kész" : "Tovább") { next() }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 6)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: at)
        .preferredColorScheme(.dark)
    }
    private func next() { if at < qs.count - 1 { at += 1 } else { finish() } }
    private func finish() { dismiss(); nav.say("Kész. A virág kinyílt a kertben.") }
}
