import SwiftUI
import BoopCore
import BoopDesign

// Edzés in the Graphite look (mezo-r36n9.419, reference `ref-edzes.jpg`): the same `EdzesFulModel` and
// `EdzesFulActions` as the shipped tab — only the forms differ. The view draws the model; it never fetches.

/// The whole tab in the Graphite forms.
struct EdzesGrPage: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            EdzesGrHead(model: model, actions: actions).padding(.top, 6)
            EdzesGrWeekStrip(days: model.week, onPick: actions.pickDay).padding(.top, 8)

            // today: the same three cases as the shipped tab
            if model.today.kind == .loading {
                VKSkeleton("Töltöm a mai edzésedet") {
                    VStack(alignment: .leading, spacing: 18) {
                        VKBone(90, height: 12); VKBone(250, height: 38); VKBone(130)
                        HStack(spacing: 24) { ForEach(0..<3, id: \.self) { _ in VKBone(height: 40, radius: 12) } }
                        VKBone(height: 54)
                    }
                    .padding(.vertical, 24).vkShimmer()
                }
            } else if model.today.showsPoster || model.mezo != nil || model.today.kind != .none {
                EdzesGrToday(today: model.today, ageText: model.ageText, actions: actions)
            }

            GRRule().padding(.top, 24)
            section("Mezociklus") {
                if let mezo = model.mezo { EdzesGrMezo(mezo: mezo, onOpen: actions.openMezo) }
                else { EdzesGrBuild(onOpen: actions.buildOrStart) }
            }
            .id("mezo")
            section("Szabad edzés") { EdzesGrFree(actions: actions) }.id("free")
            section("A heted") { EdzesGrWeek(loads: model.loads, sport: model.sport, actions: actions) }.id("loads")
            section("Izmok terhelése") { EdzesGrMuscles(muscles: model.muscles) }.id("muscles")
            Color.clear.frame(height: 1).id("bottom")
        }
        .padding(.horizontal, GR.margin)
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            GRSectionHead(title, rule: true, size: 22)
            content()
        }
        .padding(.top, 28)
    }
}

// MARK: - Head and week

