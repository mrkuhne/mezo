import SwiftUI
import BoopDesign

/// The sport layer's own hue on the Edzés tab (the gym is Terhelés orange): a calm blue, our own value.
enum EdzesFulHue {
    static let gym = VKHue.terheles
    static let sport = VKHue(strong: Color(red: 0.30, green: 0.55, blue: 0.97), light: Color(red: 0.62, green: 0.78, blue: 1.0))
}

/// **Edzés** — the new tab (spec §5.6, §11, owner round 2, `mezo-r36n9.288.6`): the lit top (calendar button, the week
/// strip, the day's Terhelés ring), today's workout or rest day as a poster, the mezociklus (or the card that builds /
/// starts one), „Egyedi edzés" and „Egyedi sport" as two drawn cards, this week's load per muscle group, and the
/// sport. Every deep screen it opens is the Edzés room's own, unchanged.
struct EdzesFulView: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    /// The Atrium experiment's face (mezo-r36n9.428): today's session as the instrument, the shell's header and day.
    @Environment(\.atriumHosted) private var atrium
    @Environment(AtriumChrome.self) private var chrome: AtriumChrome?

    var body: some View {
        if atrium { atriumBody } else { classicBody }
    }

    private var atriumBody: some View {
        AtriumPage(room: .edzes) { m in
            AtriumEdzesHero(model: model, actions: actions, width: m.width, archWidth: m.archWidth)
        } floor: {
            VStack(spacing: 30) {
                VStack(spacing: 18) {
                    if let mezo = model.mezo {
                        EdzesFulMezoCard(mezo: mezo, onOpen: actions.openMezo)
                    } else {
                        EdzesFulBuildCard(onOpen: actions.buildOrStart)
                    }
                    EdzesFulFreeCards(actions: actions)
                }
                EdzesWeekCarousel(loads: model.loads, sport: model.sport, actions: actions)
                EdzesFulMuscles(muscles: model.muscles)
            }
            .padding(.horizontal, 16)
        }
        .onAppear { follow(); chrome?.marks[.edzes] = model.atriumMarks }
        .onChange(of: model.week) { _, _ in chrome?.marks[.edzes] = model.atriumMarks }
        .onChange(of: chrome?.day) { _, _ in if chrome?.room == .edzes { follow() } }
        .onChange(of: chrome?.room) { _, r in if r == .edzes { follow() } }
    }

    /// The shared day leads: when it is not the shown one, the room picks it (the old strip's tap).
    private func follow() {
        guard let chrome, let shown = model.week.first(where: \.isSelected)?.date ?? model.week.first(where: \.isToday)?.date,
              chrome.ymd != shown else { return }
        actions.pickDay(chrome.ymd)
    }

    private var classicBody: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: 22) {
                EdzesFulHero(model: model, actions: actions)
                VStack(spacing: 30) {
                    // today and the block
                    VStack(spacing: 18) {
                        // With no mezociklus and nothing today the build card says it all — no second „nincs edzés" card.
                        if model.today.kind == .loading {
                            VKSkeleton("Töltöm a mai edzésedet") {
                                VStack(alignment: .leading, spacing: 18) {
                                    VKBone(90, height: 12); VKBone(250, height: 38); VKBone(130)
                                    HStack(spacing: 24) { ForEach(0..<3, id: \.self) { _ in VKBone(height: 40, radius: 12) } }
                                    VKBone(height: 54)
                                }
                                .padding(.horizontal, 8).padding(.vertical, 24).vkShimmer()
                            }
                        } else if model.today.showsPoster {
                            EdzesPosterScene(today: model.today, ageText: model.ageText, actions: actions).padding(.horizontal, -16)
                        } else if model.mezo != nil || model.today.kind != .none {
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
                        EdzesFulFreeCards(actions: actions)
                    }
                    EdzesWeekCarousel(loads: model.loads, sport: model.sport, actions: actions).id("loads")
                    EdzesFulMuscles(muscles: model.muscles).id("muscles")
                    Color.clear.frame(height: 1).id("bottom")
                        .edzesTint(EdzesFulHue.gym.strong, at: .topLeading, strength: 0.12)
                        .edzesTint(EdzesFulHue.sport.strong, at: .bottomTrailing, strength: 0.16)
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

// MARK: - Hero: calendar, the week strip, the day's load

private struct EdzesFulHero: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center, spacing: 12) {
                VKCalendarButton(action: actions.calendar)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Edzés").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(model.dayTitle) · \(model.dateLine)").font(.subheadline).foregroundStyle(VK.ink2)
                }
                Spacer()
                Button(action: actions.openSettings) {
                    Image(systemName: "slider.horizontal.3").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular.interactive(), in: .circle)
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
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
                            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.fg.opacity(0.12))
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(VK.fg.opacity(0.18), lineWidth: 1))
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
        VKGlassCard(padding: 20) {
            VStack(alignment: .leading, spacing: 0) {
                // head: the little light, what it is, where it sits
                HStack(spacing: 10) {
                    EdzesFulGlyphOrb(icon: icon, hue: EdzesFulHue.gym, size: 30)
                    Text(today.label.uppercased()).font(.caption.weight(.bold)).tracking(1.2)
                        .foregroundStyle(EdzesFulHue.gym.text)
                    if today.progress != nil {
                        Text("FUT").font(.caption2.weight(.heavy)).tracking(1).foregroundStyle(.black.opacity(0.8))
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill(EdzesFulHue.gym.light))
                    }
                    Spacer(minLength: 8)
                    if let badge = today.badge {
                        Text(badge).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2).lineLimit(1)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Capsule().fill(VK.fg.opacity(0.07)))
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
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.fg.opacity(0.05)))
    }

    @ViewBuilder private var actionsRow: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                primary
                if today.canPickOtherDay && today.primary != .none {
                    VKButton("Másik nap", primary: false, icon: "arrow.left.arrow.right", height: 46, action: actions.otherDay)
                        .frame(maxWidth: 150)
                }
            }
            if today.movement && today.primary == .none {
                VKButton("Aznapi mozgás", primary: false, icon: "figure.mixed.cardio", height: 46, action: actions.movement)
            }
            if today.movement && today.primary != .none { link("Aznapi mozgás", action: actions.movement) }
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
        case .start: VKButton("Indítás", style: .hue(EdzesFulHue.gym), icon: "play.fill", height: 46, action: actions.start)
        case .resume: VKButton("Folytatom", style: .hue(EdzesFulHue.gym), icon: "play.fill", height: 46, action: actions.start)
        case .result: VKButton("Megnézem a mai eredményt", primary: false, icon: "medal.fill", height: 46, action: actions.result)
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

