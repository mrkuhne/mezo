import SwiftUI
import BoopDesign

/// The sport layer's own hue on the Edzés tab (the gym is Terhelés orange): a calm blue, our own value.
enum EdzesFulHue {
    static let gym = VKHue.terheles
    static let sport = VKHue(strong: Color(red: 0.30, green: 0.55, blue: 0.97), light: Color(red: 0.62, green: 0.78, blue: 1.0))
}

/// **Edzés** — the new tab (spec §5.6, §11, owner round 2, `mezo-r36n9.288.6`): the lit top (calendar button, the week
/// strip, the day's Terhelés ring, „Heti terv készítése"), today's workout with one big Indítás, „Egyedi edzés" and
/// „Egyedi sport", the mezociklus (or the card that builds / starts one), this week's load per muscle group, and the
/// sport. Every deep screen it opens is the Edzés room's own, unchanged.
struct EdzesFulView: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: VK.gap) {
                EdzesFulHero(model: model, actions: actions)
                VStack(spacing: VK.gap) {
                    // With no mezociklus and nothing today the build card says it all — no second „nincs edzés" card.
                    if model.mezo != nil || model.today.kind != .none {
                        EdzesFulTodayCard(today: model.today, ageText: model.ageText, actions: actions)
                    }
                    EdzesFulCustomTiles(onWorkout: actions.customWorkout, onSport: actions.customSport)
                    if let mezo = model.mezo {
                        EdzesFulMezoCard(mezo: mezo, onOpen: actions.openMezo)
                    } else {
                        EdzesFulBuildCard(onOpen: actions.buildOrStart)
                    }
                    EdzesFulMuscles(muscles: model.muscles).id("muscles")
                    EdzesFulSportCard(sport: model.sport, onOpen: actions.openSport, onLog: actions.logSport).id("bottom")
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 170)   // room for the Boop bar and the tab bar
        }
        .scrollIndicators(.hidden)
        #if DEBUG
        // Simulator review: `-edzesFulScroll muscles|bottom`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "edzesFulScroll") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            proxy.scrollTo(to, anchor: to == "bottom" ? .bottom : .top)
        }
        #endif
        }
        .background(VK.ground.ignoresSafeArea())
    }
}

// MARK: - Hero: calendar, the week strip, the day's load, Heti terv

private struct EdzesFulHero: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center, spacing: 12) {
                VKCalendarButton(action: actions.calendar)
                VStack(alignment: .leading, spacing: 0) {
                    Text(model.dayTitle).font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(model.dateLine).font(.subheadline).foregroundStyle(VK.ink2)
                }
                Spacer()
                Button(action: actions.openSettings) {
                    Image(systemName: "slider.horizontal.3").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Mi van a termemben")
            }
            .padding(.top, 6)
            EdzesFulWeekStrip(days: model.week, onPick: actions.pickDay)
            EdzesFulLoadRow(load: model.load, onOpen: actions.openScore)
            Button(action: actions.weekPlan) {
                HStack(spacing: 10) {
                    Image(systemName: "calendar.badge.plus").font(.headline)
                    Text("Heti terv készítése").font(.headline)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink3)
                }
                .foregroundStyle(VK.ink)
                .padding(.horizontal, 18)
                .frame(minHeight: 54)
                .glassEffect(.regular.interactive(), in: .capsule)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
        .background { VKHeroPanel(tone: .terheles) }
    }
}

