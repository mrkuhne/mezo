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
        .onAppear { shown = true }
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
                VStack(alignment: .leading, spacing: TS.gapL) {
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

/// Today's session in the one mist pane: what it is, how long, where it stands — and the one thing to start
/// (Indítás / Folytatás / Eredmény, in sage). Every other act of the day is a quiet link under it. A loading day is the
/// fog skeleton, an unreachable one a calm problem; with no mezociklus and nothing today the pane offers building one.
struct TSEdzesGlance: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var still

    private var today: EdzesFulToday { model.today }

    var body: some View {
        Group {
            switch today.kind {
            case .loading:
                TSMistPane { skeleton }
                    .transition(.opacity)
            case .unreachable:
                TSProblem(today.title, line: today.line)
            default:
                if model.tsBuildInGlance {
                    TSMistPane { build }
                } else {
                    TSMistPane { session }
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

    // MARK: a day

    private var session: some View {
        VStack(alignment: .leading, spacing: 18) {
            head
            VStack(alignment: .leading, spacing: 6) {
                Text(today.title).font(TSType.voiceL).foregroundStyle(TS.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let sub = today.focus ?? today.line {
                    Text(sub).font(TSType.label).foregroundStyle(TS.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if !today.facts.isEmpty { facts }
            if let p = today.progress { progress(p) }
            acts
        }
    }

    private var head: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            HStack(spacing: 10) {
                TSEdzesGlyph(icon: icon)
                Text(today.label).tsEyebrow(TS.ink2)
                if today.progress != nil { TSBadge("Fut", tint: TS.sageText, filled: true) }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            if let badge = today.badge { TSBadge(badge, tint: TS.stoneText).lineLimit(1) }
        }
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        switch today.kind {
        case .rest: "moon.zzz"
        case .sport: "figure.run"
        case .done, .past: "checkmark"
        case .future: "calendar"
        default: "dumbbell"
        }
    }

    /// Start, length, exercise count: each a value with its small label (the fact's own icon beside the label).
    private var facts: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            ForEach(today.facts) { f in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: f.icon).font(.caption2.weight(.semibold)).accessibilityHidden(true)
                        Text(f.label)
                    }
                    .tsEyebrow(TS.ink2)
                    Text(f.value).font(TSType.numberS).foregroundStyle(TS.ink)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .contentTransition(.numericText())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func progress(_ p: Double) -> some View {
        let pct = Int((p * 100).rounded())
        return VStack(alignment: .leading, spacing: 6) {
            TSLevel(p, tint: TS.sage, height: 8)
            Text("\(pct) % megvan").font(TSType.small.weight(.semibold)).monospacedDigit()
                .foregroundStyle(TS.ink2).contentTransition(.numericText())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(pct) százalék megvan")
    }

    // MARK: the acts

    @ViewBuilder private var acts: some View {
        let quiet = quietActs
        VStack(alignment: .leading, spacing: 6) {
            switch today.primary {
            case .start:
                TSButton("Indítás", icon: "play", action: actions.start)
                    .accessibilityHint("Megnyitja a mai edzés eligazítását, onnan indul")
            case .resume:
                TSButton("Folytatás", icon: "play", action: actions.start)
                    .accessibilityHint("Visszavisz a futó edzéshez")
            case .result:
                TSButton("Eredmény", icon: "medal", action: actions.result)
                    .accessibilityHint("Megmutatja a mai edzés eredményét")
            case .none:
                EmptyView()
            }
            // With nothing to start, the day's first act is the clear one (outlined); the rest stay quiet links.
            if today.primary == .none, let lead = quiet.first {
                TSButton(lead.id, kind: .secondary, icon: lead.icon, action: lead.action)
                    .accessibilityHint(lead.hint)
                TSEdzesLinks(acts: Array(quiet.dropFirst()))
            } else {
                TSEdzesLinks(acts: quiet)
            }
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
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                TSEdzesGlyph(icon: "calendar.badge.plus")
                Text("Mezociklus").tsEyebrow(TS.ink2)
            }
            .accessibilityElement(children: .combine)
            Text(TSEdzesCopy.buildTitle).font(TSType.voiceL).foregroundStyle(TS.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(TSEdzesCopy.buildLine).font(TSType.label).foregroundStyle(TS.ink2)
                .fixedSize(horizontal: false, vertical: true)
            TSButton(TSEdzesCopy.buildButton, icon: "plus", action: actions.buildOrStart)
                .accessibilityHint(TSEdzesCopy.buildHint)
            TSEdzesLinks(acts: [TSEdzesAct(id: "Egyedi edzés", icon: "dumbbell",
                                           hint: "Megnyitja a saját edzéseidet", action: actions.customWorkout)])
        }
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
