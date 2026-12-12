import SwiftUI

// D · Edzés — the muscle-load map is the central figure: one hill per muscle group on a body layout, the height of
// the hill is the load; the eight muscles on leader lines. Then the workout's data sheet, the block, the week.

struct DEdzesScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 26) {
                DHeader(title: Fx.edzesTitle, sub: lab.dateLine(.edzes)) {
                    DIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.edzes)) }
                    DIconButton(kind: .settings, label: Fx.gymSettings) { lab.open(.outside(Fx.gymSettings)) }
                }
                weekStrip
                switch lab.dataState {
                case .loading:
                    DStatePanel(tab: .edzes)
                case .empty:
                    emptyState
                case .offline, .error:
                    DNotice(tab: .edzes)
                    content
                case .normal:
                    content
                }
            }
            .padding(.bottom, 36)
        }
    }

    @ViewBuilder private var content: some View {
        // The day's workout comes before the map: starting it must not need a scroll.
        if lab.isToday(.edzes) { workout } else { dayCard }
        mapFigure
        block
        freeCards
        week
        muscles
    }

    // MARK: Week strip — two layers that differ by shape

    private var weekStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            DWeekStrip(tab: .edzes, allowFuture: true, spoken: { i in
                var s = "\(LabState.dayNames[i]) \(Fx.weekNumbers[i]), \(Fx.weekGymNames[i]), \(Fx.dayLine(i))"
                if let sport = Fx.sportLine(i) { s += ", \(sport)" }
                return s
            }) { i in
                HStack(spacing: 5) {
                    gymMark(Fx.gymWeek[i])
                    sportMark(Fx.sportWeek[i])
                }
            }
            HStack(spacing: 16) {
                HStack(spacing: 6) { Circle().fill(pal.load).frame(width: 8, height: 8); Text(Fx.legendGym).dMono(10).foregroundStyle(pal.graphite) }
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 1.5).fill(pal.ink).frame(width: 8, height: 8)
                    Text(Fx.legendSport).dMono(10).foregroundStyle(pal.graphite)
                }
            }
            .padding(.horizontal, 22)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func gymMark(_ mark: Fx.DayMark) -> some View {
        switch mark {
        case .done: Circle().fill(pal.load).frame(width: 7, height: 7)
        case .planned: Circle().strokeBorder(pal.load, lineWidth: 1.2).frame(width: 7, height: 7)
        case .missed: DGlyph(kind: .minus).frame(width: 7, height: 7).rotationEffect(.degrees(45))
        case .rest: Rectangle().fill(pal.faint).frame(width: 5, height: 1)
        }
    }

    @ViewBuilder private func sportMark(_ mark: Fx.DayMark) -> some View {
        switch mark {
        case .done: RoundedRectangle(cornerRadius: 1.5).fill(pal.ink).frame(width: 7, height: 7)
        case .planned, .missed: RoundedRectangle(cornerRadius: 1.5).strokeBorder(pal.ink, lineWidth: 1.2).frame(width: 7, height: 7)
        case .rest: EmptyView()
        }
    }

    // MARK: The map

    /// Position of each muscle's hill on the body layout (unit space of the map) and the side its label sits on.
    private struct Place { let name: String; let hills: [CGPoint]; let side: DCallout.Side; let y: CGFloat; let anchor: CGPoint }
    private let places: [Place] = [
        Place(name: "Váll", hills: [CGPoint(x: 0.4, y: 0.2), CGPoint(x: 0.6, y: 0.2)], side: .left, y: 0.1, anchor: CGPoint(x: 0.4, y: 0.2)),
        Place(name: "Mell", hills: [CGPoint(x: 0.5, y: 0.3)], side: .left, y: 0.3, anchor: CGPoint(x: 0.46, y: 0.3)),
        Place(name: "Bicepsz", hills: [CGPoint(x: 0.35, y: 0.38), CGPoint(x: 0.65, y: 0.38)], side: .left, y: 0.5, anchor: CGPoint(x: 0.35, y: 0.38)),
        Place(name: "Comb", hills: [CGPoint(x: 0.43, y: 0.8), CGPoint(x: 0.57, y: 0.8)], side: .left, y: 0.82, anchor: CGPoint(x: 0.43, y: 0.8)),
        Place(name: "Hát", hills: [CGPoint(x: 0.5, y: 0.41)], side: .right, y: 0.2, anchor: CGPoint(x: 0.54, y: 0.4)),
        Place(name: "Tricepsz", hills: [CGPoint(x: 0.67, y: 0.49), CGPoint(x: 0.33, y: 0.49)], side: .right, y: 0.4, anchor: CGPoint(x: 0.67, y: 0.49)),
        Place(name: "Törzs", hills: [CGPoint(x: 0.5, y: 0.53)], side: .right, y: 0.6, anchor: CGPoint(x: 0.54, y: 0.54)),
        Place(name: "Far", hills: [CGPoint(x: 0.5, y: 0.65)], side: .right, y: 0.8, anchor: CGPoint(x: 0.55, y: 0.65)),
    ]

    private var mapFigure: some View {
        let byName = Dictionary(uniqueKeysWithValues: Fx.muscles.map { ($0.name, $0) })
        var bumps: [Bump] = []
        var callouts: [DCallout] = []
        for place in places {
            guard let m = byName[place.name] else { continue }
            let amp = Double(m.level) / 100
            for hill in place.hills { bumps.append(Bump(x: hill.x, y: hill.y, amp: amp, r: 0.045 + 0.02 * amp)) }
            let ax = place.anchor.x, ay = place.anchor.y
            callouts.append(DCallout(id: m.name, side: place.side, y: place.y, anchor: DCallout.unit(ax, ay), label: m.name,
                                     value: "\(m.level) %", sub: nil, color: m.sport > m.gym ? pal.ink : pal.load,
                                     spoken: "\(m.name), \(m.level) % terhelés"))
        }
        return VStack(alignment: .leading, spacing: 10) {
            DMap(height: 440, callouts: callouts) { size in
                ZStack {
                    InkArt(name: "ink-bioform", fill: false, opacity: 0.4)
                        .frame(width: size.width * 0.5, height: size.height).position(x: size.width / 2, y: size.height / 2)
                    ContourField(bumps: bumps, levels: 8, color: pal.load, lineWidth: 0.9, index: 3)
                        .frame(width: size.width, height: size.height)
                }
            }
            DCaption(number: 1, text: Fx.musclesTitle, trailing: Fx.weekTitle)
        }
    }

    // MARK: Day card / workout

    private var dayCard: some View {
        let i = lab.selectedDay(.edzes)
        return DSection(index: "02", title: LabState.dayNames[i]) {
            VStack(alignment: .leading, spacing: 10) {
                Text(Fx.weekGymNames[i]).font(.avenir(24, .medium, relativeTo: .title2)).foregroundStyle(pal.ink)
                Text(Fx.dayLine(i)).font(.avenir(16, relativeTo: .body)).foregroundStyle(pal.graphite)
                if let sport = Fx.sportLine(i) { Text(sport).font(.avenir(16, relativeTo: .body)).foregroundStyle(pal.ink) }
                LabQuietButton(title: Fx.dayMovement) { lab.open(.outside(Fx.dayMovement)) }
                LabQuietButton(title: Fx.backToToday) { withAnimation { lab.day[.edzes] = nil } }
            }
            .dPlate()
        }
    }

    private var workout: some View {
        DSection(index: "02", title: Fx.posterEyebrow, trailing: Fx.posterBadge) {
            VStack(alignment: .leading, spacing: 12) {
                Text(Fx.sessionTitle).font(.avenir(28, .medium, relativeTo: .title)).foregroundStyle(pal.ink)
                Text(Fx.posterFocus).dMono(11).foregroundStyle(pal.graphite)
                DGrid(spacing: 0) {
                    ForEach(Array(Fx.posterFacts.enumerated()), id: \.offset) { _, fact in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(fact.value).font(.avenir(20, .regular, relativeTo: .title3)).foregroundStyle(pal.ink)
                            Text(fact.label).dMono(10).foregroundStyle(pal.graphite)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .combine)
                    }
                }
                LabPrimaryButton(title: lab.workoutButton) { lab.startWorkout() }
                if lab.workout == .running {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(Int((lab.workoutProgress * 100).rounded())) % megvan").font(.avenir(14, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                        RangeBar(value: lab.workoutProgress, top: 1, color: pal.load, track: pal.hair, bandColor: .clear, weight: 4)
                    }
                }
                LabQuietButton(title: Fx.otherDay) { lab.open(.otherDay) }
            }
            .dPlate()
        }
    }

    // MARK: Block

    private var block: some View {
        DSection(index: "03", title: Fx.mezoLabel, trailing: Fx.mezoWeek) {
            Button { lab.open(.outside(Fx.mezoLabel)) } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(Fx.mezoTitle).font(.avenir(20, .medium, relativeTo: .title3)).foregroundStyle(pal.ink)
                        Spacer(minLength: 8)
                        DGlyph(kind: .arrow).frame(width: 14, height: 14)
                    }
                    Text(Fx.mezoSub).font(.mono(12)).foregroundStyle(pal.graphite)
                    WeekBars(loads: Fx.mezoLoads, current: Fx.mezoCurrent, color: pal.load, track: pal.ink.opacity(0.12), corner: 4).frame(height: 70)
                    HStack(spacing: 6) {
                        Circle().fill(pal.load).frame(width: 7, height: 7)
                        Text("\(Fx.mezoCurrent). hét · \(Fx.mezoPhases[Fx.mezoCurrent - 1])").font(.avenir(14, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .dPlate()
        }
    }

    // MARK: Free cards

    private var freeCards: some View {
        DSection(index: "04", title: Fx.freeEyebrow) {
            DGrid(spacing: 10) {
                ForEach(Array(Fx.freeCards.enumerated()), id: \.offset) { _, card in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(card.title).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(pal.ink)
                        Text(card.text).font(.avenir(14, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                        Spacer(minLength: 0)
                        LabQuietButton(title: card.action) { lab.open(.outside(card.title)) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .dPlate()
                }
            }
        }
    }

    // MARK: Week

    private var week: some View {
        DSection(index: "05", title: Fx.weekTitle) {
            VStack(spacing: 10) {
                ForEach(Array(Fx.loadGauges.enumerated()), id: \.offset) { _, g in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(g.eyebrow).dMono(10.5, .semibold).foregroundStyle(pal.ink)
                            Spacer(minLength: 8)
                            Text(g.status).font(.avenir(14, .demi, relativeTo: .subheadline)).foregroundStyle(g.status == "Optimális" ? pal.recovery : pal.load)
                        }
                        Text("\(g.value)").font(.avenir(34, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                        RangeBar(value: Double(g.value), band: Double(g.band.lowerBound)...Double(g.band.upperBound), top: Double(g.top),
                                 color: pal.load, track: pal.hair, bandColor: pal.loadTint, weight: 8)
                        Text(Fx.bandCaption(g)).font(.mono(11.5)).foregroundStyle(pal.graphite)
                    }
                    .dPlate()
                    .accessibilityElement(children: .combine)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text(Fx.sportWeekEyebrow).dMono(10.5, .semibold).foregroundStyle(pal.ink)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(Fx.sportDone)").font(.avenir(34, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                        Text(Fx.sportOf).font(.mono(12)).foregroundStyle(pal.graphite)
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(Fx.sportRows.enumerated()), id: \.offset) { i, row in
                            if i > 0 { Rectangle().fill(pal.hair).frame(height: 1) }
                            HStack(spacing: 10) {
                                RoundedRectangle(cornerRadius: 1.5).fill(row.done ? pal.ink : .clear)
                                    .overlay(RoundedRectangle(cornerRadius: 1.5).strokeBorder(pal.ink, lineWidth: 1.2)).frame(width: 9, height: 9)
                                Text(row.name).font(.avenir(15, .medium, relativeTo: .callout)).foregroundStyle(pal.ink)
                                Spacer(minLength: 8)
                                Text(row.when).font(.mono(12)).foregroundStyle(pal.graphite)
                            }
                            .frame(minHeight: 40)
                            .accessibilityElement(children: .combine)
                            .accessibilityValue(row.done ? "megvolt" : "tervezve")
                        }
                    }
                    HStack(spacing: 12) {
                        LabQuietButton(title: Fx.details) { lab.open(.outside("\(Fx.sportWeekEyebrow) · \(Fx.details)")) }
                        LabQuietButton(title: Fx.record) { lab.open(.outside(Fx.record)) }
                    }
                }
                .dPlate()
            }
        }
    }

    // MARK: Muscles

    private var muscles: some View {
        DSection(index: "06", title: Fx.musclesTitle) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    HStack(spacing: 6) { Rectangle().fill(pal.load).frame(width: 14, height: 8); Text(Fx.legendGym).dMono(10).foregroundStyle(pal.graphite) }
                    HStack(spacing: 6) {
                        Rectangle().strokeBorder(pal.load, lineWidth: 1).background(Hatch(spacing: 3, color: pal.load).clipped()).frame(width: 14, height: 8)
                        Text(Fx.legendSport).dMono(10).foregroundStyle(pal.graphite)
                    }
                }
                .padding(.bottom, 6)
                .accessibilityHidden(true)
                ForEach(Array(Fx.muscles.enumerated()), id: \.offset) { i, m in
                    if i > 0 { Rectangle().fill(pal.hair).frame(height: 1) }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(m.name).font(.avenir(16, .medium, relativeTo: .callout)).foregroundStyle(pal.ink)
                            Spacer(minLength: 8)
                            Text("\(m.level) % terhelés").font(.mono(12.5)).foregroundStyle(pal.graphite)
                        }
                        SegmentBar(gym: m.gym, sport: m.sport, gymColor: pal.load, sportColor: pal.load, track: pal.ink.opacity(0.1), corner: 3)
                            .frame(height: 8)
                    }
                    .padding(.vertical, 9)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(m.name), \(m.level) % terhelés, terem \(m.gym), sport \(m.sport) a tízből")
                }
            }
            .dPlate()
        }
    }

    // MARK: Empty

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 18) {
            ZStack {
                InkArt(name: "ink-contour", opacity: 0.35)
            }
            .frame(height: 200).clipShape(RoundedRectangle(cornerRadius: 12)).padding(.horizontal, 22)
            DStatePanel(tab: .edzes)
            DSection(index: "01", title: Fx.edzesBuildTitle) {
                Text(Fx.edzesBuildText).font(.avenir(16, relativeTo: .body)).foregroundStyle(pal.graphite).dPlate()
            }
        }
    }
}
