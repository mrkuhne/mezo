import SwiftUI

// C · Ma — three score bands with three hero figures, Boop's line like a coach's call, then the day in bands that
// alternate paper / inverted, the workout in a blue band with the poster action at its foot.

struct CMaScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(spacing: 0) {
                CHeader(title: Fx.dateTitle) {
                    CIconButton(.calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.ma)) }
                    CIconButton(.person, label: Fx.accountEyebrow) { lab.open(.account) }
                }
                switch lab.dataState {
                case .loading, .empty: CStatePanel(tab: .ma)
                case .offline, .error: CStatePanel(tab: .ma); content
                case .normal: content
                }
            }
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder private var content: some View {
        scoreBand(Fx.scores[0], kind: .inverse, art: "ink-force-arc", align: .trailing)
        scoreBand(Fx.scores[1], kind: .paper, art: "ink-sport-ridge", align: .bottomTrailing)
        scoreBand(Fx.scores[2], kind: .inverse, art: "ink-sleep-strata", align: .trailing)
        boopBand
        if !lab.learnDismissed { learningBand }
        kajaBand
        sportBand
        healthBand
        habitsBand
        rutinBand
        expertsBand
        timelineBand
    }

    // MARK: Scores

    private func scoreBand(_ s: Fx.Score, kind: CBandKind, art: String, align: Alignment) -> some View {
        CBand(kind, top: 22, bottom: 30, spacing: 6, art: { _ in InkArt(name: art, opacity: kind == .inverse ? 0.5 : 0.42, alignment: align).offset(y: kind == .paper ? 70 : 0) }) { p in
            Button { lab.open(.score(s.id)) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        CLabel(text: s.name, color: p.ink)
                        Spacer()
                        CGlyph(kind: .arrow, weight: 2.4).frame(width: 22, height: 14)
                    }
                    CHero(text: "\(s.value)", size: 124, color: cColor(s.sense, p))
                    Text(s.caption).font(.avenir(17, .medium, relativeTo: .body)).foregroundStyle(p.ink)
                    scoreBar(s, p).padding(.top, 6)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(s.name) \(s.value), \(s.caption)")
            .accessibilityHint("Megnyitja a részleteket")
        }
    }

    @ViewBuilder private func scoreBar(_ s: Fx.Score, _ p: Palette) -> some View {
        switch s.id {
        case "terheles":
            RangeBar(value: Double(s.value), band: s.band.map { Double($0.lowerBound)...Double($0.upperBound) }, top: 100,
                     color: p.load, track: p.hair, bandColor: p.load.opacity(0.32), weight: 12)
        case "regeneracio":
            RangeBar(value: Double(s.value), top: 100, color: p.recovery, track: p.hair, bandColor: .clear, weight: 12)
        default:
            SleepStrata(stages: Fx.sleepStages, color: p.ink).frame(height: 16)
        }
    }

    // MARK: Boop

    private var boopBand: some View {
        CBand(.paper, top: 30, bottom: 30, art: { _ in InkArt(name: "ink-sport-wind", opacity: 0.16, alignment: .topTrailing) }) { p in
            HStack(spacing: 10) {
                BoopMark(state: .jelen, color: p.ink).frame(width: 34, height: 34)
                CLabel(text: Fx.boopEyebrow, color: p.ink)
                Spacer()
                Text(Fx.boopTime).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(p.graphite)
            }
            CHero(text: Fx.boopHeadline, size: 50, lines: 2)
            Text(Fx.boopBody).font(.avenir(19, .demi, relativeTo: .body)).lineSpacing(5).foregroundStyle(p.ink)
            CLink(Fx.boopTalk) { lab.open(.boop) }
            CRule()
            Button { lab.open(.yesterday) } label: {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Fx.yesterdayTitle).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(p.ink)
                        Text(Fx.yesterdayPreview).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(p.graphite)
                    }
                    Spacer()
                    CGlyph(kind: .arrow).frame(width: 20, height: 14)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(Fx.yesterdayTitle). \(Fx.yesterdayPreview)")
        }
    }

    // MARK: Weekly learning

    private var learningBand: some View {
        CBand(.inverse, art: { _ in InkArt(name: "ink-force-smear", opacity: 0.4, alignment: .trailing) }) { p in
            HStack(alignment: .firstTextBaseline) {
                CLabel(text: Fx.learnEyebrow, color: p.ink)
                Spacer()
                Text(Fx.learnRange).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(p.graphite)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                CHero(text: Fx.learnStep, size: 100, color: p.load)
                Text(Fx.learnUnit).font(.avenir(20, .medium, relativeTo: .title3)).foregroundStyle(p.ink)
            }
            Text(Fx.learnHeadline).font(.avenir(19, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
            Text("\(Fx.learnOld) → \(Fx.learnNew)").font(.avenir(16, relativeTo: .callout)).foregroundStyle(p.graphite)
            HStack(spacing: 5) {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 6) {
                        Rectangle().fill(Fx.learnGoodDays[i] ? p.load : Color.clear).frame(height: 40)
                            .overlay(Rectangle().strokeBorder(Fx.learnGoodDays[i] ? p.load : p.hair, lineWidth: 2))
                        Text(Fx.learnDayLetters[i]).font(.avenir(12, .demi, relativeTo: .caption))
                            .foregroundStyle(Fx.learnGoodDays[i] ? p.ink : p.faint)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore).accessibilityLabel(Fx.learnGoodLabel)
            Text(Fx.learnNote).font(.avenir(16, relativeTo: .callout)).foregroundStyle(p.ink)
            HStack(spacing: 14) {
                CLink(Fx.learnOpen) { lab.open(.outside(Fx.learnEyebrow)) }
                CButton(Fx.learnDismiss, style: .quiet) { withAnimation(.easeInOut(duration: 0.3)) { lab.learnDismissed = true } }
            }
        }
    }

    // MARK: A mai napod

    private var kajaBand: some View {
        CBand(.paper, top: 30, bottom: 30) { p in
            CTitle(text: Fx.dayTitle, size: 40)
            Button { lab.open(.outside(Fx.kajaLabel)) } label: {
                HStack(alignment: .firstTextBaseline) {
                    CLabel(text: Fx.kajaLabel, color: p.ink)
                    Spacer()
                    Text(Fx.kajaScore).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(p.ink)
                    CGlyph(kind: .arrow).frame(width: 20, height: 14)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(Fx.kajaLabel), \(Fx.kajaScore)")
            .padding(.top, 8)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                CHero(text: "\(Fx.kcalSoFar)", size: 72)
                Text("/ 2 400 kcal").font(.avenir(18, relativeTo: .body)).foregroundStyle(p.graphite)
            }
            RangeBar(value: Double(Fx.kcalSoFar), top: Double(Fx.kcalTarget), color: p.ink, track: p.hair, bandColor: .clear, weight: 12)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
            layout {
                ForEach(Fx.macros, id: \.name) { macro in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(macro.grams) g").font(.avenir(20, .demi, relativeTo: .title3)).foregroundStyle(p.ink)
                        Text(macro.name).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(p.graphite)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var sportBand: some View {
        CBand(.blue, top: 28, bottom: 0, art: { _ in InkArt(name: "ink-force-burst", opacity: 0.55, alignment: .trailing) }) { p in
            Button { lab.tab = .edzes } label: {
                HStack(alignment: .firstTextBaseline) {
                    CLabel(text: Fx.sportLabel, color: p.ink)
                    Spacer()
                    Text(Fx.sessionTime).font(.condensed(34, .heavy, relativeTo: .title)).foregroundStyle(p.ink)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(Fx.sportLabel), \(Fx.sessionTime), \(Fx.sessionTitle)")
            CHero(text: Fx.sessionTitle, size: 76, lines: 2)
            Text(Fx.sessionDetail).font(.avenir(18, .medium, relativeTo: .body)).foregroundStyle(p.ink)
            HStack(alignment: .firstTextBaseline) {
                Text(Fx.stepsText).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(p.ink)
                Spacer()
                Text("/ 10 000").font(.avenir(14, relativeTo: .footnote)).foregroundStyle(p.graphite)
            }
            .padding(.top, 6)
            RangeBar(value: Double(Fx.steps), top: Double(Fx.stepsGoal), color: p.ink, track: p.hair, bandColor: .clear, weight: 12)
                .padding(.bottom, 14)
            CActionBar(title: "\(lab.workoutButton)", fill: p.inverse, text: p.onInverse) { lab.startWorkout() }
                .padding(.horizontal, -22)
        }
    }

    private var healthBand: some View {
        CBand(.paper, top: 28, bottom: 30) { p in
            Button { lab.tab = .test } label: {
                HStack(alignment: .firstTextBaseline) {
                    CLabel(text: Fx.healthLabel, color: p.ink)
                    Spacer()
                    CGlyph(kind: .arrow).frame(width: 20, height: 14)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(Fx.healthLabel), \(Fx.healthCount) \(Fx.healthWord)")
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                CHero(text: Fx.healthCount, size: 88, color: p.recovery)
                Text(Fx.healthWord).font(.avenir(22, .medium, relativeTo: .title3)).foregroundStyle(p.ink)
            }
            CBlocks(total: 9, done: 9, color: p.recovery, track: p.hair, height: 14, spacing: 4)
            Text(Fx.healthHeadline).font(.avenir(19, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
            Text(Fx.healthSub).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(p.graphite)
        }
    }

    // MARK: Habits

    private var habitsBand: some View {
        CBand(.inverse) { p in
            CTitle(text: Fx.habitsTitle, size: 40)
            ForEach(Array(Fx.chains.enumerated()), id: \.offset) { index, chain in
                if index > 0 { CRule().padding(.vertical, 6) }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(chain.name).font(.avenir(19, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
                    Spacer(minLength: 6)
                    CHero(text: "\(lab.doneCount(chain))/\(chain.habits.count)", size: 52, color: p.recovery)
                    Text("· \(chain.streak) nap").font(.avenir(14, relativeTo: .footnote)).foregroundStyle(p.graphite)
                }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(chain.habits, id: \.title) { habit in
                        let done = lab.isHabitDone(habit.title)
                        Button { lab.toggleHabit(habit.title) } label: {
                            HStack(spacing: 14) {
                                CCheck(done: done, tint: p.recovery)
                                Text(habit.title).font(.avenir(17, relativeTo: .callout))
                                    .foregroundStyle(done ? p.graphite : p.ink).strikethrough(done, color: p.faint)
                                Spacer()
                            }
                            .frame(minHeight: 46).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(habit.title).accessibilityValue(done ? "megvan" : "hátravan")
                    }
                }
                if let next = lab.nextHabit(chain) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            CLabel(text: Fx.habitNext)
                            Text(next).font(.avenir(18, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
                        }
                        Spacer(minLength: 6)
                        CButton(Fx.habitDone, style: .blue) { lab.toggleHabit(next) }
                    }
                    .padding(.top, 6)
                }
            }
        }
    }

    // MARK: Rutin

    private var rutinBand: some View {
        CBand(.paper, art: { _ in InkArt(name: "ink-force-arc-2", opacity: 0.35, alignment: .bottomTrailing) }) { p in
            HStack(alignment: .firstTextBaseline) {
                CLabel(text: Fx.rutinLabel, color: p.ink)
                Spacer()
                Text(Fx.rutinWeek).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(p.ink)
            }
            Button { lab.open(.outside(Fx.rutinLabel)) } label: {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        CTitle(text: Fx.rutinTitle, size: 44)
                        Spacer()
                        CGlyph(kind: .arrow).frame(width: 20, height: 14)
                    }
                    CBlocks(total: Fx.rutinWeeks, done: Fx.rutinCurrent - 1, current: Fx.rutinCurrent, color: p.load, track: p.hair, height: 18, spacing: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Fx.rutinTitle), \(Fx.rutinWeek)")
            HStack(alignment: .lastTextBaseline, spacing: 10) {
                CHero(text: Fx.weightNow, size: 96)
                Text(Fx.weightUnit).font(.avenir(20, relativeTo: .title3)).foregroundStyle(p.graphite)
                Sparkline(values: Fx.weightTrend, color: p.ink, lineWidth: 2).frame(height: 56)
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("\(Fx.weightNow) \(Fx.weightUnit)")
            HStack(spacing: 8) {
                Rectangle().fill(p.recovery).frame(width: 12, height: 12)
                Text(Fx.weightGoal).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(p.ink)
            }
            VStack(spacing: 0) {
                ForEach(Fx.rutinFigures, id: \.label) { figure in
                    CRule()
                    HStack(alignment: .firstTextBaseline) {
                        Text(figure.label).font(.avenir(16, relativeTo: .callout)).foregroundStyle(p.graphite)
                        Spacer(minLength: 8)
                        Text(figure.value).font(.avenir(22, .demi, relativeTo: .title3)).foregroundStyle(p.ink)
                    }
                    .frame(minHeight: 48)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    // MARK: Experts

    private var expertsBand: some View {
        CBand(.inverse) { p in
            CTitle(text: Fx.expertsTitle, size: 40)
            Text(Fx.expertLabel).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(p.graphite)
            Text("„\(Fx.experts[0].claim)”").font(.avenir(24, .demi, relativeTo: .title2)).lineSpacing(4).foregroundStyle(p.ink)
            HStack(spacing: 14) {
                CButton(Fx.expertAnswer, style: .blue) { lab.open(.outside("\(Fx.expertLead) · \(Fx.expertAnswer)")) }
                CLink(Fx.expertsMore) { lab.open(.experts) }
            }
        }
    }

    // MARK: Timeline

    private var timelineBand: some View {
        CBand(.paper, bottom: 40) { p in
            CTitle(text: Fx.timelineTitle, size: 40)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Fx.timeline) { moment in
                    Button { tap(moment) } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Text(moment.time).font(.avenir(14, .demi, relativeTo: .footnote)).monospacedDigit().foregroundStyle(p.graphite)
                                .frame(width: 46, alignment: .leading).padding(.top, 2)
                            ZStack(alignment: .top) {
                                Rectangle().fill(p.ink).frame(width: 2)
                                mark(moment, p).frame(width: 16, height: 16).padding(.top, 2).background(p.paper)
                            }
                            .frame(width: 16)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(moment.title).font(.avenir(17, .demi, relativeTo: .callout)).foregroundStyle(p.ink)
                                Text(moment.detail).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(p.graphite)
                            }
                            .padding(.bottom, 18)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(moment.time), \(moment.title), \(moment.detail)")
                }
            }
            .padding(.top, 6)
        }
    }

    @ViewBuilder private func mark(_ moment: Fx.Moment, _ p: Palette) -> some View {
        switch moment.kind {
        case .workout: Rectangle().fill(p.load)
        case .sleep, .bedtime:
            Circle().fill(moment.done ? p.ink : p.paper).overlay(Circle().strokeBorder(p.ink, lineWidth: 2))
        case .checkin: Circle().strokeBorder(p.recovery, lineWidth: 3)
        case .meal: Rectangle().strokeBorder(p.ink, lineWidth: 2).rotationEffect(.degrees(45)).scaleEffect(0.75)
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
