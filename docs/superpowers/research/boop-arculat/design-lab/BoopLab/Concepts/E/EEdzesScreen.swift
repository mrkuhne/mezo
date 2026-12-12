import SwiftUI

// E · Edzés — the sports page: results table, today's workout as the lead story, the block, the week's gauges, muscles.

struct EEdzesScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 28) {
                EMasthead(title: LabTab.edzes.title, dateline: lab.isToday(.edzes) ? [lab.dateLine(.edzes), Fx.posterBadge] : [lab.dateLine(.edzes)]) {
                    EIconButton(symbol: "calendar", label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.edzes)) }
                }
                switch lab.dataState {
                case .loading: EStatePanel(tab: .edzes)
                case .empty: EStatePanel(tab: .edzes); build
                case .offline, .error: EStatePanel(tab: .edzes); content
                case .normal: content
                }
            }
            .padding(.bottom, 30)
        }
    }

    @ViewBuilder private var content: some View {
        week
        if lab.isToday(.edzes) { workout } else { dayCard }
        block
        free
        weekGauges
        muscles
    }

    private var build: some View {
        ESection(title: Fx.mezoLabel) {
            Text(Fx.edzesBuildTitle).font(.serif(34, .bold, relativeTo: .largeTitle)).foregroundStyle(pal.ink).fixedSize(horizontal: false, vertical: true)
            Text(Fx.edzesBuildText).font(.serif(18, .regular, relativeTo: .body)).lineSpacing(4).foregroundStyle(pal.ink)
        }
    }

    // MARK: Week strip — two layers, told apart by shape (square = terem, circle = sport)

    private var week: some View {
        VStack(alignment: .leading, spacing: 8) {
            EWeekStrip(tab: .edzes, allowFuture: true, minHeight: 100) { i, selected in
                let c = selected ? pal.onInverse : pal.ink
                VStack(spacing: 6) {
                    gymMark(Fx.gymWeek[i], c)
                    sportMark(Fx.sportWeek[i], c)
                }
            }
            // One row when it fits; at large type the three keys stack instead of splitting words.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    legend(square: true, Fx.legendGym)
                    legend(square: false, Fx.legendSport)
                    Spacer(minLength: 8)
                    plannedKey
                }
                VStack(alignment: .leading, spacing: 6) {
                    legend(square: true, Fx.legendGym)
                    legend(square: false, Fx.legendSport)
                    plannedKey
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, eMargin)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private func gymMark(_ m: Fx.DayMark, _ c: Color) -> some View {
        switch m {
        case .done: Rectangle().fill(c).frame(width: 14, height: 14)
        case .planned: Rectangle().strokeBorder(c, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])).frame(width: 14, height: 14)
        case .missed: ZStack { Rectangle().strokeBorder(c, lineWidth: 1.2); Hatch(spacing: 3, color: c, lineWidth: 1) }.frame(width: 14, height: 14)
        case .rest: Rectangle().fill(c.opacity(0.5)).frame(width: 10, height: 1.5).frame(height: 14)
        }
    }
    @ViewBuilder private func sportMark(_ m: Fx.DayMark, _ c: Color) -> some View {
        switch m {
        case .done: Circle().fill(c).frame(width: 14, height: 14)
        case .planned: Circle().strokeBorder(c, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])).frame(width: 14, height: 14)
        case .missed: Circle().strokeBorder(c, lineWidth: 1.2).frame(width: 14, height: 14)
        case .rest: Rectangle().fill(c.opacity(0.5)).frame(width: 10, height: 1.5).frame(height: 14)
        }
    }
    private func legend(square: Bool, _ text: String) -> some View {
        HStack(spacing: 6) {
            if square { Rectangle().fill(pal.ink).frame(width: 11, height: 11) } else { Circle().fill(pal.ink).frame(width: 11, height: 11) }
            ECaps(text, size: 10.5, color: pal.graphite).lineLimit(1)
        }
        .fixedSize()
    }
    private var plannedKey: some View {
        HStack(spacing: 6) {
            Rectangle().strokeBorder(pal.ink, style: StrokeStyle(lineWidth: 1.2, dash: [2, 2])).frame(width: 11, height: 11)
            ECaps("Tervezve", size: 10.5, color: pal.graphite).lineLimit(1)
        }
        .fixedSize()
    }

    // MARK: Another day

    @ViewBuilder private var dayCard: some View {
        let i = lab.selectedDay(.edzes)
        ESection(title: LabState.dayNames[i], note: "december \(Fx.weekNumbers[i]).") {
            Text(Fx.weekGymNames[i]).font(.serif(38, .bold, relativeTo: .largeTitle)).foregroundStyle(pal.ink).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) { Rectangle().fill(pal.ink).frame(width: 11, height: 11); Text(Fx.dayLine(i)).font(.serif(18, .regular, relativeTo: .body)).foregroundStyle(pal.ink) }
            if let sport = Fx.sportLine(i) {
                HStack(spacing: 8) { Circle().fill(pal.ink).frame(width: 11, height: 11); Text(sport).font(.serif(18, .regular, relativeTo: .body)).foregroundStyle(pal.ink) }
            }
            HStack(spacing: 20) {
                ELink(title: Fx.dayMovement) { lab.open(.outside(Fx.dayMovement)) }
                LabQuietButton(title: Fx.backToToday) { withAnimation(.snappy(duration: 0.25)) { lab.day[.edzes] = nil } }
            }
        }
    }

    // MARK: Today's workout — the lead story

    private var workout: some View {
        ESection(title: Fx.posterEyebrow, note: Fx.posterBadge) {
            Text(Fx.sessionTitle).font(.serif(46, .bold, relativeTo: .largeTitle)).foregroundStyle(pal.ink).fixedSize(horizontal: false, vertical: true)
            Text(Fx.posterFocus).font(.serif(21, .regular, relativeTo: .title3)).italic().foregroundStyle(pal.graphite)
            ZStack {
                pal.plate
                InkArt(name: "ink-brayer")
            }
            .frame(height: 120).clipped().overlay(Rectangle().strokeBorder(pal.ink, lineWidth: 1)).accessibilityHidden(true)
            EFactRow(items: Fx.posterFacts.map { (value: $0.value, label: $0.label) }, size: 30)
            LabPrimaryButton(title: lab.workoutButton, sense: .load) { lab.startWorkout() }
            if lab.workout == .running {
                HStack(spacing: 12) {
                    EInkBar(value: lab.workoutProgress, color: pal.load, height: 12)
                    Text("\(Int((lab.workoutProgress * 100).rounded())) % megvan").font(.sf(14, .bold, relativeTo: .subheadline))
                        .foregroundStyle(pal.ink).fixedSize()
                }
            }
            ELink(title: Fx.otherDay) { lab.open(.otherDay) }
        }
    }

    // MARK: Block

    private var block: some View {
        ESection(title: Fx.mezoLabel, note: Fx.mezoWeek) {
            Button { lab.open(.outside(Fx.mezoLabel)) } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(Fx.mezoTitle).font(.serif(28, .bold, relativeTo: .title)).foregroundStyle(pal.ink)
                        Spacer()
                        Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(pal.ink)
                    }
                    Text(Fx.mezoSub).font(.sf(14, .regular, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                    WeekBars(loads: Fx.mezoLoads, current: Fx.mezoCurrent, color: pal.load, track: pal.hair, corner: 0, spacing: 6).frame(height: 70)
                    HStack(spacing: 8) {
                        ECaps(Fx.mezoWeek, size: 11, color: pal.graphite)
                        Text(Fx.mezoPhases[Fx.mezoCurrent - 1]).font(.serif(18, .bold, relativeTo: .headline)).foregroundStyle(pal.load)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Fx.mezoLabel), \(Fx.mezoTitle), \(Fx.mezoWeek), \(Fx.mezoPhases[Fx.mezoCurrent - 1])")
        }
    }

    // MARK: Free cards

    private var free: some View {
        ESection(title: Fx.freeEyebrow) {
            EGrid(items: Fx.freeCards.map { card in
                AnyView(VStack(alignment: .leading, spacing: 8) {
                    Text(card.title).font(.serif(21, .bold, relativeTo: .title3)).foregroundStyle(pal.ink)
                    Text(card.text).font(.serif(16, .regular, relativeTo: .callout)).foregroundStyle(pal.graphite).fixedSize(horizontal: false, vertical: true)
                    LabQuietButton(title: card.action) { lab.open(.outside(card.title)) }
                })
            })
        }
    }

    // MARK: A heted

    private var weekGauges: some View {
        ESection(title: Fx.weekTitle) {
            EGrid(items: Fx.loadGauges.map { g in
                AnyView(VStack(alignment: .leading, spacing: 6) {
                    ECaps(g.eyebrow, size: 10.5, color: pal.graphite)
                    Text(g.status).font(.serif(24, .bold, relativeTo: .title2)).foregroundStyle(pal.ink)
                    Text("\(g.value)").font(.serif(34, .bold, relativeTo: .title)).monospacedDigit().foregroundStyle(pal.load)
                    RangeBar(value: Double(g.value), band: Double(g.band.lowerBound)...Double(g.band.upperBound), top: Double(g.top),
                             color: pal.load, track: pal.ink.opacity(0.4), bandColor: pal.loadTint, filled: false, weight: 12).frame(height: 16)
                    Text(Fx.bandCaption(g)).font(.sf(12, .regular, relativeTo: .caption)).foregroundStyle(pal.graphite)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(g.eyebrow), \(g.status), \(g.value). \(Fx.bandCaption(g))"))
            })
            VStack(alignment: .leading, spacing: 8) {
                ECaps(Fx.sportWeekEyebrow)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(Fx.sportDone)").font(.serif(40, .bold, relativeTo: .largeTitle)).monospacedDigit().foregroundStyle(pal.ink)
                    Text(Fx.sportOf).font(.serif(19, .regular, relativeTo: .body)).foregroundStyle(pal.graphite)
                }
                VStack(spacing: 0) {
                    ERule(weight: .thin)
                    ForEach(Array(Fx.sportRows.enumerated()), id: \.offset) { i, r in
                        if i > 0 { ERule(weight: .hair) }
                        HStack(spacing: 10) {
                            if r.done { Circle().fill(pal.ink).frame(width: 12, height: 12) }
                            else { Circle().strokeBorder(pal.ink, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])).frame(width: 12, height: 12) }
                            Text(r.name).font(.serif(18, .semibold, relativeTo: .headline)).foregroundStyle(pal.ink)
                            Spacer(minLength: 6)
                            Text(r.when).font(.sf(14, .regular, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                            Text(r.done ? Fx.done : "Tervezve").font(.sf(12, .bold, relativeTo: .caption)).textCase(.uppercase).tracking(0.8)
                                .foregroundStyle(pal.ink).fixedSize()
                        }
                        .frame(minHeight: 44)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(r.name), \(r.when), \(r.done ? Fx.done : "tervezve")")
                    }
                    ERule(weight: .thin)
                }
                HStack(spacing: 20) {
                    ELink(title: Fx.details) { lab.open(.outside(Fx.sportWeekEyebrow)) }
                    LabQuietButton(title: Fx.record) { lab.open(.outside(Fx.record)) }
                }
            }
        }
    }

    // MARK: Muscles

    private var muscles: some View {
        ESection(title: Fx.musclesTitle) {
            HStack(spacing: 18) {
                HStack(spacing: 6) { Rectangle().fill(pal.ink).frame(width: 18, height: 10); ECaps(Fx.legendGym, size: 10.5, color: pal.graphite) }
                HStack(spacing: 6) {
                    ZStack { Rectangle().strokeBorder(pal.ink, lineWidth: 1); Hatch(spacing: 3, color: pal.ink, lineWidth: 1) }.frame(width: 18, height: 10)
                    ECaps(Fx.legendSport, size: 10.5, color: pal.graphite)
                }
            }
            .accessibilityElement(children: .combine)
            EGrid(items: Fx.muscles.map { m in
                AnyView(VStack(alignment: .leading, spacing: 5) {
                    Text(m.name).font(.serif(19, .bold, relativeTo: .headline)).foregroundStyle(pal.ink)
                    Text("\(m.level) % terhelés").font(.sf(13, .regular, relativeTo: .footnote)).monospacedDigit().foregroundStyle(pal.graphite)
                    SegmentBar(gym: m.gym, sport: m.sport, gymColor: pal.ink, sportColor: pal.ink, track: pal.hair).frame(height: 14)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(m.name), \(m.level) % terhelés, \(Fx.legendGym) \(m.gym) tized, \(Fx.legendSport) \(m.sport) tized"))
            })
        }
    }
}