/// „ATLAS | EDZÉS", the day (opens the calendar) and the gym settings.
private struct EdzesGrHead: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    /// „dec. 12., Szo" of the picked day; the day's own word when it is outside the shown week.
    private var short: String {
        guard let ymd = model.week.first(where: \.isSelected)?.date else { return model.dayTitle }
        let p = DateFormatter(); p.dateFormat = "yyyy-MM-dd"; p.locale = Locale(identifier: "en_US_POSIX")
        guard let d = p.date(from: ymd) else { return model.dayTitle }
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMM d., EEE"
        return f.string(from: d)
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { brand; Spacer(minLength: 6); date; settings }
            VStack(alignment: .leading, spacing: 0) { brand; HStack(spacing: 4) { date; Spacer(minLength: 6); settings } }
        }
    }

    private var brand: some View { GRBrandLine(section: "Edzés") }

    private var date: some View {
        Button(action: actions.calendar) {
            HStack(spacing: 7) {
                Image(systemName: "calendar").font(.body)
                Text(short).font(.subheadline)
                Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
            }
            .foregroundStyle(GR.ink)
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(GRPress())
        .accessibilityLabel("Naptár, \(model.dayTitle), \(model.dateLine)")
        .accessibilityHint("Másik nap választása")
    }

    private var settings: some View {
        Button(action: actions.openSettings) {
            Image(systemName: "slider.horizontal.3").font(.title3).foregroundStyle(GR.ink)
                .frame(width: 44, height: 44).contentShape(Rectangle())
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .buttonStyle(GRPress())
        .accessibilityLabel("Mi van a termemben")
    }
}

/// The week: a glyph per day — done, gym, sport, or nothing — and a small dot when a gym day also has sport.
private struct EdzesGrWeekStrip: View {
    let days: [EdzesFulDay]
    let onPick: (String) -> Void

    var body: some View {
        GRWeekStrip(days: days.enumerated().map { i, d in
                        GRWeekDay(id: i, letter: d.letter, number: "\(d.number).", label: d.accessibility)
                    },
                    selected: days.firstIndex { $0.isSelected },
                    onPick: { onPick(days[$0.id].date) }) { g in
            let d = days[g.id]
            VStack(spacing: 4) {
                mark(d).frame(width: 26, height: 22)
                Circle().fill(dot(d)).frame(width: 5, height: 5)
            }
        }
    }

    @ViewBuilder private func mark(_ d: EdzesFulDay) -> some View {
        switch d.gym {
        case .done: GRStateMark(.done, size: 20)
        case .planned:
            Image(systemName: "dumbbell.fill").font(.system(size: 15, weight: .semibold))
                .foregroundStyle(d.isToday ? GR.forest : GR.ink2)
        case .missed: GRStateMark(.missed, size: 20)
        case .rest:
            switch d.sport {
            case .done: Image(systemName: "figure.run").font(.system(size: 16, weight: .semibold)).foregroundStyle(GR.forest)
            case .planned: Image(systemName: "figure.run").font(.system(size: 16, weight: .semibold)).foregroundStyle(GR.ocean)
            case .missed: Image(systemName: "figure.run").font(.system(size: 16, weight: .semibold)).foregroundStyle(GR.alert)
            case .rest: Circle().fill(GR.track).frame(width: 7, height: 7)
            }
        }
    }

    /// A gym day's sport, as the small dot under its glyph (a sport-only day wears the runner itself).
    private func dot(_ d: EdzesFulDay) -> Color {
        guard d.gym != .rest else { return .clear }
        switch d.sport {
        case .done: return GR.ocean
        case .planned: return GR.ocean.opacity(0.45)
        case .missed: return GR.alert.opacity(0.8)
        case .rest: return .clear
        }
    }
}

// MARK: - Today

/// Today, frameless: the name big, the engraving bleeding off the edge, the facts on one line, the acts under them.
private struct EdzesGrToday: View {
    let today: EdzesFulToday
    let ageText: String?
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    private var art: String {
        switch today.kind {
        case .rest: "fern"
        case .sport: "shoe"
        default: "dumbbell"
        }
    }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text(today.label.uppercased()).font(.grEyebrow).tracking(1.6).foregroundStyle(GR.forest)
                if today.progress != nil {
                    Text("FUT").font(.caption2.weight(.heavy)).tracking(1).foregroundStyle(GR.onGo)
                        .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(GR.go))
                }
                if let b = today.badge { Text(b).font(.footnote).foregroundStyle(GR.ink2) }
            }
            .accessibilityElement(children: .combine)
            VStack(alignment: .leading, spacing: 6) {
                Text(today.title).font(.grTitle(40, relativeTo: .largeTitle)).foregroundStyle(GR.ink)
                    .lineLimit(3).minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.trailing, big ? 0 : 96)
                    .accessibilityAddTraits(.isHeader)
                if let f = today.focus ?? today.line {
                    Text(f).font(.subheadline).foregroundStyle(GR.ink2)
                        .fixedSize(horizontal: false, vertical: true).padding(.trailing, big ? 0 : 120)
                }
            }
            .frame(minHeight: big ? nil : 118, alignment: .bottomLeading)
            if !today.facts.isEmpty { facts }
            if let p = today.progress { progress(p) }
            buttons
            links
            if let ageText { Text(ageText).font(.footnote).foregroundStyle(GR.ink2) }
        }
        .padding(.top, 34)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) {
            if !big {
                ZStack(alignment: .topTrailing) {
                    GRContours(lines: 6, seed: 4.1, amplitude: 14).frame(height: 150)
                        .padding(.horizontal, -GR.margin).offset(y: 6)
                    GRArt("flow-evening", alignment: .topTrailing).frame(width: 250, height: 260).opacity(0.55).offset(x: 60, y: -30)
                    GRArt(art, alignment: .topTrailing).frame(width: 244, height: 226).offset(x: 56, y: -4)
                }
            }
        }
    }

    private var facts: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { factItems(rules: true) }
            VStack(alignment: .leading, spacing: 6) { factItems(rules: false) }
        }
    }

    @ViewBuilder private func factItems(rules: Bool) -> some View {
        ForEach(Array(today.facts.enumerated()), id: \.element.id) { i, f in
            if rules && i > 0 { Rectangle().fill(GR.ink3.opacity(0.6)).frame(width: 1, height: 18) }
            HStack(spacing: 7) {
                Image(systemName: f.icon).font(.subheadline).foregroundStyle(GR.ink)
                // a bare number carries its word („5 gyakorlat"); a time or „68 perc" speaks for itself
                Text(Int(f.value) != nil ? "\(f.value) \(f.label)" : f.value)
                    .font(ATType.display(17, .medium, relativeTo: .body)).foregroundStyle(GR.ink).monospacedDigit()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(f.label): \(f.value)")
        }
    }

    private func progress(_ p: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(GR.track)
                    Capsule().fill(GR.forest).frame(width: g.size.width * min(max(p, 0), 1))
                }
            }
            .frame(height: 6)
            Text("\(Int((p * 100).rounded())) % megvan").font(.footnote.weight(.medium)).foregroundStyle(GR.ink2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Int((p * 100).rounded())) százalék megvan")
    }

    @ViewBuilder private var buttons: some View {
        let other = today.canPickOtherDay && today.primary != .none
        if today.primary != .none || (today.movement && today.primary == .none) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { primary; if other { otherDay } }
                VStack(alignment: .leading, spacing: 10) { primary; if other { otherDay } }
            }
            .padding(.top, 4)
        }
    }

    @ViewBuilder private var primary: some View {
        switch today.primary {
        case .start:
            Button(action: actions.start) { GRCapsuleLabel("Indítás", kind: .go, size: .large, icon: "play.fill", wide: true) }
                .buttonStyle(GRPress())
        case .resume:
            Button(action: actions.start) { GRCapsuleLabel("Folytatom", kind: .go, size: .large, icon: "play.fill", wide: true) }
                .buttonStyle(GRPress())
        case .result:
            Button(action: actions.result) {
                GRCapsuleLabel("Megnézem a mai eredményt", kind: .outline, size: .large, arrow: "arrow.right", wide: true)
            }
            .buttonStyle(GRPress())
        case .none:
            if today.movement {
                Button(action: actions.movement) { GRCapsuleLabel("Aznapi mozgás", kind: .outline, size: .large, arrow: "arrow.right", wide: true) }
                    .buttonStyle(GRPress())
            }
        }
    }

    private var otherDay: some View {
        Button(action: actions.otherDay) { GRCapsuleLabel("Másik nap", kind: .outline, size: .large) }
            .buttonStyle(GRPress())
    }

    @ViewBuilder private var links: some View {
        VStack(alignment: .leading, spacing: 0) {
            if today.movement && today.primary != .none { link("Aznapi mozgás", action: actions.movement) }
            if today.canPickOtherDay && today.primary == .none { link("Másik napot csinálok ma", action: actions.otherDay) }
            if today.canTakeToday { link("Mégis a mai napot csinálom", action: actions.takeToday) }
        }
    }

    private func link(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(text).font(.subheadline.weight(.medium)).foregroundStyle(GR.forest)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(GR.forest)
            }
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(GRPress())
    }
}

