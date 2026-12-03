// The gym room and the workout player. Controls, labels and their order follow ios/Boop/Edzes/WorkoutPlayer.swift;
// only the look differs. Weight and reps use Boop's scale (#167), in the RPG kit's type and glass.
import SwiftUI

// MARK: - A small stand-in for the workout

enum Verdict { case record, above, on, below
    var title: String { switch self { case .record: "Rekord"; case .above: "A terv fölött"; case .on: "Pontosan a terv"; case .below: "A terv alatt" } }
    var row: String { switch self { case .record: "rekord"; case .above: "terv fölött"; case .on: "terv szerint"; case .below: "terv alatt" } }
    var color: Color { switch self { case .record: C.gold; case .above, .on: C.good; case .below: C.under } }
}

struct Done: Identifiable { let id = UUID(); var kg: Double, reps: Int, rir: Int, verdict: Verdict }

struct Lift: Identifiable {
    let id: String, name: String, kg: Double, reps: Int, best: (Double, Int)
    var sets: Int, done: [Done] = [], skipped = false, asked = false, note: String? = nil
    var full: Bool { skipped || done.count >= sets }
}

@MainActor @Observable final class Workout {
    enum Step { case lift, rest, questions, finished }
    var step: Step = .lift
    var at = 0
    var lifts = [
        Lift(id: "i_bb", name: "Fekvenyomás", kg: 62.5, reps: 8, best: (62.5, 9), sets: 3, note: "Lapocka hátra, könyök kicsit közelebb."),
        Lift(id: "i_db", name: "Döntött nyomás kézisúlyzóval", kg: 22, reps: 10, best: (24, 9), sets: 3),
        Lift(id: "i_fly", name: "Tárogatás gépen", kg: 45, reps: 12, best: (47.5, 12), sets: 3),
        Lift(id: "i_dip", name: "Tolódzkodás", kg: 10, reps: 8, best: (12.5, 8), sets: 2),
        Lift(id: "i_cable", name: "Letolás kötéllel", kg: 25, reps: 12, best: (27.5, 11), sets: 3),
    ]
    var kg = 62.5
    var reps = 8
    var rir = 2
    var touched = false
    var restEnds: Date?
    var restTotal = 120.0
    var last: (lift: String, index: Int, set: Done)?
    let began = Date().addingTimeInterval(-11 * 60)

    var lift: Lift { lifts[at] }
    var total: Int { lifts.filter { !$0.skipped }.reduce(0) { $0 + $1.sets } + lifts.filter(\.skipped).reduce(0) { $0 + $1.done.count } }
    var doneCount: Int { lifts.reduce(0) { $0 + $1.done.count } }
    var finishedLifts: Int { lifts.filter { $0.full && !$0.skipped }.count }
    var next: Int? { lift.full ? lifts.indices.first { !lifts[$0].full } : at }

    private func prefill() { kg = lift.kg; reps = lift.reps; rir = 2; touched = false }

    func log() {
        let l = lift, score = kg * (1 + Double(reps) / 30), plan = l.kg * (1 + Double(l.reps) / 30)
        let record = kg > l.best.0 || (kg == l.best.0 && reps > l.best.1)
        let v: Verdict = record ? .record : kg == l.kg && reps == l.reps || abs(score - plan) < 0.01 ? .on : score > plan ? .above : .below
        let set = Done(kg: kg, reps: reps, rir: rir, verdict: v)
        lifts[at].done.append(set)
        last = (l.name, lifts[at].done.count, set)
        restEnds = .now.addingTimeInterval(120); restTotal = 120
        step = lifts[at].full ? .questions : .rest
        touched = false
    }
    func endRest() { restEnds = nil; if step == .rest { step = .lift } }
    func addRest() { restEnds = restEnds?.addingTimeInterval(30); restTotal += 30 }
    func answered() {
        lifts[at].asked = true
        advance(resting: restEnds != nil)
    }
    func advance(resting: Bool = false) {
        guard let n = lifts.indices.first(where: { !lifts[$0].full }) else { step = .finished; return }
        at = n; prefill(); step = resting ? .rest : .lift
    }
    func postpone() { let l = lifts.remove(at: at); lifts.append(l); if at >= lifts.count { at = 0 }; restEnds = nil; advance() }
    func skip() { lifts[at].skipped = true; restEnds = nil; advance() }
    func pick(_ i: Int) { at = i; restEnds = nil; prefill(); step = .lift }