private struct EdzesFulWeekStrip: View {
    let days: [EdzesFulDay]
    let onPick: (String) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(days) { day in
                Button { onPick(day.date) } label: {
                    VStack(spacing: 8) {
                        Text(day.letter).font(.caption.weight(.semibold))
                            .foregroundStyle(day.isSelected ? VK.ink : VK.ink3)
                        Text(day.number).font(.subheadline.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(day.isSelected ? VK.ink : VK.ink2)
                        EdzesFulDayMark(day: day)
                        Circle().fill(sportDot(day)).frame(width: 6, height: 6)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if day.isSelected {
                            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.12))
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(.white.opacity(0.18), lineWidth: 1))
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if day.isToday && !day.isSelected {
                            Capsule().fill(EdzesFulHue.gym.light).frame(width: 14, height: 3)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.accessibility)
                .accessibilityAddTraits(day.isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func sportDot(_ d: EdzesFulDay) -> Color {
        switch d.sport {
        case .done: EdzesFulHue.sport.strong
        case .planned: EdzesFulHue.sport.strong.opacity(0.45)
        case .missed: VK.worse.opacity(0.7)
        case .rest: .clear
        }
    }
}

/// The day's gym mark: done = a lit disc with a tick, planned = a ring, missed = a dashed red ring, rest = a quiet dot.
private struct EdzesFulDayMark: View {
    let day: EdzesFulDay
    private let size: CGFloat = 30
    private var hue: VKHue { EdzesFulHue.gym }

    var body: some View {
        ZStack {
            switch day.gym {
            case .done:
                Circle().fill(LinearGradient(colors: [hue.light, hue.strong], startPoint: .top, endPoint: .bottom))
                    .shadow(color: hue.strong.opacity(0.7), radius: 8)
                Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.black.opacity(0.75))
            case .planned:
                Circle().strokeBorder(hue.strong.opacity(day.isToday ? 1 : 0.7), lineWidth: 2.5)
                if day.isToday { Circle().fill(hue.strong.opacity(0.18)).padding(4) }
            case .missed:
                Circle().strokeBorder(VK.worse.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
            case .rest:
                Circle().fill(VK.track).frame(width: 8, height: 8)
            }
        }
        .frame(width: size, height: size)
    }
}

/// The day's Terhelés ring with its target band, and what it means today; opens the Terhelés page.
private struct EdzesFulLoadRow: View {
    let load: EdzesFulLoadRing
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 18) {
                ZStack {
                    VKRing(spec: VKRingSpec(value: load.percent.map { min(Double($0) / 100, 1) }, hue: .terheles,
                                            band: load.band.map(vkBandTrim), over: (load.percent ?? 0) > 100),
                           size: 96, stroke: 10)
                    VKRingCenter(percent: load.percent, learning: nil, size: 96)
                }
                .padding(8)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Mai terhelés").font(.headline).foregroundStyle(VK.ink)
                    Text(load.target).font(.subheadline.weight(.semibold)).foregroundStyle(EdzesFulHue.gym.light)
                    Text(load.line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mai terhelés: \(load.percent.map { "\($0) százalék" } ?? "nincs adat"). \(load.target). \(load.line)")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Today

private struct EdzesFulTodayCard: View {
    let today: EdzesFulToday
    let ageText: String?
    let actions: EdzesFulActions

    var body: some View {
        VKCard(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 16) {
                    EdzesFulGlyphOrb(icon: icon, hue: EdzesFulHue.gym)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(today.label.uppercased()).font(.caption.weight(.bold)).tracking(1.2)
                                .foregroundStyle(EdzesFulHue.gym.light)
                            if today.progress != nil {
                                Text("FUT").font(.caption2.weight(.heavy)).tracking(1)
                                    .foregroundStyle(.black.opacity(0.8))
                                    .padding(.horizontal, 7).padding(.vertical, 2)
                                    .background(Capsule().fill(EdzesFulHue.gym.light))
                            }
                            Spacer(minLength: 0)
                            if let ageText { Text(ageText).font(.footnote).foregroundStyle(VK.ink3) }
                        }
                        Text(today.title).font(.title.weight(.bold)).foregroundStyle(VK.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if let line = today.line {
                            Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                if let p = today.progress { progress(p) }
                primary
                if today.canTakeToday { link("Mégis a mai napot csinálom", action: actions.takeToday) }
                if today.canPickOtherDay { link("Másik napot csinálok ma", action: actions.otherDay) }
            }
        }
        .overlay(alignment: .topTrailing) {
            Circle().fill(EdzesFulHue.gym.strong.opacity(0.30)).frame(width: 120, height: 120).blur(radius: 50)
                .allowsHitTesting(false)
        }
    }

    private var icon: String {
        switch today.kind {
        case .rest: "moon.zzz.fill"
        case .sport: "figure.volleyball"
        case .done, .past: "checkmark"
        default: "dumbbell.fill"
        }
    }

    private func progress(_ p: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            VKTickBar(fraction: p, hue: EdzesFulHue.gym.strong, count: 36)
            Text("\(Int((p * 100).rounded()))% megvan").font(.footnote).foregroundStyle(VK.ink3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Int((p * 100).rounded())) százalék megvan")
    }

    @ViewBuilder private var primary: some View {
        switch today.primary {
        case .start: EdzesFulBigButton(title: "Indítás", icon: "play.fill", action: actions.start)
        case .resume: EdzesFulBigButton(title: "Folytatom", icon: "play.fill", action: actions.start)
        case .result: EdzesFulBigButton(title: "Megnézem a mai eredményt", icon: "medal.fill", filled: false, action: actions.result)
        case .none: EmptyView()
        }
    }

    private func link(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A lit disc with a glyph: the card's own little light.
struct EdzesFulGlyphOrb: View {
    let icon: String
    let hue: VKHue
    var size: CGFloat = 56
    var body: some View {
        Image(systemName: icon).font(.system(size: size * 0.4, weight: .semibold)).foregroundStyle(.black.opacity(0.8))
            .frame(width: size, height: size)
            .background(Circle().fill(LinearGradient(colors: [hue.light, hue.strong], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .shadow(color: hue.strong.opacity(0.6), radius: 12)
            .accessibilityHidden(true)
    }
}

/// The one big button: a lit capsule with a soft glow (or a quiet glass one for a secondary act).
struct EdzesFulBigButton: View {
    let title: String
    let icon: String
    var filled = true
    var hue: VKHue = EdzesFulHue.gym
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.headline)
                Text(title).font(.headline)
            }
            .foregroundStyle(filled ? Color.black.opacity(0.85) : VK.ink)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background {
                if filled {
                    Capsule().fill(LinearGradient(colors: [hue.light, hue.strong], startPoint: .top, endPoint: .bottom))
                        .shadow(color: hue.strong.opacity(0.55), radius: 14, y: 4)
                } else {
                    Capsule().fill(.white.opacity(0.1)).overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 1))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// „Egyedi edzés" and „Egyedi sport", side by side.
private struct EdzesFulCustomTiles: View {
    let onWorkout: () -> Void
    let onSport: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: VK.gap)) : AnyLayout(HStackLayout(spacing: VK.gap))
        layout {
            tile("dumbbell.fill", "Egyedi edzés", "Saját edzés, bármikor", EdzesFulHue.gym, onWorkout)
            tile("figure.run", "Egyedi sport", "Röpi, futás, bármi", EdzesFulHue.sport, onSport)
        }
    }

    private func tile(_ icon: String, _ title: String, _ text: String, _ hue: VKHue, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VKCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    EdzesFulGlyphOrb(icon: icon, hue: hue, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.headline).foregroundStyle(VK.ink)
                        Text(text).font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). \(text)")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Mezociklus

private struct EdzesFulMezoCard: View {
    let mezo: EdzesFulMezo
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VKCard {
                VStack(alignment: .leading, spacing: 14) {
                    VKCardHead(icon: "calendar", title: "Mezociklus", trailing: "\(mezo.week). hét / \(mezo.weeks)")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(mezo.title).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                        Text([mezo.split, mezo.dateText].compactMap { $0 }.joined(separator: " · "))
                            .font(.footnote).foregroundStyle(VK.ink3)
                    }
                    EdzesFulWeekBars(mezo: mezo)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mezociklus: \(mezo.title), \(mezo.week). hét a \(mezo.weeks)-ből. \(mezo.phases[safe: mezo.week - 1] ?? "")")
        .accessibilityHint("Megnyitja a mezociklus részleteit")
        .accessibilityAddTraits(.isButton)
    }
}

private struct EdzesFulWeekBars: View {
    let mezo: EdzesFulMezo
    private var hue: VKHue { EdzesFulHue.gym }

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
                        .foregroundStyle(n == mezo.week ? hue.light : VK.ink3)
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
            shape.fill(LinearGradient(colors: [hue.light, hue.strong], startPoint: .top, endPoint: .bottom))
                .shadow(color: hue.strong.opacity(0.7), radius: 8)
        } else if isDeload {
            shape.strokeBorder(.white.opacity(0.28), style: StrokeStyle(lineWidth: 1.4, dash: [3, 3]))
        } else if n < mezo.week {
            shape.fill(hue.strong.opacity(0.42))
        } else {
            shape.fill(VK.track)
        }
    }
}

/// No running mezociklus: the card that opens the one page where he builds a new one or starts one he has.
private struct EdzesFulBuildCard: View {
    let onOpen: () -> Void

    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 16) {
                    EdzesFulGlyphOrb(icon: "calendar.badge.plus", hue: EdzesFulHue.gym)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("MEZOCIKLUS").font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(EdzesFulHue.gym.light)
                        Text("Mezociklus építése / indítása").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text("Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül.")
                    .font(.body).foregroundStyle(VK.ink2).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                EdzesFulBigButton(title: "Építés vagy indítás", icon: "plus", action: onOpen)
            }
        }
        .overlay(alignment: .topTrailing) {
            Circle().fill(EdzesFulHue.gym.strong.opacity(0.35)).frame(width: 90, height: 90).blur(radius: 40)
                .allowsHitTesting(false)
        }
    }
}

// MARK: - Muscle groups

/// This week's load per muscle group: a two-column grid of small cards, each with its own ring and the gym / sport
/// split under it.
private struct EdzesFulMuscles: View {
    let muscles: [EdzesFulMuscle]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Izomcsoportok a héten").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                HStack(spacing: 10) {
                    dot("terem", EdzesFulHue.gym.strong)
                    dot("sport", EdzesFulHue.sport.strong)
                }
            }
            .padding(.horizontal, 4).padding(.top, 10)
            if muscles.isEmpty {
                VKCard {
                    Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyit dolgozott.")
                        .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: VK.gap),
                                         count: typeSize.isAccessibilitySize ? 1 : 2), spacing: VK.gap) {
                    ForEach(muscles) { card($0) }
                }
            }
        }
    }

    private func dot(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 4) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption).foregroundStyle(VK.ink3) }
    }

    private func card(_ m: EdzesFulMuscle) -> some View {
        VKCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    ZStack {
                        VKRing(spec: VKRingSpec(value: min(m.level, 1), hue: .terheles, over: m.level > 1), size: 52, stroke: 6)
                        Text("\(Int((m.level * 100).rounded()))").font(.system(size: 15, weight: .semibold, design: .rounded))
                            .monospacedDigit().foregroundStyle(VK.ink)
                    }
                    .padding(5)
                    Text(m.name).font(.headline).foregroundStyle(VK.ink).lineLimit(2).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                split(m)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }

    private func split(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        return GeometryReader { g in
            HStack(spacing: 2) {
                if m.gymShare > 0 {
                    Capsule().fill(EdzesFulHue.gym.strong).frame(width: g.size.width * Double(m.gymShare) / Double(total))
                }
                if m.sportShare > 0 {
                    Capsule().fill(EdzesFulHue.sport.strong)
                }
            }
        }
        .frame(height: 5)
    }
}

