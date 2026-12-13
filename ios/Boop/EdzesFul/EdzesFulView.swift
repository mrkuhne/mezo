import SwiftUI
import BoopDesign

/// The sport layer's own hue on the Edzés tab (the gym is Terhelés orange): a calm blue, our own value.
enum EdzesFulHue {
    static let gym = VKHue.terheles
    static let sport = VKHue(strong: Color(red: 0.30, green: 0.55, blue: 0.97), light: Color(red: 0.62, green: 0.78, blue: 1.0))
}

/// **Edzés** on ATLAS Rosé (`mezo-r36n9.429`): the shared header with the week, today's workout as the one hero pane
/// with the one copper primary button, then Mezociklus · Szabad edzések · Heti terhelés · Izmok terhelése as open
/// sections on the ground. The page is pure: it draws `EdzesFulModel` and calls `EdzesFulActions`; every deep screen
/// it opens is the Edzés room's own, unchanged.
struct EdzesFulView: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    @Environment(AtlasDay.self) private var atlasDay: AtlasDay?
    @Environment(\.openAccount) private var openAccount

    private var selectedId: String? { model.week.first(where: \.isSelected)?.date }
    private var todayId: String { model.week.first(where: \.isToday)?.date ?? AtlasWeek.ymd(Date()) }
    private var onToday: Bool { model.week.first(where: \.isSelected)?.isToday ?? true }

    /// No card at all when there is nothing today and no mezociklus: the build card is the hero then.
    private var heroShown: Bool {
        model.today.kind == .loading || model.today.showsPoster || model.mezo != nil || model.today.kind != .none
    }
    private var heroHasPrimary: Bool { heroShown && model.today.kind != .loading && model.today.primary != .none }

    var body: some View {
        ScrollViewReader { proxy in
            RZPage(tone: .edzes, header: headerSpec, week: weekStrip) {
                if heroShown {
                    EdzesPosterScene(today: model.today, ageText: model.ageText, actions: actions).id("top")
                }
                mezoSection
                EdzesFulFreeCards(actions: actions)
                // the gym's kit list left the header (one short line, owner 2026-12-13) for a row of its own
                RZPillRow(symbol: "slider.horizontal.3", title: "Mi van a termemben", detail: "az eszközök, amikből a terv választ",
                          action: actions.openSettings)
                EdzesWeekCarousel(loads: model.loads, sport: model.sport, actions: actions).id("loads")
                EdzesFulMuscles(muscles: model.muscles).id("muscles")
                Color.clear.frame(height: 1).id("bottom")
            }
            #if DEBUG
            // Simulator review: `-edzesFulScroll muscles|bottom`.
            .task {
                guard let to = UserDefaults.standard.string(forKey: "edzesFulScroll") else { return }
                try? await Task.sleep(for: .milliseconds(900))
                proxy.scrollTo(to, anchor: to == "bottom" ? .bottom : .top)
            }
            #endif
        }
        .onChange(of: atlasDay?.picked, initial: true) { _, picked in adopt(picked) }
        .onChange(of: selectedId) { _, now in publish(now) }
    }

    // MARK: - Header and week

    /// The date line carries the day's name („Ma · december 12., szombat"); a name it lacks is put in front.
    private var dateLine: String {
        model.dateLine.hasPrefix(model.dayTitle) ? model.dateLine : "\(model.dayTitle) · \(model.dateLine)"
    }

    private var headerSpec: RZHeaderSpec {
        RZHeaderSpec(title: "Edzés", dateLine: dateLine, isToday: onToday,
                     onCalendar: actions.calendar, onToday: { actions.pickDay(todayId) }, onAccount: openAccount)
    }

    private var weekStrip: RZWeekStrip {
        RZWeekStrip(days: model.week.map(rzDay), accent: RZTone.edzes.accent, onPick: actions.pickDay)
    }

    /// Gym mark → the strip's mark; a sport mark → a second dot beside it (or the mark itself on a day with no gym).
    private func rzDay(_ d: EdzesFulDay) -> RZWeekDay {
        func mapped(_ m: EdzesFulDay.Mark) -> RZWeekDay.Mark {
            switch m {
            case .done: .done
            case .planned: .planned
            case .missed: .missed
            case .rest: .none
            }
        }
        let accent = RZTone.edzes.accent
        var mark = mapped(d.gym)
        var second: Color?
        if d.sport != .rest {
            if d.gym == .rest { mark = mapped(d.sport) } else {
                second = d.sport == .done ? accent : d.sport == .planned ? accent.opacity(0.5) : RZ.alert
            }
        }
        return RZWeekDay(id: d.date, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                         mark: mark, secondDot: second, accessibility: d.accessibility)
    }

    /// Another main page picked a day: follow it. Compared before it is set, so it never loops.
    private func adopt(_ picked: String?) {
        let target = picked ?? todayId
        guard let selectedId, target != selectedId else { return }
        actions.pickDay(target)
    }

    /// This page's day changed: tell the others (nil = today).
    private func publish(_ day: String?) {
        guard let day else { return }
        let value: String? = day == todayId ? nil : day
        if atlasDay?.picked != value { atlasDay?.picked = value }
    }

    // MARK: - Mezociklus

    @ViewBuilder private var mezoSection: some View {
        if let mezo = model.mezo {
            VStack(alignment: .leading, spacing: RZ.Space.m) {
                RZSectionHead("Mezociklus")
                EdzesFulMezoCard(mezo: mezo, onOpen: actions.openMezo)
            }
        } else {
            VStack(alignment: .leading, spacing: RZ.Space.m) {
                if heroShown { RZSectionHead("Mezociklus") }
                EdzesFulBuildCard(asHero: !heroShown, primary: !heroHasPrimary, onOpen: actions.buildOrStart)
            }
        }
    }
}

