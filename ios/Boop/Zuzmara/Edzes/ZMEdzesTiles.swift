import SwiftUI
import BoopCore
import BoopDesign

// The Edzés blocks of Atlas · Zúzmara (mezo-r36n9.439). Each keeps every control and line of the Világos block it
// replaces (`EdzesFulView`, `EdzesFulScenes`); the model and the actions are the room's, unchanged.

// MARK: - today: the slate focus tile

/// Today's block (or the picked day's): the skeleton while it loads, the error tile when the plan cannot be read,
/// otherwise the one slate tile — what it is, where it sits in the block, the facts as coins, the running workout's
/// ticks, and every act of the old poster and card (Indítás · Folytatom · eredmény · Másik nap · Aznapi mozgás ·
/// Mégis a mai napot).
struct ZMEdzesToday: View {
    let today: EdzesFulToday
    let ageText: String?
    let hasMezo: Bool
    let offline: Bool
    let actions: EdzesFulActions
    let retry: (() -> Void)?

    var body: some View {
        switch today.kind {
        case .loading:
            ZMSkeletonTile(height: 236, style: .slate)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Töltöm a mai edzésedet")
        case .unreachable:
            ZMErrorTile(today.line ?? today.title, offline: offline, retry: retry)
        case .none where !hasMezo:
            // With no mezociklus and nothing today the build card below says it all — no second „nincs edzés" tile.
            EmptyView()
        default:
            focus
        }
    }

