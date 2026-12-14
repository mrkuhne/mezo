import SwiftUI
import BoopCore
import BoopDesign

/// **Edzés in the Tengerszem look** (design experiment `mezo-r36n9.432`) — "what do I train, how do I perform, how
/// do I progress?". A pure view over the room's own `EdzesFulModel` + `EdzesFulActions`: the same feed and the same
/// flows as `EdzesFulView`. `EdzesRoom` stays the host (state, loaders, the workout's covers, every sheet and page).
///
/// Top to bottom: the shared header (the week's pebbles — a check for a day with something done, a dot for a planned
/// one — the two lanes under them, terem and sport, and the gym settings on the right); the glance in one mist pane:
/// today's session and the one thing to start; **A heted** (Kardió and Izom as two tarns, the week's sport);
/// **Izmok terhelése** (the eight groups); **Tovább** (the mezociklus, Egyedi edzés, Egyedi sport, Terem-beállítások).
/// Round 4: Ma's „Elindítod az edzést?" → „Indítom" switches to Edzés and asks this page to start (the same path as
/// its own play button), whether the page is already alive or appears now.
@MainActor enum TSWorkoutStart {
    static var pending = false
    static let note = Notification.Name("ts.workout.start")
    static func request() { pending = true; NotificationCenter.default.post(name: note, object: nil) }
    static func take() -> Bool { defer { pending = false }; return pending }
}