// MARK: - Mezociklus

private struct EdzesFulMezoCard: View {
    let mezo: EdzesFulMezo
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 12) {
                    RZMedal("chart.bar.fill", size: 40, style: .pearl)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(mezo.title).font(RZType.title).foregroundStyle(RZ.ink).fixedSize(horizontal: false, vertical: true)
                        Text([mezo.split, mezo.dateText].compactMap { $0 }.joined(separator: " · "))
                            .font(.footnote).foregroundStyle(RZ.ink2)
                    }
                    Spacer(minLength: 6)
                    RZTag("\(mezo.week). hét / \(mezo.weeks)")
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                        .frame(width: 30, height: 30).background(RZ.well, in: Circle()).accessibilityHidden(true)
                }
                EdzesFulWeekBars(mezo: mezo)
            }
            .rzPane()
            .contentShape(RoundedRectangle(cornerRadius: RZ.Radius.pane, style: .continuous))
        }
        .buttonStyle(RZPress(scale: 0.99))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mezociklus: \(mezo.title), \(mezo.week). hét a \(mezo.weeks)-ből. \(mezo.phases[safe: mezo.week - 1] ?? "")")
        .accessibilityHint("Megnyitja a mezociklus részleteit")
        .accessibilityAddTraits(.isButton)
    }
}

private struct EdzesFulWeekBars: View {
    let mezo: EdzesFulMezo

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(mezo.loads.enumerated()), id: \.offset) { i, load in
                let n = i + 1
                VStack(spacing: 6) {
                    GeometryReader { g in
                        VStack {
                            Spacer(minLength: 0)
                            bar(n: n, isDeload: mezo.phases[safe: i] == "Pihenőhét")
                                .frame(height: max(10, g.size.height * load))
                        }
                    }
                    Text(n == mezo.week ? (mezo.phases[safe: i] ?? "\(n).") : "\(n).")
                        .font(.caption2.weight(n == mezo.week ? .bold : .medium))
                        .foregroundStyle(n == mezo.week ? RZ.copperText : RZ.ink3)
                        .lineLimit(1).fixedSize()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 86)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    @ViewBuilder private func bar(n: Int, isDeload: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        if n == mezo.week {
            shape.fill(RZ.metal).overlay(shape.strokeBorder(.white.opacity(0.30), lineWidth: 0.8))
        } else if isDeload {
            shape.strokeBorder(RZ.ink3.opacity(0.7), style: StrokeStyle(lineWidth: 1.4, dash: [3, 3]))
        } else if n < mezo.week {
            shape.fill(RZ.copper.opacity(0.42))
        } else {
            shape.fill(RZ.well)
        }
    }
}

/// No running mezociklus: the pane that opens the one page where he builds a new one or starts one he has. When
/// today has no card the build pane is the page's hero; its button is the copper one only if the hero has none.
private struct EdzesFulBuildCard: View {
    let asHero: Bool
    let primary: Bool
    let onOpen: () -> Void