// MARK: - Sport

private struct EdzesFulSportCard: View {
    let sport: EdzesFulSport
    let onOpen: () -> Void
    let onLog: () -> Void

    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onOpen) {
                    VKCardHead(icon: "figure.volleyball", title: "Sport",
                               trailing: sport.planned > 0 ? "\(sport.done)/\(sport.planned) a héten" : nil)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Sport megnyitása")
                if sport.rows.isEmpty {
                    Text("Ezen a héten nincs sportod. Röplabda, futás, bármi — rögzítsd, és beleszámít a terhelésbe.")
                        .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(sport.rows) { row in
                        HStack(spacing: 12) {
                            Image(systemName: row.done ? "checkmark.circle.fill" : "circle.dashed")
                                .font(.title3)
                                .foregroundStyle(row.done ? EdzesFulHue.sport.strong : VK.ink3)
                                .shadow(color: row.done ? EdzesFulHue.sport.strong.opacity(0.6) : .clear, radius: 6)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(row.name).font(.body.weight(.medium)).foregroundStyle(VK.ink)
                                Text([row.when, row.detail].compactMap { $0 }.joined(separator: " · "))
                                    .font(.footnote).foregroundStyle(VK.ink3)
                            }
                            Spacer(minLength: 0)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                EdzesFulBigButton(title: "Sport rögzítése", icon: "plus", filled: false, hue: EdzesFulHue.sport, action: onLog)
            }
        }
    }
}
