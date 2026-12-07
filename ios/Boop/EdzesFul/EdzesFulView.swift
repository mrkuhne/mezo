import SwiftUI
import BoopDesign

/// The sport layer's own hue on the Edzés tab (the gym is Terhelés orange): a calm blue, our own value.
enum EdzesFulHue {
    static let gym = VKHue.terheles
    static let sport = VKHue(strong: Color(red: 0.30, green: 0.55, blue: 0.97), light: Color(red: 0.62, green: 0.78, blue: 1.0))
}

/// **Edzés** — the new tab (spec §5.6, §11, `mezo-r36n9.288.6`): the lit top with the week strip, today's workout with
/// one big Indítás, the mezociklus (or the card that builds / starts one), the sport, and the load of recent weeks.
/// Every deep screen it opens is the Edzés room's own, unchanged.
struct EdzesFulView: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: VK.gap) {
                EdzesFulHero(model: model, onSettings: actions.openSettings)
                VStack(spacing: VK.gap) {
                    // With no mezociklus and nothing today the build card says it all — no second „nincs edzés" card.
                    if model.mezo != nil || model.today.kind != .none {
                        EdzesFulTodayCard(today: model.today, ageText: model.ageText, actions: actions)
                    }
                    if let mezo = model.mezo {
                        EdzesFulMezoCard(mezo: mezo, onOpen: actions.openMezo)
                    } else {
                        EdzesFulBuildCard(onOpen: actions.buildOrStart)
                    }
                    EdzesFulSportCard(sport: model.sport, onOpen: actions.openSport, onLog: actions.logSport).id("sport")
                    EdzesFulLoadCard(load: model.load)
                    EdzesFulDoors(actions: actions, hasMezo: model.mezo != nil).id("bottom")
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 170)   // room for the Boop bar and the tab bar
        }
        .scrollIndicators(.hidden)
        #if DEBUG
        // Simulator review: `-edzesFulScroll sport|bottom`.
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

// MARK: - Hero: title and the week strip

private struct EdzesFulHero: View {
    let model: EdzesFulModel
    let onSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Edzés").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle).font(.subheadline).foregroundStyle(VK.ink2)
                }
                Spacer()
                Button(action: onSettings) {
                    Image(systemName: "slider.horizontal.3").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Mi van a termemben")
            }
            .padding(.top, 6)
            EdzesFulWeekStrip(days: model.week)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
        .background { VKHeroPanel(tone: .terheles) }
    }

    private var subtitle: String {
        if let m = model.mezo { return "\(m.title) · \(m.week). hét / \(m.weeks)" }
        return "Nincs futó mezociklus"
    }
}

