import SwiftUI

// E · Ma — the front page: masthead, the lead story (Boop's message), the figures table, then the rubrics.

struct EMaScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 28) {
                EMasthead(title: LabTab.ma.title, dateline: [Fx.dateTitle, "\(Fx.dayOfYear). nap", "\(Fx.healthCount) \(Fx.healthWord)"]) {
                    EIconButton(symbol: "calendar", label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.ma)) }
                    EIconButton(symbol: "person", label: Fx.accountEyebrow) { lab.open(.account) }
                }
                switch lab.dataState {
                case .loading, .empty: EStatePanel(tab: .ma)
                case .offline, .error: EStatePanel(tab: .ma); content
                case .normal: content
                }
            }
            .padding(.bottom, 30)
        }
    }

    @ViewBuilder private var content: some View {
        story
        scores
        if !lab.learnDismissed { learning }
        today
        habits
        rutin
        experts
        timeline
    }

    private func tint(_ s: Sense) -> Color { s == .load ? pal.load : s == .recovery ? pal.recovery : pal.ink }

    // MARK: Lead story

    private var story: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                ECaps(Fx.boopEyebrow)
                ECaps("· \(Fx.boopTime)", color: pal.graphite)
                Spacer()
                BoopMark(state: .jelen, color: pal.ink).frame(width: 30, height: 30).accessibilityHidden(true)
            }
            Text(Fx.boopHeadline).font(.serif(42, .bold, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Text(Fx.boopLines[0]).font(.serif(20, .regular, relativeTo: .title3)).italic().foregroundStyle(pal.graphite)
                .fixedSize(horizontal: false, vertical: true)
            ERule(weight: .hair)
            layout {
                VStack(alignment: .leading, spacing: 5) {
                    ZStack {
                        pal.plate
                        InkArt(name: "ink-halftone")
                    }
                    .frame(width: typeSize.isAccessibilitySize ? nil : 138, height: 140).clipped()
                    .overlay(Rectangle().strokeBorder(pal.ink, lineWidth: 1))
                    .accessibilityHidden(true)
                    Text("\(Fx.scores[1].name) \(Fx.scores[1].value) · \(Fx.scores[1].caption)")
                        .font(.sf(11, .regular, relativeTo: .caption2)).foregroundStyle(pal.graphite)
                        .frame(width: typeSize.isAccessibilitySize ? nil : 138, alignment: .leading)
                }
                Text(Fx.boopLines.dropFirst().joined(separator: " ")).font(.serif(18, .regular, relativeTo: .body)).lineSpacing(5)
                    .foregroundStyle(pal.ink).fixedSize(horizontal: false, vertical: true)
            }
            ELink(title: Fx.boopTalk) { lab.open(.boop) }
            ERule(weight: .hair)
            Button { lab.open(.yesterday) } label: {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        ECaps(Fx.yesterdayTitle)
                        Text(Fx.yesterdayPreview).font(.serif(17, .regular, relativeTo: .body)).italic().foregroundStyle(pal.graphite)
                    }
                    Spacer()
                    Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(pal.ink)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Fx.yesterdayTitle). \(Fx.yesterdayPreview)")
        }
        .padding(.horizontal, eMargin)
    }

    // MARK: Figures table

    private var scores: some View {
        let acc = typeSize.isAccessibilitySize
        let layout = acc ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return VStack(spacing: 0) {
            ERule(weight: .thick)
            layout {
                ForEach(Array(Fx.scores.enumerated()), id: \.offset) { i, score in
                    if i > 0 && !acc { Rectangle().fill(pal.faint.opacity(0.7)).frame(width: 1) }
                    if i > 0 && acc { ERule(weight: .hair) }
                    Button { lab.open(.score(score.id)) } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            ECaps(score.name, size: 11, color: pal.ink)
                            Text("\(score.value)").font(.serif(54, .bold, relativeTo: .largeTitle)).monospacedDigit()
                                .foregroundStyle(tint(score.sense)).lineLimit(1).minimumScaleFactor(0.6)
                            if let band = score.band {
                                RangeBar(value: Double(score.value), band: Double(band.lowerBound)...Double(band.upperBound), top: 100,
                                         color: tint(score.sense), track: pal.ink.opacity(0.4), bandColor: pal.loadTint, filled: false, weight: 9)
                                    .frame(height: 12)
                            } else {
                                EInkBar(value: Double(score.value) / 100, color: tint(score.sense), height: 9, hatched: score.sense == .neutral)
                            }
                            Text(score.caption).font(.sf(13, .regular, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                        }
                        .padding(.vertical, 12).padding(.leading, i > 0 && !acc ? 10 : 0).padding(.trailing, acc ? 0 : 8)
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(score.name) \(score.value), \(score.caption)")
                    .accessibilityHint("Megnyitja a részleteket")
                }
            }
            .fixedSize(horizontal: false, vertical: !acc)
            ERule(weight: .thin)
        }
        .padding(.horizontal, eMargin)
    }

    // MARK: Weekly learning

    private var learning: some View {
        ESection(title: Fx.learnEyebrow, note: Fx.learnRange) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Fx.learnStep).font(.serif(54, .bold, relativeTo: .largeTitle)).monospacedDigit().foregroundStyle(pal.ink)
                Text(Fx.learnUnit).font(.serif(20, .regular, relativeTo: .title3)).foregroundStyle(pal.graphite)
            }
            Text(Fx.learnHeadline).font(.serif(22, .bold, relativeTo: .title3)).foregroundStyle(pal.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(Fx.learnOld) → \(Fx.learnNew)").font(.sf(15, .semibold, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
            // Seven days as a small printed strip: a screened block is a good day, an empty hatched one is not.
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 5) {
                        ZStack {
                            if Fx.learnGoodDays[i] { Halftone(level: 0.95, mode: .flat, pitch: 4, color: pal.ink) }
                            else { Hatch(spacing: 5, color: pal.faint, lineWidth: 0.8) }
                        }
                        .frame(height: 34).clipped().overlay(Rectangle().strokeBorder(pal.ink, lineWidth: 1))
                        ECaps(Fx.learnDayLetters[i], size: 11, color: Fx.learnGoodDays[i] ? pal.ink : pal.graphite)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore).accessibilityLabel(Fx.learnGoodLabel)
            Text(Fx.learnNote).font(.serif(17, .regular, relativeTo: .body)).italic().foregroundStyle(pal.graphite)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 22) {
                ELink(title: Fx.learnOpen) { lab.open(.outside(Fx.learnEyebrow)) }
                Button(Fx.learnDismiss) { withAnimation(.easeInOut(duration: 0.3)) { lab.learnDismissed = true } }
                    .font(.serif(17, .regular, relativeTo: .body)).foregroundStyle(pal.graphite).frame(minHeight: 44)
            }
        }
    }

    // MARK: A mai napod

    private var today: some View {
        ESection(title: Fx.dayTitle) {
            VStack(alignment: .leading, spacing: 0) {
                // Kaja
                head(Fx.kajaLabel, Fx.kajaScore) { lab.open(.outside(Fx.kajaLabel)) }
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(Fx.kcalSoFar) / 2 400 kcal").font(.serif(28, .bold, relativeTo: .title)).monospacedDigit().foregroundStyle(pal.ink)
                    EInkBar(value: Double(Fx.kcalSoFar) / Double(Fx.kcalTarget), height: 12)
                    EFactRow(items: Fx.macros.map { (value: "\($0.grams) g", label: $0.name) }, size: 22)
                }
                .padding(.bottom, 16)
                ERule(weight: .hair)
                // Sport
                head(Fx.sportLabel, Fx.sessionTime) { lab.tab = .edzes }
                VStack(alignment: .leading, spacing: 10) {
                    Text(Fx.sessionTitle).font(.serif(30, .bold, relativeTo: .title)).foregroundStyle(pal.ink)
                    Text(Fx.sessionDetail).font(.sf(15, .regular, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                    LabPrimaryButton(title: lab.workoutButton) { lab.startWorkout() }
                    HStack(alignment: .firstTextBaseline) {
                        Text(Fx.stepsText).font(.serif(19, .bold, relativeTo: .headline)).monospacedDigit().foregroundStyle(pal.ink)
                        Spacer()
                        Text("/ 10 000").font(.sf(13, .regular, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                    }
                    EInkBar(value: Double(Fx.steps) / Double(Fx.stepsGoal), color: pal.load, height: 12)
                }
                .padding(.bottom, 16)
                ERule(weight: .hair)
                // Egészség
                head(Fx.healthLabel, "\(Fx.healthCount) \(Fx.healthWord)") { lab.tab = .test }
                VStack(alignment: .leading, spacing: 10) {
                    Text(Fx.healthHeadline).font(.serif(22, .bold, relativeTo: .title3)).foregroundStyle(pal.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        StepDots(total: 9, done: 9, color: pal.recovery, track: pal.hair, size: 9, spacing: 6, square: true)
                    }
                    Text(Fx.healthSub).font(.serif(17, .regular, relativeTo: .body)).foregroundStyle(pal.graphite)
                }
            }
        }
    }

    private func head(_ name: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline) {
                ECaps(name, size: 12)
                Spacer(minLength: 8)
                Text(value).font(.sf(15, .bold, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                Image(systemName: "arrow.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(pal.ink)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name), \(value)")
    }

    // MARK: Habits

    private var habits: some View {
        ESection(title: Fx.habitsTitle) {
            EGrid(items: Fx.chains.map { chain in AnyView(chainView(chain)) })
        }
    }

    private func chainView(_ chain: Fx.Chain) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(chain.name).font(.serif(20, .bold, relativeTo: .title3)).foregroundStyle(pal.ink)
            HStack(spacing: 6) {
                Text("\(lab.doneCount(chain))/\(chain.habits.count)").font(.sf(13, .bold, relativeTo: .footnote)).foregroundStyle(pal.ink)
                Text("· \(chain.streak) nap").font(.sf(13, .regular, relativeTo: .footnote)).foregroundStyle(pal.graphite)
            }
            ForEach(chain.habits, id: \.title) { habit in
                let done = lab.isHabitDone(habit.title)
                Button { lab.toggleHabit(habit.title) } label: {
                    HStack(alignment: .top, spacing: 8) {
                        ETick(on: done, color: done ? pal.recovery : pal.ink, size: 18).padding(.top, 3)
                        Text(habit.title).font(.serif(16, .regular, relativeTo: .callout)).strikethrough(done, color: pal.faint)
                            .foregroundStyle(done ? pal.graphite : pal.ink).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(habit.title).accessibilityValue(done ? "megvan" : "hátravan")
                .accessibilityAddTraits(.isButton)
            }
            if let next = lab.nextHabit(chain) {
                VStack(alignment: .leading, spacing: 4) {
                    ERule(weight: .hair)
                    ECaps(Fx.habitNext, size: 10.5, color: pal.graphite)
                    Text(next).font(.serif(16, .semibold, relativeTo: .callout)).foregroundStyle(pal.ink)
                    LabQuietButton(title: Fx.habitDone) { lab.toggleHabit(next) }
                }
                .padding(.top, 4)
            }
        }
    }

    // MARK: Rutin

    private var rutin: some View {
        ESection(title: Fx.rutinLabel, note: Fx.rutinWeek) {
            Button { lab.open(.outside(Fx.rutinLabel)) } label: {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(Fx.rutinTitle).font(.serif(28, .bold, relativeTo: .title)).foregroundStyle(pal.ink)
                        Spacer()
                        Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(pal.ink)
                    }
                    StepDots(total: Fx.rutinWeeks, done: Fx.rutinCurrent - 1, current: Fx.rutinCurrent, color: pal.recovery,
                             track: pal.ink.opacity(0.25), size: 11, spacing: 6, square: true)
                    HStack(alignment: .lastTextBaseline, spacing: 14) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(Fx.weightNow).font(.serif(50, .bold, relativeTo: .largeTitle)).monospacedDigit().foregroundStyle(pal.ink)
                            Text(Fx.weightUnit).font(.serif(18, .regular, relativeTo: .body)).foregroundStyle(pal.graphite)
                        }
                        Sparkline(values: Fx.weightTrend, color: pal.ink, lineWidth: 1.4, scatter: false).frame(height: 48)
                    }
                    ECaps(Fx.weightGoal, size: 12, color: pal.recovery)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            EFactRow(items: Fx.rutinFigures.map { (value: $0.value, label: $0.label) }, size: 24)
        }
    }

    // MARK: Experts

    private var experts: some View {
        ESection(title: Fx.expertsTitle) {
            ECaps(Fx.expertLabel, color: pal.graphite)
            Text("„\(Fx.experts[0].claim)”").font(.serif(24, .semibold, relativeTo: .title2)).italic().lineSpacing(3)
                .foregroundStyle(pal.ink).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 20) {
                LabQuietButton(title: Fx.expertAnswer) { lab.open(.outside("\(Fx.expertLead) · \(Fx.expertAnswer)")) }
                ELink(title: Fx.expertsMore) { lab.open(.experts) }
            }
        }
    }

    // MARK: Timeline — the day's schedule

    private var timeline: some View {
        ESection(title: Fx.timelineTitle) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(Fx.timeline.enumerated()), id: \.offset) { i, moment in
                    if i > 0 { ERule(weight: .hair) }
                    Button { tap(moment) } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Text(moment.time).font(.sf(15, .bold, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                                .frame(width: typeSize.isAccessibilitySize ? 70 : 52, alignment: .leading)
                            mark(moment).frame(width: 14, height: 14).padding(.top, 4)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(moment.title).font(.serif(18, .semibold, relativeTo: .headline)).foregroundStyle(pal.ink)
                                Text(moment.detail).font(.sf(13.5, .regular, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 9).frame(minHeight: 44).contentShape(Rectangle())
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
        case .sleep, .bedtime: Circle().fill(moment.done ? pal.ink : Color.clear).overlay(Circle().strokeBorder(pal.ink, lineWidth: 1.5))
        case .checkin: Rectangle().strokeBorder(pal.recovery, lineWidth: 2)
        case .meal: Rectangle().strokeBorder(pal.ink, lineWidth: 1.5).rotationEffect(.degrees(45)).scaleEffect(0.7)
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
