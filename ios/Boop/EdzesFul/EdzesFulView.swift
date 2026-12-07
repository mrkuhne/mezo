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
            VStack(spacing: 22) {
                EdzesFulHero(model: model, actions: actions)
                VStack(spacing: 30) {
                    // today and the block
                    VStack(spacing: 18) {
                        // With no mezociklus and nothing today the build card says it all — no second „nincs edzés" card.
                        if model.mezo != nil || model.today.kind != .none {
                            EdzesFulTodayCard(today: model.today, ageText: model.ageText, actions: actions)
                                .edzesTint(EdzesFulHue.gym.strong, at: .topLeading, strength: 0.26)
                        }
                        if let mezo = model.mezo {
                            EdzesFulMezoCard(mezo: mezo, onOpen: actions.openMezo)
                                .edzesTint(EdzesFulHue.gym.light, at: .bottomTrailing, strength: 0.12)
                        } else {
                            EdzesFulBuildCard(onOpen: actions.buildOrStart)
                                .edzesTint(EdzesFulHue.gym.strong, at: .topLeading, strength: 0.2)
                        }
                        EdzesFulPlanButtons(actions: actions)
                    }
                    EdzesFulLoads(loads: model.loads).id("loads")
                    EdzesFulMuscles(muscles: model.muscles).id("muscles")
                        .edzesTint(EdzesFulHue.gym.strong, at: .topLeading, strength: 0.12)
                        .edzesTint(EdzesFulHue.sport.strong, at: .bottomTrailing, strength: 0.16)
                    EdzesFulSportCard(sport: model.sport, onOpen: actions.openSport, onLog: actions.logSport).id("bottom")
                        .edzesTint(EdzesFulHue.sport.strong, at: .topTrailing, strength: 0.24)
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

/// A soft wash of colour under a card's glass, from one corner (owner round 6: „nagyon egyszínű, monoton").
private extension View {
    func edzesTint(_ color: Color, at corner: UnitPoint, strength: Double) -> some View {
        background(
            RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous)
                .fill(RadialGradient(colors: [color.opacity(strength), color.opacity(0)], center: corner,
                                     startRadius: 0, endRadius: 340))
        )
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

// MARK: - Today

private struct EdzesFulTodayCard: View {
    let today: EdzesFulToday
    let ageText: String?
    let actions: EdzesFulActions

    var body: some View {
        VKCard(padding: 20) {
            VStack(alignment: .leading, spacing: 0) {
                // head: the little light, what it is, where it sits
                HStack(spacing: 10) {
                    EdzesFulGlyphOrb(icon: icon, hue: EdzesFulHue.gym, size: 30)
                    Text(today.label.uppercased()).font(.caption.weight(.bold)).tracking(1.2)
                        .foregroundStyle(EdzesFulHue.gym.light)
                    if today.progress != nil {
                        Text("FUT").font(.caption2.weight(.heavy)).tracking(1).foregroundStyle(.black.opacity(0.8))
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill(EdzesFulHue.gym.light))
                    }
                    Spacer(minLength: 8)
                    if let badge = today.badge {
                        Text(badge).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2).lineLimit(1)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Capsule().fill(.white.opacity(0.07)))
                    } else if let ageText {
                        Text(ageText).font(.footnote).foregroundStyle(VK.ink3)
                    }
                }
                // the workout itself
                VStack(alignment: .leading, spacing: 4) {
                    Text(today.title).font(.title.weight(.bold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let focus = today.focus {
                        Text(focus).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    } else if let line = today.line {
                        Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 14)
                // the facts, in tiles
                if !today.facts.isEmpty {
                    facts.padding(.top, 18)
                }
                if let p = today.progress { progress(p).padding(.top, 16) }
                // the acts
                actionsRow.padding(.top, 18)
            }
        }
    }

    private var facts: some View {
        HStack(spacing: 0) {
            ForEach(Array(today.facts.enumerated()), id: \.element.id) { i, f in
                if i > 0 { Rectangle().fill(VK.hairline).frame(width: 1, height: 34) }
                VStack(spacing: 3) {
                    Text(f.value).font(.system(.headline, design: .rounded).weight(.semibold)).monospacedDigit()
                        .foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.8)
                    Text(f.label).font(.caption).foregroundStyle(VK.ink3).lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.05)))
    }

    @ViewBuilder private var actionsRow: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                primary
                if today.canPickOtherDay && today.primary != .none {
                    EdzesFulBigButton(title: "Másik nap", icon: "arrow.left.arrow.right", filled: false, action: actions.otherDay)
                        .frame(maxWidth: 150)
                }
            }
            if today.canPickOtherDay && today.primary == .none { link("Másik napot csinálok ma", action: actions.otherDay) }
            if today.canTakeToday { link("Mégis a mai napot csinálom", action: actions.takeToday) }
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

/// The card's main button (owner round 3: „ne legyen rikító, ne legyen túl nagy"): a tinted capsule in the hue, the
/// label in the light end — or a quiet glass one for a secondary act.
struct EdzesFulBigButton: View {
    let title: String
    let icon: String
    var filled = true
    var hue: VKHue = EdzesFulHue.gym
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.subheadline.weight(.semibold))
                Text(title).font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(filled ? hue.light : VK.ink)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background {
                if filled {
                    Capsule().fill(hue.strong.opacity(0.22))
                        .overlay(Capsule().strokeBorder(hue.light.opacity(0.35), lineWidth: 1))
                } else {
                    Capsule().fill(.white.opacity(0.08)).overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 1))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Under the mezociklus (owner round 3): „Heti terv készítése", then „Egyedi edzés" and „Egyedi sport" — quiet glass
/// buttons with a small coloured glyph.
private struct EdzesFulPlanButtons: View {
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 10) {
            button("calendar.badge.plus", "Heti terv készítése", EdzesFulHue.gym, chevron: true, actions.weekPlan)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                button("dumbbell.fill", "Egyedi edzés", EdzesFulHue.gym, chevron: false, actions.customWorkout)
                button("figure.run", "Egyedi sport", EdzesFulHue.sport, chevron: false, actions.customSport)
            }
        }
    }

    private func button(_ icon: String, _ title: String, _ hue: VKHue, chevron: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.subheadline.weight(.semibold)).foregroundStyle(hue.light)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(hue.strong.opacity(0.2)))
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if chevron {
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background { VKCardBackground(radius: 18) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
        VKCard {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .firstTextBaseline) {
                    VKCardHead(icon: "figure.strengthtraining.traditional", title: "Izmok terhelése", arrow: false)
                    Spacer()
                    HStack(spacing: 10) {
                        dot("terem", EdzesFulHue.gym.strong)
                        dot("sport", EdzesFulHue.sport.strong)
                    }
                }
                if muscles.isEmpty {
                    Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
                        .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .leading),
                                             count: typeSize.isAccessibilitySize ? 1 : 2), alignment: .leading, spacing: 24) {
                        ForEach(muscles) { row($0) }
                    }
                }
            }
        }
    }

    private func dot(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 4) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption).foregroundStyle(VK.ink3) }
    }

    private func row(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        return HStack(alignment: .center, spacing: 10) {
            VKMuscleMark(muscles: m.tokens, level: 1, first: EdzesFulHue.gym.strong, second: EdzesFulHue.sport.strong,
                         firstShare: Double(m.gymShare) / Double(total), crop: true)
                .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 4) {
                Text(m.name).font(.headline).foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.8)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(Int((min(m.level, 1) * 100).rounded())) %").font(.subheadline.weight(.semibold))
                        .monospacedDigit().foregroundStyle(VK.ink2)
                    Text("terhelés").font(.subheadline).foregroundStyle(VK.ink3)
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
                    .fill(i < gym ? EdzesFulHue.gym.strong : i < lit ? EdzesFulHue.sport.strong : Color.white.opacity(0.12))
                    .frame(height: 8)
            }
        }
        .frame(maxWidth: 140)
    }
}

