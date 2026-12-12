import SwiftUI

// B · Ma — the day's graphite plate, three ultra-light figures, Boop's note in serif, then the catalogue of the day.
// Every block of the shipped Ma tab is here, in the same order (see TARTALOM-LELTAR.md §Ma).

struct BMaScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var originPlayed = false

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 26) {
                BHeader(title: Fx.dateTitle) {
                    BIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.ma)) }
                    BIconButton(kind: .person, label: Fx.accountEyebrow) { lab.open(.account) }
                }
                plate
                switch lab.dataState {
                case .loading, .empty:
                    BStatePanel(tab: .ma)
                case .offline, .error:
                    BStatePanel(tab: .ma)
                    content
                case .normal:
                    content
                }
            }
            .padding(.bottom, 36)
        }
    }

    // MARK: Plate

    /// The day draws its plate: the amount of loose dust follows the load, how gathered it is follows the recovery.
    private var plate: some View {
        let load = Double(Fx.scores[0].value), recovery = Double(Fx.scores[1].value)
        return BPlate(height: 292, caption: "Tábla \(Fx.dayOfYear) · \(Fx.dateShort)", trailing: "por: terhelés · nyugalom: regeneráció") {
            ZStack {
                if lab.dataState == .empty || lab.dataState == .loading {
                    InkArt(name: "ink-empty", opacity: 0.8, alignment: .trailing)
                } else {
                    InkArt(name: "ink-origin")
                    DustField(count: Int(40 + load * 2.2), gather: 0.45 + recovery / 100 * 0.5, focus: UnitPoint(x: 0.62, y: 0.46), seed: UInt64(Fx.dayOfYear), color: pal.ink)
                    if lab.chrome && !originPlayed {
                        ZStack {
                            pal.plate
                            InkMotion(name: "origin") { withAnimation(.easeInOut(duration: 0.9)) { originPlayed = true } }
                        }
                        .transition(.opacity)
                    }
                }
            }
        }
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        scores
        boopNote
        if !lab.learnDismissed { learning }
        today
        habits
        rutin
        experts
        timeline
    }

    private var scores: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return layout {
            ForEach(Fx.scores) { score in
                Button { lab.open(.score(score.id)) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(score.value)").font(.avenir(68, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                            .minimumScaleFactor(0.6).lineLimit(1)
                        HStack(spacing: 6) {
                            Circle().fill(color(score.sense)).frame(width: 5, height: 5)
                            Rectangle().fill(color(score.sense)).frame(width: 30, height: 1)
                        }
                        Text(score.name).font(.avenir(10.5, .demi, relativeTo: .caption2)).textCase(.uppercase).tracking(1.3).foregroundStyle(pal.ink)
                        Text(score.caption).font(.avenir(13, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(score.name) \(score.value), \(score.caption)")
                .accessibilityHint("Megnyitja a részleteket")
            }
        }
        .padding(.horizontal, 24)
    }

    private func color(_ sense: Sense) -> Color {
        switch sense {
        case .load: pal.load
        case .recovery: pal.recovery
        case .neutral: pal.ink
        }
    }

    private var boopNote: some View {
        BSection(label: Fx.boopEyebrow, note: Fx.boopTime) {
            Text(Fx.boopHeadline).font(.serif(27, relativeTo: .title2)).foregroundStyle(pal.ink)
            Text(Fx.boopBody).font(.serif(17.5, relativeTo: .body)).lineSpacing(4).foregroundStyle(pal.ink)
            BLink(title: Fx.boopTalk) { lab.open(.boop) }
            Rectangle().fill(pal.hair).frame(height: 1)
            Button { lab.open(.yesterday) } label: {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Fx.yesterdayTitle).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                        Text(Fx.yesterdayPreview).font(.serif(15, relativeTo: .subheadline)).italic().foregroundStyle(pal.graphite)
                    }
                    Spacer()
                    BGlyph(kind: .arrow).frame(width: 16, height: 16)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var learning: some View {
        BSection(label: Fx.learnEyebrow, note: Fx.learnRange) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Fx.learnStep).font(.avenir(46, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                Text(Fx.learnUnit).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
            }
            Text(Fx.learnHeadline).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(pal.ink)
            Text("\(Fx.learnOld) → \(Fx.learnNew)").font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
            // Seven days as seven piles of dust: a full pile is a day that could be used for learning.
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 4) {
                        DustPile(amount: Fx.learnGoodDays[i] ? 0.72 : 0.06, seed: UInt64(11 + i), color: pal.ink).frame(height: 36)
                        Text(Fx.learnDayLetters[i]).font(.avenir(10.5, .demi, relativeTo: .caption2)).foregroundStyle(Fx.learnGoodDays[i] ? pal.ink : pal.faint)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Fx.learnGoodLabel)
            Text(Fx.learnNote).font(.serif(15.5, relativeTo: .subheadline)).italic().foregroundStyle(pal.graphite)
            HStack(spacing: 18) {
                BLink(title: Fx.learnOpen) { lab.open(.outside(Fx.learnEyebrow)) }
                Button(Fx.learnDismiss) { withAnimation(.easeInOut(duration: 0.3)) { lab.learnDismissed = true } }
                    .font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite).frame(minHeight: 44)
            }
        }
    }

    private var today: some View {
        BSection(label: Fx.dayTitle) {
            // 01 Kaja
            entry("01", Fx.kajaLabel, trailing: Fx.kajaScore) { lab.open(.outside(Fx.kajaLabel)) } body: {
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
            Rectangle().fill(pal.hair).frame(height: 1)
            // 02 Sport
            entry("02", Fx.sportLabel, trailing: Fx.sessionTime) { lab.tab = .edzes } body: {
                Text(Fx.sessionTitle).font(.serif(23, relativeTo: .title3)).foregroundStyle(pal.ink)
                Text(Fx.sessionDetail).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                LabPrimaryButton(title: lab.workoutButton) { lab.startWorkout() }
                HStack {
                    Text(Fx.stepsText).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                    Spacer()
                    Text("/ 10 000").font(.avenir(13, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                }
                RangeBar(value: Double(Fx.steps), top: Double(Fx.stepsGoal), color: pal.load, track: pal.hair, bandColor: .clear)
            }
            Rectangle().fill(pal.hair).frame(height: 1)
            // 03 Egészség
            entry("03", Fx.healthLabel, trailing: "\(Fx.healthCount) \(Fx.healthWord)") { lab.tab = .test } body: {
                Text(Fx.healthHeadline).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(pal.ink)
                HStack(spacing: 10) {
                    StepDots(total: 9, done: 9, color: pal.recovery, track: pal.hair, size: 6, spacing: 5)
                    Text(Fx.healthSub).font(.avenir(14, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                }
            }
        }
    }

    /// A numbered catalogue entry: number and name on one line, the figure at the right, the detail below.
    private func entry<Body: View>(_ number: String, _ name: String, trailing: String, open: @escaping () -> Void,
                                   @ViewBuilder body: () -> Body) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: open) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(number).font(.avenir(12, relativeTo: .caption)).foregroundStyle(pal.faint)
                    Text(name).font(.avenir(12, .demi, relativeTo: .caption)).textCase(.uppercase).tracking(1.3).foregroundStyle(pal.ink)
                    Spacer(minLength: 8)
                    Text(trailing).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                    BGlyph(kind: .arrow).frame(width: 14, height: 14)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(name), \(trailing)")
            body()
        }
    }

    private var habits: some View {
        BSection(label: Fx.habitsTitle) {
            ForEach(Array(Fx.chains.enumerated()), id: \.offset) { index, chain in
                if index > 0 { Rectangle().fill(pal.hair).frame(height: 1) }
                HStack(alignment: .firstTextBaseline) {
                    Text(chain.name).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(pal.ink)
                    Spacer()
                    Text("\(lab.doneCount(chain))/\(chain.habits.count)").font(.avenir(22, .ultraLight, relativeTo: .title3)).foregroundStyle(pal.ink)
                    Text("· \(chain.streak) nap").font(.avenir(13, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(chain.habits, id: \.title) { habit in
                        let done = lab.isHabitDone(habit.title)
                        Button { lab.toggleHabit(habit.title) } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle().strokeBorder(done ? pal.recovery : pal.ink.opacity(0.4), lineWidth: 1)
                                    if done { Circle().fill(pal.recovery).padding(4) }
                                }
                                .frame(width: 16, height: 16)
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
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Fx.habitNext).font(.avenir(10.5, .demi, relativeTo: .caption2)).textCase(.uppercase).tracking(1.3).foregroundStyle(pal.graphite)
                            Text(next).font(.serif(17, relativeTo: .callout)).foregroundStyle(pal.ink)
                        }
                        Spacer()
                        LabQuietButton(title: Fx.habitDone) { lab.toggleHabit(next) }
                    }
                }
            }
        }
    }

    private var rutin: some View {
        BSection(label: Fx.rutinLabel, note: Fx.rutinWeek) {
            Button { lab.open(.outside(Fx.rutinLabel)) } label: {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(Fx.rutinTitle).font(.serif(23, relativeTo: .title3)).foregroundStyle(pal.ink)
                        Spacer()
                        BGlyph(kind: .arrow).frame(width: 14, height: 14)
                    }
                    StepDots(total: Fx.rutinWeeks, done: Fx.rutinCurrent - 1, current: Fx.rutinCurrent, color: pal.recovery, track: pal.ink.opacity(0.14), size: 8, spacing: 8)
                    HStack(alignment: .lastTextBaseline, spacing: 10) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(Fx.weightNow).font(.avenir(46, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                            Text(Fx.weightUnit).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                        }
                        Sparkline(values: Fx.weightTrend, color: pal.ink, lineWidth: 1, scatter: true).frame(height: 44)
                    }
                    HStack(spacing: 6) {
                        Circle().fill(pal.recovery).frame(width: 5, height: 5)
                        Text(Fx.weightGoal).font(.avenir(13, .demi, relativeTo: .footnote)).foregroundStyle(pal.ink)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            VStack(spacing: 0) {
                ForEach(Fx.rutinFigures, id: \.label) { figure in
                    Rectangle().fill(pal.hair).frame(height: 1)
                    HStack(alignment: .firstTextBaseline) {
                        Text(figure.label).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                        Spacer()
                        Text(figure.value).font(.avenir(19, .regular, relativeTo: .title3)).foregroundStyle(pal.ink)
                    }
                    .frame(minHeight: 40)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var experts: some View {
        BSection(label: Fx.expertsTitle) {
            Text(Fx.expertLabel).font(.avenir(13, relativeTo: .footnote)).foregroundStyle(pal.graphite)
            Text("„\(Fx.experts[0].claim)”").font(.serif(20, relativeTo: .title3)).lineSpacing(3).foregroundStyle(pal.ink)
            HStack(spacing: 18) {
                LabQuietButton(title: Fx.expertAnswer) { lab.open(.outside("\(Fx.expertLead) · \(Fx.expertAnswer)")) }
                BLink(title: Fx.expertsMore) { lab.open(.experts) }
            }
        }
    }

    private var timeline: some View {
        BSection(label: Fx.timelineTitle) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Fx.timeline) { moment in
                    Button { tap(moment) } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Text(moment.time).font(.avenir(13, .demi, relativeTo: .footnote)).monospacedDigit().foregroundStyle(pal.graphite)
                                .frame(width: 44, alignment: .leading)
                            // The thin vertical line of the day, a mark on it for each moment.
                            ZStack(alignment: .top) {
                                Rectangle().fill(pal.hair).frame(width: 1)
                                mark(moment).frame(width: 9, height: 9).padding(.top, 4).background(pal.paper)
                            }
                            .frame(width: 9)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(moment.title).font(.avenir(16.5, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                                Text(moment.detail).font(.avenir(13.5, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                            }
                            .padding(.bottom, 16)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(moment.time), \(moment.title), \(moment.detail)")
                }
            }
        }
    }

    @ViewBuilder private func mark(_ moment: Fx.Moment) -> some View {
        switch moment.kind {
        case .workout: Rectangle().fill(pal.load)
        case .sleep, .bedtime: Circle().fill(moment.done ? pal.ink : pal.paper).overlay(Circle().strokeBorder(pal.ink, lineWidth: 1))
        case .checkin: Circle().strokeBorder(pal.recovery, lineWidth: 1.5)
        case .meal: Rectangle().strokeBorder(pal.ink, lineWidth: 1).rotationEffect(.degrees(45)).scaleEffect(0.8)
        }
    }

    private func tap(_ moment: Fx.Moment) {
        switch moment.kind {
        case .workout: lab.startWorkout()
        case .checkin: lab.open(.checkin(moment.id == 1 ? 0 : moment.id == 4 ? 1 : 3))
        case .sleep: lab.open(.score("alvas"))
        case .meal: lab.open(.outside(moment.title))
        case .bedtime: lab.open(.outside(moment.title))
        }
    }
}