// MARK: - Mezociklus

/// The running block: its name (opens it), where it stands, and the weeks as segments — a heavier week stands taller,
/// a lighter week wears a dashed edge.
private struct EdzesGrMezo: View {
    let mezo: EdzesFulMezo
    let onOpen: () -> Void

    var body: some View {
        let phase = mezo.phases.indices.contains(mezo.week - 1) ? mezo.phases[mezo.week - 1] : nil
        let rest = Set(mezo.phases.enumerated().filter { $0.element == "Pihenőhét" }.map { $0.offset + 1 })
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(mezo.title).font(.grTitle(27, relativeTo: .title)).foregroundStyle(GR.ink)
                        .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    GRRowChevron()
                }
                let sub = [mezo.split, mezo.dateText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
                if !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(GR.ink2) }
                HStack(alignment: .firstTextBaseline) {
                    (Text("\(mezo.week). hét").font(ATType.display(17, .bold, relativeTo: .body)).foregroundStyle(GR.ink)
                     + Text(" / \(mezo.weeks)").font(ATType.display(17, .regular, relativeTo: .body)).foregroundStyle(GR.ink2))
                    Spacer(minLength: 8)
                    Text(phase ?? "Heti előrehaladás").font(.subheadline).foregroundStyle(GR.ink2)
                }
                .padding(.top, 4)
                GRSegmentBar(count: mezo.weeks, current: mezo.week, levels: mezo.loads, rest: rest)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(GRPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mezociklus: \(mezo.title), \(mezo.week). hét a \(mezo.weeks)-ből. \(phase ?? "")")
        .accessibilityHint("Megnyitja a mezociklus részleteit")
        .accessibilityAddTraits(.isButton)
    }
}