    var body: some View {
        if asHero { content.rzHeroPane() } else { content.rzPane() }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                RZMedal("calendar.badge.plus", size: 40, style: .copper)
                VStack(alignment: .leading, spacing: 4) {
                    Text("MEZOCIKLUS").rzLabel(RZTone.edzes.accent)
                    Text(RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása")
                        .font(asHero ? RZType.hero : RZType.title).foregroundStyle(RZ.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(RutinFeature.enabled ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
                 : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül.")
                .font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
            RZPillButton(RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", symbol: "plus",
                         style: primary ? .primary : .secondary, action: onOpen)
        }
    }
}

/// The card's own little light: a drawn glossy icon, no disc (Kaja-minta canon, `mezo-r36n9.288.17`).
struct EdzesFulGlyphOrb: View {
    let icon: String
    let hue: VKHue
    var size: CGFloat = 56
    var body: some View {
        edzesIcon(icon, hue: hue.strong, size: size * 0.62).frame(width: size, height: size)
    }
}

// MARK: - Szabad edzések

/// Under the mezociklus: „Egyedi edzés" and „Egyedi sport" as two tiles side by side (they stack at accessibility
/// sizes). Each tile is one button.
struct EdzesFulFreeCards: View {
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct Card: Identifiable {
        let id: String, eyebrow: String, title: String, line: String, cta: String, symbol: String, medal: RZMedal.Style
        let action: () -> Void
    }

    private var cards: [Card] {
        [Card(id: "gym", eyebrow: "Szabadon", title: "Egyedi edzés", line: "Egy saját edzésed, a blokkon kívül.",
              cta: "Választok", symbol: "dumbbell.fill", medal: .copper, action: actions.customWorkout),
         Card(id: "sport", eyebrow: "Szabadon", title: "Egyedi sport", line: "Futás, röplabda, bármi, amit mozogtál.",
              cta: "Rögzítem", symbol: "figure.run", medal: .hue(EdzesFulHue.sport.strong), action: actions.customSport)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: RZ.Space.m) {
            RZSectionHead("Szabad edzések")
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: RZ.Space.m))
                                                      : AnyLayout(HStackLayout(alignment: .top, spacing: RZ.Space.m))
            layout {
                ForEach(cards) { tile($0) }
            }
        }
    }

    private func tile(_ c: Card) -> some View {
        Button(action: c.action) {
            VStack(alignment: .leading, spacing: 8) {
                RZMedal(c.symbol, size: 44, style: c.medal)
                Text(c.eyebrow).rzLabel(RZTone.edzes.accent).padding(.top, 4)
                Text(c.title).font(RZType.title).foregroundStyle(RZ.ink).fixedSize(horizontal: false, vertical: true)
                Text(c.line).font(.footnote).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                HStack(spacing: 6) {
                    Text(c.cta).font(.subheadline.weight(.semibold))
                    Image(systemName: "arrow.right").font(.footnote.weight(.bold)).accessibilityHidden(true)
                }
                .foregroundStyle(RZ.copperText)
                .frame(minHeight: 44, alignment: .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .rzPane(padding: 16)
            .contentShape(RoundedRectangle(cornerRadius: RZ.Radius.pane, style: .continuous))
        }
        .buttonStyle(RZPress(scale: 0.98))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(c.title)
        .accessibilityHint(c.line)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Muscle groups

/// This week's load per muscle group: the small vector body figure (cropped to the group) with the group's name,
/// percent and the gym / sport split under it. Two columns, one at accessibility sizes.
private struct EdzesFulMuscles: View {
    let muscles: [EdzesFulMuscle]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: RZ.Space.m) {
            RZSectionHead("Izmok terhelése") {
                HStack(spacing: 10) {
                    dot("terem", EdzesFulHue.gym.strong)
                    dot("sport", EdzesFulHue.sport.strong)
                }
                .accessibilityElement(children: .combine)
            }
            Group {
                if muscles.isEmpty {
                    Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
                        .font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .leading),
                                             count: typeSize.isAccessibilitySize ? 1 : 2), alignment: .leading, spacing: 22) {
                        ForEach(muscles) { row($0) }
                    }
                }
            }
            .rzPane()
        }
    }

    private func dot(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 4) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption).foregroundStyle(RZ.ink3) }
    }

    private func row(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        return HStack(alignment: .center, spacing: 10) {
            VKMuscleMark(muscles: m.tokens, level: 1, first: EdzesFulHue.gym.strong, second: EdzesFulHue.sport.strong,
                         firstShare: Double(m.gymShare) / Double(total), crop: true)
                .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 4) {
                Text(m.name).font(RZType.rowTitle).foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.8)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(Int((min(m.level, 1) * 100).rounded())) %").font(.subheadline.weight(.semibold))
                        .monospacedDigit().foregroundStyle(RZ.ink2)
                    Text("terhelés").font(.subheadline).foregroundStyle(RZ.ink3)
                }
                .lineLimit(1).minimumScaleFactor(0.8)
                EdzesFulSegmentBar(used: m.level, gymPart: Double(m.gymShare) / Double(total))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }
}

/// Ten pills: the used-up part lit — gym orange first, then sport blue, adding up — the rested part dim.
private struct EdzesFulSegmentBar: View {
    let used: Double
    let gymPart: Double
    private let count = 10

    var body: some View {
        let lit = Int((max(0, min(1, used)) * Double(count)).rounded())
        let gym = Int((Double(lit) * gymPart).rounded())
        HStack(spacing: 3) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i < gym ? EdzesFulHue.gym.strong : i < lit ? EdzesFulHue.sport.strong : RZ.ink.opacity(0.10))
                    .frame(height: 8)
            }
        }
        .frame(maxWidth: 140)
    }
}
