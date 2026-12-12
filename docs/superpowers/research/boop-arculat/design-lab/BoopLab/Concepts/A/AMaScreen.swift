import SwiftUI

// A · Ma — the day as a measuring sheet: ruler, three scored rows, Boop's paragraph, three small tables, the schedule.

struct AMaScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 0) {
                AHeader(title: Fx.dateTitle) {
                    AIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.ma)) }
                    AIconButton(kind: .person, label: Fx.accountEyebrow) { lab.open(.account) }
                }
                ruler
                switch lab.dataState {
                case .loading, .empty:
                    AStatePanel(tab: .ma)
                case .offline, .error:
                    AStatePanel(tab: .ma)
                    content
                case .normal:
                    content
                }
            }
            .padding(.bottom, 36)
        }
    }

    // MARK: Ruler

    private var ruler: some View {
        let marks: [(at: Double, done: Bool)] = Fx.timeline.map { m in
            (m.kind == .sleep ? DayRuler.fraction("6:17") : DayRuler.fraction(m.time), m.done)
        }
        return VStack(alignment: .leading, spacing: 2) {
            DayRuler(marks: lab.dataState == .empty || lab.dataState == .loading ? [] : marks,
                     now: DayRuler.fraction(Fx.clock), color: pal.ink, quiet: pal.faint, accent: pal.ink)
            Text("\(Fx.dateShort) · \(Fx.clock)").font(.aSmall(11.5)).foregroundStyle(pal.graphite)
        }
        .padding(.horizontal, AGrid.margin).padding(.top, 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap vonalzója, most \(Fx.clock)")
    }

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

    // MARK: Scores

    private var scores: some View {
        ASection(top: 20) {
            ForEach(Fx.scores) { score in
                Button { lab.open(.score(score.id)) } label: {
                    ASplit(alignment: .center) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(score.name).font(.aHead(14)).foregroundStyle(pal.ink)
                            Text(score.caption).font(.aSmall()).foregroundStyle(pal.graphite)
                        }
                    } trail: {
                        HStack(spacing: 10) {
                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                Text("\(score.value)").font(.aFig(32)).foregroundStyle(pal.ink)
                                Text(score.id == "alvas" ? "pont" : "%").font(.aSmall(12)).foregroundStyle(pal.graphite)
                            }
                            .lineLimit(1).minimumScaleFactor(0.5)
                            .frame(width: typeSize.isAccessibilitySize ? nil : 92, alignment: .trailing)
                            RangeBar(value: Double(score.value),
                                     band: score.band.map { Double($0.lowerBound)...Double($0.upperBound) },
                                     top: 100, color: aColor(score.sense, pal), track: pal.hair,
                                     bandColor: aColor(score.sense, pal).opacity(0.3), filled: true, weight: 8)
                                .frame(width: typeSize.isAccessibilitySize ? nil : 96)
                        }
                    }
                    .aRow(minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(score.name) \(score.value), \(score.caption)")
                .accessibilityHint("Megnyitja a részleteket")
            }
        }
    }

    // MARK: Boop

    private var boopNote: some View {
        ASection(label: Fx.boopEyebrow, summary: Fx.boopTime) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    BoopMark(state: .jelen, color: pal.ink).frame(width: 26, height: 26)
                    Text(Fx.boopHeadline).font(.sf(19, .semibold, relativeTo: .title3)).foregroundStyle(pal.ink)
                }
                Text(Fx.boopBody).font(.aText(15.5)).lineSpacing(3).foregroundStyle(pal.ink)
                ALink(title: Fx.boopTalk) { lab.open(.boop) }.padding(.top, -4)
            }
            .padding(.top, 12).padding(.bottom, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) { ARule() }
            ATapRow(title: Fx.yesterdayTitle, detail: Fx.yesterdayPreview) { lab.open(.yesterday) }
        }
    }

    // MARK: Weekly learning

    private var learning: some View {
        ASection(label: Fx.learnEyebrow, summary: Fx.learnRange) {
            VStack(alignment: .leading, spacing: 10) {
                ASplit(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(Fx.learnStep).font(.aFig(32)).foregroundStyle(pal.ink)
                            Text(Fx.learnUnit).font(.aText(14)).foregroundStyle(pal.graphite)
                        }
                    }
                } trail: {
                    slope.frame(width: 190)
                }
                Text(Fx.learnHeadline).font(.aText(14.5)).foregroundStyle(pal.ink)
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in
                        VStack(spacing: 4) {
                            AMarkView(mark: Fx.learnGoodDays[i] ? .filled : .hollow, color: pal.ink, size: 11)
                            Text(Fx.learnDayLetters[i]).font(.aSmall(11.5)).foregroundStyle(Fx.learnGoodDays[i] ? pal.ink : pal.graphite)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Fx.learnGoodLabel)
                Text(Fx.learnNote).font(.aText(14.5)).foregroundStyle(pal.graphite)
                HStack(spacing: 22) {
                    ALink(title: Fx.learnOpen) { lab.open(.outside(Fx.learnEyebrow)) }
                    Button { withAnimation(.easeInOut(duration: 0.3)) { lab.learnDismissed = true } } label: {
                        Text(Fx.learnDismiss).font(.aText(14)).foregroundStyle(pal.graphite).tapTarget()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Fx.learnDismiss)
                }
                .padding(.vertical, -4)
            }
            .padding(.vertical, 10)
        }
    }

    /// The "old → new" slope: two points, a line between them.
    private var slope: some View {
        HStack(spacing: 8) {
            Text(Fx.learnOld).font(.aSmall(12.5)).foregroundStyle(pal.graphite)
            Canvas { ctx, size in
                let a = CGPoint(x: 3, y: size.height * 0.25), b = CGPoint(x: size.width - 3, y: size.height * 0.75)
                var p = Path(); p.move(to: a); p.addLine(to: b)
                ctx.stroke(p, with: .color(pal.ink), lineWidth: 1.5)
                ctx.fill(Path(ellipseIn: CGRect(x: a.x - 3, y: a.y - 3, width: 6, height: 6)), with: .color(pal.faint))
                ctx.fill(Path(ellipseIn: CGRect(x: b.x - 3.5, y: b.y - 3.5, width: 7, height: 7)), with: .color(pal.ink))
            }
            .frame(height: 22)
            Text(Fx.learnNew).font(.aFig(13)).foregroundStyle(pal.ink).fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Fx.learnOld) → \(Fx.learnNew)")
    }

    // MARK: Today

    private var today: some View {
        ASection(label: Fx.dayTitle) {
            tableHead(Fx.kajaLabel, Fx.kajaScore) { lab.open(.outside(Fx.kajaLabel)) }
            VStack(alignment: .leading, spacing: 0) {
                ASplit {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(Fx.kcalSoFar)").font(.aFig(20)).foregroundStyle(pal.ink)
                        Text("/ 2 400 kcal").font(.aSmall(13)).foregroundStyle(pal.graphite)
                    }
                } trail: {
                    RangeBar(value: Double(Fx.kcalSoFar), top: Double(Fx.kcalTarget), color: pal.ink, track: pal.hair, bandColor: .clear, weight: 5).frame(width: 150)
                }
                .aRow(minHeight: 44)
                ForEach(Fx.macros, id: \.name) { macro in
                    ASplit {
                        HStack(alignment: .firstTextBaseline) {
                            Text(macro.name).font(.aText(14)).foregroundStyle(pal.graphite)
                            Spacer(minLength: 6)
                            Text("\(macro.grams) / \(macro.target) g").font(.aFig(14)).foregroundStyle(pal.ink)
                        }
                    } trail: {
                        RangeBar(value: Double(macro.grams), top: Double(macro.target), color: pal.ink, track: pal.hair, bandColor: .clear, weight: 4).frame(width: 150)
                    }
                    .aRow(minHeight: 36)
                    .accessibilityElement(children: .combine)
                }
            }
            tableHead(Fx.sportLabel, Fx.sessionTime) { lab.tab = .edzes }
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(Fx.sessionTitle).font(.sf(19, .semibold, relativeTo: .title3)).foregroundStyle(pal.ink)
                    Text(Fx.sessionDetail).font(.aText(14)).foregroundStyle(pal.graphite)
                }
                LabPrimaryButton(title: lab.workoutButton) { lab.startWorkout() }
                    .accessibilityLabel(lab.workoutButton)
                ASplit {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(Fx.stepsText).font(.aFig(15)).foregroundStyle(pal.ink)
                        Text("/ 10 000").font(.aSmall(12.5)).foregroundStyle(pal.graphite)
                    }
                } trail: {
                    RangeBar(value: Double(Fx.steps), top: Double(Fx.stepsGoal), color: pal.ink, track: pal.hair, bandColor: .clear, weight: 5).frame(width: 150)
                }
            }
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) { ARule() }
            tableHead(Fx.healthLabel, "\(Fx.healthCount) \(Fx.healthWord)", sense: .recovery) { lab.tab = .test }
            VStack(alignment: .leading, spacing: 6) {
                Text(Fx.healthHeadline).font(.aText(15)).foregroundStyle(pal.ink)
                HStack(spacing: 10) {
                    StepDots(total: 9, done: 9, color: pal.recovery, track: pal.hair, size: 7, spacing: 4, square: true)
                    Text(Fx.healthSub).font(.aSmall()).foregroundStyle(pal.graphite)
                }
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The caption of a small table: name left, figure and chevron right, a hairline under.
    private func tableHead(_ name: String, _ figure: String, sense: Sense = .neutral, open: @escaping () -> Void) -> some View {
        Button(action: open) {
            ASplit(alignment: .firstTextBaseline) {
                HStack(spacing: 7) {
                    if sense != .neutral { Rectangle().fill(aColor(sense, pal)).frame(width: 6, height: 6) }
                    Text(name).font(.aHead(13)).foregroundStyle(pal.ink)
                }
            } trail: {
                HStack(spacing: 8) {
                    Text(figure).font(.aFig(14)).foregroundStyle(pal.ink)
                    AGlyph(kind: .chevron).frame(width: 9, height: 9)
                }
            }
            .frame(minHeight: 44)
            .overlay(alignment: .bottom) { ARule() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(figure)")
    }

    // MARK: Habits

    private var habits: some View {
        ASection(label: Fx.habitsTitle) {
            ForEach(Array(Fx.chains.enumerated()), id: \.offset) { index, chain in
                ASplit(alignment: .firstTextBaseline) {
                    Text(chain.name).font(.aHead(14)).foregroundStyle(pal.ink)
                } trail: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(lab.doneCount(chain))/\(chain.habits.count)").font(.aFig(16)).foregroundStyle(pal.ink)
                        Text("· \(chain.streak) nap").font(.aSmall()).foregroundStyle(pal.graphite)
                    }
                }
                .padding(.top, index == 0 ? 10 : 18).padding(.bottom, 4)
                ForEach(chain.habits, id: \.title) { habit in
                    let done = lab.isHabitDone(habit.title)
                    Button { lab.toggleHabit(habit.title) } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 2).strokeBorder(done ? pal.ink : pal.graphite, lineWidth: 1.25)
                                if done {
                                    RoundedRectangle(cornerRadius: 2).fill(pal.ink)
                                    AGlyph(kind: .check, weight: 1.5, color: pal.onInverse).padding(3)
                                }
                            }
                            .frame(width: 18, height: 18)
                            Text(habit.title).font(.aText(15)).foregroundStyle(done ? pal.graphite : pal.ink)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: 44).contentShape(Rectangle())
                        .overlay(alignment: .bottom) { ARule() }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(habit.title)
                    .accessibilityValue(done ? "megvan" : "hátravan")
                }
                if let next = lab.nextHabit(chain) {
                    ASplit {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(Fx.habitNext).font(.aSmall(11.5)).foregroundStyle(pal.graphite)
                            Text(next).font(.aHead(15)).foregroundStyle(pal.ink)
                        }
                    } trail: {
                        LabQuietButton(title: Fx.habitDone) { lab.toggleHabit(next) }.accessibilityLabel("\(next): \(Fx.habitDone)")
                    }
                    .padding(.vertical, 8)
                }
            }
        }
    }

    // MARK: Rutin

    private var rutin: some View {
        ASection(label: Fx.rutinLabel, summary: Fx.rutinWeek) {
            Button { lab.open(.outside(Fx.rutinLabel)) } label: {
                VStack(alignment: .leading, spacing: 10) {
                    ASplit(alignment: .firstTextBaseline) {
                        Text(Fx.rutinTitle).font(.sf(19, .semibold, relativeTo: .title3)).foregroundStyle(pal.ink)
                    } trail: {
                        AGlyph(kind: .chevron).frame(width: 9, height: 9)
                    }
                    StepDots(total: Fx.rutinWeeks, done: Fx.rutinCurrent - 1, current: Fx.rutinCurrent, color: pal.ink, track: pal.hair, size: 12, spacing: 4, square: true)
                    ASplit(alignment: .lastTextBaseline) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(Fx.weightNow).font(.aFig(32)).foregroundStyle(pal.ink)
                            Text(Fx.weightUnit).font(.aText(14)).foregroundStyle(pal.graphite)
                            Text(Fx.weightGoal).font(.aSmall()).foregroundStyle(pal.graphite).padding(.leading, 6)
                        }
                    } trail: {
                        Sparkline(values: Fx.weightTrend, color: pal.ink, lineWidth: 1.25).frame(width: 130, height: 38)
                    }
                }
                .padding(.vertical, 10)
                .overlay(alignment: .bottom) { ARule() }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            ForEach(Fx.rutinFigures, id: \.label) { figure in
                ASplit(alignment: .firstTextBaseline) {
                    Text(figure.label).font(.aText(14)).foregroundStyle(pal.graphite)
                } trail: {
                    Text(figure.value).font(.aFig(16)).foregroundStyle(pal.ink)
                }
                .aRow(minHeight: 40)
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Experts

    private var experts: some View {
        ASection(label: Fx.expertsTitle) {
            VStack(alignment: .leading, spacing: 6) {
                Text(Fx.expertLabel).font(.aSmall()).foregroundStyle(pal.graphite)
                Text("„\(Fx.experts[0].claim)”").font(.sf(17, .medium, relativeTo: .body)).foregroundStyle(pal.ink)
                HStack(spacing: 18) {
                    LabQuietButton(title: Fx.expertAnswer) { lab.open(.outside("\(Fx.expertLead) · \(Fx.expertAnswer)")) }
                    ALink(title: Fx.expertsMore) { lab.open(.experts) }
                }
                .padding(.top, 4)
            }
            .padding(.vertical, 10)
        }
    }

    // MARK: Timeline

    private var timeline: some View {
        ASection(label: Fx.timelineTitle) {
            ForEach(Fx.timeline) { moment in
                Button { tap(moment) } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Text(moment.time).font(.sf(14, .medium, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                            .frame(width: 46, alignment: .leading)
                        AMarkView(mark: markKind(moment), color: moment.kind == .workout ? pal.load : pal.ink, size: 10).padding(.top, 2)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(moment.title).font(.aText(15)).foregroundStyle(pal.ink)
                            Text(moment.detail).font(.aSmall()).foregroundStyle(pal.graphite)
                        }
                        Spacer(minLength: 0)
                    }
                    .aRow(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(moment.time), \(moment.title), \(moment.detail)")
            }
        }
    }

    private func markKind(_ m: Fx.Moment) -> AMark {
        switch m.kind {
        case .workout: .filled
        case .sleep: m.done ? .dot : .ring
        case .checkin: .ring
        case .meal: .hollow
        case .bedtime: .dash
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