    /// Sample state for the rest, questions and menu screens.
    func sample(_ screen: Int) {
        switch screen {
        case 6: log(); endRest()
        case 7, 9: log(); endRest(); reps = 9; log()
        case 8: log(); endRest(); reps = 9; log(); endRest(); reps = 10; log()
        default: break
        }
    }
}

// MARK: - 5. The gym room

struct GymRoom: View {
    @Environment(Nav.self) private var nav
    @State private var tab = 0
    private let vilma = Who.of(.vilma)
    private let plan = Workout().lifts

    var body: some View { page.areaBar(["Ma", "Mezociklus", "Gyakorlatok", "Előzmények"], badges: [0, 0, 0, 1], ask: .vilma, tab: $tab) }
    @ViewBuilder private var page: some View {
        ScenePage(scene: "s_vaskoho", lift: 18, head: 470, depth: 560, glow: [Color(0xC7503C), Color(0x3D4F86)], title: "Vaskohó") { _ in
            VStack(alignment: .leading, spacing: 3) {
                Spacer()
                Cap("Edzés", .white.opacity(0.85))
                Text("Vaskohó").title(38).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, 22).padding(.bottom, 14).frame(height: 470)
        } content: {
            VStack(spacing: 26) {
                if tab == 0 { today } else {
                    Text("Ez a fül a próbában nincs megrajzolva.").ty(16).foregroundStyle(C.soft).card()
                }
            }
        }
    }

    @ViewBuilder private var today: some View {
        Button { nav.go(.chat(.vilma, nil)) } label: {
            HStack(spacing: 14) {
                Portrait(who: vilma, size: 60)
                Text("Minden a helyén. Ma a mell és a tricepsz van soron.").ty(16.5).foregroundStyle(.white)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .pressable().accessibilityHint("Beszélek Vilmával")
        VStack(alignment: .leading, spacing: 18) {
            Text("Mell és tricepsz").title(28).fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top) {
                stat("55", "perc"); stat("5", "gyakorlat"); stat("14", "éles sorozat")
            }
            MainPill(label: "Indítás", glyph: .dumbbell) { nav.cover = .workout }
            Button("Másik napot csinálok ma") { nav.say("A napválasztó a próbában nincs megrajzolva") }
                .ty(15).foregroundStyle(C.soft).frame(maxWidth: .infinity, minHeight: 44).pressable()
        }
        .card(32, pad: 20, tint: vilma.color)
        Section(title: "A mai gyakorlatok") {
            Cards(items: plan) { l in
                HStack(spacing: 16) {
                    Pixel(l.id).frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(l.name).ty(17, .medium).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                        Text("\(l.sets) szett · \(num(l.kg)) kg · \(l.reps) ismétlés").ty(14.5).foregroundStyle(C.soft)
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 78).card()
            }
        }
        Section(title: "Küldetés") { QuestCard(quest: vilma.quest!, who: vilma) }
    }

    private func stat(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(v).title(34)
            Text(l).ty(14).foregroundStyle(C.soft).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}

// MARK: - 6–9. The player

struct Player: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.dynamicTypeSize) private var dts
    @State private var w = Workout()
    @State private var now = Date()
    @State private var menu = false
    @State private var fixing: Int?
    @State private var picking = false
    @State private var toast: String?
    @State private var pump = 2
    @State private var joint = 0
    @State private var load = 1
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var remaining: Int { max(0, Int((w.restEnds ?? now).timeIntervalSince(now).rounded(.up))) }