    private var focus: some View {
        ZMTile(.slate, padding: 18) {
            VStack(alignment: .leading, spacing: 0) {
                head
                VStack(alignment: .leading, spacing: 6) {
                    Text(today.title).font(.system(.title, weight: .semibold)).zmInk(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let focus = today.focus {
                        Text(focus).font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                    } else if let line = today.line, !quietLine {
                        Text(line).font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(quietLine ? today.line ?? "" : "")
                .padding(.top, 12)
                if !today.facts.isEmpty { facts.padding(.top, 18) }
                if let p = today.progress { progress(p).padding(.top, 16) }
                if hasActs { acts.padding(.top, 16) }
            }
        }
    }

    // MARK: head

    @Environment(\.dynamicTypeSize) private var type

    private var head: some View {
        Group {
            if type.isAccessibilitySize {
                // one column: the label and the badge each get the full width instead of being cut
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) { ZMGlyphView(glyph, size: 18).zmInk(.accent); label }
                    trailing
                }
            } else {
                HStack(spacing: 8) {
                    ZMGlyphView(glyph, size: 18).zmInk(.accent)
                    label
                    Spacer(minLength: 8)
                    trailing
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var label: some View {
        ZMLabel(today.label, ink: .secondary)
        if today.progress != nil { ZMChip("FUT", on: true).accessibilityLabel("Fut") }
    }

    @ViewBuilder private var trailing: some View {
        if let badge = today.badge {
            ZMChip(badge)
        }
    }

    /// A rest or finished day: the title (and the check) already say it; the sentence stays for VoiceOver.
    private var quietLine: Bool { today.kind == .rest || today.kind == .done }

    private var glyph: ZMGlyph {
        switch today.kind {
        case .rest: .sleep
        case .sport: .run
        case .done, .past: .check
        case .future: .calendar
        default: .edzes
        }
    }

    // MARK: facts as coins

    private var facts: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(today.facts) { f in
                ZMCoin(coinValue(f), label: coinLabel(f), size: 62)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(f.label): \(f.value)")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// „62 perc" reads as a coin „62" over „kb. perc"; the other facts keep their value and their label.
    private func coinValue(_ f: EdzesFulFact) -> String {
        f.value.hasSuffix(" perc") ? String(f.value.dropLast(5)) : f.value
    }

    private func coinLabel(_ f: EdzesFulFact) -> String {
        guard f.value.hasSuffix(" perc") else { return f.label }
        return f.label.hasPrefix("kb.") ? "kb. perc" : "perc"
    }

    private func progress(_ p: Double) -> some View {
        let pct = Int((p * 100).rounded())
        return VStack(alignment: .leading, spacing: 6) {
            ZMTicks(p, count: 36)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(pct) százalék megvan")
    }

    // MARK: acts

    private var hasActs: Bool {
        today.primary != .none || today.movement || today.canPickOtherDay || today.canTakeToday
    }

    private var acts: some View {
        // every act is a round icon (44 pt, the word in its label): play · check · run · calendar · today
        HStack(spacing: 12) {
            primary
            if today.movement {
                ZMRoundButton(.run, label: "Aznapi mozgás", hint: "Megnyitja a nap mozgását",
                              kind: today.primary == .none ? .onSlate : .quiet, action: actions.movement)
            }
            if today.canPickOtherDay {
                ZMRoundButton(.calendar, label: today.primary == .none ? "Másik napot csinálok ma" : "Másik nap",
                              hint: "A hét egy másik edzésnapját választhatod mára", kind: .quiet, action: actions.otherDay)
            }
            if today.canTakeToday {
                ZMRoundButton(.ma, label: "Mégis a mai napot csinálom", hint: "Visszaáll a mai nap saját tervére",
                              kind: .quiet, action: actions.takeToday)
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private var primary: some View {
        switch today.primary {
        case .start:
            ZMRoundButton(.play, label: "Indítás", hint: "Megnyitja a mai edzés eligazítását", kind: .onSlate, action: actions.start)
        case .resume:
            ZMRoundButton(.play, label: "Folytatom", hint: "Visszavisz a futó edzéshez", kind: .onSlate, action: actions.start)
        case .result:
            ZMRoundButton(.check, label: "Megnézem a mai eredményt", hint: "Megmutatja a mai edzés eredményét",
                          kind: .onSlate, action: actions.result)
        case .none:
            EmptyView()
        }
    }

}

// MARK: - the season: the mezociklus as the page's window

/// The running mezociklus in the window tile (the page's one winter scene: the season of the training), or — with
/// none running — the card that builds the Rutin / a new block. Either is one tap.
struct ZMEdzesSeason: View {
    let mezo: EdzesFulMezo?
    let actions: EdzesFulActions

    var body: some View {
        if let mezo { running(mezo) } else { build }
    }

    private func running(_ m: EdzesFulMezo) -> some View {
        let sub = [m.split, m.dateText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")   // VoiceOver only
        let shownSub = m.split ?? ""   // the dates are for VoiceOver; the week is the lit bar
        let phase = m.phases[safe: m.week - 1]
        return Button(action: actions.openMezo) {
            ZMWindow(.edzes, height: 244) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(m.title).font(.system(.title2, design: .serif).weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                    if !shownSub.isEmpty { Text(shownSub).font(.footnote).opacity(0.88) }
                    ZMEdzesWindowBars(mezo: m).frame(height: 56).padding(.top, 2)
                }
                .shadow(color: .black.opacity(0.28), radius: 6, y: 1)
                .background { ZMEdzesWindowScrim() }
            }
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mezociklus: \(m.title), \(m.week). hét a \(m.weeks)-ből.\(phase.map { " \($0)." } ?? "")\(sub.isEmpty ? "" : " \(sub).")")
        .accessibilityHint("Megnyitja a mezociklus részleteit")
        .accessibilityAddTraits(.isButton)
    }

    private var build: some View {
        let rutin = RutinFeature.enabled
        let title = rutin ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása"
        let text = rutin ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
            : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül."
        let cta = rutin ? "Rutin építése" : "Építés vagy indítás"
        return Button(action: actions.buildOrStart) {
            ZMWindow(.edzes, height: 200) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(title).font(.system(.title2, design: .serif).weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                    ZMGlyphView(.plus, size: 20, weight: 2)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(.white.opacity(0.24)))
                        .overlay(Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1))
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .shadow(color: .black.opacity(0.28), radius: 6, y: 1)
                .background { ZMEdzesWindowScrim() }
            }
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). \(text) \(cta)")
        .accessibilityHint(rutin ? "Elindítja a Rutin építését" : "Megnyitja a mezociklusaidat")
        .accessibilityAddTraits(.isButton)
    }

}

/// A second, deeper shade behind the window's text block, reaching the tile's edges (the kit's scrim starts at the
/// middle, and the pale snowy ridges behind a longer text block left white type at too low a contrast).
struct ZMEdzesWindowScrim: View {
    var body: some View {
        LinearGradient(stops: [.init(color: .black.opacity(0), location: 0),
                               .init(color: .black.opacity(0.30), location: 0.45),
                               .init(color: .black.opacity(0.42), location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .padding(.horizontal, -16).padding(.bottom, -16).padding(.top, -28)
            .allowsHitTesting(false)
    }
}

/// The block's weeks drawn in white on the window: the current week lit with its phase name, past weeks half,
/// future weeks a whisper, the deload week dashed. (A window-tile variant of `ZMBars`.)
struct ZMEdzesWindowBars: View {
    let mezo: EdzesFulMezo
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var grown = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(mezo.loads.enumerated()), id: \.offset) { i, load in
                let n = i + 1
                VStack(spacing: 4) {
                    GeometryReader { g in
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            bar(n, deload: mezo.phases[safe: i] == "Pihenőhét")
                                .frame(width: 12, height: max(6, g.size.height * (grown ? min(max(load, 0), 1) : 0.08)))
                                .frame(maxWidth: .infinity)
                        }
                    }
                    Text(n == mezo.week ? (mezo.phases[safe: i] ?? "\(n).") : "\(n).")
                        .font(.caption2.weight(n == mezo.week ? .bold : .regular))
                        .opacity(n == mezo.week ? 1 : 0.75)
                        .lineLimit(1).fixedSize()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { grown = true } }
    }

    @ViewBuilder private func bar(_ n: Int, deload: Bool) -> some View {
        let shape = Capsule()
        if n == mezo.week {
            shape.fill(.white)
        } else if deload {
            shape.strokeBorder(.white.opacity(0.7), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
        } else if n < mezo.week {
            shape.fill(.white.opacity(0.55))
        } else {
            shape.fill(.white.opacity(0.22))
        }
    }
}

// MARK: - free cards

/// „Egyedi edzés" and „Egyedi sport" side by side — each one tap, as before.
struct ZMEdzesFree: View {
    let actions: EdzesFulActions

    var body: some View {
        ZMPair {
            card(.edzes, "Egyedi edzés", "Egy saját edzésed, a blokkon kívül.", mark: .play,
                 hint: "Megnyitja a saját edzéseidet", action: actions.customWorkout)
        } b: {
            card(.run, "Egyedi sport", "Futás, röplabda, bármi, amit mozogtál.", mark: .plus,
                 hint: "Megnyitja a sport rögzítését", action: actions.customSport)
        }
    }

    /// The whole card is the button; the round mark only says what it does (play = start one, plus = log one).
    private func card(_ glyph: ZMGlyph, _ title: String, _ line: String, mark: ZMGlyph, hint: String,
                      action: @escaping () -> Void) -> some View {
        ZMTapTile(.milk, padding: 16, label: "\(title). \(line)", hint: hint, action: action) {
            VStack(alignment: .leading, spacing: 12) {
                ZMGlyphView(glyph, size: 20).foregroundStyle(ZM.glacier)
                Text(title).font(.headline).foregroundStyle(ZM.ink).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer(minLength: 0)
                    ZMGlyphView(mark, size: 18, weight: 1.9).foregroundStyle(ZM.glacier)
                        .frame(width: 40, height: 40).background(Circle().fill(ZM.glacierSoft))
                }
            }
        }
    }
}

// MARK: - A heted: Kardió and Izom as tick dials

struct ZMEdzesLoads: View {
    let loads: [EdzesFulLoad]

    var body: some View {
        if loads.count >= 2 {
            ZMPair { tile(loads[0]) } b: { tile(loads[1]) }
        } else {
            ForEach(loads) { tile($0) }
        }
    }

    private func status(_ l: EdzesFulLoad) -> (String, Color) {
        switch l.status {
        case .calibrating: ("Tanulom", ZM.frost)
        case .low: ("Alacsony", ZM.ink3)
        case .optimal: ("Optimális", ZM.good)
        case .high: ("Magas", ZM.watch)
        }
    }

    private func tile(_ l: EdzesFulLoad) -> some View {
        let (_, dot) = status(l)
        let band: ClosedRange<Double>? = l.status == .calibrating || l.low > l.high ? nil : Double(l.low)...Double(l.high)
        return ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    ZMLabel("\(l.title) terhelés")
                    Spacer(minLength: 2)
                    // the state is the dot (the band on the dial is the optimum); the word is for VoiceOver
                    Circle().fill(dot).frame(width: 8, height: 8)
                }
                ZMDial(value: Double(l.value), max: Double(max(1, l.top)), band: band, text: "\(l.value)",
                       word: l.status == .calibrating ? "tanulom" : nil, size: 112)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.accessibility)
    }
}

// MARK: - A heted: sport

struct ZMEdzesSport: View {
    let sport: EdzesFulSport
    let actions: EdzesFulActions
    private let shownRows = 4

    var body: some View {
        ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                let lay = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                   : AnyLayout(HStackLayout(spacing: 14))
                lay {
                    ZMCoin(sport.planned > 0 ? "\(sport.done)/\(sport.planned)" : "\(sport.done)", label: nil,
                           progress: sport.planned > 0 ? Double(sport.done) / Double(sport.planned) : nil, size: 62)
                    VStack(alignment: .leading, spacing: 3) {
                        ZMLabel("Sport a héten")
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(sport.planned > 0 ? "Sport a héten: \(sport.done) a \(sport.planned) alkalomból megvolt"
                                                      : "Sport a héten: \(sport.done) alkalom")
                if !sport.rows.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(sport.rows.prefix(shownRows).enumerated()), id: \.element.id) { i, r in
                            if i > 0 { Rectangle().fill(ZM.hairline).frame(height: 1) }
                            row(r)
                        }
                    }
                    if sport.rows.count > shownRows {
                        Text("+\(sport.rows.count - shownRows)").font(.footnote).foregroundStyle(ZM.ink3)
                            .accessibilityLabel("És még \(sport.rows.count - shownRows) a Részletekben")
                    }
                }
                HStack(spacing: 12) { log; details; Spacer(minLength: 0) }
            }
        }
    }

    private var log: some View {
        ZMRoundButton(.plus, label: "Rögzítés", hint: "Megnyitja a sport rögzítését", kind: .prominent, action: actions.logSport)
    }

    private var details: some View {
        ZMRoundButton(.list, label: "Részletek", hint: "Megnyitja a sport oldalt", kind: .quiet, action: actions.openSport)
    }

    @Environment(\.dynamicTypeSize) private var type

    private func row(_ r: EdzesFulSport.Row) -> some View {
        HStack(alignment: type.isAccessibilitySize ? .top : .center, spacing: 10) {
            ZStack {
                if r.done {
                    Circle().fill(ZM.good.opacity(0.16))
                    ZMGlyphView(.check, size: 12, weight: 2).foregroundStyle(ZM.good)
                } else {
                    Circle().strokeBorder(ZM.frost, lineWidth: 1.4)
                }
            }
            .frame(width: 22, height: 22)
            if type.isAccessibilitySize {
                // one column: the name keeps the full width, the time goes under it
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.name).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                    if let d = r.detail { Text(d).font(.caption).foregroundStyle(ZM.ink2) }
                    Text(r.when).font(.footnote).foregroundStyle(ZM.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    Text(r.name).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                    if let d = r.detail { Text(d).font(.caption).foregroundStyle(ZM.ink2) }
                }
                Spacer(minLength: 6)
                Text(r.when).font(.footnote).foregroundStyle(ZM.ink2).multilineTextAlignment(.trailing)
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(r.name), \(r.when), \(r.done ? "megvolt" : "még nem volt meg")\(r.detail.map { ", \($0)" } ?? "")")
    }
}

// MARK: - Izmok terhelése

/// The eight muscle groups: the existing small body mark (kept as it is, fed the kit's two colours), the name, the
/// level, and a split meter — the gym part first, the sport part after it, the rested part the track.
struct ZMEdzesMuscles: View {
    let muscles: [EdzesFulMuscle]
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        if muscles.isEmpty {
            ZMEmptyTile(glyph: .edzes, title: "Még nincs terhelés", text: "")
                .zmSilentTitle("Izmok terhelése")
        } else {
            ZMTile(.milk, padding: 16) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        legend("terem", ZM.glacier)
                        legend("sport", ZM.steel)
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Sötétebb: terem, világosabb: sport")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .leading),
                                             count: type.isAccessibilitySize ? 1 : 2),
                              alignment: .leading, spacing: 18) {
                        ForEach(muscles) { row($0) }
                    }
                }
            }
            .zmSilentTitle("Izmok terhelése")
        }
    }

    private func legend(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 5) {
            Capsule().fill(c).frame(width: 12, height: 5)
            Text(t).font(.caption).foregroundStyle(ZM.ink2)
        }
    }