// MARK: - Training load

private struct EdzesFulLoads: View {
    let loads: [EdzesFulLoad]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Terhelés a héten").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                .accessibilityAddTraits(.isHeader).padding(.horizontal, 4).padding(.bottom, 4)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: VK.gap),
                                     count: typeSize.isAccessibilitySize ? 1 : 2), spacing: VK.gap) {
                ForEach(loads) { l in
                    EdzesFulLoadCard(load: l)
                        .edzesTint(l.status == .high ? VK.worse : l.status == .optimal ? EdzesFulHue.gym.strong : .white,
                                   at: .top, strength: l.status == .calibrating || l.status == .low ? 0.05 : 0.2)
                }
            }
        }
    }
}

private struct EdzesFulLoadCard: View {
    let load: EdzesFulLoad

    private var statusText: String {
        switch load.status {
        case .calibrating: "Tanulom"
        case .low: "Alacsony"
        case .optimal: "Optimális"
        case .high: "Magas"
        }
    }
    private var statusColor: Color {
        switch load.status {
        case .calibrating, .low: VK.ink3
        case .optimal: EdzesFulHue.gym.light
        case .high: VK.worse
        }
    }

    var body: some View {
        VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(load.title).font(.headline).foregroundStyle(VK.ink)
                    Spacer()
                    Image(systemName: "arrow.right").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3)
                }
                Text(statusText).font(.title3.weight(.semibold)).foregroundStyle(statusColor)
                    .lineLimit(1).minimumScaleFactor(0.7)
                EdzesFulGauge(load: load).frame(height: 140).padding(.top, 18)
                HStack {
                    Text("0")
                    Spacer()
                    Text(load.status == .calibrating ? "0" : "\(load.top)")
                }
                .font(.caption2).monospacedDigit().foregroundStyle(VK.ink3)
                .padding(.horizontal, 22).padding(.top, -6).padding(.bottom, 12)
                .accessibilityHidden(true)
                HStack(spacing: 5) {
                    Capsule().fill(EdzesFulHue.gym.light).frame(width: 14, height: 4)
                    Text("Optimális:").foregroundStyle(VK.ink3)
                    Text(load.status == .calibrating ? "még nincs" : "\(load.low)–\(load.high)")
                        .foregroundStyle(VK.ink).monospacedDigit()
                }
                .font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(load.status == .calibrating ? "\(load.title) terhelés: még tanulom, kell néhány hét adat" : load.accessibility)
    }
}