    var body: some View {
        ZStack(alignment: .top) {
            Ground(glow: [Color(0xC7503C), Color(0x3D4F86)])
            Pixel("s_vaskoho").scaledToFill().frame(width: 220 * S, height: 330, alignment: .center).clipped()
                .blur(radius: w.step == .lift ? 5 : 12).opacity(0.55)
                .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
                .ignoresSafeArea().accessibilityHidden(true)
            VStack(spacing: 0) {
                header
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 16) {
                            Color.clear.frame(height: 0).id("top")
                            switch w.step {
                            case .lift: lifting
                            case .rest: resting
                            case .questions: questions
                            case .finished: finished
                            }
                        }
                        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
                    }
                    .scrollIndicators(.hidden).defaultScrollAnchor(atEnd ? .bottom : .top)
                    .onChange(of: w.step) { proxy.scrollTo("top", anchor: .top) }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    footer.padding(.horizontal, 16).padding(.top, 26).padding(.bottom, 6)
                        .background(Rectangle().fill(.ultraThinMaterial)
                            .mask(LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .center))
                            .ignoresSafeArea().allowsHitTesting(false))
                }
            }
            if let toast { VStack { Spacer(); Toast(text: toast).padding(.bottom, 90) } }
        }
        .blur(radius: menu || picking ? 12 : 0)
        .animation(still ? nil : .smooth(duration: 0.3), value: menu || picking)
        .animation(still ? nil : .smooth(duration: 0.3), value: w.step)
        .preferredColorScheme(.dark)
        .onReceive(tick) { t in
            now = t
            if let e = w.restEnds, e <= t { w.endRest() }
        }
        .onAppear {
            let n = UserDefaults.standard.integer(forKey: "screen")
            if (6...9).contains(n), w.doneCount == 0 { w.sample(n); now = .now; if n == 9 { menu = true } }
        }
        .sheet(isPresented: $menu) { menuSheet.presentationDetents([.large]) }
        .sheet(item: Binding(get: { fixing.map(Fix.init) }, set: { fixing = $0?.id })) { f in fixSheet(f.id).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $picking) { pickSheet.presentationDetents([.medium, .large]) }
    }

    private func say(_ t: String) {
        toast = t
        Task { try? await Task.sleep(for: .seconds(2.6)); if toast == t { toast = nil } }
    }

    private var header: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.down").font(.system(size: 17, weight: .medium)).foregroundStyle(.white).frame(width: 46, height: 46)
                }
                .buttonStyle(.plain).glassEffect(.regular.interactive(), in: .circle).accessibilityLabel("Kis méretre")
                VStack(spacing: 2) {
                    Text("Edzés").ty(17, .medium, cap: 1.3).foregroundStyle(.white)
                    Text("\(max(0, Int(now.timeIntervalSince(w.began) / 60))) perc · \(w.doneCount) / \(w.total) szett")
                        .ty(13.5, cap: 1.3).monospacedDigit().foregroundStyle(C.soft)
                }
                .frame(maxWidth: .infinity)
                RoundButton(glyph: .dots, label: "Mit csinálunk ezzel a gyakorlattal?") { menu = true }.disabled(w.step == .finished)
            }
            HStack(spacing: 8) {
                ForEach(w.lifts) { l in
                    HStack(spacing: 3) {
                        ForEach(0..<l.sets, id: \.self) { i in
                            Capsule().fill(i < l.done.count ? AnyShapeStyle(l.done[i].verdict == .record ? C.gold : C.amber)
                                           : AnyShapeStyle(.white.opacity(l.id == w.lift.id && i == l.done.count ? 0.6 : l.skipped ? 0.08 : 0.2)))
                                .frame(height: 4)
                        }
                    }
                }
            }
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 10)
    }

    // MARK: lifting

    @ViewBuilder private var lifting: some View {
        HStack(alignment: .center, spacing: 16) {
            Pixel(w.lift.id).frame(width: 64, height: 64)
            Text(w.lift.name).title(27).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
        if let note = w.lift.note {
            Button { say("A jegyzet lapja a próbában nincs megrajzolva") } label: {
                HStack(alignment: .top, spacing: 10) {
                    Icon(.book, 18, C.soft)
                    Text(note).ty(15).foregroundStyle(C.soft).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 4)
            }
            .pressable()
        }
        HStack(spacing: 12) {
            RpgScale(label: "Súly · kg", value: w.kg, step: 0.5, range: 0...300, tag: w.touched ? nil : "terv", plan: w.lift.kg,
                     format: { $0 > 0 ? num($0) : "–" }, onChange: { w.kg = $0; w.touched = true },
                     onSet: { t in if let v = Double(t.replacingOccurrences(of: ",", with: ".")) { w.kg = max(0, v); w.touched = true } })
            RpgScale(label: "Ismétlés", value: Double(w.reps), step: 1, range: 1...60, tag: w.touched ? nil : "terv", plan: Double(w.lift.reps),
                     format: { "\(Int($0))" }, onChange: { w.reps = max(1, Int($0)); w.touched = true },
                     onSet: { t in if let v = Int(t.filter(\.isNumber)), v > 0 { w.reps = v; w.touched = true } })
        }
        .id(w.lift.id + "\(w.lift.done.count)")
        HStack(spacing: 8) {
            Cap("Tartalék · ismétlés").frame(maxWidth: .infinity, alignment: .leading)
            step(.minus, "Kevesebb tartalék") { w.rir = max(0, w.rir - 1) }
            Text(w.rir >= 5 ? "5+" : "\(w.rir)").ty(24, .light, cap: 1.3).monospacedDigit().foregroundStyle(.white)
                .contentTransition(still ? .identity : .numericText()).frame(minWidth: 44)
            step(.plus, "Több tartalék") { w.rir = min(5, w.rir + 1) }
        }
        .padding(.leading, 18).padding([.trailing, .vertical], 7)
        .background(Capsule().fill(.white.opacity(0.05))).overlay(Capsule().strokeBorder(.white.opacity(0.16)))
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Cap("Terv", C.amber)
                Text("\(num(w.lift.kg)) kg · \(w.lift.reps) ismétlés · 2 tartalék").ty(15.5, .medium).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            SetTable(lift: w.lift) { fixing = $0 }
        }
        .card(26, pad: 16)
    }

    private func step(_ g: Glyph, _ label: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Icon(g, 18).frame(width: 46, height: 46).background(Circle().fill(.white.opacity(0.09))) }
            .pressable().accessibilityLabel(label)
    }

    // MARK: rest

    @ViewBuilder private var resting: some View {
        restClock
        if let last = w.last {
            let (lift, index, set) = last
            HStack(alignment: .top, spacing: 14) {
                Group {
                    if set.verdict == .record { Icon(.medal, 28, C.gold) } else {
                        Image(systemName: set.verdict == .below ? "arrow.down.right" : "arrow.up.right")
                            .font(.system(size: 21, weight: .medium)).foregroundStyle(set.verdict.color)
                    }
                }
                .frame(width: 30)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(lift == w.lift.name ? "" : "\(lift) · ")\(index). szett · \(num(set.kg)) × \(set.reps)").ty(14).monospacedDigit().foregroundStyle(C.soft)
                    Text(set.verdict.title).ty(22, .light).foregroundStyle(.white)
                    Text(line(set, lift)).ty(15).foregroundStyle(C.soft)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .card(26, tint: set.verdict.color)
        }
        SetTable(lift: w.lift) { fixing = $0 }.card(26, pad: 16)
        if let n = w.next {
            let l = w.lifts[n]
            HStack(spacing: 14) {
                Pixel(l.id).frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Cap("Következik · \(l.done.count + 1). szett / \(l.sets)")
                    Text("\(l.name) · \(num(l.kg)) × \(l.reps)").ty(16, .medium).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .card(26, pad: 14)
        }
    }

    private func line(_ s: Done, _ name: String) -> String {
        guard let l = w.lifts.first(where: { $0.name == name }) else { return "Rögzítve." }
        if s.verdict == .record { return "Az eddigi legjobb \(num(l.best.0)) kg × \(l.best.1) volt." }
        let d = s.reps - l.reps
        return d > 0 ? "\(d) ismétléssel több, mint amit a terv kért." : d < 0 ? "\(-d) ismétléssel kevesebb, mint amit a terv kért."
            : "Pontosan annyi, amennyit a terv kért."
    }

    /// As in Boop: the countdown is a big number and a bar under it (never a ring, never a wheel).
    private var restClock: some View {
        let low = remaining <= 10
        return VStack(spacing: 4) {
            Cap("Pihenő", low ? C.amber : C.faint)
            Text("\(remaining / 60):" + String(format: "%02d", remaining % 60)).ty(72, .ultraLight, cap: 1.2).monospacedDigit()
                .foregroundStyle(low ? C.amber : .white).contentTransition(still ? .identity : .numericText(countsDown: true))
                .animation(still ? nil : .smooth(duration: 0.4), value: remaining).padding(.vertical, 20)
            GeometryReader { g in
                Capsule().fill(.white.opacity(0.14))
                    .overlay(alignment: .leading) {
                        Capsule().fill(low ? C.amber : .white.opacity(0.85))
                            .frame(width: g.size.width * min(1, Double(remaining) / w.restTotal))
                            .animation(still ? nil : .linear(duration: 1), value: remaining)
                    }
            }
            .frame(height: 4)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Pihenő, \(remaining) másodperc van hátra")
    }

    // MARK: questions

    @ViewBuilder private var questions: some View {
        let records = w.lift.done.filter { $0.verdict == .record }.count
        VStack(alignment: .leading, spacing: 8) {
            Flow {
                Cap("\(w.lift.name) kész").padding(.vertical, 5)
                if records > 0 {
                    HStack(spacing: 6) { Icon(.medal, 15, C.gold); Text("\(records) rekord").ty(13, .medium).foregroundStyle(C.gold) }
                        .padding(.horizontal, 11).padding(.vertical, 5).background(Capsule().fill(C.gold.opacity(0.14)))
                }
            }
            Text("Hogy ment?").title(34).accessibilityAddTraits(.isHeader)
            Pixel("bar_\(min(5, w.finishedLifts))").aspectRatio(150 / 36, contentMode: .fit).frame(maxWidth: 300)
                .shadow(color: C.amber.opacity(0.35), radius: 16)
                .frame(maxWidth: .infinity).padding(.top, 6)
                .accessibilityLabel("\(w.finishedLifts) gyakorlat kész az ötből")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if w.restEnds != nil, w.next != nil {
            HStack(spacing: 14) {
                Cap("Pihenő")
                Text("\(remaining / 60):" + String(format: "%02d", remaining % 60)).ty(22, .light).monospacedDigit().foregroundStyle(.white)
                Capsule().fill(.white.opacity(0.14)).frame(height: 4).overlay(alignment: .leading) {
                    GeometryReader { g in Capsule().fill(.white.opacity(0.85)).frame(width: g.size.width * min(1, Double(remaining) / w.restTotal)) }
                }
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("Pihenő, \(remaining) másodperc van hátra")
        }
        SetTable(lift: w.lift) { fixing = $0 }.card(26, pad: 16)
        VStack(alignment: .leading, spacing: 22) {
            question("Pumpa · érzed?", ["Semmi", "Enyhe", "Jó", "Brutális"], $pump)
            question("Ízületi fájdalom", ["Nincs", "Enyhe", "Erős"], $joint)
            question("Akarunk még?", ["Kevés volt", "Pont jó", "Sok volt"], $load)
        }
        .card(30, pad: 18)
        Button { say("A jegyzet lapja a próbában nincs megrajzolva") } label: {
            HStack(spacing: 10) {
                Icon(.book, 18, C.soft)
                Text(w.lift.note ?? "Jegyzet a következő alkalomra").ty(15.5).foregroundStyle(C.soft).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .card(24, pad: 16)
        }
        .pressable()
    }

    private func question(_ title: String, _ options: [String], _ value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).ty(16, .medium).foregroundStyle(.white)
            if dts.isAccessibilitySize {
                Flow { ForEach(options.indices, id: \.self) { i in Chip(text: options[i], on: value.wrappedValue == i) { value.wrappedValue = i } } }
            } else { Segments(items: options, selection: value) }
        }
    }

    private var finished: some View {
        VStack(spacing: 18) {
            Pixel("bar_\(min(5, w.finishedLifts))").aspectRatio(150 / 36, contentMode: .fit).frame(maxWidth: 320)
                .shadow(color: C.amber.opacity(0.5), radius: 24).padding(.top, 120)
            Text("Megvan a mai edzés").title(32).multilineTextAlignment(.center)
            Text("\(w.doneCount) szett. Az ünneplő összegzés a próbában nincs megrajzolva.").ty(16).foregroundStyle(C.soft)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: the bottom

    @ViewBuilder private var footer: some View {
        switch w.step {
        case .lift:
            let n = w.lift.done.count + 1
            MainPill(label: w.touched ? "Kész \(n == 1 || n == 5 ? "az" : "a") \(n). szett" : "Kész · a terv szerint", glyph: .check) { w.log(); now = .now }
        case .rest:
            HStack(spacing: 10) {
                QuietPill(label: "+30 mp") { w.addRest(); now = .now }
                MainPill(label: "Tovább ›") { w.endRest() }
            }
        case .questions:
            MainPill(label: w.next == nil ? "Mentés · edzés vége" : "Mentés · tovább", glyph: .check) {
                w.answered(); pump = 2; joint = 0; load = 1
            }
        case .finished: MainPill(label: "Vissza a Vaskohóba") { dismiss() }
        }
    }

    // MARK: menu

    struct Fix: Identifiable { let id: Int }
    /// Szett javítása, as in Boop: the same two scales and the reserve, on a set already logged.
    private func fixSheet(_ i: Int) -> some View {
        let set = w.lift.done.indices.contains(i) ? w.lift.done[i] : Done(kg: w.lift.kg, reps: w.lift.reps, rir: 2, verdict: .on)
        return SheetFrame(eyebrow: "\(w.lift.name) · \(i + 1). szett", title: "Szett javítása") {
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    RpgScale(label: "Súly · kg", value: set.kg, step: 0.5, range: 0...300, plan: w.lift.kg, format: { $0 > 0 ? num($0) : "–" },
                             onChange: { w.lifts[w.at].done[i].kg = $0 },
                             onSet: { t in if let v = Double(t.replacingOccurrences(of: ",", with: ".")) { w.lifts[w.at].done[i].kg = max(0, v) } })
                    RpgScale(label: "Ismétlés", value: Double(set.reps), step: 1, range: 1...60, plan: Double(w.lift.reps), format: { "\(Int($0))" },
                             onChange: { w.lifts[w.at].done[i].reps = max(1, Int($0)) },
                             onSet: { t in if let v = Int(t.filter(\.isNumber)), v > 0 { w.lifts[w.at].done[i].reps = v } })
                }
                HStack(spacing: 8) {
                    Cap("Tartalék · ismétlés").frame(maxWidth: .infinity, alignment: .leading)
                    step(.minus, "Kevesebb tartalék") { w.lifts[w.at].done[i].rir = max(0, set.rir - 1) }
                    Text(set.rir >= 5 ? "5+" : "\(set.rir)").ty(24, .light, cap: 1.3).monospacedDigit().foregroundStyle(.white).frame(minWidth: 44)
                    step(.plus, "Több tartalék") { w.lifts[w.at].done[i].rir = min(5, set.rir + 1) }
                }
                .padding(.leading, 18).padding([.trailing, .vertical], 7)
                .background(Capsule().fill(.white.opacity(0.05))).overlay(Capsule().strokeBorder(.white.opacity(0.16)))
            }
        }
    }

    private var menuSheet: some View {
        SheetFrame(eyebrow: w.lift.name, title: "Mit csinálunk vele?") {
            VStack(spacing: 0) {
                row(.book, "Jegyzet a gyakorlathoz")
                row(.bolt, "Eligazítás — a mai edzés")
                row(.swap, "Ma mást csinálok helyette")
                row(.swap, "Lecserélem a mezociklusban is")
                row(.medal, "Rekordok")
                row(.camera, "Technika")
                row(.plus, "Egy szettel több") { w.lifts[w.at].sets += 1; if w.step == .questions { w.step = w.restEnds == nil ? .lift : .rest }; say("Egy szettel több") }
                if w.lift.sets - 1 >= max(1, w.lift.done.count) {
                    row(.minus, "Egy szettel kevesebb") {
                        w.lifts[w.at].sets -= 1; say("Egy szettel kevesebb")
                        if w.lift.full { w.step = .questions }
                    }
                }
                row(.dumbbell, "Foglalt a gép — mást csinálok most") { Task { try? await Task.sleep(for: .seconds(0.5)); picking = true } }
                row(.clock, "Később csinálom meg") { w.postpone(); say("A gyakorlat a sor végére került") }
                row(.skip, "Kihagyom ezt a gyakorlatot") { w.skip(); say("Kihagyva — az összegzés nem büntet érte") }
                Rectangle().fill(.white.opacity(0.14)).frame(height: 1).padding(.vertical, 6)
                let left = w.total - w.doneCount
                row(.flag, left > 0 ? "Befejezem az edzést · \(left) szett hátra" : "Lezárom az edzést") { w.restEnds = nil; w.step = .finished }
            }
        }
    }

    private func row(_ g: Glyph, _ text: String, _ act: (() -> Void)? = nil) -> some View {
        Button {
            menu = false
            if let act { act() } else { say("Ez a lap a próbában nincs megrajzolva") }
        } label: {
            HStack(spacing: 16) {
                Icon(g, 22, C.cream)
                Text(text).ty(16.5).foregroundStyle(.white).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 12).frame(minHeight: 52)
        }
        .pressable()
    }

    private var pickSheet: some View {
        SheetFrame(eyebrow: "Foglalt a gép", title: "Melyik jöjjön most?") {
            VStack(spacing: 10) {
                ForEach(w.lifts.indices.filter { $0 != w.at && !w.lifts[$0].full }, id: \.self) { i in
                    Button { picking = false; w.pick(i) } label: {
                        HStack(spacing: 14) {
                            Pixel(w.lifts[i].id).frame(width: 48, height: 48)
                            Text(w.lifts[i].name).ty(16.5).foregroundStyle(.white).multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .card(24, pad: 12)
                    }
                    .pressable()
                }
            }
        }
    }
}

/// # · KG · ISM. · TART., and how it went against the plan.
struct SetTable: View {
    let lift: Lift
    let edit: (Int) -> Void
    var body: some View {
        VStack(spacing: 2) {
            line("#", "KG", "ISM.", "TART.", "", C.faint, head: true)
            ForEach(Array(lift.done.enumerated()), id: \.element.id) { i, s in
                Button { edit(i) } label: {
                    line("\(i + 1)", num(s.kg), "\(s.reps)", s.rir >= 5 ? "5+" : "\(s.rir)", s.verdict.row, s.verdict.color)
                }
                .pressable().accessibilityHint("Szett javítása")
            }
            ForEach(Array(lift.done.count..<max(lift.done.count, lift.sets)), id: \.self) { i in
                line("\(i + 1)", num(lift.kg), "\(lift.reps)", "2", i == lift.done.count ? "most" : "hátra", i == lift.done.count ? C.cream : C.faint)
                    .opacity(i == lift.done.count ? 1 : 0.7)
            }
        }
    }
    private func line(_ a: String, _ b: String, _ c: String, _ d: String, _ e: String, _ color: Color, head: Bool = false) -> some View {
        HStack(spacing: 4) {
            Text(a).frame(width: 24, alignment: .leading)
            Text(b).frame(maxWidth: .infinity, alignment: .leading)
            Text(c).frame(maxWidth: .infinity, alignment: .leading)
            Text(d).frame(maxWidth: .infinity, alignment: .leading)
            Text(e).foregroundStyle(color).frame(width: 100, alignment: .trailing)
        }
        .ty(head ? 11.5 : 16, head ? .medium : .regular, cap: 1.25).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        .foregroundStyle(head ? C.faint : .white).frame(minHeight: head ? 22 : 40)
        .accessibilityElement(children: .combine).accessibilityHidden(head)
    }
}