    private func row(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        let gymPart = Double(m.gymShare) / Double(total)
        return HStack(alignment: .center, spacing: 10) {
            VKMuscleMark(muscles: m.tokens, level: 1, first: ZM.glacier, second: ZM.steel, firstShare: gymPart, crop: true)
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    Text("\(Int((min(m.level, 1) * 100).rounded())) %").font(.subheadline.weight(.light)).monospacedDigit()
                        .foregroundStyle(ZM.ink2)
                }
                ZMEdzesSplitMeter(m.level, first: gymPart)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }
}

/// `ZMMeter` with two parts: the lit length split into a first (glacier) and a second (steel) share. Candidate for the
/// kit (a load that comes from two sources).
struct ZMEdzesSplitMeter: View {
    let fraction: Double
    let first: Double
    init(_ fraction: Double, first: Double) { self.fraction = fraction; self.first = first }

    var body: some View {
        GeometryReader { g in
            let f = min(max(fraction, 0), 1)
            let lit = g.size.width * f
            let a = lit * min(max(first, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(ZM.frost)
                HStack(spacing: 0) {
                    Rectangle().fill(ZM.glacier).frame(width: a)
                    Rectangle().fill(ZM.steel).frame(width: max(0, lit - a))
                }
                .frame(width: f > 0 ? max(4, lit) : 0, alignment: .leading)
                .clipShape(Capsule())
            }
        }
        .frame(height: 5)
        .animation(ZMMotion.component, value: fraction)
        .accessibilityHidden(true)
    }
}

// MARK: - Mi van a termemben (the round window)

/// „Mi van a termemben": a round window onto a drawn winter gym and, under it, the gym kit rows with drawn line glyphs.
/// It reads the same profile the settings page edits (`TrainClient.gymProfile`, the server's gym profile); the whole tile
/// opens that settings page (the route of the header's coin). With no profile read — signed out, offline, a failed read —
/// a quiet row offers to set it up by the same route.
struct ZMEdzesGymTile: View {
    let onOpen: () -> Void
    @Environment(\.trainClient) private var train
    @State private var phase: Phase = .loading
    private enum Phase { case loading, ready(GymProfile), unavailable }