/// No running block: the way to build one (the Rutin) or start one.
private struct EdzesGrBuild: View {
    let onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása")
                .font(.grTitle(24, relativeTo: .title2)).foregroundStyle(GR.ink).fixedSize(horizontal: false, vertical: true)
            Text(RutinFeature.enabled ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
                 : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül.")
                .font(.body).foregroundStyle(GR.ink2).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            Button(action: onOpen) {
                GRCapsuleLabel(RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", kind: .go, icon: "plus")
            }
            .buttonStyle(GRPress())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Szabad edzés

/// „Egyedi edzés" and „Egyedi sport": two cards with their engravings; each card is one button.
private struct EdzesGrFree: View {
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
            card("Egyedi edzés", "Egy saját edzésed, a blokkon kívül.", "Választok", "kettlebell", actions.customWorkout)
            card("Egyedi sport", "Futás, röplabda, bármi, amit mozogtál.", "Rögzítem", "shoe", actions.customSport)
        }
    }

    private func card(_ title: String, _ line: String, _ cta: String, _ art: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Color.clear.frame(height: typeSize.isAccessibilitySize ? 0 : 84)
                Text(title).font(.grTitle(21, relativeTo: .title3)).foregroundStyle(GR.ink)
                    .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                Text(line).font(.footnote).foregroundStyle(GR.ink2)
                    .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                GRCapsuleLabel(cta, kind: .outline, size: .small, arrow: "chevron.right", wide: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? nil : 244, alignment: .topLeading)
            .background(alignment: .topTrailing) {
                if !typeSize.isAccessibilitySize {
                    GRArt(art, alignment: .topTrailing).frame(width: 118, height: 100).padding(.top, 8).padding(.trailing, 6)
                }
            }
            .grCard(radius: 20)
        }
        .buttonStyle(GRPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityHint(line)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - A heted

/// Cardio load, muscle load and the week's sport as cards in a carousel: half-circle instruments with their own band.
private struct EdzesGrWeek: View {
    let loads: [EdzesFulLoad]
    let sport: EdzesFulSport
    let actions: EdzesFulActions

    private enum Slide: Identifiable {
        case load(EdzesFulLoad), sport
        var id: String { if case .load(let l) = self { return l.id }; return "sport" }
    }

    var body: some View {
        VKSceneCarousel(items: loads.map(Slide.load) + [.sport], widthFraction: 0.6, height: 236, inset: GR.margin) { s in
            switch s {
            case .load(let l): loadCard(l)
            case .sport: sportCard
            }
        }
    }

    private func status(_ l: EdzesFulLoad) -> (String, Color) {
        switch l.status {
        case .calibrating: ("Tanulom", GR.ink2)
        case .low: ("Alacsony", GR.ink2)
        case .optimal: ("Optimális", GR.forest)
        case .high: ("Magas", GR.alert)
        }
    }

    private func loadCard(_ l: EdzesFulLoad) -> some View {
        let (word, color) = status(l)
        let top = Double(max(1, l.top))
        let cardio = l.title.lowercased().contains("kard")
        return VStack(spacing: 8) {
            Text(l.title + " terhelés").font(ATType.display(17, .demi, relativeTo: .headline)).foregroundStyle(GR.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            GRHalfGauge(value: Double(l.value) / top,
                        band: l.status == .calibrating ? nil : (Double(l.low) / top)...(Double(max(l.high, l.low)) / top),
                        figure: "\(l.value)", tone: cardio ? .ocean : .forest, width: 146)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            Text(word).font(.subheadline.weight(.semibold)).foregroundStyle(color)
            Text(l.status == .calibrating ? "Még tanulom, kell néhány hét adat" : "Optimális sáv: \(l.low)–\(l.high)")
                .font(.footnote).foregroundStyle(GR.ink2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .grCard(radius: 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.accessibility)
    }

    private var sportCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sport a héten").font(ATType.display(17, .demi, relativeTo: .headline)).foregroundStyle(GR.ink)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(sport.done)").font(.grFigure(34)).foregroundStyle(GR.ink).monospacedDigit()
                Text(sport.planned > 0 ? "/ \(sport.planned) alkalom" : "alkalom").font(.subheadline).foregroundStyle(GR.ink2)
            }
            .accessibilityElement(children: .combine)
            ForEach(sport.rows.prefix(3)) { r in
                HStack(spacing: 7) {
                    GRStateMark(r.done ? .done : .open, size: 15)
                    Text(r.name).font(.footnote.weight(.semibold)).foregroundStyle(GR.ink).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(r.when).font(.caption).foregroundStyle(GR.ink2).lineLimit(1).minimumScaleFactor(0.8)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(r.name), \(r.when), \(r.done ? "megvolt" : "tervezett")")
            }
            if sport.rows.isEmpty {
                Text("Ezen a héten nincs tervezett sport.").font(.footnote).foregroundStyle(GR.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { sportButtons }
                VStack(alignment: .leading, spacing: 8) { sportButtons }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .topTrailing) { GRArt("shoe", alignment: .topTrailing).frame(width: 84, height: 60).opacity(0.9).padding(.top, 34).padding(.trailing, 4) }
        .grCard(radius: 20)
    }

    @ViewBuilder private var sportButtons: some View {
        Button(action: actions.openSport) { GRCapsuleLabel("Részletek", kind: .outline, size: .small) }.buttonStyle(GRPress())
        Button(action: actions.logSport) { GRCapsuleLabel("Rögzítés", kind: .go, size: .small) }.buttonStyle(GRPress())
    }
}

// MARK: - Izmok terhelése

/// This week's load per muscle group: the engraved figure (front and back, by the body-figure choice) washed with the
/// real load — blue for the gym, green for sport — and the readable table under it. With the neutral choice there is
/// no figure; the table and its legend always stay.
private struct EdzesGrMuscles: View {
    let muscles: [EdzesFulMuscle]
    @AppStorage(GRBodyChoice.storageKey) private var choiceRaw = GRBodyChoice.auto.rawValue
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var variant: GRBodyVariant { GRBodyReader.variant(raw: choiceRaw, profile: testadatok?.profile) }

    /// The map's group for a row, from its body-map tokens.
    static func key(_ m: EdzesFulMuscle) -> String? {
        guard let t = m.tokens.first else { return nil }
        if t.hasPrefix("chest") { return "chest" }
        if t.hasPrefix("back") { return "back" }
        if t.hasPrefix("shoulder") { return "shoulder" }
        if t.hasPrefix("biceps") { return "biceps" }
        if t.hasPrefix("triceps") { return "triceps" }
        if t.hasPrefix("quad") { return "thigh" }
        if t.hasPrefix("glute") { return "glute" }
        if t.hasPrefix("core") { return "core" }
        return nil
    }

    private var loads: [GRMuscleLoad] {
        muscles.compactMap { m in
            Self.key(m).map { GRMuscleLoad(group: $0, level: m.level, sportShare: Double(m.sportShare) / Double(max(1, m.gymShare + m.sportShare))) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 14) { legend; Spacer(minLength: 6); GRBodyChoiceMenu() }
                VStack(alignment: .leading, spacing: 6) { legend; GRBodyChoiceMenu() }
            }
            if muscles.isEmpty {
                Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
                    .font(.body).foregroundStyle(GR.ink2).fixedSize(horizontal: false, vertical: true)
            } else {
                if let front = GRMusclePlate.of(back: false, variant: variant), let back = GRMusclePlate.of(back: true, variant: variant) {
                    HStack(alignment: .bottom, spacing: 18) {
                        GRMuscleFigure(plate: front, loads: loads)
                        GRMuscleFigure(plate: back, loads: loads)
                    }
                    .frame(height: 310)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                }
                table
            }
        }
    }

    private var legend: some View {
        // side by side where both fit; one under the other at the largest text sizes
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) { swatch("Edzőterem", GR.ocean); swatch("Sport", GR.forest) }
            VStack(alignment: .leading, spacing: 6) { swatch("Edzőterem", GR.ocean); swatch("Sport", GR.forest) }
        }
    }

    private func swatch(_ text: String, _ color: Color) -> some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(color).frame(width: 14, height: 14)
            Text(text).font(.footnote).foregroundStyle(GR.ink).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    private var table: some View {
        let big = typeSize.isAccessibilitySize
        return VStack(spacing: 0) {
            if !big {
                HStack(spacing: 10) {
                    Text("Izomcsoport").frame(width: 92, alignment: .leading)
                    Text("Terhelés").frame(width: 62, alignment: .trailing)
                    Spacer(minLength: 0)
                    Text("Megoszlás").frame(width: 92, alignment: .trailing)
                }
                .font(.caption).foregroundStyle(GR.ink2)
                .padding(.bottom, 8)
                .accessibilityHidden(true)
                GRRule()
            }
            ForEach(muscles) { m in
                row(m, big: big)
                GRRule()
            }
        }
    }

    private func row(_ m: EdzesFulMuscle, big: Bool) -> some View {
        let total = m.gymShare + m.sportShare
        let pct = "\(Int((min(m.level, 1) * 100).rounded()))%"
        let split = total == 0 ? "–" : "\(m.gymShare)% / \(m.sportShare)%"
        let bar = GRSplitBar(total: m.level, first: total == 0 ? 0 : Double(m.gymShare) / Double(total), height: 11)
        return Group {
            if big {
                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text(m.name).font(.headline).foregroundStyle(GR.ink); Spacer(); Text(pct).font(.headline).foregroundStyle(GR.ink) }
                    bar
                    Text(split).font(.subheadline).foregroundStyle(GR.ink2)
                }
            } else {
                HStack(spacing: 10) {
                    Text(m.name).font(ATType.display(16, .demi, relativeTo: .subheadline)).foregroundStyle(GR.ink)
                        .lineLimit(1).minimumScaleFactor(0.8).frame(width: 92, alignment: .leading)
                    Text(pct).font(ATType.display(16, .bold, relativeTo: .subheadline)).foregroundStyle(GR.ink).monospacedDigit()
                        .frame(width: 62, alignment: .trailing)
                    bar
                    Text(split).font(.footnote).foregroundStyle(GR.ink2).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.8).frame(width: 92, alignment: .trailing)
                }
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility + (total == 0 ? "" : ", ebből edzőterem \(m.gymShare), sport \(m.sportShare) százalék"))
    }
}