private struct EdzesFulWeekStrip: View {
    let days: [EdzesFulDay]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(days) { day in
                VStack(spacing: 8) {
                    Text(day.letter).font(.caption.weight(.semibold))
                        .foregroundStyle(day.isToday ? VK.ink : VK.ink3)
                    Text(day.number).font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(day.isToday ? VK.ink : VK.ink2)
                    EdzesFulDayMark(day: day)
                    Circle().fill(sportDot(day)).frame(width: 6, height: 6)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background {
                    if day.isToday {
                        RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.12))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(.white.opacity(0.18), lineWidth: 1))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.accessibility)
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

/// The day's gym mark: done = a lit disc with a tick, planned = a ring, missed = a red ring, rest = a quiet dot.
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
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 14) {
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
                VStack(alignment: .leading, spacing: 4) {
                    Text(today.title).font(.title.weight(.bold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let line = today.line {
                        Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if today.minutes != nil || today.exercises != nil { stats }
                if !today.preview.isEmpty { preview }
                if let p = today.progress { progress(p) }
                primary
                if today.canTakeToday { link("Mégis a mai napot csinálom", action: actions.takeToday) }
                if today.canPickOtherDay { link("Másik napot csinálok ma", action: actions.otherDay) }
            }
        }
    }

    @ViewBuilder private var stats: some View {
        let items: [(String, String)] = [(today.minutes.map { "\($0)" } ?? "–", "perc"),
                                         (today.exercises.map { "\($0)" } ?? "–", "gyakorlat"),
                                         (today.workingSets.map { "\($0)" } ?? "–", "sorozat")]
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                                                  : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
            ForEach(items, id: \.1) { item in
                VKNumber(item.0, unit: item.1, font: .system(.title, design: .rounded).weight(.semibold))
                    .frame(maxWidth: typeSize.isAccessibilitySize ? nil : .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
            }
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(today.preview.enumerated()), id: \.element.id) { i, e in
                HStack(spacing: 12) {
                    Text("\(i + 1)").font(.footnote.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(e.done ? .black.opacity(0.75) : VK.ink2)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(e.done ? EdzesFulHue.gym.light : VK.track))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(e.name).font(.body.weight(.medium)).foregroundStyle(VK.ink)
                        Text(e.detail).font(.footnote).foregroundStyle(VK.ink3)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 8)
                .accessibilityElement(children: .combine)
                if i < today.preview.count - 1 { Rectangle().fill(VK.hairline).frame(height: 1).padding(.leading, 36) }
            }
        }
    }

    private func progress(_ p: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    Capsule().fill(LinearGradient(colors: [EdzesFulHue.gym.light, EdzesFulHue.gym.strong],
                                                  startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * p)
                        .shadow(color: EdzesFulHue.gym.strong.opacity(0.6), radius: 6)
                }
            }
            .frame(height: 8)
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

/// The one big button: a lit orange capsule with a soft glow (or a quiet glass one for a secondary act).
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
                VKCardHead(icon: "calendar.badge.plus", title: "Mezociklus", arrow: false)
                Text("Mezociklus építése / indítása").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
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

// MARK: - Load of recent weeks

private struct EdzesFulLoadCard: View {
    let load: EdzesFulLoad

    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                VKCardHead(icon: "chart.bar.fill", title: "Terhelés az elmúlt hetekben", arrow: false)
                if load.weeks.allSatisfy({ $0.total == 0 }) {
                    Text("Még nincs mért terhelésed. Az edzések és a sport után itt látod hétről hétre.")
                        .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    chart
                    HStack(spacing: 14) {
                        legend("Edzőterem", EdzesFulHue.gym.strong)
                        legend("Sport", EdzesFulHue.sport.strong)
                    }
                    if let note = load.note {
                        Text(note).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var chart: some View {
        let top = Double(max(1, load.weeks.map(\.total).max() ?? 1))
        return HStack(alignment: .bottom, spacing: 10) {
            ForEach(load.weeks) { w in
                VStack(spacing: 6) {
                    GeometryReader { g in
                        VStack(spacing: 2) {
                            Spacer(minLength: 0)
                            if w.sport > 0 {
                                segment(EdzesFulHue.sport, lit: w.isCurrent)
                                    .frame(height: g.size.height * Double(w.sport) / top)
                            }
                            if w.gym > 0 {
                                segment(EdzesFulHue.gym, lit: w.isCurrent)
                                    .frame(height: g.size.height * Double(w.gym) / top)
                            }
                            if w.total == 0 { Capsule().fill(VK.track).frame(height: 4) }
                        }
                    }
                    Text(w.label).font(.caption2.weight(w.isCurrent ? .bold : .medium))
                        .foregroundStyle(w.isCurrent ? VK.ink : VK.ink3).lineLimit(1).fixedSize()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 120)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }

    private func segment(_ hue: VKHue, lit: Bool) -> some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(LinearGradient(colors: [hue.light.opacity(lit ? 1 : 0.55), hue.strong.opacity(lit ? 1 : 0.55)],
                                 startPoint: .top, endPoint: .bottom))
            .shadow(color: lit ? hue.strong.opacity(0.6) : .clear, radius: 7)
    }

    private func legend(_ text: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text).font(.footnote).foregroundStyle(VK.ink2)
        }
    }
}

// MARK: - Doors to the rest of the Edzés room

private struct EdzesFulDoors: View {
    let actions: EdzesFulActions
    let hasMezo: Bool

    var body: some View {
        VKCard(padding: 6) {
            VStack(spacing: 0) {
                door("list.bullet", "Gyakorlatok", "A mozdulataid, technika, csere", actions.openExercises)
                divider
                door("clock.arrow.circlepath", "Előzmények", "Korábbi edzéseid és rekordjaid", actions.openHistory)
                divider
                door("map", "Éves terv", "Az év blokkjai egy térképen", actions.openYear)
            }
        }
    }

    private var divider: some View { Rectangle().fill(VK.hairline).frame(height: 1).padding(.leading, 52) }

    private func door(_ icon: String, _ title: String, _ text: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.body.weight(.semibold)).foregroundStyle(EdzesFulHue.gym.light)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(EdzesFulHue.gym.strong.opacity(0.18)))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                    Text(text).font(.footnote).foregroundStyle(VK.ink3)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
            }
            .padding(.horizontal, 12).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