    var body: some View {
        Group {
            switch phase {
            case .loading: ZMSkeletonTile(height: 230)
            case .ready(let profile): tile(profile)
            case .unavailable: quiet
            }
        }
        .task { await load() }
    }

    private func load() async {
        guard let train else { phase = .unavailable; return }
        if let p = try? await train.gymProfile() { phase = .ready(p) } else { phase = .unavailable }
    }

    private static func gear(_ k: EquipmentKind) -> ZMGear {
        switch k {
        case .barbell: .barbell
        case .dumbbell: .dumbbell
        case .kettlebell: .kettlebell
        case .cable: .cable
        case .machine: .machine
        case .smith: .smith
        case .bench: .bench
        case .pullupBar: .pullup
        case .specialty: .specialty
        }
    }

    private func tile(_ p: GymProfile) -> some View {
        let on = EquipmentKind.allCases.filter { !p.offKinds.contains($0.rawValue) }
        let off = EquipmentKind.allCases.count - on.count
        let rows = on.prefix(4).map { ZMRoundWindow.Row(id: $0.rawValue, title: $0.label, gear: Self.gear($0)) }
        let summary: String = {
            var s = "\(on.count) eszköz elérhető"
            if off > 0 { s += " · \(off) kikapcsolva" }
            if !p.missing.isEmpty { s += " · \(p.missing.count) gyakorlat hiányzik" }
            return s
        }()
        return ZMTapTile(.milk, padding: 16,
                         label: "Mi van a termemben. \(summary). \(rows.map(\.title).joined(separator: ", "))",
                         hint: "Megnyitja a terem felszereltségét", action: onOpen) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    ZMGlyphView(.edzes, size: 18).foregroundStyle(ZM.glacier)
                    ZMLabel("Mi van a termemben")
                    Spacer(minLength: 4)
                }
                ZMRoundWindow(rows: Array(rows))
                Text(summary).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// No profile to show: one calm row that offers the setup.
    private var quiet: some View {
        ZMTapTile(.milk, padding: 14, label: "Mi van a termemben. Állítsd be, milyen eszközök vannak a termedben.",
                  hint: "Megnyitja a terem felszereltségét", action: onOpen) {
            HStack(spacing: 14) {
                ZMGlyphView(.edzes, size: 20).foregroundStyle(ZM.glacier)
                    .frame(width: 44, height: 44).background(Circle().fill(ZM.glacierSoft))
                Text("Mi van a termemben").font(.headline).foregroundStyle(ZM.ink)
                Spacer(minLength: 4)
            }
        }
    }
}

// MARK: - the day's training and the sport week: one card deck

/// The day's training card and the week's sport card as two equal, swipeable cards in one paging row, with page dots
/// under it (outside any card). The cards share the taller one's height; the second peeks in from the right so the
/// swipe is visible; with no training card (no block, nothing today) the sport card stands alone, without dots.
struct ZMEdzesDeck<A: View, B: View>: View {
    let today: A
    let showToday: Bool
    let sport: B
    @State private var position: Int?
    @State private var heights: [Int: CGFloat] = [:]
    @Environment(\.dynamicTypeSize) private var type

    private var index: Int { position ?? 0 }
    private var tall: CGFloat { heights.values.max() ?? 0 }

    var body: some View {
        if showToday {
            VStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: ZM.gap) {
                        page(0) { today }
                        page(1) { sport }
                    }
                    .scrollTargetLayout()
                }
                .scrollClipDisabled()
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $position)
                HStack(spacing: 7) {
                    ForEach(0..<2, id: \.self) { i in
                        Circle().fill(i == index ? ZM.glacier : ZM.frost).frame(width: i == index ? 7 : 6, height: i == index ? 7 : 6)
                    }
                }
                .animation(ZMMotion.tap, value: index)
                .frame(minHeight: 24)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(index + 1). kártya a 2 közül: \(index == 0 ? "a mai edzés" : "a sport a héten")")
            }
        } else {
            sport
        }
    }

    private func page<V: View>(_ i: Int, @ViewBuilder _ content: () -> V) -> some View {
        content()
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[i] = $1 }
            .frame(minHeight: tall, alignment: .top)
            .containerRelativeFrame(.horizontal) { w, _ in w * (type.isAccessibilitySize ? 0.94 : 0.88) }
            .id(i)
    }
}
