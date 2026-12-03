// Sleep, statistics, season, journal and the character sheet. Every value is invented.
import SwiftUI

// MARK: - 15. Sleep

enum Stage: Int, CaseIterable {
    case awake, rem, light, deep
    var name: String { ["Ébren", "REM", "Könnyű", "Mély"][rawValue] }
    var color: Color { [Color.white, Color(0xC97D33), Color(0x5F8FE0), Color(0x7A4FD0)][rawValue] }
}

struct SleepPage: View {
    @Environment(Nav.self) private var nav
    @State private var tab = 0
    private let szunya = Who.of(.szunya)
    private let lift: CGFloat = 12
    var body: some View { page.areaBar(["Ma", "Hét", "Előzmények"], ask: .szunya, tab: $tab) }
    @ViewBuilder private var page: some View {
        ScenePage(scene: "s_otthon", lift: lift, head: 440, depth: 560, pinned: true, solid: 0.5, glow: [Color(0x4B55B8), Color(0x8A4A3A)], title: "Alvás · 84") { k in
            // The ring stands around the bedroom window; its verdict sits on the lower edge.
            ZStack(alignment: .topLeading) {
                Ring(value: 0.84, width: 6).frame(width: 128 * k, height: 128 * k).position(x: 105 * k, y: (99 - lift) * k + 24)
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("84").title(50)
                    Text("Nyugodt éjszaka").ty(16, .medium, cap: 1.2).foregroundStyle(.white).lineLimit(1).fixedSize()
                }
                .padding(.horizontal, 22).padding(.vertical, 6).glass(34, dark: 0.6)
                .position(x: 110 * k, y: (99 - lift + 64) * k + 24)
                .accessibilityElement(children: .combine)
            }
            .offset(y: 0)
        } content: {
            VStack(spacing: 24) {
                if tab == 0 { tonight } else { Text("Ez a fül a próbában nincs megrajzolva.").ty(16).foregroundStyle(C.soft).card() }
            }
        }
    }

    @ViewBuilder private var tonight: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), alignment: .leading)], alignment: .leading, spacing: 14) {
            stat("7 ó 12 p", "alvás"); stat("72 p", "mély alvás"); stat("54 bpm", "nyugalmi pulzus")
        }
        Section(title: "Az éjszaka menete") { StageCurve().card(30, pad: 16, tint: szunya.color) }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
            tile(.moon, "Lefekvés", "22:48"); tile(.bell, "Ébredés", "6:31")
            tile(.clock, "Elalvás", "12 perc"); tile(.bolt, "Alvásigény", "7 ó 45 p")
        }
        Button { nav.go(.profile(.szunya)) } label: {
            HStack(spacing: 14) {
                Portrait(who: szunya, size: 60)
                Text("Elsőre elaludtál, és a mély alvásod nagy része az éjszaka első felére esett.").ty(16.5).foregroundStyle(.white)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .card(tint: szunya.color)
        }
        .pressable()
        QuietPill(label: "Kérdezd meg Szunyát az alvásodról", glyph: .chat) { nav.go(.chat(.szunya, nil)) }
    }
    private func stat(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).ty(24, .light, cap: 1.3).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
            Text(l).ty(14).foregroundStyle(C.soft)
        }
        .accessibilityElement(children: .combine)
    }
    private func tile(_ g: Glyph, _ l: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(l).ty(14.5).foregroundStyle(C.soft)
            HStack(spacing: 10) { Icon(g, 24, C.cream); Text(v).ty(22, .light, cap: 1.3).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7) }
        }
        .card(28, pad: 16).accessibilityElement(children: .combine)
    }
}

/// The night as one glowing line: flat while a stage lasts, curved between stages. Deep sleep is at the bottom.
struct StageCurve: View {
    static let night: [(Stage, Int)] = [(.awake, 12), (.light, 38), (.deep, 28), (.light, 34), (.rem, 14), (.light, 42), (.deep, 24), (.awake, 5),
        (.light, 30), (.rem, 22), (.light, 46), (.deep, 20), (.light, 28), (.rem, 26), (.awake, 6), (.light, 48), (.rem, 32), (.awake, 8)]
    static let total = night.reduce(0) { $0 + $1.1 }
    static func minutes(_ s: Stage) -> Int { night.filter { $0.0 == s }.reduce(0) { $0 + $1.1 } }
    @State private var touch: Double?