struct TSEdzesFul: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    @State private var shown = false

    var body: some View {
        ScrollViewReader { proxy in
            page
            #if DEBUG
                .task { await debugScroll(proxy) }
            #endif
        }
        .onAppear {
            shown = true
            if TSWorkoutStart.take() { actions.start() }
        }
        .onReceive(NotificationCenter.default.publisher(for: TSWorkoutStart.note)) { _ in
            if TSWorkoutStart.take() { actions.start() }
        }
    }

    private var page: some View {
        let day = TSDay.shared
        return TSPage(weather: .edzes, title: TSTab.edzes.title, compactDate: day.compact,
                      onCompactDate: actions.calendar, hour: day.plateHour) {
            TSMainHeader(tab: .edzes, marks: marks, markHint: "edzés vagy sport", onCalendar: actions.calendar) {
                TSIconButton("slider.horizontal.3", label: "Terem-beállítások", action: actions.openSettings)
                    .accessibilityHint("Megnyitja, mi van a termedben")
            }
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                underHeader
                VStack(alignment: .leading, spacing: TS.gap) {
                    TSEdzesGlance(model: model, actions: actions)
                        .tsRise(0, shown: shown)
                    TSEdzesHeted(loads: model.loads, sport: model.sport, actions: actions)
                        .tsRise(1, shown: shown).id("loads")
                    TSEdzesIzmok(muscles: model.muscles)
                        .tsRise(2, shown: shown).id("muscles")
                    TSEdzesTovabb(model: model, actions: actions)
                        .tsRise(3, shown: shown)
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(.top, TS.gap)
            }
            .padding(.horizontal, TS.margin)
        }
    }

    // MARK: the week

    /// The pebbles' marks from the room's own week: something done that day = a check, something planned = a dot.
    /// What was done or missed, and in which lane, is in the lanes under the pebbles.
    private var marks: [String: TSDayMark] {
        var out: [String: TSDayMark] = [:]
        for d in model.week {
            if d.gym == .done || d.sport == .done { out[d.date] = TSDayMark.check }
            else if d.gym == .planned || d.sport == .planned { out[d.date] = TSDayMark.dot }
        }
        return out
    }

    private var selectedDay: String? { model.week.first(where: \.isSelected)?.date }

    /// Right under the header: the two lanes (when the room's week is the header's week), a future day picked in the
    /// room's calendar (the shared day cannot hold one), and the age of a cached answer.
    @ViewBuilder private var underHeader: some View {
        if !model.week.isEmpty, model.week.first?.date == TSDay.shared.week().first?.id {
            TSEdzesLanes(days: model.week).padding(.top, 2)
        }
        if let selected = selectedDay, selected > EdzesFulBuild.ymd(Date()) {
            futureLine.padding(.top, 10)
        }
        if let age = model.ageText {
            Label(age, systemImage: "clock.arrow.circlepath")
                .font(TSType.small).foregroundStyle(TS.ink2)
                .padding(.top, 8)
                .accessibilityLabel("Mentett adat: \(age)")
        }
    }

    private var futureLine: some View {
        HStack(spacing: 10) {
            Image(systemName: "calendar").font(.footnote.weight(.medium)).foregroundStyle(TS.ink2)
                .accessibilityHidden(true)
            Text("\(model.dayTitle) · \(model.dateLine)").font(TSType.labelStrong).foregroundStyle(TS.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Előre nézed: \(model.dayTitle), \(model.dateLine)")
            Spacer(minLength: 8)
            Button { actions.pickDay(EdzesFulBuild.ymd(Date())) } label: {
                Text("Vissza mára").font(.footnote.weight(.semibold)).foregroundStyle(TS.sageText)
                    .padding(.horizontal, 12).frame(minHeight: 32)
                    .tsMist(in: Capsule())
                    .frame(minHeight: TS.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TSPressStyle())
            .accessibilityHint("A mai napot mutatja újra")
        }
    }

    #if DEBUG
    /// Simulator review: `-edzesFulScroll loads|muscles|bottom`, as on the shipped face.
    private func debugScroll(_ proxy: ScrollViewProxy) async {
        guard let to = UserDefaults.standard.string(forKey: "edzesFulScroll") else { return }
        try? await Task.sleep(for: .milliseconds(900))
        proxy.scrollTo(to, anchor: to == "bottom" ? .bottom : .top)
    }
    #endif
}

// MARK: - The lanes under the pebbles

/// Under each pebble its two lanes — the old strip's gym disc and sport dot: terem (a stone dash) on top, sport (a
/// dusk dot) under it; done = filled, planned = outlined, missed = blush (attention, never red). One VoiceOver element
/// reads the whole week with the room's own sentences.
struct TSEdzesLanes: View {
    let days: [EdzesFulDay]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(days) { d in
                VStack(spacing: 5) {
                    gym(d.gym)
                    sport(d.sport)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A hét edzései és sportjai")
        .accessibilityValue(days.map(\.accessibility).joined(separator: "; "))
    }

    @ViewBuilder private func gym(_ m: EdzesFulDay.Mark) -> some View {
        switch m {
        case .done:
            Capsule().fill(TS.stone).frame(width: 18, height: 6)
        case .planned:
            Capsule().strokeBorder(TS.stone, lineWidth: 1.2).frame(width: 18, height: 6)
        case .missed:
            Capsule().strokeBorder(TS.blushText, style: StrokeStyle(lineWidth: 1.2, dash: [2.5, 2])).frame(width: 18, height: 6)
        case .rest:
            Circle().fill(TS.track).frame(width: 4, height: 4).frame(width: 18, height: 6)
        }
    }

    @ViewBuilder private func sport(_ m: EdzesFulDay.Mark) -> some View {
        switch m {
        case .done: Circle().fill(TS.dusk).frame(width: 6, height: 6)
        case .planned: Circle().strokeBorder(TS.dusk, lineWidth: 1.2).frame(width: 6, height: 6)
        case .missed: Circle().fill(TS.blush).frame(width: 6, height: 6)
        case .rest: Color.clear.frame(width: 6, height: 6)
        }
    }
}


// MARK: - The glance

/// Today's session as the reference's photo card: the workout's name over a stone-grey photograph, a round play
/// button to start (Indítás / Folytatás / Eredmény), and under it a glass panel with the facts as three tiles and the
/// quiet acts. A loading day is the fog skeleton, an unreachable one a calm problem; a rest day or nothing planned is
/// a panel with a painted picture; with no mezociklus and nothing today the panel offers building one.
struct TSEdzesGlance: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var asking = false
    @State private var slide: Slide?

    /// The carousel's two cards (owner round 5b): the workout and the sport log.
    enum Slide: Hashable { case workout, sport }

    private var today: EdzesFulToday { model.today }

    var body: some View {
        Group {
            switch today.kind {
            case .loading:
                TSPanel { skeleton }
                    .transition(.opacity)
            case .unreachable:
                TSProblem(today.title, line: today.line)
            default:
                if model.tsBuildInGlance {
                    build
                } else if today.primary != .none {
                    session
                        .transition(.opacity)
                } else {
                    VStack(alignment: .leading, spacing: TS.gap) {
                        // A rest day with a sport: the sport card leads, alone (nothing to page to, no dots).
                        if today.kind == .rest, sportRow != nil { sportCard }
                        calm
                    }
                    .transition(.opacity)
                }
            }
        }
        .animation(still ? nil : TSMotion.fog, value: today.kind == .loading)
    }

    private var skeleton: some View {
        TSSkeleton("A mai edzésed") {
            VStack(alignment: .leading, spacing: 16) {
                TSBone(90, height: 12)
                TSBone(220, height: 28)
                TSBone(140)
                HStack(spacing: 18) { ForEach(0..<3, id: \.self) { _ in TSBone(height: 38, radius: 12) } }
                TSBone(height: 50, radius: 16)
            }
        }
    }

    private var tileShape: RoundedRectangle { RoundedRectangle(cornerRadius: TS.rInner, style: .continuous) }

    // MARK: a day with something to start

    private var session: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            carousel
                .confirmationDialog(askTitle, isPresented: $asking, titleVisibility: .visible) {
                    Button(today.primary == .resume ? "Folytatom" : "Indítom", action: actions.start)
                    Button("Mégse", role: .cancel) {}
                }
            if today.progress != nil || !today.facts.isEmpty || !quietActs.isEmpty {
                TSPanel {
                    VStack(alignment: .leading, spacing: TS.stack) {
                        if let p = today.progress { progress(p) }
                        factsRow
                    }
                }
            }
        }
    }

    // MARK: the carousel — workout card + sport card

    /// The sport the card stands for: the next planned session, else (all done) the last done one.
    private var sportRow: EdzesFulSport.Row? {
        model.sport.rows.first(where: { !$0.done }) ?? model.sport.rows.last
    }

    private var workoutCard: some View {
        TSPhotoCard(image: nil, eyebrow: eyebrow, title: today.title, subtitle: nil,
                    symbol: today.primary == .result ? nil : "play.fill", height: 230,
                    fallback: .edzes, action: cardTap)
            .accessibilityHint(primaryHint)
    }

    /// The sport as the same kind of photo card: its name, when it is, and the round button that starts logging it
    /// (the sport panel's „+": `logSport`). A done one carries a check and opens like the sport row did (`openSport`).
    @ViewBuilder private var sportCard: some View {
        if let r = sportRow {
            TSPhotoCard(image: nil, eyebrow: r.when.isEmpty ? nil : r.when, title: r.name, subtitle: nil,
                        symbol: r.done ? "checkmark" : "plus", height: 230,
                        fallback: .test, action: r.done ? actions.openSport : actions.logSport)
                .accessibilityHint(r.done ? "Megnyitja a sportot" : "Egy sportalkalom rögzítése")
        }
    }

    private var slides: [Slide] {
        sportRow == nil ? [.workout] : [.workout, .sport]
    }

    @ViewBuilder private func card(_ s: Slide) -> some View {
        switch s {
        case .workout: workoutCard
        case .sport: sportCard
        }
    }

    /// Bare on the page, never in a panel: cards a page wide minus a peek of the next, snapping, with page dots under
    /// it. Accessibility type sizes stack the cards instead; one card alone has no dots.
    @ViewBuilder private var carousel: some View {
        if slides.count == 1 {
            workoutCard
        } else if typeSize.isAccessibilitySize {
            VStack(spacing: TS.gap) { ForEach(slides, id: \.self) { card($0) } }
        } else {
            VStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(slides, id: \.self) { s in
                            card(s)
                                .containerRelativeFrame(.horizontal) { w, _ in w - 28 }
                                .accessibilityValue("\((slides.firstIndex(of: s) ?? 0) + 1) / \(slides.count)")
                                .id(s)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $slide)
                .scrollClipDisabled()
                HStack(spacing: 7) {
                    ForEach(slides, id: \.self) { s in
                        Circle().fill((slide ?? .workout) == s ? TS.ink : TS.ink.opacity(0.22))
                            .frame(width: 7, height: 7)
                    }
                }
                .accessibilityHidden(true)
            }
        }
    }

    /// Only where the day sits in the block („3. hét · 1. nap"); the label and the muscles are the card's noise.
    private var eyebrow: String? {
        guard let b = today.badge, !b.isEmpty else { return nil }
        return b
    }

    /// A tap asks before starting or resuming; a finished workout opens its result straight away.
    private var cardTap: () -> Void {
        today.primary == .result ? actions.result : { asking = true }
    }

    private var askTitle: String { today.primary == .resume ? "Folytatod az edzést?" : "Elindítod az edzést?" }

    private var primaryHint: String {
        switch today.primary {
        case .start: "Megnyitja a mai edzés eligazítását, onnan indul"
        case .resume: "Visszavisz a futó edzéshez"
        case .result: "Megmutatja a mai edzés eredményét"
        case .none: ""
        }
    }

    /// Start, length, exercise count: one row of icon + value, no labels (VoiceOver keeps the words).
    private var tiles: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        return layout {
            ForEach(today.facts) { f in
                TSIconValue(f.icon, f.value, label: f.label)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? nil : .infinity)
            }
        }
    }

    /// One row: the facts spread evenly, the quiet acts (Másik nap…) as round glass icons at the trailing end.
    @ViewBuilder private var factsRow: some View {
        if !today.facts.isEmpty || !quietActs.isEmpty {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: TS.stack) {
                    tiles
                    HStack(spacing: 8) { actButtons }
                }
            } else {
                HStack(alignment: .center, spacing: 8) {
                    if !today.facts.isEmpty {
                        tiles
                    } else {
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 8) { actButtons }
                }
            }
        }
    }

    @ViewBuilder private var actButtons: some View {
        ForEach(quietActs) { a in
            TSRoundButton(a.id == "Másik nap" || a.id == "Másik napot csinálok ma" ? "calendar" : a.icon,
                          label: a.id, kind: .glass, size: 44, action: a.action)
                .accessibilityHint(a.hint)
        }
    }

    private func progress(_ p: Double) -> some View {
        let pct = Int((p * 100).rounded())
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: "play.fill").font(.footnote).foregroundStyle(TS.sageText)
                TSLevel(p, tint: TS.sage, height: 8)
                Text("\(pct) %").font(TSType.small.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(TS.ink2).contentTransition(.numericText())
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Fut az edzés, \(pct) százalék megvan")
    }

    // MARK: a day with nothing to start (rest, done, sport, past, future, no plan)

    private var calm: some View {
        TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
                layout {
                    picture
                    VStack(alignment: .leading, spacing: 6) {
                        Text(today.title).font(.title2.bold()).foregroundStyle(TS.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if let sub = today.focus ?? today.line {
                            Text(sub).font(TSType.label).foregroundStyle(TS.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let badge = today.badge { TSBadge(badge, tint: TS.stoneText).lineLimit(1) }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
                if !today.facts.isEmpty { tiles }
                TSEdzesActs(acts: quietActs, leadSecondary: true)
            }
        }
    }

    @ViewBuilder private var picture: some View {
        switch today.kind {
        case .done, .past:
            TSSuccessMark(size: 64, symbol: "checkmark")
        case .rest:
            TSIllustration(.cairn, radius: 18).frame(width: 84, height: 84)
        case .sport:
            TSIllustration(.reeds, radius: 18).frame(width: 84, height: 84)
        case .future:
            TSIllustration(.sun, radius: 18).frame(width: 84, height: 84)
        default:
            TSIllustration(.leaf, radius: 18).frame(width: 84, height: 84)
        }
    }

    /// The day's secondary acts, as the shipped face offers them (another day, the day's movement, back to today's
    /// own plan) — plus Egyedi edzés on a day with nothing planned.
    private var quietActs: [TSEdzesAct] {
        var out: [TSEdzesAct] = []
        if today.canPickOtherDay {
            out.append(TSEdzesAct(id: today.primary == .none ? "Másik napot csinálok ma" : "Másik nap",
                                  icon: "arrow.left.arrow.right",
                                  hint: "Kiválasztod, a hét melyik edzését csinálod ma", action: actions.otherDay))
        }
        if today.movement {
            out.append(TSEdzesAct(id: "Aznapi mozgás", icon: "figure.mixed.cardio",
                                  hint: "Megnyitja a nap mozgását", action: actions.movement))
        }
        if today.canTakeToday {
            out.append(TSEdzesAct(id: "Mégis a mai napot csinálom", icon: "arrow.uturn.backward",
                                  hint: "Visszaállítja a mai nap saját edzését", action: actions.takeToday))
        }
        if today.kind == .rest || today.kind == .none {
            out.append(TSEdzesAct(id: "Egyedi edzés", icon: "dumbbell",
                                  hint: "Megnyitja a saját edzéseidet", action: actions.customWorkout))
        }
        return out
    }

    // MARK: no mezociklus, nothing today

    private var build: some View {
        TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
                layout {
                    TSIllustration(.leaf, radius: 18).frame(width: 84, height: 84)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(TSEdzesCopy.buildTitle).font(.title2.bold()).foregroundStyle(TS.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(TSEdzesCopy.buildLine).font(TSType.label).foregroundStyle(TS.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                TSButton(TSEdzesCopy.buildButton, icon: "plus", action: actions.buildOrStart)
                    .accessibilityHint(TSEdzesCopy.buildHint)
                TSEdzesActs(acts: [TSEdzesAct(id: "Egyedi edzés", icon: "dumbbell",
                                              hint: "Megnyitja a saját edzéseidet", action: actions.customWorkout)],
                            leadSecondary: false)
            }
        }
    }
}

/// The glance's quiet acts: ghost buttons side by side, stacked when they do not fit. With nothing to start
/// (`leadSecondary`) the first one is the clear glass button.
struct TSEdzesActs: View {
    let acts: [TSEdzesAct]
    let leadSecondary: Bool

    var body: some View {
        if !acts.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { ForEach(Array(acts.enumerated()), id: \.element.id) { i, a in button(a, i, wide: false) } }
                VStack(spacing: 6) { ForEach(Array(acts.enumerated()), id: \.element.id) { i, a in button(a, i, wide: true) } }
            }
        }
    }

    private func button(_ a: TSEdzesAct, _ i: Int, wide: Bool) -> some View {
        TSButton(a.id, kind: leadSecondary && i == 0 ? .secondary : .ghost, icon: a.icon, wide: wide, action: a.action)
            .accessibilityHint(a.hint)
    }
}


extension EdzesFulModel {
    /// No running mezociklus and nothing today: the glance is the build card (the shipped face showed only it).
    var tsBuildInGlance: Bool { mezo == nil && today.kind == .none }
}

/// One quiet act of the glance: its words are its id.
struct TSEdzesAct: Identifiable {
    let id: String
    let icon: String
    let hint: String
    let action: () -> Void
}

/// Quiet sage links in a row, stacked when they do not fit.
struct TSEdzesLinks: View {
    let acts: [TSEdzesAct]

    var body: some View {
        if !acts.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 20) { ForEach(acts) { link($0) } }
                VStack(alignment: .leading, spacing: 0) { ForEach(acts) { link($0) } }
            }
        }
    }

    private func link(_ a: TSEdzesAct) -> some View {
        Button(action: a.action) {
            HStack(spacing: 6) {
                Image(systemName: a.icon).font(.footnote.weight(.medium)).accessibilityHidden(true)
                Text(a.id).font(TSType.labelStrong).multilineTextAlignment(.leading)
            }
            .foregroundStyle(TS.sageText)
            .frame(minHeight: TS.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityLabel(a.id)
        .accessibilityHint(a.hint)
    }
}

/// A line icon in a stone pebble: the glance's small light.
struct TSEdzesGlyph: View {
    let icon: String
    var body: some View {
        Image(systemName: icon).font(.body.weight(.regular)).foregroundStyle(TS.stoneText)
            .frame(width: 34, height: 34)
            .background { TSPebble(seed: 1).fill(TS.stone.opacity(0.16)) }
            .accessibilityHidden(true)
    }
}

/// The build card's words, as the shipped face has them (they follow the Rutin switch).
enum TSEdzesCopy {
    static var buildTitle: String { RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása" }
    static var buildLine: String {
        RutinFeature.enabled
            ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
            : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül."
    }
    static var buildButton: String { RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás" }
    static var buildHint: String {
        RutinFeature.enabled ? "Elindítja a Rutin összeállítását" : "Megnyitja a mezociklusaidat"
    }
}


/// The glance's small acts as glass chips (Másik nap, Aznapi mozgás…): icon + short word, 44 pt, wrapping to a stack.
struct TSEdzesChips: View {
    let acts: [TSEdzesAct]

    var body: some View {
        if !acts.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { ForEach(acts) { chip($0) } }
                VStack(alignment: .leading, spacing: 6) { ForEach(acts) { chip($0) } }
            }
        }
    }

    private func chip(_ a: TSEdzesAct) -> some View {
        Button(action: a.action) {
            HStack(spacing: 6) {
                Image(systemName: a.icon).font(.footnote.weight(.medium)).accessibilityHidden(true)
                Text(a.id).font(.footnote.weight(.semibold)).lineLimit(1)
            }
            .foregroundStyle(TS.sageText)
            .padding(.horizontal, 12).frame(minHeight: 32)
            .tsMist(in: Capsule())
            .frame(minHeight: TS.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityLabel(a.id)
        .accessibilityHint(a.hint)
    }
}
