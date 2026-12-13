import SwiftUI
import BoopDesign

/// The sport layer's own hue on the Edzés tab (the gym is Terhelés orange): a calm blue, our own value.
enum EdzesFulHue {
    static let gym = VKHue.terheles
    static let sport = VKHue(strong: Color(red: 0.30, green: 0.55, blue: 0.97), light: Color(red: 0.62, green: 0.78, blue: 1.0))
}

/// **Edzés** on ATLAS Rosé (`mezo-r36n9.429`), bold pass: the shared header with the week, today's workout as a photo
/// card with the white „Indítás" pill, then Mezociklus (coins) · Szabad edzések (jewel tiles) · Heti terhelés (pearl
/// gauge coins) · Sport (capsule rows) · Izmok terhelése (little tiles) on the glass. The page is pure: it draws `EdzesFulModel` and calls `EdzesFulActions`; every deep screen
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
                RZOrnament()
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

/// The block as one pane: its name in serif, „3. hét / 8", and the weeks as a row of small coins — done copper,
/// current cocoa, future pearl (a rest week is ringed with a dashed line). One button that opens the block.
private struct EdzesFulMezoCard: View {
    let mezo: EdzesFulMezo
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(mezo.title).font(RZType.hero).foregroundStyle(RZ.ink).fixedSize(horizontal: false, vertical: true)
                        let line = [mezo.split, mezo.dateText].compactMap { $0 }.joined(separator: " · ")
                        if !line.isEmpty { Text(line).font(.footnote).foregroundStyle(RZ.ink2) }
                    }
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(mezo.week). hét / \(mezo.weeks)").font(RZType.number(22, relativeTo: .title2)).monospacedDigit()
                            .foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.7)
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                            .frame(width: 30, height: 30).background(RZ.well, in: Circle()).accessibilityHidden(true)
                    }
                }
                EdzesFulWeekCoins(mezo: mezo)
                if let phase = mezo.phases[safe: mezo.week - 1], !phase.isEmpty {
                    Text(phase).rzLabel(RZ.copperText).frame(maxWidth: .infinity, alignment: .center)
                }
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

private struct EdzesFulWeekCoins: View {
    let mezo: EdzesFulMezo

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(mezo.weeks, mezo.loads.count), id: \.self) { i in
                coin(n: i + 1, isDeload: mezo.phases[safe: i] == "Pihenőhét")
                    .frame(maxWidth: 36)
                    .frame(maxWidth: .infinity)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    @ViewBuilder private func coin(n: Int, isDeload: Bool) -> some View {
        let current = n == mezo.week, done = n < mezo.week
        ZStack {
            if current {
                Circle().fill(RZ.cocoa).overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.8))
                    .shadow(color: RZ.glassShadow, radius: 5, x: 0, y: 3)
            } else if done {
                Circle().fill(RZ.metal).overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.8))
            } else {
                Circle().fill(RZ.well).overlay(Circle().strokeBorder(RZ.glassRim, lineWidth: 1))
            }
            if isDeload && !done && !current {
                Circle().strokeBorder(RZ.ink3.opacity(0.7), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3])).padding(2)
            }
            Text("\(n)").font(RZType.number(13, relativeTo: .caption)).monospacedDigit()
                .foregroundStyle(current || done ? RZ.onMetal : RZ.ink3).minimumScaleFactor(0.6).lineLimit(1)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// No running mezociklus: the pane that opens the one page where he builds a new one or starts one he has. When
/// today has no card the build card is the page's hero (a photo card); its button is the copper one only if the
/// hero has none.
private struct EdzesFulBuildCard: View {
    let asHero: Bool
    let primary: Bool
    let onOpen: () -> Void

    private var title: String { RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása" }
    private var line: String {
        RutinFeature.enabled ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
            : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül."
    }
    private var button: String { RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás" }

    var body: some View {
        if asHero {
            RZPhotoCard(photo: .edzes, eyebrow: "Mezociklus", title: title, detail: line, button: button,
                        buttonSymbol: "plus", action: onOpen)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    RZMedal("calendar.badge.plus", size: 44, style: .cocoa)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("MEZOCIKLUS").rzLabel(RZTone.edzes.accent)
                        Text(title).font(RZType.title).foregroundStyle(RZ.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(line).font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
                RZPillButton(button, symbol: "plus", style: primary ? .primary : .secondary, action: onOpen)
            }
            .rzPane()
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

/// Under the mezociklus: „Egyedi edzés" and „Egyedi sport" as two jewel tiles (a copper stone and a teal one); they
/// stack at accessibility sizes. Each tile is one button.
struct EdzesFulFreeCards: View {
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: RZ.Space.m) {
            RZSectionHead("Szabad edzések", eyebrow: "Szabadon")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 2),
                      spacing: 12) {
                RZJewelTile("dumbbell.fill", title: "Egyedi edzés", detail: "Saját, blokkon kívül", stone: .copper,
                            height: 124, action: actions.customWorkout)
                    .accessibilityHint("Egy saját edzésed, a blokkon kívül. Választok.")
                RZJewelTile("figure.run", title: "Egyedi sport", detail: "Bármi, amit mozogtál", stone: .teal,
                            height: 124, action: actions.customSport)
                    .accessibilityHint("Futás, röplabda, bármi, amit mozogtál. Rögzítem.")
            }
        }
    }
}

// MARK: - Muscle groups

/// This week's load per muscle group: a little tile each — the vector body (cropped to the group) on a pearl coin,
/// the group's name in serif, the percent as a serif number and the gym / sport split as a bead bar. Two columns,
/// one at accessibility sizes.
private struct EdzesFulMuscles: View {
    let muscles: [EdzesFulMuscle]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: RZ.Space.m) {
            RZSectionHead("Izmok terhelése", eyebrow: "Test") {
                HStack(spacing: 10) {
                    dot("terem", EdzesFulHue.gym.strong)
                    dot("sport", EdzesFulHue.sport.strong)
                }
                .accessibilityElement(children: .combine)
            }
            if muscles.isEmpty {
                Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
                    .font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
                    .rzPane()
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12),
                                         count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                    ForEach(muscles) { tile($0) }
                }
            }
        }
    }

    private func dot(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 4) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption).foregroundStyle(RZ.ink3) }
    }

    private func tile(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        return VStack(spacing: 8) {
            VKMuscleMark(muscles: m.tokens, level: 1, first: EdzesFulHue.gym.strong, second: EdzesFulHue.sport.strong,
                         firstShare: Double(m.gymShare) / Double(total), crop: true)
                .frame(width: 44, height: 44)
                .padding(8)
                .background(Circle().fill(RZ.well))
                .overlay(Circle().strokeBorder(RZ.glassRim, lineWidth: 1.2))
            Text(m.name).font(RZType.rowTitle).foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.75)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(Int((min(m.level, 1) * 100).rounded()))").font(RZType.number(28, relativeTo: .title2))
                    .monospacedDigit().foregroundStyle(RZ.ink)
                Text("% terhelés").rzLabel(RZ.copperText)
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            EdzesFulSegmentBar(used: m.level, gymPart: Double(m.gymShare) / Double(total))
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background { RZPaneShape(radius: RZ.Radius.tile, lift: .raised) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }
}

/// Ten beads: the used-up part lit — gym orange first, then sport blue, adding up — the rested part dim.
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
                    .frame(height: 7)
            }
        }
        .frame(maxWidth: 130)
    }
}