    private struct Line: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path(), t = 0.0, last: CGFloat?
            for (s, m) in StageCurve.night {
                let y = r.minY + r.height * CGFloat(s.rawValue) / 3, x0 = r.width * t / Double(StageCurve.total)
                t += Double(m)
                let x1 = r.width * t / Double(StageCurve.total), b = min(5, (x1 - x0) / 3)
                if let last { p.addCurve(to: .init(x: x0 + b, y: y), control1: .init(x: x0, y: last), control2: .init(x: x0, y: y)) }
                else { p.move(to: .init(x: x0, y: y)) }
                p.addLine(to: .init(x: x1 - b, y: y)); last = y
            }
            return p
        }
    }
    private func at(_ f: Double) -> (Stage, Int) {
        let m = Int(f * Double(Self.total)); var t = 0
        for (s, n) in Self.night { t += n; if m < t { return (s, m) } }
        return (.awake, Self.total)
    }
    private func clock(_ m: Int) -> String { let c = (22 * 60 + 48 + m) % 1440; return "\(c / 60):" + String(format: "%02d", c % 60) }

    var body: some View {
        let paint = LinearGradient(stops: Stage.allCases.map { .init(color: $0.color, location: Double($0.rawValue) / 3) }, startPoint: .top, endPoint: .bottom)
        VStack(alignment: .leading, spacing: 12) {
            let hit = touch.map(at)
            Text(hit.map { "\(clock($0.1)) · \($0.0.name)" } ?? "Húzd végig az ujjad az éjszakán").ty(15, hit == nil ? .regular : .medium)
                .foregroundStyle(hit == nil ? C.soft : .white).monospacedDigit()
            HStack(spacing: 10) {
                VStack(alignment: .leading) {
                    ForEach(Stage.allCases, id: \.self) { s in
                        Text(s.name).ty(12.5, cap: 1.1).foregroundStyle(C.soft).lineLimit(1)
                        if s != .deep { Spacer(minLength: 0) }
                    }
                }
                .frame(width: 58, alignment: .leading)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        VStack(spacing: 0) { ForEach(0..<4) { i in
                            Rectangle().fill(.white.opacity(0.08)).frame(height: 1); if i < 3 { Spacer(minLength: 0) }
                        } }
                        Line().stroke(paint, style: .init(lineWidth: 7, lineJoin: .round)).blur(radius: 9).opacity(0.8)
                        Line().stroke(paint, style: .init(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        if let touch { Rectangle().fill(.white.opacity(0.6)).frame(width: 1).offset(x: g.size.width * touch) }
                    }
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 4).onChanged { v in
                        if abs(v.translation.width) > abs(v.translation.height) || touch != nil { touch = min(0.999, max(0, v.location.x / g.size.width)) }
                    }.onEnded { _ in touch = nil })
                }
                .padding(.vertical, 8)
            }
            .frame(height: 170)
            HStack { Text("22:48"); Spacer(); Text("6:31") }.ty(13).monospacedDigit().foregroundStyle(C.soft).padding(.leading, 68)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), alignment: .leading)], alignment: .leading, spacing: 10) {
                ForEach(Stage.allCases, id: \.self) { s in
                    let m = Self.minutes(s)
                    HStack(spacing: 8) {
                        Circle().fill(s.color).frame(width: 10, height: 10)
                        Text(s.name).foregroundStyle(C.soft)
                        Text(m >= 60 ? "\(m / 60) ó \(m % 60) p" : "\(m) p").foregroundStyle(.white)
                    }
                    .ty(15).monospacedDigit().accessibilityElement(children: .combine)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

// MARK: - 16. Statistics

struct Stats: View {
    @State private var range = 0
    private let sleep = [[7.1, 6.6, 7.4, 6.9, 7.2, 8.0, 7.2], [7.0, 6.8, 7.2, 7.3], [6.7, 6.9, 7.2]]
    private let gym = [[1.0, 0, 1, 0, 1, 0, 0], [3, 4, 3, 4], [13, 14, 10]]
    private let names = [["Sze", "Cs", "P", "Szo", "V", "H", "K"], ["46.", "47.", "48.", "49."], ["Okt.", "Nov.", "Dec."]]
    var body: some View {
        ScenePage(scene: "s_csillag", lift: 0, head: 300, depth: 400, solid: 0.4, glow: [Color(0x3D5E9E), C.ember], title: "Statisztika") { _ in
            VStack(alignment: .leading, spacing: 3) {
                Spacer()
                Text("Statisztika").title(38).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, 22).padding(.bottom, 16).frame(height: 300)
        } content: {
            VStack(spacing: 24) {
                Segments(items: ["Napok", "Hetek", "Hónapok"], selection: $range)
                VStack(alignment: .leading, spacing: 14) {
                    Text("Alvás").title(26)
                    LineChart(values: sleep[range], names: names[range], low: 6, high: 8.5)
                }
                .card(30).id("a\(range)")
                VStack(alignment: .leading, spacing: 14) {
                    Text("Edzőterem").title(26)
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(gym[range].indices, id: \.self) { i in
                            let v = gym[range][i], top = gym[range].max() ?? 1
                            VStack(spacing: 6) {
                                Text(v > 0 ? "\(Int(v))" : "–").ty(14, cap: 1.2).foregroundStyle(v > 0 ? .white : C.faint)
                                UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
                                    .fill(LinearGradient(colors: [C.cream, C.ember], startPoint: .top, endPoint: .bottom))
                                    .frame(width: 22, height: max(2, 92 * v / top))
                                Text(names[range][i]).ty(13, cap: 1.1).foregroundStyle(C.soft).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .frame(maxWidth: .infinity).accessibilityElement(children: .combine).accessibilityLabel("\(names[range][i]): \(Int(v)) edzés")
                        }
                    }
                    .frame(minHeight: 140, alignment: .bottom)
                    Text("edzés").ty(14).foregroundStyle(C.soft)
                }
                .card(30, tint: C.ember)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                    tile("i_vball", "Sport", "2 alkalom"); tile("i_soup", "Étkezés", "19 rögzítve")
                    tile("bloom_4", "Check-in", "9 alkalom"); tile("i_book", "Napló", "4 sor")
                }
            }
        }
    }
    private func tile(_ art: String, _ l: String, _ v: String) -> some View {
        HStack(spacing: 12) {
            Pixel(art).aspectRatio(contentMode: .fit).frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(l).ty(14).foregroundStyle(C.soft)
                Text(v).ty(16.5, .medium, cap: 1.4).foregroundStyle(.white)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .card(28, pad: 14).accessibilityElement(children: .combine)
    }
}

/// One series, its dashed average, and a readout under the finger.
struct LineChart: View {
    let values: [Double], names: [String], low: Double, high: Double
    @State private var pick: Int?
    var body: some View {
        let avg = values.reduce(0, +) / Double(values.count)
        VStack(alignment: .leading, spacing: 10) {
            Text(pick.map { "\(names[$0]) · \(hours(values[$0]))" } ?? "Átlag \(hours(avg))").ty(15, .medium).foregroundStyle(.white).monospacedDigit()
            GeometryReader { g in
                let pts = values.indices.map { CGPoint(x: 8 + (g.size.width - 16) * Double($0) / Double(max(1, values.count - 1)), y: g.size.height * (1 - (values[$0] - low) / (high - low))) }
                let line = Path { p in
                    p.move(to: pts[0])
                    for (a, b) in zip(pts, pts.dropFirst()) {
                        let m = (a.x + b.x) / 2
                        p.addCurve(to: b, control1: .init(x: m, y: a.y), control2: .init(x: m, y: b.y))
                    }
                }
                let paint = LinearGradient(colors: [C.cream, C.ember], startPoint: .top, endPoint: .bottom)
                ZStack {
                    Path { p in let y = g.size.height * (1 - (avg - low) / (high - low)); p.move(to: .init(x: 0, y: y)); p.addLine(to: .init(x: g.size.width, y: y)) }
                        .stroke(Color(0x9FB4E8), style: .init(lineWidth: 1.5, dash: [6, 5]))
                    line.stroke(paint, lineWidth: 7).blur(radius: 9).opacity(0.6)
                    line.stroke(paint, style: .init(lineWidth: 2.5, lineCap: .round))
                    if let pick { Circle().fill(.white).frame(width: 11, height: 11).position(pts[pick]) }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 4).onChanged { v in
                    if abs(v.translation.width) > abs(v.translation.height) || pick != nil {
                        pick = min(values.count - 1, max(0, Int((v.location.x / g.size.width * Double(values.count - 1)).rounded())))
                    }
                }.onEnded { _ in pick = nil })
            }
            .frame(height: 130)
            .accessibilityElement().accessibilityLabel(values.indices.map { "\(names[$0]): \(hours(values[$0]))" }.joined(separator: ", "))
            HStack { ForEach(names.indices, id: \.self) { i in
                Text(names[i]).ty(13, cap: 1.1).foregroundStyle(C.soft).lineLimit(1)
                if i < names.count - 1 { Spacer(minLength: 0) }
            } }
            .accessibilityHidden(true)
        }
    }
    private func hours(_ v: Double) -> String { let m = Int((v * 60).rounded()); return "\(m / 60) ó \(m % 60) p" }
}

// MARK: - 17. The season's path

struct Season: View {
    @Environment(Nav.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var tab = 0
    struct Stop: Identifiable { let id: Int, x, y: CGFloat, name: String; var sub = "" }
    private let stops = [
        Stop(id: 1, x: 110, y: 776, name: "1. hét"), Stop(id: 2, x: 56, y: 706, name: "2. hét"),
        Stop(id: 3, x: 150, y: 640, name: "3. hét", sub: "itt jársz"), Stop(id: 4, x: 66, y: 570, name: "4. hét"),
        Stop(id: 5, x: 154, y: 500, name: "5. hét"), Stop(id: 6, x: 62, y: 430, name: "6. hét", sub: "könnyebb hét"),
        Stop(id: 7, x: 152, y: 360, name: "7. hét"), Stop(id: 8, x: 80, y: 290, name: "8. hét"),
        Stop(id: 9, x: 110, y: 200, name: "Az évad vége")]

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Ground(glow: [C.ember, C.plum])
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            map
                            cards.padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 130 + geo.safeAreaInsets.bottom)
                        }
                    }
                    .scrollIndicators(.hidden).ignoresSafeArea()
                    .onAppear { proxy.scrollTo("now", anchor: .init(x: 0.5, y: 0.55)) }
                }
                .blur(radius: tab == 0 ? 0 : 14).animation(still ? nil : .smooth, value: tab).allowsHitTesting(tab == 0)
                Rectangle().fill(.ultraThinMaterial)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    .frame(height: geo.safeAreaInsets.top + 150).allowsHitTesting(false)
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        RoundButton(glyph: nil, label: "Vissza") { nav.back() }
                        Text("Téli alap · 8 hétből a 3.").ty(16, .medium, cap: 1.25).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 46).glass(23, dark: 0.5)
                    }
                    Segments(items: ["Most", "Hét", "Terv", "Kísérlet"], selection: $tab)
                        .background { Color.clear.glass(30, dark: 0.5) }
                    if tab != 0 { Text("Ez a fül a próbában nincs megrajzolva.").ty(16).foregroundStyle(.white).card().padding(.top, 40) }
                }
                .padding(.horizontal, 16).padding(.top, geo.safeAreaInsets.top + 4)
            }
            .ignoresSafeArea()
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var map: some View {
        Pixel("s_evad").aspectRatio(220 / 820, contentMode: .fit).frame(width: 220 * S, height: 820 * S)
            .mask(LinearGradient(stops: [.init(color: .black, location: 0.95), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
            .accessibilityHidden(true)
            .overlay(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    VStack(spacing: 0) { Color.clear.frame(height: 640 * S); Color.clear.frame(height: 1).id("now"); Spacer(minLength: 0) }
                    ForEach(stops) { s in
                        VStack(spacing: 1) {
                            Text(s.name).ty(14, .medium, cap: 1.15).foregroundStyle(.white)
                            if !s.sub.isEmpty { Text(s.sub).ty(13, cap: 1.15).foregroundStyle(s.id == 3 ? C.cream : C.soft) }
                        }
                        .fixedSize().padding(.horizontal, 14).padding(.vertical, 8)
                        .glassEffect(.regular.tint(s.id == 3 ? C.ember.opacity(0.7) : C.ground.opacity(0.55)), in: .capsule)
                        .scrollTransition(.interactive, axis: .vertical) { v, p in v.blur(radius: abs(p.value) * 5).opacity(1 - abs(p.value) * 0.5) }
                        .position(x: (s.id == 9 ? 160 : s.x < 110 ? s.x + 48 : s.x - 54) * S, y: s.y * S)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
    }

    private var cards: some View {
        VStack(spacing: 22) {
            Button { nav.go(.profile(.ambrus)) } label: {
                HStack(spacing: 14) {
                    Portrait(who: .of(.ambrus), size: 60)
                    Text("Jó ütemben haladsz. Most nem kell változtatni semmin.").ty(16.5).foregroundStyle(.white)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .card(tint: Who.of(.ambrus).color)
            }
            .pressable()
            Section(title: "A hét eddig") {
                HStack(spacing: 12) { mini("i_bb", "1 / 4", "edzés"); mini("i_moon", "7 ó 12 p", "alvás"); mini("i_soup", "118 g", "fehérje ma") }.card(28, pad: 14)
            }
            Section(title: "Ami jön") {
                HStack(spacing: 14) {
                    Pixel("i_flag").frame(width: 48, height: 48)
                    Text("A 6. hét könnyebb lesz").ty(16.5).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .card(26, pad: 14)
            }
        }
    }
    private func mini(_ art: String, _ v: String, _ l: String) -> some View {
        VStack(spacing: 6) {
            Pixel(art).frame(width: 44, height: 44)
            Text(v).ty(16, .medium, cap: 1.2).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
            Text(l).ty(13, cap: 1.2).foregroundStyle(C.soft).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}

// MARK: - 18. Journal

struct Journal: View {
    @Environment(Nav.self) private var nav
    struct Day: Identifiable { let id: Int; let date, word, goal, quote: String; let art: String; let line: [Double] }
    private let days = [
        Day(id: 0, date: "Hétfő", word: "Jó", goal: "Korábban lefeküdni · sikerült", quote: "Végre nem siettem sehova.", art: "v_good", line: [5, 6, 7, 6, 6, 5]),
        Day(id: 1, date: "Vasárnap", word: "Remek", goal: "Egy óra a homokban · sikerült", quote: "Régen nevettünk ennyit a pályán.", art: "v_good", line: [6, 7, 8, 8, 7, 6]),
        Day(id: 2, date: "Szombat", word: "Rendben", goal: "Nagy bevásárlás · részben", quote: "", art: "v_ok", line: [5, 5, 6, 6, 5, 5]),
        Day(id: 3, date: "Péntek", word: "Inkább nehéz", goal: "Séta munka után · nem", quote: "Sok volt a megbeszélés.", art: "v_low", line: [5, 4, 4, 3, 4, 4]),
        Day(id: 4, date: "Csütörtök", word: "Rendben", goal: "Edzés · sikerült", quote: "", art: "v_ok", line: [4, 5, 6, 6, 5, 4])]
    var body: some View {
        ScenePage(scene: "s_kert", lift: 78, head: 372, depth: 420, glow: [Color(0xA4568A), Color(0x3F7A55)], title: "Napló", root: true) { _ in
            VStack(alignment: .leading, spacing: 3) {
                Spacer()
                Cap("Derű vigyáz rá", .white.opacity(0.85))
                Text("Napló").title(40).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, 22).padding(.bottom, 16).frame(height: 372)
        } content: {
            VStack(spacing: 22) {
                MainPill(label: "Írok egy sort", glyph: .pen) { nav.say("Az írás lapja a próbában nincs megrajzolva") }
                Section(title: "A napok") {
                    VStack(spacing: 12) { ForEach(days) { d in
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 14) {
                                Pixel(d.art).frame(width: 44, height: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Cap(d.date)
                                    Text(d.word).ty(20, .light).foregroundStyle(.white)
                                }
                                Spacer(minLength: 8)
                                Spark(values: d.line).frame(width: 96, height: 34)
                            }
                            Text(d.goal).ty(15).foregroundStyle(C.soft).fixedSize(horizontal: false, vertical: true)
                            if !d.quote.isEmpty { Text("„\(d.quote)”").ty(18, .light).foregroundStyle(C.cream).fixedSize(horizontal: false, vertical: true) }
                        }
                        .card(28)
                        .scrollTransition(.interactive, axis: .vertical) { v, p in v.blur(radius: abs(p.value) * 4).opacity(1 - abs(p.value) * 0.4) }
                        .accessibilityElement(children: .combine)
                    } }
                }
            }
        }
    }
}

struct Spark: View {
    let values: [Double]
    var body: some View {
        GeometryReader { g in
            let line = Path { p in
                for (i, v) in values.enumerated() {
                    let pt = CGPoint(x: g.size.width * Double(i) / Double(values.count - 1), y: g.size.height * (1 - v / 10))
                    if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
            }
            line.stroke(C.amber, style: .init(lineWidth: 5, lineJoin: .round)).blur(radius: 6).opacity(0.7)
            line.stroke(C.cream, style: .init(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 19. The character sheet

struct Character: View {
    @Environment(Nav.self) private var nav
    struct Memory: Identifiable { let id: String, title, sub: String }
    private let traits: [(Glyph, String, String, Double)] = [
        (.dumbbell, "Erő", "lassan épül", 0.62), (.ball, "Állóképesség", "egyenletes", 0.5), (.moon, "Kipihentség", "jó", 0.78),
        (.bowl, "Táplálkozás", "kiegyensúlyozott", 0.7), (.heart, "Kedv", "hullámzik", 0.55)]
    private let memories = [Memory(id: "i_banner", title: "Zászló a Vaskohóból", sub: "Három tiszta szett"),
                            Memory(id: "i_basket", title: "Béni kosara", sub: "Egy hét közös menüje"),
                            Memory(id: "i_moon", title: "Szunya holdja", sub: "Két korai este")]
    var body: some View {
        ScenePage(scene: "s_otthon_reggel", lift: 40, head: 400, depth: 440, solid: 0.5, glow: [C.ember, Color(0x2F8A82)], title: "Te", root: true) { _ in
            VStack(spacing: 6) {
                Spacer()
                Pixel("p_hero").aspectRatio(contentMode: .fit).frame(height: 184)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Color(0x4FC2B4).opacity(0.7), radius: 30).accessibilityHidden(true)
                Text("Te").title(38).accessibilityAddTraits(.isHeader)
                Text("Téli alap · 3. hét").ty(15).foregroundStyle(C.soft)
            }
            .padding(.bottom, 14).frame(maxWidth: .infinity).frame(height: 400)
        } content: {
            VStack(spacing: 28) {
                Section(title: "Az elmúlt négy heted képe") {
                    VStack(spacing: 18) { ForEach(traits, id: \.1) { g, n, w, v in
                        HStack(spacing: 14) {
                            Icon(g, 24, C.cream)
                            VStack(alignment: .leading, spacing: 8) {
                                Flow(gap: 10) { Text(n).foregroundStyle(.white); Text(w).foregroundStyle(C.soft) }.ty(16)
                                GeometryReader { geo in
                                    Capsule().fill(.white.opacity(0.12)).overlay(alignment: .leading) {
                                        Capsule().fill(LinearGradient(colors: [C.ember, C.cream], startPoint: .leading, endPoint: .trailing))
                                            .frame(width: geo.size.width * v).shadow(color: C.amber.opacity(0.6), radius: 6)
                                    }
                                }
                                .frame(height: 4)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    } }
                    .card(30)
                }
                Section(title: "Emlékek a völgyből") {
                    Cards(items: memories) { m in
                        HStack(spacing: 16) {
                            Pixel(m.id).frame(width: 72, height: 72)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(m.title).ty(17, .medium).foregroundStyle(.white)
                                Text(m.sub).ty(14.5).foregroundStyle(C.soft)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .card(tint: C.amber)
                    }
                }
                Section(title: "Amit elvállaltál") { AcceptedQuests() }
                HStack(spacing: 10) {
                    QuietPill(label: "Statisztika", glyph: .chart) { nav.go(.stats) }
                    QuietPill(label: "Évad", glyph: .flag) { nav.go(.season) }
                }
            }
        }
    }
}
