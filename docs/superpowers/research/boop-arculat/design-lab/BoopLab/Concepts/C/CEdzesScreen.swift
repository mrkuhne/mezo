import SwiftUI

// C · Edzés — the home ground. The week is seven blocks, today's workout is the poster, the two loads are big figures
// on thick bars with the optimal band on them, the muscles are fat bars. Same order as the shipped tab.

struct CEdzesScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(spacing: 0) {
                CHeader(title: Fx.edzesTitle, sub: lab.dateLine(.edzes)) {
                    CIconButton(.calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.edzes)) }
                    CIconButton(.settings, label: Fx.gymSettings) { lab.open(.outside(Fx.gymSettings)) }
                }
                weekStrip
                switch lab.dataState {
                case .loading:
                    CStatePanel(tab: .edzes)
                case .empty:
                    CStatePanel(tab: .edzes)
                    buildBand
                case .offline, .error:
                    CStatePanel(tab: .edzes); content
                case .normal:
                    content
                }
            }
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder private var content: some View {
        if lab.isToday(.edzes) { posterBand } else { dayBand }
        blockBand
        freeBand
        weekBand
        musclesBand
    }

    // MARK: Week strip — gym is a square, sport is a circle

    private var weekStrip: some View {
        CBand(.inverse, top: 0, bottom: 0, hPad: 0, spacing: 0) { p in
            CWeekStrip(tab: .edzes, markHeight: 34, enabled: { _ in true },
                       markLabel: { i in "terem: \(Fx.dayLine(i)). \(Fx.sportLine(i).map { "sport: \($0)" } ?? "")" }) { i, fg in
                VStack(spacing: 4) {
                    gymMark(Fx.gymWeek[i], fg)
                    sportMark(Fx.sportWeek[i], fg)
                }
            }
            HStack(spacing: 16) {
                legend(square: true, Fx.legendGym, p)
                legend(square: false, Fx.legendSport, p)
                Spacer()
            }
            .padding(.horizontal, 22).padding(.vertical, 12)
        }
    }

    @ViewBuilder private func gymMark(_ m: Fx.DayMark, _ fg: Color) -> some View {
        switch m {
        case .done: Rectangle().fill(fg).frame(width: 16, height: 16)
        case .planned: Rectangle().strokeBorder(fg, lineWidth: 2.5).frame(width: 16, height: 16)
        case .missed: Rectangle().strokeBorder(fg, lineWidth: 2).overlay(Hatch(spacing: 5, color: fg, lineWidth: 1.2).padding(2).clipped()).frame(width: 16, height: 16)
        case .rest: Rectangle().fill(fg.opacity(0.45)).frame(width: 14, height: 3).frame(width: 16, height: 16)
        }
    }

    @ViewBuilder private func sportMark(_ m: Fx.DayMark, _ fg: Color) -> some View {
        switch m {
        case .done: Circle().fill(fg).frame(width: 12, height: 12)
        case .planned: Circle().strokeBorder(fg, lineWidth: 2.5).frame(width: 12, height: 12)
        default: Color.clear.frame(width: 12, height: 12)
        }
    }

    private func legend(square: Bool, _ text: String, _ p: Palette) -> some View {
        HStack(spacing: 6) {
            if square { Rectangle().fill(p.ink).frame(width: 11, height: 11) } else { Circle().fill(p.ink).frame(width: 11, height: 11) }
            Text(text).font(.avenir(13, relativeTo: .footnote)).foregroundStyle(p.graphite)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Another day

    private var dayBand: some View {
        let i = lab.selectedDay(.edzes)
        return CBand(.paper, top: 28, bottom: 34) { p in
            CLabel(text: LabState.dayNames[i], color: p.ink)
            CHero(text: Fx.weekGymNames[i], size: 64, lines: 2)
            Text(Fx.dayLine(i)).font(.avenir(18, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
            if let sport = Fx.sportLine(i) { Text(sport).font(.avenir(17, relativeTo: .body)).foregroundStyle(p.graphite) }
            HStack(spacing: 14) {
                CButton(Fx.dayMovement, style: .quiet) { lab.open(.outside(Fx.dayMovement)) }
                CButton(Fx.backToToday, style: .blue) { withAnimation(.snappy(duration: 0.25)) { lab.day[.edzes] = nil } }
            }
        }
    }

    // MARK: Today's workout — the poster

    private var posterBand: some View {
        CBand(.blue, top: 22, bottom: 0, spacing: 10, art: { _ in InkArt(name: "ink-force-burst", opacity: 0.5, alignment: .trailing) }) { p in
            HStack(alignment: .firstTextBaseline) {
                CLabel(text: Fx.posterEyebrow, color: p.ink)
                Spacer()
                Text(Fx.posterBadge).font(.avenir(14, .demi, relativeTo: .footnote)).foregroundStyle(p.ink)
            }
            CHero(text: Fx.sessionTitle, size: 66, lines: 2)
            Text(Fx.posterFocus).font(.avenir(20, .medium, relativeTo: .title3)).foregroundStyle(p.ink)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
            layout {
                ForEach(Fx.posterFacts, id: \.label) { fact in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(fact.value).font(.condensed(36, .heavy, relativeTo: .title)).foregroundStyle(p.ink).lineLimit(1).minimumScaleFactor(0.6)
                        Text(fact.label).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(p.graphite)
                    }
                    .padding(.trailing, 10)   // keeps the three figures apart on the narrowest phone
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.top, 4)
            if lab.workout == .running {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(Int((lab.workoutProgress * 100).rounded())) % megvan").font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(p.ink)
                    RangeBar(value: lab.workoutProgress, top: 1, color: p.ink, track: p.hair, bandColor: .clear, weight: 12)
                }
            }
            CLink(Fx.otherDay) { lab.open(.otherDay) }
                .padding(.bottom, 4)
            CActionBar(title: lab.workoutButton, fill: p.inverse, text: p.onInverse) { lab.startWorkout() }
                .padding(.horizontal, -22)
        }
    }

    // MARK: Block

    private var blockBand: some View {
        CBand(.paper, top: 30, bottom: 30) { p in
            Button { lab.open(.outside(Fx.mezoTitle)) } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        CLabel(text: Fx.mezoLabel, color: p.ink)
                        Spacer()
                        Text(Fx.mezoWeek).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(p.ink)
                        CGlyph(kind: .arrow).frame(width: 20, height: 14)
                    }
                    CTitle(text: Fx.mezoTitle, size: 40)
                    Text(Fx.mezoSub).font(.avenir(16, relativeTo: .callout)).foregroundStyle(p.graphite)
                    WeekBars(loads: Fx.mezoLoads, current: Fx.mezoCurrent, color: p.load, track: p.hair, corner: 0, spacing: 5)
                        .frame(height: 120).padding(.top, 6)
                    HStack(spacing: 8) {
                        Rectangle().fill(p.load).frame(width: 12, height: 12)
                        Text(Fx.mezoPhases[Fx.mezoCurrent - 1]).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(p.ink)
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

    private var freeBand: some View {
        CBand(.inverse, top: 30, bottom: 34, art: { _ in InkArt(name: "ink-force-arc-2", opacity: 0.3, alignment: .bottomTrailing) }) { p in
            CLabel(text: Fx.freeEyebrow, color: p.ink)
            ForEach(Array(Fx.freeCards.enumerated()), id: \.offset) { index, card in
                if index > 0 { CRule() }
                VStack(alignment: .leading, spacing: 8) {
                    CTitle(text: card.title, size: 32)
                    Text(card.text).font(.avenir(16, relativeTo: .callout)).foregroundStyle(p.graphite)
                    CButton(card.action, style: index == 0 ? .blue : .quiet) { lab.open(.outside(card.title)) }
                }
            }
        }
    }

    // MARK: A heted

    private var weekBand: some View {
        CBand(.paper, top: 30, bottom: 34) { p in
            CTitle(text: Fx.weekTitle, size: 40)
            ForEach(Array(Fx.loadGauges.enumerated()), id: \.offset) { _, g in gauge(g, p) }
            CRule(heavy: true).padding(.top, 8)
            sportWeek(p)
        }
    }

    private func gauge(_ g: Fx.LoadGauge, _ p: Palette) -> some View {
        let low = g.value < g.band.lowerBound
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                CLabel(text: g.eyebrow, color: p.ink)
                Spacer()
                if low { CTriangle(down: true).fill(p.ink).frame(width: 12, height: 10) } else { Rectangle().fill(p.load).frame(width: 11, height: 11) }
                Text(g.status).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(p.ink)
            }
            CHero(text: "\(g.value)", size: 104, color: p.load)
            RangeBar(value: Double(g.value), band: Double(g.band.lowerBound)...Double(g.band.upperBound), top: Double(g.top),
                     color: p.load, track: p.hair, bandColor: p.load.opacity(0.3), weight: 14)
            Text(Fx.bandCaption(g)).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(p.graphite)
        }
        .padding(.top, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(g.eyebrow), \(g.status), \(g.value). \(Fx.bandCaption(g))")
    }

    private func sportWeek(_ p: Palette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            CLabel(text: Fx.sportWeekEyebrow, color: p.ink)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                CHero(text: "\(Fx.sportDone)", size: 72)
                Text(Fx.sportOf).font(.avenir(20, .medium, relativeTo: .title3)).foregroundStyle(p.ink)
            }
            CBlocks(total: Fx.sportPlanned, done: Fx.sportDone, color: p.load, track: p.hair, height: 14)
            ForEach(Array(Fx.sportRows.enumerated()), id: \.offset) { _, r in
                CRule()
                HStack(spacing: 12) {
                    if r.done { Circle().fill(p.ink).frame(width: 12, height: 12) } else { Circle().strokeBorder(p.ink, lineWidth: 2.5).frame(width: 12, height: 12) }
                    Text(r.name).font(.avenir(17, .demi, relativeTo: .callout)).foregroundStyle(p.ink)
                    Spacer(minLength: 6)
                    Text(r.when).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(p.graphite)
                }
                .frame(minHeight: 46)
                .accessibilityElement(children: .combine)
                .accessibilityValue(r.done ? "megvolt" : "tervezve")
            }
            HStack(spacing: 14) {
                CButton(Fx.details, style: .quiet) { lab.open(.outside("\(Fx.sportWeekEyebrow) · \(Fx.details)")) }
                CButton(Fx.record, style: .blue) { lab.open(.outside("\(Fx.sportWeekEyebrow) · \(Fx.record)")) }
            }
            .padding(.top, 4)
        }
    }

    // MARK: Muscles

    private var musclesBand: some View {
        CBand(.inverse, top: 30, bottom: 40) { p in
            CTitle(text: Fx.musclesTitle, size: 40)
            HStack(spacing: 18) {
                HStack(spacing: 6) {
                    Rectangle().fill(p.load).frame(width: 14, height: 11)
                    Text(Fx.legendGym).font(.avenir(13, relativeTo: .footnote)).foregroundStyle(p.graphite)
                }
                .accessibilityElement(children: .combine)
                HStack(spacing: 6) {
                    Rectangle().strokeBorder(p.ink, lineWidth: 1).overlay(Hatch(spacing: 3, color: p.ink, lineWidth: 1).clipped()).frame(width: 14, height: 11)
                    Text(Fx.legendSport).font(.avenir(13, relativeTo: .footnote)).foregroundStyle(p.graphite)
                }
                .accessibilityElement(children: .combine)
            }
            ForEach(Array(Fx.muscles.enumerated()), id: \.offset) { _, m in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(m.name).font(.avenir(18, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
                        Spacer()
                        Text("\(m.level) % terhelés").font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(p.graphite)
                    }
                    SegmentBar(gym: m.gym, sport: m.sport, gymColor: p.load, sportColor: p.ink, track: p.hair, corner: 0).frame(height: 20)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(m.name), \(m.level) % terhelés, \(Fx.legendGym) \(m.gym), \(Fx.legendSport) \(m.sport) a tízből")
            }
        }
    }

    // MARK: Empty

    private var buildBand: some View {
        CBand(.blue, top: 30, bottom: 36) { p in
            CTitle(text: Fx.edzesBuildTitle, size: 44)
            Text(Fx.edzesBuildText).font(.avenir(17, relativeTo: .body)).lineSpacing(4).foregroundStyle(p.ink)
        }
    }
}