/// A 270° dial: a dark track with fine ticks, the optimal band lit along its outer edge, a soft trail up to this
/// week's value and a dot on it; the number in the middle, the scale's ends under the arc.
private struct EdzesFulGauge: View {
    let load: EdzesFulLoad
    private let start = 135.0, sweep = 270.0

    var body: some View {
        let top = Double(max(1, load.top))
        let calibrating = load.status == .calibrating
        let frac = calibrating ? 0 : min(1, Double(load.value) / top)
        Canvas { ctx, size in
            let side = min(size.width, size.height * 1.12)
            let c = CGPoint(x: size.width / 2, y: side / 2 + 4)
            let r = side / 2 - 10
            func arc(_ from: Double, _ to: Double, _ radius: Double) -> Path {
                var p = Path()
                p.addArc(center: c, radius: radius, startAngle: .degrees(start + sweep * from),
                         endAngle: .degrees(start + sweep * to), clockwise: false)
                return p
            }
            ctx.stroke(arc(0, 1, r - 9), with: .color(.white.opacity(0.06)), style: StrokeStyle(lineWidth: 18, lineCap: .round))
            for i in 0...44 {
                let a = Angle.degrees(start + sweep * Double(i) / 44).radians
                let p1 = CGPoint(x: c.x + cos(a) * (r - 22), y: c.y + sin(a) * (r - 22))
                let p2 = CGPoint(x: c.x + cos(a) * (r - 14), y: c.y + sin(a) * (r - 14))
                var t = Path(); t.move(to: p1); t.addLine(to: p2)
                ctx.stroke(t, with: .color(.white.opacity(0.12)), lineWidth: 1.2)
            }
            if !calibrating {
                ctx.stroke(arc(Double(load.low) / top, Double(load.high) / top, r + 2),
                           with: .linearGradient(Gradient(colors: [EdzesFulHue.gym.strong, EdzesFulHue.gym.light]),
                                                 startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: size.width, y: 0)),
                           style: StrokeStyle(lineWidth: 4, lineCap: .round))
                if frac > 0.01 {
                    ctx.stroke(arc(max(0, frac - 0.22), frac, r - 9),
                               with: .color(EdzesFulHue.gym.strong.opacity(0.28)), style: StrokeStyle(lineWidth: 18, lineCap: .round))
                }
            } else {
                ctx.stroke(arc(0.35, 0.65, r + 2), with: .color(.white.opacity(0.18)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
            let a = Angle.degrees(start + sweep * frac).radians
            let d = CGPoint(x: c.x + cos(a) * (r - 9), y: c.y + sin(a) * (r - 9))
            let dot = Path(ellipseIn: CGRect(x: d.x - 9, y: d.y - 9, width: 18, height: 18))
            ctx.fill(dot, with: .color(calibrating ? Color.white.opacity(0.35) : EdzesFulHue.gym.light))
            ctx.stroke(dot, with: .color(VK.ground.opacity(0.9)), lineWidth: 3)
            let inner = Path(ellipseIn: CGRect(x: d.x - 3.5, y: d.y - 3.5, width: 7, height: 7))
            ctx.fill(inner, with: .color(VK.ground))
        }
        .overlay {
            Text("\(calibrating ? 0 : load.value)").font(.system(size: 34, weight: .semibold, design: .rounded))
                .monospacedDigit().foregroundStyle(VK.ink).minimumScaleFactor(0.6)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Sport

private struct EdzesFulSportCard: View {
    let sport: EdzesFulSport
    let onOpen: () -> Void
    let onLog: () -> Void

    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 16) {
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
