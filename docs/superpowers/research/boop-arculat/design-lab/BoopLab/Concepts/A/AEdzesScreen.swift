import SwiftUI

// A · Edzés — the week as seven columns, today's workout as a data sheet, load on range bars, muscles as ten-cell bars.

struct AEdzesScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 0) {
                AHeader(title: Fx.edzesTitle, sub: lab.dateLine(.edzes)) {
                    AIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.edzes)) }
                    AIconButton(kind: .settings, label: Fx.gymSettings) { lab.open(.outside(Fx.gymSettings)) }
                }
                weekStrip
                switch lab.dataState {
                case .loading:
                    AStatePanel(tab: .edzes)
                case .empty:
                    buildPanel
                case .offline, .error:
                    AStatePanel(tab: .edzes)
                    content
                case .normal:
                    content
                }
            }
            .padding(.bottom, 36)
        }
    }

    @ViewBuilder private var content: some View {
        if lab.isToday(.edzes) {
            workout
            block
            free
        } else {
            dayCard(lab.selectedDay(.edzes))
        }
        week
        muscles
    }

    // MARK: Week strip — gym as squares (top), sport as circles (below)

    private var weekStrip: some View {
        VStack(alignment: .leading, spacing: 0) {
            AWeekStrip(tab: .edzes, allowFuture: true) { i in
                VStack(spacing: 3) {
                    AMarkView(mark: gymMark(Fx.gymWeek[i]), color: gymColor(Fx.gymWeek[i]), size: 10)
                    AMarkView(mark: sportMark(Fx.sportWeek[i]), color: pal.ink, size: 8)
                }
                .frame(height: 30)
            }
            .padding(.bottom, 0)
            HStack(spacing: 16) {
                legend(.filled, pal.load, Fx.legendGym)
                legend(.dot, pal.ink, Fx.legendSport)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, AGrid.margin).padding(.top, 6)
            .accessibilityHidden(true)
        }
    }

    private func legend(_ mark: AMark, _ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) { AMarkView(mark: mark, color: color, size: 8); Text(text).font(.aSmall(11.5)).foregroundStyle(pal.graphite) }
    }
    private func gymMark(_ m: Fx.DayMark) -> AMark {
        switch m { case .done: .filled; case .planned: .hollow; case .missed: .cross; case .rest: .dash }
    }
    private func sportMark(_ m: Fx.DayMark) -> AMark {
        switch m { case .done: .dot; case .planned: .ring; case .missed: .cross; case .rest: .none }
    }
    private func gymColor(_ m: Fx.DayMark) -> Color { m == .rest ? pal.faint : pal.load }

    // MARK: Picked day

    private func dayCard(_ i: Int) -> some View {
        ASection(label: LabState.dayNames[i].capitalized, summary: Fx.weekGymNames[i]) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Fx.weekGymNames[i]).font(.sf(20, .semibold, relativeTo: .title3)).foregroundStyle(pal.ink)
                Text(Fx.dayLine(i)).font(.aText(15)).foregroundStyle(pal.graphite)
                if let sport = Fx.sportLine(i) { Text(sport).font(.aText(15)).foregroundStyle(pal.graphite) }
            }
            .padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .bottom) { ARule() }
            ATapRow(title: Fx.dayMovement) { lab.open(.outside(Fx.dayMovement)) }
            ALink(title: Fx.backToToday) { lab.day[.edzes] = nil }
        }
    }

    // MARK: Today's workout — the data sheet

    private var workout: some View {
        ASection(label: Fx.posterEyebrow, summary: Fx.posterBadge, sense: .load, top: 22) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Fx.sessionTitle).font(.sf(26, .semibold, relativeTo: .title2)).foregroundStyle(pal.ink)
                Text(Fx.posterFocus).font(.aText(15)).foregroundStyle(pal.graphite)
            }
            .padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .bottom) { ARule() }
            HStack(spacing: 0) {
                ForEach(Array(Fx.posterFacts.enumerated()), id: \.offset) { i, fact in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(fact.value).font(.aFig(21)).foregroundStyle(pal.ink).lineLimit(1).minimumScaleFactor(0.7)
                        Text(fact.label).font(.aSmall(12)).foregroundStyle(pal.graphite)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, i == 0 ? 0 : 12)
                    .overlay(alignment: .leading) { if i > 0 { Rectangle().fill(pal.hair).frame(width: 1) } }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.vertical, 12).overlay(alignment: .bottom) { ARule() }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            VStack(alignment: .leading, spacing: 10) {
                LabPrimaryButton(title: lab.workoutButton) { lab.startWorkout() }
                    .accessibilityLabel(lab.workoutButton)
                if lab.workout == .running {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(Int((lab.workoutProgress * 100).rounded())) % megvan").font(.aFig(14)).foregroundStyle(pal.ink)
                        RangeBar(value: lab.workoutProgress, top: 1, color: pal.load, track: pal.hair, bandColor: .clear, weight: 4)
                    }
                    .accessibilityElement(children: .combine)
                }
                ALink(title: Fx.otherDay) { lab.open(.otherDay) }
            }
            .padding(.top, 12)
        }
    }

    // MARK: Block (mezociklus)

    private var block: some View {
        ASection(label: Fx.mezoLabel, summary: Fx.mezoWeek) {
            Button { lab.open(.outside(Fx.mezoTitle)) } label: {
                VStack(alignment: .leading, spacing: 10) {
                    ASplit(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(Fx.mezoTitle).font(.sf(18, .semibold, relativeTo: .headline)).foregroundStyle(pal.ink)
                            Text(Fx.mezoSub).font(.aSmall()).foregroundStyle(pal.graphite)
                        }
                    } trail: { AGlyph(kind: .chevron).frame(width: 9, height: 9) }
                    WeekBars(loads: Fx.mezoLoads, current: Fx.mezoCurrent, color: pal.load, track: pal.hair, corner: 1, spacing: 5).frame(height: 44)
                    HStack {
                        Text("\(Fx.mezoCurrent). hét").font(.aFig(13)).foregroundStyle(pal.ink)
                        Text(Fx.mezoPhases[Fx.mezoCurrent - 1]).font(.aText(13.5)).foregroundStyle(pal.graphite)
                    }
                }
                .padding(.vertical, 12).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Fx.mezoLabel) \(Fx.mezoTitle), \(Fx.mezoWeek), \(Fx.mezoPhases[Fx.mezoCurrent - 1])")
        }
    }

    // MARK: Free

    private var free: some View {
        ASection(label: Fx.freeEyebrow) {
            ForEach(Array(Fx.freeCards.enumerated()), id: \.offset) { _, card in
                ASplit {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(card.title).font(.aText(15.5)).foregroundStyle(pal.ink)
                        Text(card.text).font(.aSmall()).foregroundStyle(pal.graphite)
                    }
                } trail: {
                    LabQuietButton(title: card.action) { lab.open(.outside(card.title)) }.accessibilityLabel("\(card.title): \(card.action)")
                }
                .aRow(minHeight: 56)
            }
        }
    }

    // MARK: The week's load

    private var week: some View {
        ASection(label: Fx.weekTitle) {
            ForEach(Array(Fx.loadGauges.enumerated()), id: \.offset) { _, g in
                VStack(alignment: .leading, spacing: 4) {
                    ASplit(alignment: .firstTextBaseline) {
                        HStack(spacing: 8) {
                            Text(g.eyebrow).font(.aText(15)).foregroundStyle(pal.ink)
                            Text(g.status).font(.aHead(12)).foregroundStyle(pal.ink)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(pal.ink, lineWidth: 1))
                        }
                    } trail: {
                        Text("\(g.value)").font(.aFig(22)).foregroundStyle(pal.ink)
                    }
                    RangeBar(value: Double(g.value), band: Double(g.band.lowerBound)...Double(g.band.upperBound), top: Double(g.top),
                             color: pal.load, track: pal.hair, bandColor: pal.load.opacity(0.22), weight: 7)
                    Text(Fx.bandCaption(g)).font(.aSmall()).foregroundStyle(pal.graphite)
                }
                .aRow(minHeight: 70)
                .accessibilityElement(children: .combine)
            }
            VStack(alignment: .leading, spacing: 4) {
                ASplit(alignment: .firstTextBaseline) {
                    Text(Fx.sportWeekEyebrow).font(.aText(15)).foregroundStyle(pal.ink)
                } trail: {
                    Text("\(Fx.sportDone) \(Fx.sportOf)").font(.aFig(16)).foregroundStyle(pal.ink)
                }
                StepDots(total: Fx.sportPlanned, done: Fx.sportDone, color: pal.ink, track: pal.hair, size: 10, spacing: 5, square: true)
            }
            .aRow(minHeight: 60)
            .accessibilityElement(children: .combine)
            ForEach(Array(Fx.sportRows.enumerated()), id: \.offset) { _, row in
                ASplit(alignment: .firstTextBaseline) {
                    HStack(spacing: 10) {
                        AMarkView(mark: row.done ? .dot : .ring, color: pal.ink, size: 9)
                        Text(row.name).font(.aText(14.5)).foregroundStyle(pal.ink)
                    }
                } trail: {
                    Text(row.when).font(.aSmall(13)).foregroundStyle(pal.graphite)
                }
                .aRow(minHeight: 38)
                .accessibilityElement(children: .combine)
            }
            HStack(spacing: 24) {
                ALink(title: Fx.details) { lab.open(.outside("\(Fx.weekTitle) · \(Fx.details)")) }
                ALink(title: Fx.record) { lab.open(.outside(Fx.record)) }
            }
        }
    }

    // MARK: Muscles

    private var muscles: some View {
        ASection(label: Fx.musclesTitle) {
            HStack(spacing: 16) {
                HStack(spacing: 5) { Rectangle().fill(pal.load).frame(width: 12, height: 8); Text(Fx.legendGym).font(.aSmall(11.5)).foregroundStyle(pal.graphite) }
                HStack(spacing: 5) {
                    Hatch(spacing: 3, color: pal.load, lineWidth: 1).frame(width: 12, height: 8)
                        .overlay(Rectangle().strokeBorder(pal.load, lineWidth: 1))
                    Text(Fx.legendSport).font(.aSmall(11.5)).foregroundStyle(pal.graphite)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 8).overlay(alignment: .bottom) { ARule() }
            .accessibilityHidden(true)
            ForEach(Fx.muscles, id: \.name) { m in
                ASplit(alignment: .center, trailWidth: 150) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(m.name).font(.aText(14.5)).foregroundStyle(pal.ink)
                        Spacer(minLength: 4)
                        Text("\(m.level) % terhelés").font(.aSmall(12)).foregroundStyle(pal.graphite).lineLimit(1).minimumScaleFactor(0.8)
                    }
                } trail: {
                    SegmentBar(gym: m.gym, sport: m.sport, gymColor: pal.load, sportColor: pal.load, track: pal.hair, corner: 1).frame(height: 10)
                }
                .aRow(minHeight: 40)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(m.name), \(m.level) % terhelés, \(Fx.legendGym) \(m.gym * 10) %, \(Fx.legendSport) \(m.sport * 10) %")
            }
        }
    }

    // MARK: Empty — build the routine

    private var buildPanel: some View {
        ASection(label: lab.dataState.title) {
            VStack(alignment: .leading, spacing: 10) {
                InkArt(name: "ink-empty", opacity: 0.9, alignment: .trailing).frame(height: 70).clipped().accessibilityHidden(true)
                Text(Fx.edzesBuildTitle).font(.sf(19, .semibold, relativeTo: .title3)).foregroundStyle(pal.ink)
                Text(Fx.edzesBuildText).font(.aText(15)).foregroundStyle(pal.graphite)
                if let action = Fx.stateCopy(.edzes, .empty)?.action {
                    LabQuietButton(title: action) { lab.open(.outside(action)) }
                }
            }
            .padding(.vertical, 12)
        }
    }
}
