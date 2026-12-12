import SwiftUI

// C · Napló — the quiet version of the poster: the bands settle into thin rows, the four check-ins are four blocks
// (filled = done), the quickest entry has big steppers. Same order as the shipped tab (TARTALOM-LELTAR.md §Napló).

struct CNaploScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(spacing: 0) {
                CHeader(title: Fx.naploTitle, sub: lab.dateLine(.naplo)) {
                    CIconButton(.calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.naplo)) }
                }
                CBand(.inverse, top: 0, bottom: 0, hPad: 0) { _ in
                    CWeekStrip(tab: .naplo, markHeight: 12, markLabel: { Fx.naploMarks[$0] ? "van bejegyzés" : "nincs bejegyzés" }) { i, fg in
                        Rectangle().fill(Fx.naploMarks[i] ? fg : Color.clear)
                            .overlay(Rectangle().strokeBorder(fg.opacity(Fx.naploMarks[i] ? 0 : 0.4), lineWidth: 2))
                            .frame(width: 12, height: 12)
                    }
                }
                switch lab.dataState {
                case .loading, .empty: CStatePanel(tab: .naplo)
                case .offline, .error: CStatePanel(tab: .naplo); content
                case .normal: content
                }
            }
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder private var content: some View {
        if lab.isToday(.naplo) {
            fourBand
            averageBand
            manualBand
            journalBand
            autoBand
        } else {
            pastBand
        }
    }

    // MARK: Another day

    private var pastBand: some View {
        let i = lab.selectedDay(.naplo)
        let past = Fx.pastDays[i]
        return CBand(.paper, top: 28, bottom: 36) { p in
            CLabel(text: Fx.pastTitle, color: p.ink)
            CHero(text: LabState.dayNames[i], size: 60)
            if let line = past?.boop {
                Text(line).font(.avenir(19, .demi, relativeTo: .body)).lineSpacing(5).foregroundStyle(p.ink)
            }
            VStack(spacing: 0) {
                ForEach(Array((past?.checkins ?? []).enumerated()), id: \.offset) { _, c in
                    CRule()
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(c.time).font(.avenir(15, .demi, relativeTo: .subheadline)).monospacedDigit().foregroundStyle(p.graphite)
                        Text(c.slot).font(.avenir(17, .demi, relativeTo: .callout)).foregroundStyle(p.ink)
                        Spacer(minLength: 6)
                        Text("\(Fx.questions[0]) \(c.energy) / 10").font(.avenir(16, relativeTo: .callout)).foregroundStyle(p.ink)
                    }
                    .frame(minHeight: 48)
                    .accessibilityElement(children: .combine)
                }
                CRule()
            }
            Text(past?.journal ?? Fx.pastJournalEmpty).font(.avenir(17, relativeTo: .body)).lineSpacing(4)
                .foregroundStyle(past?.journal == nil ? p.graphite : p.ink)
            CButton(Fx.backToToday, style: .blue) { withAnimation(.snappy(duration: 0.25)) { lab.day[.naplo] = nil } }
        }
    }

    // MARK: The four check-ins

    private var fourBand: some View {
        CBand(.paper, top: 30, bottom: 34, art: { _ in InkArt(name: "ink-force-smear", opacity: 0.3, alignment: .topTrailing) }) { p in
            CLabel(text: Fx.fourEyebrow, color: p.ink)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                CHero(text: "\(lab.checkinsDone)", size: 88, color: p.load)
                Text(Fx.fourOf).font(.avenir(20, .medium, relativeTo: .title3)).foregroundStyle(p.ink)
            }
            Text(Fx.fourOpenLine).font(.avenir(17, .medium, relativeTo: .body)).foregroundStyle(p.ink)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
            layout { ForEach(Fx.slots) { slotCell($0, p) } }
            CButton(Fx.fourFill, style: .blue, fill: true) { lab.open(.checkin(1)) }
            Text(Fx.fourHint).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(p.graphite)
        }
    }

    private func slotCell(_ slot: Fx.Slot, _ p: Palette) -> some View {
        let state = lab.slotState(slot)
        let sub = lab.slotSub(slot)
        return Button { lab.open(.checkin(slot.id)) } label: {
            VStack(alignment: .leading, spacing: 5) {
                block(state, p).frame(height: 64)
                Text(slot.title).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(p.ink).lineLimit(1).minimumScaleFactor(0.8)
                Text(sub).font(.avenir(13, relativeTo: .footnote)).foregroundStyle(p.graphite).lineLimit(1).minimumScaleFactor(0.8)
                if state == .missed {
                    Text(Fx.catchUp).font(.avenir(13, .demi, relativeTo: .footnote)).foregroundStyle(p.load).underline()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(slot.title), \(sub)")
    }

    /// done = filled with a check, now = blue, missed = hatched, upcoming = empty outline: four states, four shapes.
    @ViewBuilder private func block(_ state: Fx.SlotState, _ p: Palette) -> some View {
        switch state {
        case .done:
            Rectangle().fill(p.ink).overlay(CGlyph(kind: .check, color: p.paper, weight: 3).padding(18))
        case .now:
            Rectangle().fill(p.load)
        case .missed:
            Rectangle().strokeBorder(p.ink, lineWidth: 2).overlay(Hatch(spacing: 7, color: p.ink.opacity(0.55), lineWidth: 1.5).padding(2).clipped())
        case .upcoming:
            Rectangle().strokeBorder(p.ink.opacity(0.4), lineWidth: 2)
        }
    }

    // MARK: Averages

    private var averageBand: some View {
        CBand(.inverse, top: 30, bottom: 30) { p in
            CTitle(text: Fx.averageTitle, size: 36)
            ForEach(Array(Fx.questions.enumerated()), id: \.offset) { q, name in
                VStack(alignment: .leading, spacing: 6) {
                    CRule()
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(name).font(.avenir(18, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
                        Spacer(minLength: 6)
                        if lab.average(q) == nil {
                            Text("–").font(.avenir(34, .regular, relativeTo: .title)).foregroundStyle(p.graphite)
                        } else {
                            CHero(text: lab.averageText(q), size: 48, color: q == 0 ? p.load : p.ink)
                        }
                        Text(Fx.averageOf).font(.avenir(13, relativeTo: .footnote)).foregroundStyle(p.graphite)
                    }
                    HStack(spacing: 0) {
                        ForEach(Fx.slots) { slot in
                            VStack(alignment: .leading, spacing: 1) {
                                Text(slot.title).font(.avenir(12, relativeTo: .caption)).foregroundStyle(p.graphite).lineLimit(1).minimumScaleFactor(0.7)
                                Text(lab.answers[slot.id].map { "\($0[q])" } ?? "–").font(.avenir(17, .demi, relativeTo: .callout)).foregroundStyle(p.ink)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    if q == 0 {
                        Text("heti átlag \(String(format: "%.1f", Fx.energyWeekAverage).replacingOccurrences(of: ".", with: ","))")
                            .font(.avenir(14, .demi, relativeTo: .footnote)).foregroundStyle(p.ink)
                    }
                }
            }
        }
    }

    // MARK: Manual entry

    private var manualBand: some View {
        CBand(.paper, top: 30, bottom: 30) { p in
            CTitle(text: Fx.manualTitle, size: 36)
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Fx.quickDoors[0].title).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
                    Spacer(minLength: 6)
                    Text(lab.waterText).font(.avenir(16, relativeTo: .callout)).foregroundStyle(p.graphite).lineLimit(1).minimumScaleFactor(0.7)
                }
                RangeBar(value: lab.waterFraction, top: 1, color: p.load, track: p.hair, bandColor: .clear, weight: 12)
                CButton(Fx.waterAdd, style: .blue, fill: true) { lab.addWater() }
                    .accessibilityLabel("\(Fx.quickDoors[0].title) \(Fx.waterAdd)")
            }
            CRule()
            CStepper(title: Fx.caffeine, value: lab.countText(lab.caffeine, Fx.caffeineUnit), minusLabel: "\(Fx.caffeine) kevesebb", plusLabel: "\(Fx.caffeine) több") {
                lab.step(\.caffeine, by: -1)
            } plus: { lab.step(\.caffeine, by: 1) }
            CStepper(title: Fx.alcohol, value: lab.countText(lab.alcohol, Fx.alcoholUnit), minusLabel: "\(Fx.alcohol) kevesebb", plusLabel: "\(Fx.alcohol) több") {
                lab.step(\.alcohol, by: -1)
            } plus: { lab.step(\.alcohol, by: 1) }
            CRule()
            row(Fx.supplements, value: Fx.supplementsValue, p) { lab.open(.outside(Fx.supplements)) }
            row(Fx.sportLog, value: nil, p) { lab.open(.outside(Fx.sportLog)) }
        }
    }

    private func row(_ title: String, value: String?, _ p: Palette, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(title).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
                Spacer(minLength: 6)
                if let value { Text(value).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(p.graphite) }
                CGlyph(kind: .arrow).frame(width: 20, height: 14)
            }
            .frame(minHeight: 48).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(value.map { "\(title), \($0)" } ?? title)
    }

    // MARK: Journal

    private var journalBand: some View {
        CBand(.inverse, top: 30, bottom: 30) { p in
            CTitle(text: Fx.journalTitle, size: 36)
            TextField("", text: $lab.journalDraft, prompt: Text(Fx.journalPlaceholder).foregroundStyle(p.graphite), axis: .vertical)
                .font(.avenir(17, relativeTo: .body)).foregroundStyle(p.ink).tint(p.load)
                .lineLimit(2...6)
                .padding(14)
                .overlay(Rectangle().strokeBorder(p.ink, lineWidth: 2))
                .accessibilityLabel(Fx.journalPlaceholder)
            HStack(spacing: 14) {
                CButton(Fx.journalSave, style: .blue) { lab.saveJournal() }
                CLink(Fx.journalOtherDay) { lab.open(.calendar(.naplo)) }
            }
            if lab.journal.isEmpty {
                Text(Fx.journalEmpty).font(.avenir(16, relativeTo: .callout)).foregroundStyle(p.graphite)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(lab.journal.enumerated().reversed()), id: \.offset) { _, entry in
                        CRule()
                        Text(entry).font(.avenir(17, relativeTo: .body)).lineSpacing(3).foregroundStyle(p.ink)
                            .padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    // MARK: Automatic

    private var autoBand: some View {
        CBand(.paper, top: 30, bottom: 40) { p in
            CTitle(text: Fx.autoTitle, size: 36)
            ForEach(Array(Fx.autoRows.enumerated()), id: \.offset) { _, r in
                VStack(alignment: .leading, spacing: 6) {
                    CRule()
                    if r.link {
                        Button { lab.tab = .edzes } label: {
                            HStack(spacing: 10) {
                                Text(r.title).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
                                Spacer(minLength: 6)
                                Text(r.value).font(.avenir(16, relativeTo: .callout)).foregroundStyle(p.graphite)
                                CGlyph(kind: .arrow).frame(width: 20, height: 14)
                            }
                            .frame(minHeight: 48).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(r.title), \(r.value)")
                    } else {
                        HStack(spacing: 10) {
                            Text(r.title).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
                            Spacer(minLength: 6)
                            Text(r.value).font(.avenir(16, relativeTo: .callout)).foregroundStyle(p.graphite)
                        }
                        .frame(minHeight: 40)
                        .accessibilityElement(children: .combine)
                        if let f = r.fraction {
                            RangeBar(value: f, top: 1, color: p.load, track: p.hair, bandColor: .clear, filled: true, weight: 8)
                        }
                    }
                }
            }
        }
    }
}
