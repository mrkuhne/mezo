import SwiftUI

// D · Ma — "Mai ábra": three open orbits (load, recovery, sleep) over a faint contour field, the three scores on
// leader lines; Boop's note as the caption; then the notes of the day (every block of the shipped Ma tab).

struct DMaScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 26) {
                DHeader(title: Fx.dateTitle, sub: "\(Fx.dateShort) · \(Fx.clock)") {
                    DIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.ma)) }
                    DIconButton(kind: .person, label: Fx.accountEyebrow) { lab.open(.account) }
                }
                figure
                switch lab.dataState {
                case .loading, .empty:
                    DStatePanel(tab: .ma)
                case .offline, .error:
                    DNotice(tab: .ma)
                    content
                case .normal:
                    content
                }
            }
            .padding(.bottom, 36)
        }
    }

    // MARK: Figure

    private let orbit: CGFloat = 172

    private var figure: some View {
        let scores = Fx.scores
        let values = scores.map { Double($0.value) / 100 }
        let colors = [pal.load, pal.recovery, pal.ink]
        let empty = lab.dataState == .empty || lab.dataState == .loading
        let sides: [DCallout.Side] = [.right, .left, .left]
        let ys: [CGFloat] = [0.72, 0.66, 0.26]
        let callouts: [DCallout] = empty ? [] : scores.indices.map { i in
            let score = scores[i]
            return DCallout(id: score.id, side: sides[i], y: ys[i],
                            anchor: { [orbit] size in Self.orbitPoint(size, orbit, i, 3, values[i]) },
                            label: score.name, value: "\(score.value)", sub: score.caption, color: colors[i],
                            action: { lab.open(.score(score.id)) },
                            spoken: "\(score.name) \(score.value), \(score.caption)")
        }
        return VStack(alignment: .leading, spacing: 10) {
            DMap(height: 268, callouts: callouts) { size in
                ZStack {
                    if empty {
                        InkArt(name: "ink-contour", opacity: 0.5)
                    } else {
                        ContourField(bumps: [Bump(x: 0.62, y: 0.66, amp: values[0], r: 0.1), Bump(x: 0.36, y: 0.48, amp: values[1], r: 0.13),
                                             Bump(x: 0.6, y: 0.22, amp: values[2], r: 0.11)],
                                     levels: 7, color: pal.ink.opacity(0.22), lineWidth: 0.6, index: nil)
                        OrbitRings(values: values, colors: colors, track: pal.hair, lineWidth: 2)
                            .frame(width: orbit, height: orbit)
                            .position(x: size.width / 2, y: size.height / 2)
                    }
                }
            }
            .accessibilityElement(children: .contain)
            DCaption(number: 1, text: "Mai ábra", trailing: Fx.dateShort)
        }
    }

    /// End point of ring `index` for a value 0…1 (same maths as OrbitRings, start −90°).
    static func orbitPoint(_ size: CGSize, _ s: CGFloat, _ index: Int, _ count: Int, _ value: Double) -> CGPoint {
        let outer = s / 2 - 6
        let step = outer / CGFloat(count + 1)
        let r = outer - CGFloat(index) * step
        let a = (-90 + 360 * max(0.01, min(1, value))) * .pi / 180
        return CGPoint(x: size.width / 2 + r * CGFloat(cos(a)), y: size.height / 2 + r * CGFloat(sin(a)))
    }

    // MARK: Content

    private func n(_ k: Int) -> String { String(format: "%02d", lab.learnDismissed && k >= 3 ? k - 1 : k) }

    @ViewBuilder private var content: some View {
        boopNote
        if !lab.learnDismissed { learning }
        today
        habits
        rutin
        experts
        timeline
    }

    private var boopNote: some View {
        DSection(index: "02", title: Fx.boopEyebrow, trailing: Fx.boopTime) {
            VStack(alignment: .leading, spacing: 10) {
                Text(Fx.boopHeadline).font(.avenir(24, .medium, relativeTo: .title2)).foregroundStyle(pal.ink)
                Text(Fx.boopBody).font(.avenir(16.5, relativeTo: .body)).lineSpacing(4).foregroundStyle(pal.ink)
                DLink(title: Fx.boopTalk) { lab.open(.boop) }
                Rectangle().fill(pal.hair).frame(height: 1)
                Button { lab.open(.yesterday) } label: {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Fx.yesterdayTitle).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                            Text(Fx.yesterdayPreview).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                        }
                        Spacer()
                        DGlyph(kind: .arrow).frame(width: 16, height: 16)
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .dPlate()
        }
    }

    private var learning: some View {
        DSection(index: "03", title: Fx.learnEyebrow, trailing: Fx.learnRange) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Fx.learnStep).font(.avenir(44, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                    Text(Fx.learnUnit).font(.mono(13)).foregroundStyle(pal.graphite)
                }
                Text(Fx.learnHeadline).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(pal.ink)
                Text("\(Fx.learnOld) → \(Fx.learnNew)").font(.mono(13)).foregroundStyle(pal.graphite)
                // Seven days as seven nodes: a filled node is a day that could be used for learning.
                HStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { i in
                        VStack(spacing: 6) {
                            ZStack {
                                Circle().strokeBorder(Fx.learnGoodDays[i] ? pal.recovery : pal.faint, lineWidth: 1.2)
                                if Fx.learnGoodDays[i] { Circle().fill(pal.recovery).padding(5) }
                            }
                            .frame(width: 22, height: 22)
                            Text(Fx.learnDayLetters[i]).font(.mono(10.5)).foregroundStyle(Fx.learnGoodDays[i] ? pal.ink : pal.faint)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Fx.learnGoodLabel)
                Text(Fx.learnNote).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                HStack(spacing: 14) {
                    LabQuietButton(title: Fx.learnOpen) { lab.open(.outside(Fx.learnEyebrow)) }
                    Button(Fx.learnDismiss) { withAnimation(.easeInOut(duration: 0.3)) { lab.learnDismissed = true } }
                        .font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite).frame(minHeight: 44)
                }
            }
            .dPlate()
        }
    }

    // MARK: A mai napod

    private var today: some View {
        DSection(index: n(4), title: Fx.dayTitle) {
            VStack(spacing: 10) {
                plateHead("01", Fx.kajaLabel, trailing: Fx.kajaScore) { lab.open(.outside(Fx.kajaLabel)) } body: {
                    Text("\(Fx.kcalSoFar) / 2 400 kcal").font(.avenir(22, .regular, relativeTo: .title3)).foregroundStyle(pal.ink)
                    RangeBar(value: Double(Fx.kcalSoFar), top: Double(Fx.kcalTarget), color: pal.ink, track: pal.hair, bandColor: .clear)
                    HStack(alignment: .top) {
                        ForEach(Fx.macros, id: \.name) { macro in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(macro.grams) g").font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                                Text(macro.name).font(.avenir(12.5, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                plateHead("02", Fx.sportLabel, trailing: Fx.sessionTime) { lab.tab = .edzes } body: {
                    Text(Fx.sessionTitle).font(.avenir(22, .medium, relativeTo: .title3)).foregroundStyle(pal.ink)
                    Text(Fx.sessionDetail).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                    LabPrimaryButton(title: lab.workoutButton) { lab.startWorkout() }
                    HStack {
                        Text(Fx.stepsText).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                        Spacer()
                        Text("/ 10 000").font(.mono(12.5)).foregroundStyle(pal.graphite)
                    }
                    RangeBar(value: Double(Fx.steps), top: Double(Fx.stepsGoal), color: pal.load, track: pal.hair, bandColor: .clear)
                }
                plateHead("03", Fx.healthLabel, trailing: "\(Fx.healthCount) \(Fx.healthWord)") { lab.tab = .test } body: {
                    Text(Fx.healthHeadline).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(pal.ink)
                    HStack(spacing: 10) {
                        StepDots(total: 9, done: 9, color: pal.recovery, track: pal.hair, size: 6, spacing: 5)
                        Text(Fx.healthSub).font(.avenir(13.5, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                    }
                }
            }
        }
    }

    private func plateHead<Body: View>(_ number: String, _ name: String, trailing: String, open: @escaping () -> Void,
                                       @ViewBuilder body: () -> Body) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: open) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(number).dMono(10.5).foregroundStyle(pal.faint)
                    Text(name).dMono(11.5, .semibold).foregroundStyle(pal.ink)
                    Spacer(minLength: 8)
                    Text(trailing).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                    DGlyph(kind: .arrow).frame(width: 14, height: 14)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(name), \(trailing)")
            body()
        }
        .dPlate()
    }

    // MARK: Habits

    private var habits: some View {
        DSection(index: n(5), title: Fx.habitsTitle) {
            VStack(spacing: 10) {
                ForEach(Array(Fx.chains.enumerated()), id: \.offset) { _, chain in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(chain.name).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(pal.ink)
                            Spacer()
                            Text("\(lab.doneCount(chain))/\(chain.habits.count)").font(.avenir(22, .ultraLight, relativeTo: .title3)).foregroundStyle(pal.ink)
                            Text("· \(chain.streak) nap").font(.mono(12)).foregroundStyle(pal.graphite)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(chain.habits, id: \.title) { habit in
                                let done = lab.isHabitDone(habit.title)
                                Button { lab.toggleHabit(habit.title) } label: {
                                    HStack(spacing: 12) {
                                        ZStack {
                                            Circle().strokeBorder(done ? pal.recovery : pal.ink.opacity(0.4), lineWidth: 1.2)
                                            if done { Circle().fill(pal.recovery).padding(4) }
                                        }
                                        .frame(width: 18, height: 18)
                                        Text(habit.title).font(.avenir(16, relativeTo: .callout)).foregroundStyle(done ? pal.graphite : pal.ink)
                                            .strikethrough(done, color: pal.faint)
                                        Spacer()
                                    }
                                    .frame(minHeight: 44).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(habit.title)
                                .accessibilityValue(done ? "megvan" : "hátravan")
                            }
                        }
                        if let next = lab.nextHabit(chain) {
                            Rectangle().fill(pal.hair).frame(height: 1)
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Fx.habitNext).dMono(10).foregroundStyle(pal.graphite)
                                    Text(next).font(.avenir(16, .medium, relativeTo: .callout)).foregroundStyle(pal.ink)
                                }
                                Spacer(minLength: 8)
                                LabQuietButton(title: Fx.habitDone) { lab.toggleHabit(next) }
                            }
                        }
                    }
                    .dPlate()
                }
            }
        }
    }

    // MARK: Rutin

    private var rutin: some View {
        DSection(index: n(6), title: Fx.rutinLabel, trailing: Fx.rutinWeek) {
            VStack(spacing: 10) {
                Button { lab.open(.outside(Fx.rutinLabel)) } label: {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .center, spacing: 14) {
                            ZStack {
                                OrbitRings(values: [Double(Fx.rutinCurrent) / Double(Fx.rutinWeeks)], colors: [pal.recovery], track: pal.hair, lineWidth: 2)
                                Text("\(Fx.rutinCurrent)").font(.avenir(20, .regular, relativeTo: .title3)).foregroundStyle(pal.ink)
                            }
                            .frame(width: 66, height: 66)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(Fx.rutinTitle).font(.avenir(21, .medium, relativeTo: .title3)).foregroundStyle(pal.ink)
                                Text(Fx.rutinWeek).font(.mono(12)).foregroundStyle(pal.graphite)
                            }
                            Spacer(minLength: 0)
                            DGlyph(kind: .arrow).frame(width: 14, height: 14)
                        }
                        StepDots(total: Fx.rutinWeeks, done: Fx.rutinCurrent - 1, current: Fx.rutinCurrent, color: pal.recovery, track: pal.ink.opacity(0.14), size: 9, spacing: 7)
                        HStack(alignment: .lastTextBaseline, spacing: 10) {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text(Fx.weightNow).font(.avenir(42, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                                Text(Fx.weightUnit).font(.mono(12)).foregroundStyle(pal.graphite)
                            }
                            Sparkline(values: Fx.weightTrend, color: pal.recovery, lineWidth: 1.2).frame(height: 44)
                        }
                        HStack(spacing: 6) {
                            Circle().fill(pal.recovery).frame(width: 6, height: 6)
                            Text(Fx.weightGoal).font(.avenir(13, .demi, relativeTo: .footnote)).foregroundStyle(pal.ink)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .dPlate()
                VStack(spacing: 0) {
                    ForEach(Array(Fx.rutinFigures.enumerated()), id: \.offset) { i, figure in
                        if i > 0 { Rectangle().fill(pal.hair).frame(height: 1) }
                        HStack(alignment: .firstTextBaseline) {
                            Text(figure.label).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                            Spacer()
                            Text(figure.value).font(.avenir(19, .regular, relativeTo: .title3)).foregroundStyle(pal.ink)
                        }
                        .frame(minHeight: 44)
                        .accessibilityElement(children: .combine)
                    }
                }
                .dPlate(padding: 12)
            }
        }
    }

    // MARK: Experts

    private var experts: some View {
        DSection(index: n(7), title: Fx.expertsTitle) {
            VStack(alignment: .leading, spacing: 10) {
                Text(Fx.expertLabel).dMono(10.5).foregroundStyle(pal.graphite)
                Text("„\(Fx.experts[0].claim)”").font(.avenir(19, .regular, relativeTo: .title3)).lineSpacing(3).foregroundStyle(pal.ink)
                HStack(spacing: 14) {
                    LabQuietButton(title: Fx.expertAnswer) { lab.open(.outside("\(Fx.expertLead) · \(Fx.expertAnswer)")) }
                    DLink(title: Fx.expertsMore) { lab.open(.experts) }
                }
            }
            .dPlate()
        }
    }

    // MARK: Timeline

    private var timeline: some View {
        DSection(index: n(8), title: Fx.timelineTitle) {
            VStack(alignment: .leading, spacing: 10) {
                DayRuler(marks: Fx.timeline.map { (at: DayRuler.fraction($0.time), done: $0.done) }, now: DayRuler.fraction(Fx.clock),
                         color: pal.ink, quiet: pal.graphite, accent: pal.recovery)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Fx.timeline) { moment in
                        Button { tap(moment) } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Text(moment.time).font(.mono(12, .medium)).foregroundStyle(pal.graphite).frame(width: 44, alignment: .leading)
                                ZStack(alignment: .top) {
                                    Rectangle().fill(pal.hair).frame(width: 1)
                                    mark(moment).frame(width: 11, height: 11).padding(.top, 3).background(pal.paper)
                                }
                                .frame(width: 11)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(moment.title).font(.avenir(16.5, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                                    Text(moment.detail).font(.avenir(13.5, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                                }
                                .padding(.bottom, 16)
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: 44, alignment: .top)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(moment.time), \(moment.title), \(moment.detail)")
                    }
                }
            }
        }
    }

    @ViewBuilder private func mark(_ moment: Fx.Moment) -> some View {
        switch moment.kind {
        case .workout: RoundedRectangle(cornerRadius: 2).fill(pal.load)
        case .sleep, .bedtime: Circle().fill(moment.done ? pal.ink : pal.paper).overlay(Circle().strokeBorder(pal.ink, lineWidth: 1.2))
        case .checkin: Circle().strokeBorder(pal.recovery, lineWidth: 1.6)
        case .meal: Rectangle().strokeBorder(pal.ink, lineWidth: 1.2).rotationEffect(.degrees(45)).scaleEffect(0.78)
        }
    }

    private func tap(_ moment: Fx.Moment) {
        switch moment.kind {
        case .workout: lab.startWorkout()
        case .checkin: lab.open(.checkin(moment.id == 1 ? 0 : moment.id == 4 ? 1 : 3))
        case .sleep: lab.open(.score("alvas"))
        case .meal, .bedtime: lab.open(.outside(moment.title))
        }
    }
}