/// The card's own little light: a drawn glossy icon, no disc (Kaja-minta canon, `mezo-r36n9.288.17`).
struct EdzesFulGlyphOrb: View {
    let icon: String
    let hue: VKHue
    var size: CGFloat = 56
    var body: some View {
        edzesIcon(icon, hue: hue.strong, size: size * 0.62).frame(width: size, height: size)
    }
}

/// Under the mezociklus: „Egyedi edzés" and „Egyedi sport" as two big drawn cards in a carousel (owner 2026-12-10,
/// `mezo-r36n9.368`; the „Heti terv készítése" button left — the Rutin plans the week). Each card is one button.
struct EdzesFulFreeCards: View {
    let actions: EdzesFulActions

    private struct Card: Identifiable {
        let id: String, eyebrow: String, title: String, line: String, cta: String, art: String, hue: VKHue
        let tilt: Double, action: () -> Void
    }

    private var cards: [Card] {
        [Card(id: "gym", eyebrow: "Szabadon", title: "Egyedi edzés", line: "Egy saját edzésed, a blokkon kívül.",
              cta: "Választok", art: "kaja-edzes-barbell", hue: EdzesFulHue.gym, tilt: -14, action: actions.customWorkout),
         Card(id: "sport", eyebrow: "Szabadon", title: "Egyedi sport", line: "Futás, röplabda, bármi, amit mozogtál.",
              cta: "Rögzítem", art: "kaja-ikon-ball", hue: EdzesFulHue.sport, tilt: 12, action: actions.customSport)]
    }

    var body: some View {
        VKSceneCarousel(items: cards, widthFraction: 0.8, height: 210) { c in card(c) }
    }

    private func card(_ c: Card) -> some View {
        Button(action: c.action) {
            VStack(alignment: .leading, spacing: 6) {
                VKEyebrow(c.eyebrow, c.hue.light)
                Text(c.title).font(.system(.title, design: .serif).weight(.semibold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, 70)
                Text(c.line).font(.subheadline).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, 60)
                Spacer(minLength: 12)
                HStack(spacing: 6) {
                    Text(c.cta).font(.subheadline.weight(.semibold))
                    Image(systemName: "arrow.right").font(.footnote.weight(.bold))
                }
                .foregroundStyle(Color.vk(c.hue.light, light: .white))
                .padding(.horizontal, 16).frame(minHeight: 40)
                .background(Capsule().fill(Color.vk(c.hue.strong.opacity(0.28), light: c.hue.strong)))
                .overlay(Capsule().strokeBorder(c.hue.light.opacity(0.35), lineWidth: 1))
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background {
                LinearGradient(colors: [c.hue.strong.opacity(0.55), c.hue.light.opacity(0.16), VK.ground.opacity(0.9)],
                               startPoint: .topTrailing, endPoint: .bottomLeading)
                    .background(VK.ground)
                    .overlay(alignment: .topTrailing) {
                        Image(c.art).resizable().scaledToFit().frame(width: 150, height: 150)
                            .rotationEffect(.degrees(c.tilt)).shadow(color: c.hue.strong.opacity(0.55), radius: 24)
                            .offset(x: 34, y: -18).accessibilityHidden(true)
                    }
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(VK.fg.opacity(0.10)))
            .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(c.title)
        .accessibilityHint(c.line)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Mezociklus

private struct EdzesFulMezoCard: View {
    let mezo: EdzesFulMezo
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VKGlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    EdzesCardHead(icon: "chart.bar.fill", title: "Mezociklus", trailing: "\(mezo.week). hét / \(mezo.weeks)")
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
            shape.strokeBorder(VK.fg.opacity(0.28), style: StrokeStyle(lineWidth: 1.4, dash: [3, 3]))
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
        VKGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 16) {
                    EdzesFulGlyphOrb(icon: "calendar.badge.plus", hue: EdzesFulHue.gym)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("MEZOCIKLUS").font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(EdzesFulHue.gym.text)
                        Text(RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(RutinFeature.enabled ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
                     : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül.")
                    .font(.body).foregroundStyle(VK.ink2).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                VKButton(RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", style: .hue(EdzesFulHue.gym), icon: "plus", height: 46, action: onOpen)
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
        VKGlassCard {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .firstTextBaseline) {
                    EdzesCardHead(icon: "figure.strengthtraining.traditional", title: "Izmok terhelése", arrow: false)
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
                    .fill(i < gym ? EdzesFulHue.gym.strong : i < lit ? EdzesFulHue.sport.strong : VK.fg.opacity(0.12))
                    .frame(height: 8)
            }
        }
        .frame(maxWidth: 140)
    }
}
