import SwiftUI

// B · Edzés — a smaller motion-trace plate, today's workout as an exhibition card (serif title, three ultra-light
// figures, the black button), the block as week bars, loads on thin scales, muscles as segment bars.
// Checklist: TARTALOM-LELTAR.md §Edzés.

struct BEdzesScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 26) {
                BHeader(title: Fx.edzesTitle, sub: lab.dateLine(.edzes)) {
                    BIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.edzes)) }
                    BIconButton(kind: .settings, label: Fx.gymSettings) { lab.open(.outside(Fx.gymSettings)) }
                }
                plate
                weekStrip
                switch lab.dataState {
                case .loading: BStatePanel(tab: .edzes)
                case .empty: BStatePanel(tab: .edzes); build; muscles
                case .offline, .error: BStatePanel(tab: .edzes); content
                case .normal: content
                }
            }
            .padding(.bottom, 36)
        }
    }

    private var plate: some View {
        BPlate(height: 200, caption: "Tábla \(Fx.dayOfYear) · \(Fx.dateShort)") {
            if lab.dataState == .empty || lab.dataState == .loading {
                InkArt(name: "ink-empty", opacity: 0.8, alignment: .trailing)
            } else {
                InkArt(name: "ink-force-arc", alignment: .leading)
            }
        }
    }

    // MARK: Week strip — two layers, told apart by shape (round = gym, square = sport)

    private var weekStrip: some View {
        VStack(alignment: .leading, spacing: 4) {
            BWeekStrip(tab: .edzes, activeUpTo: 6) { i in
                VStack(spacing: 3) {
                    gymMark(Fx.gymWeek[i])
                    sportMark(Fx.sportWeek[i])
                }
                .frame(height: 12)
            }
            .padding(.bottom, 10)
            HStack(spacing: 16) {
                legend(round: true, Fx.legendGym)
                legend(round: false, Fx.legendSport)
            }
            .padding(.horizontal, 24)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func gymMark(_ m: Fx.DayMark) -> some View {
        switch m {
        case .done: Circle().fill(pal.ink).frame(width: 6, height: 6)
        case .planned: Circle().strokeBorder(pal.ink, lineWidth: 1).frame(width: 6, height: 6)
        case .missed: Circle().strokeBorder(pal.faint, style: StrokeStyle(lineWidth: 1, dash: [1.5, 1.5])).frame(width: 6, height: 6)
        case .rest: Rectangle().fill(pal.faint).frame(width: 6, height: 1)
        }
    }
    @ViewBuilder private func sportMark(_ m: Fx.DayMark) -> some View {
        switch m {
        case .done: Rectangle().fill(pal.load).frame(width: 5, height: 5)
        case .planned: Rectangle().strokeBorder(pal.load, lineWidth: 1).frame(width: 5, height: 5)
        default: Color.clear.frame(width: 5, height: 5)
        }
    }
    private func legend(round: Bool, _ title: String) -> some View {
        HStack(spacing: 6) {
            if round { Circle().fill(pal.ink).frame(width: 6, height: 6) } else { Rectangle().fill(pal.load).frame(width: 5, height: 5) }
            Text(title).font(.avenir(12, relativeTo: .caption)).foregroundStyle(pal.graphite)
        }
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        if lab.isToday(.edzes) { workoutCard } else { dayCard }
        block
        free
        week
        muscles
    }

    private var dayCard: some View {
        let i = lab.selectedDay(.edzes)
        return BSection(label: LabState.dayNames[i], note: "\(Fx.weekNumbers[i]).") {
            Text(Fx.weekGymNames[i]).font(.serif(30, relativeTo: .title)).foregroundStyle(pal.ink)
            Text(Fx.dayLine(i)).font(.avenir(16, relativeTo: .callout)).foregroundStyle(pal.graphite)
            if let sport = Fx.sportLine(i) {
                Rectangle().fill(pal.hair).frame(height: 1)
                HStack(spacing: 8) { sportMark(Fx.sportWeek[i]); Text(sport).font(.avenir(16, relativeTo: .callout)).foregroundStyle(pal.ink) }
            }
            BLink(title: Fx.dayMovement) { lab.open(.outside(Fx.dayMovement)) }
            BLink(title: Fx.backToToday) { withAnimation { lab.day[.edzes] = nil } }
        }
    }

    /// The exhibition card: plate-paper ground, serif title, three ultra-light figures, the black button.
    private var workoutCard: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(Fx.posterEyebrow).font(.avenir(10.5, .demi, relativeTo: .caption2)).textCase(.uppercase).tracking(1.3).foregroundStyle(pal.ink)
                Spacer()
                Text(Fx.posterBadge).font(.avenir(12, relativeTo: .caption)).foregroundStyle(pal.graphite)
            }
            .accessibilityElement(children: .combine)
            VStack(alignment: .leading, spacing: 4) {
                Text(Fx.sessionTitle).font(.serif(36, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                Text(Fx.posterFocus).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
            }
            .accessibilityElement(children: .combine)
            layout {
                ForEach(Array(Fx.posterFacts.enumerated()), id: \.offset) { _, fact in
                    let parts = fact.value.split(separator: " ", maxSplits: 1).map(String.init)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(parts[0]).font(.avenir(40, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                            .minimumScaleFactor(0.6).lineLimit(1)
                        Text(parts.count > 1 ? "\(parts[1]) · \(fact.label)" : fact.label).font(.avenir(12, relativeTo: .caption)).foregroundStyle(pal.graphite)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, typeSize.isAccessibilitySize || fact.label == "kezdés" ? 0 : 12)
                    .overlay(alignment: .leading) { if !typeSize.isAccessibilitySize && fact.label != "kezdés" { Rectangle().fill(pal.hair).frame(width: 1) } }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(fact.label): \(fact.value)")
                }
            }
            LabPrimaryButton(title: lab.workoutButton) { lab.startWorkout() }
            if lab.workout == .running {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(Int(lab.workoutProgress * 100)) % megvan").font(.avenir(14, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                    RangeBar(value: lab.workoutProgress, top: 1, color: pal.load, track: pal.hair, bandColor: .clear, weight: 4)
                }
            }
            BLink(title: Fx.otherDay) { lab.open(.otherDay) }
        }
        .padding(20)
        .background(pal.plate)
        .overlay(Rectangle().strokeBorder(pal.hair, lineWidth: 1))
        .overlay(alignment: .top) { Rectangle().fill(pal.load).frame(width: 40, height: 1).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 20) }
        .padding(.horizontal, 24)
    }

    // MARK: Block

    private var block: some View {
        BSection(label: Fx.mezoLabel, note: Fx.mezoWeek) {
            Button { lab.open(.outside(Fx.mezoLabel)) } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(Fx.mezoTitle).font(.serif(22, relativeTo: .title3)).foregroundStyle(pal.ink)
                        Spacer(minLength: 6)
                        BGlyph(kind: .arrow).frame(width: 14, height: 14)
                    }
                    Text(Fx.mezoSub).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                    WeekBars(loads: Fx.mezoLoads, current: Fx.mezoCurrent, color: pal.ink, track: pal.hair, corner: 0, spacing: 5).frame(height: 56)
                    Text(Fx.mezoPhases[Fx.mezoCurrent - 1]).font(.avenir(14, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                        .overlay(alignment: .bottom) { Rectangle().fill(pal.load).frame(height: 1).offset(y: 3) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a blokkot")
        }
    }

    private var free: some View {
        BSection(label: Fx.freeEyebrow) {
            ForEach(Array(Fx.freeCards.enumerated()), id: \.offset) { i, card in
                if i > 0 { Rectangle().fill(pal.hair).frame(height: 1) }
                VStack(alignment: .leading, spacing: 6) {
                    Text(card.title).font(.serif(21, relativeTo: .title3)).foregroundStyle(pal.ink)
                    Text(card.text).font(.avenir(14.5, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                    LabQuietButton(title: card.action) { lab.open(.outside(card.title)) }
                }
            }
        }
    }

    // MARK: The week's loads

    private var week: some View {
        BSection(label: Fx.weekTitle) {
            ForEach(Array(Fx.loadGauges.enumerated()), id: \.offset) { i, g in
                if i > 0 { Rectangle().fill(pal.hair).frame(height: 1) }
                VStack(alignment: .leading, spacing: 6) {
                    Text(g.eyebrow).font(.avenir(10.5, .demi, relativeTo: .caption2)).textCase(.uppercase).tracking(1.2).foregroundStyle(pal.ink)
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(g.value)").font(.avenir(44, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                        Text(g.status).font(.avenir(14, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                            .overlay(alignment: .bottom) { Rectangle().fill(g.status == "Optimális" ? pal.recovery : pal.load).frame(height: 1).offset(y: 3) }
                    }
                    RangeBar(value: Double(g.value), band: Double(g.band.lowerBound)...Double(g.band.upperBound), top: Double(g.top),
                             color: pal.ink, track: pal.hair, bandColor: pal.ink.opacity(0.16), filled: false, weight: 6)
                    Text(Fx.bandCaption(g)).font(.avenir(12.5, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                }
                .accessibilityElement(children: .combine)
            }
            Rectangle().fill(pal.hair).frame(height: 1)
            VStack(alignment: .leading, spacing: 8) {
                Text(Fx.sportWeekEyebrow).font(.avenir(10.5, .demi, relativeTo: .caption2)).textCase(.uppercase).tracking(1.2).foregroundStyle(pal.ink)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(Fx.sportDone)").font(.avenir(44, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                    Text(Fx.sportOf).font(.avenir(14, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                }
                .accessibilityElement(children: .combine)
                ForEach(Array(Fx.sportRows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 10) {
                        if row.done { Rectangle().fill(pal.load).frame(width: 5, height: 5) } else { Rectangle().strokeBorder(pal.load, lineWidth: 1).frame(width: 5, height: 5) }
                        Text(row.name).font(.avenir(15, .regular, relativeTo: .callout)).foregroundStyle(row.done ? pal.ink : pal.graphite)
                        Spacer(minLength: 6)
                        Text(row.when).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                    }
                    .frame(minHeight: 32)
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(row.done ? "megvolt" : "tervezve")
                }
                HStack(spacing: 18) {
                    BLink(title: Fx.details) { lab.open(.outside(Fx.sportWeekEyebrow)) }
                    BLink(title: Fx.record) { lab.open(.outside(Fx.record)) }
                }
            }
        }
    }

    // MARK: Muscles

    private var muscles: some View {
        BSection(label: Fx.musclesTitle) {
            if lab.dataState == .empty {
                Text(Fx.musclesEmpty).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
            } else {
                HStack(spacing: 16) {
                    HStack(spacing: 6) { Rectangle().fill(pal.ink).frame(width: 12, height: 6); Text(Fx.legendGym).font(.avenir(12, relativeTo: .caption)).foregroundStyle(pal.graphite) }
                    HStack(spacing: 6) {
                        Hatch(spacing: 3, color: pal.load).frame(width: 12, height: 6).clipped().overlay(Rectangle().strokeBorder(pal.load, lineWidth: 1))
                        Text(Fx.legendSport).font(.avenir(12, relativeTo: .caption)).foregroundStyle(pal.graphite)
                    }
                }
                .accessibilityElement(children: .combine)
                ForEach(Array(Fx.muscles.enumerated()), id: \.offset) { _, m in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(m.name).font(.avenir(15.5, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                            Spacer(minLength: 6)
                            Text("\(m.level) % terhelés").font(.avenir(13.5, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                        }
                        SegmentBar(gym: m.gym, sport: m.sport, gymColor: pal.ink, sportColor: pal.load, track: pal.hair).frame(height: 7)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(m.name), \(m.level) % terhelés, \(Fx.legendGym) \(m.gym), \(Fx.legendSport) \(m.sport)")
                }
            }
        }
    }

    private var build: some View {
        BSection(label: Fx.edzesBuildTitle) {
            Text(Fx.edzesBuildText).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
        }
    }
}
