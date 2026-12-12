import SwiftUI

// B · Napló — almost undecorated: a thin 16-pt strip of artwork, the four check-ins as four numbered catalogue items,
// quick stepper rows, the journal line, the automatic rows on hairline scales. Checklist: TARTALOM-LELTAR.md §Napló.

struct BNaploScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState private var journalFocus: Bool

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 24) {
                BFlowStrip().frame(height: 16).padding(.top, 8).accessibilityHidden(true)
                BHeader(title: Fx.naploTitle, sub: lab.dateLine(.naplo)) {
                    BIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.naplo)) }
                }
                BWeekStrip(tab: .naplo) { i in
                    if i <= Fx.todayIndex && Fx.naploMarks[i] { Circle().fill(pal.ink).frame(width: 5, height: 5) }
                    else if i <= Fx.todayIndex { Circle().strokeBorder(pal.faint, lineWidth: 1).frame(width: 5, height: 5) }
                }
                switch lab.dataState {
                case .loading, .empty: BStatePanel(tab: .naplo)
                case .offline, .error: BStatePanel(tab: .naplo); dayContent(lab.selectedDay(.naplo))
                case .normal: dayContent(lab.selectedDay(.naplo))
                }
            }
            .padding(.bottom, 36)
        }
    }

    @ViewBuilder private func dayContent(_ day: Int) -> some View {
        if lab.isToday(.naplo) {
            four
            average
            manual
            journal
            auto
        } else {
            past(day)
        }
    }

    // MARK: Another day

    private func past(_ day: Int) -> some View {
        let entry = Fx.pastDays[day]
        return VStack(alignment: .leading, spacing: 24) {
            BSection(label: Fx.pastTitle, note: lab.dateLine(.naplo), stacked: true) {
                if let boop = entry?.boop {
                    Text(boop).font(.serif(19, relativeTo: .body)).lineSpacing(4).foregroundStyle(pal.ink)
                }
                if let checkins = entry?.checkins {
                    VStack(spacing: 0) {
                        ForEach(Array(checkins.enumerated()), id: \.offset) { i, c in
                            Rectangle().fill(pal.hair).frame(height: 1)
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(String(format: "%02d", i + 1)).font(.avenir(12, relativeTo: .caption)).foregroundStyle(pal.faint)
                                Text(c.slot).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                                Text(c.time).font(.avenir(13, relativeTo: .footnote)).monospacedDigit().foregroundStyle(pal.graphite)
                                Spacer(minLength: 6)
                                Text("\(Fx.questions[0]) \(c.energy) / 10").font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                            }
                            .frame(minHeight: 44)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                Rectangle().fill(pal.hair).frame(height: 1)
                Text(entry?.journal ?? Fx.pastJournalEmpty).font(.serif(17, relativeTo: .body)).italic()
                    .foregroundStyle(entry?.journal == nil ? pal.graphite : pal.ink)
                BLink(title: Fx.backToToday) { withAnimation { lab.day[.naplo] = nil } }
            }
        }
    }

    // MARK: The four check-ins

    private var four: some View {
        BSection(label: Fx.fourEyebrow, stacked: true) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(lab.checkinsDone)").font(.avenir(48, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                Text(Fx.fourOf).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
            }
            .accessibilityElement(children: .combine)
            Text(Fx.fourOpenLine).font(.serif(18, relativeTo: .body)).foregroundStyle(pal.ink)
            VStack(spacing: 0) {
                ForEach(Fx.slots) { slot in
                    Rectangle().fill(pal.hair).frame(height: 1)
                    slotRow(slot)
                }
                Rectangle().fill(pal.hair).frame(height: 1)
            }
            LabPrimaryButton(title: Fx.fourFill) { lab.open(.checkin(1)) }
            Text(Fx.fourHint).font(.avenir(13, relativeTo: .footnote)).foregroundStyle(pal.graphite)
        }
    }

    private func slotRow(_ slot: Fx.Slot) -> some View {
        let state = lab.slotState(slot)
        return HStack(spacing: 10) {
            Button { lab.open(.checkin(slot.id)) } label: {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(String(format: "%02d", slot.id + 1)).font(.avenir(12, relativeTo: .caption)).foregroundStyle(pal.faint)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(slot.title).font(.avenir(17, state == .now ? .demi : .regular, relativeTo: .headline))
                            .foregroundStyle(state == .upcoming ? pal.graphite : pal.ink)
                        Text(lab.slotSub(slot)).font(.avenir(13, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                    }
                    Spacer(minLength: 4)
                    switch state {
                    case .done: BGlyph(kind: .check).frame(width: 16, height: 16)
                    case .now:
                        HStack(spacing: 5) { Circle().fill(pal.recovery).frame(width: 5, height: 5); Rectangle().fill(pal.recovery).frame(width: 18, height: 1) }
                    case .missed: Rectangle().strokeBorder(pal.faint, style: StrokeStyle(lineWidth: 1, dash: [2, 2])).frame(width: 18, height: 1)
                    case .upcoming: EmptyView()
                    }
                }
                .frame(minHeight: 48).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(slot.title), \(lab.slotSub(slot))")
            if state == .missed {
                Button { lab.open(.checkin(slot.id)) } label: {
                    Text(Fx.catchUp).font(.avenir(14, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                        .underline(true, color: pal.load).padding(.horizontal, 6).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(Fx.catchUp): \(slot.title)")
            }
        }
    }

    // MARK: Averages

    private var average: some View {
        BSection(label: Fx.averageTitle, stacked: true) {
            ForEach(Array(Fx.questions.enumerated()), id: \.offset) { q, name in
                if q > 0 { Rectangle().fill(pal.hair).frame(height: 1) }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(name).font(.avenir(11, .demi, relativeTo: .caption)).textCase(.uppercase).tracking(1.2).foregroundStyle(pal.ink)
                        Spacer(minLength: 6)
                        Text(lab.averageText(q)).font(lab.average(q) == nil ? .avenir(22, relativeTo: .title3) : .avenir(40, .ultraLight, relativeTo: .largeTitle))
                            .foregroundStyle(lab.average(q) == nil ? pal.faint : pal.ink)
                        Text(Fx.averageOf).font(.avenir(12, relativeTo: .caption)).foregroundStyle(pal.graphite)
                    }
                    .accessibilityElement(children: .combine)
                    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 0))
                    layout {
                        ForEach(Fx.slots) { slot in
                            HStack(spacing: 5) {
                                Text(slot.title).font(.avenir(11.5, relativeTo: .caption)).foregroundStyle(pal.graphite)
                                Text(lab.answers[slot.id].map { "\($0[q])" } ?? "–").font(.avenir(14, .demi, relativeTo: .footnote)).foregroundStyle(pal.ink)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    if q == 0 {
                        Text("Heti átlag \(String(format: "%.1f", Fx.energyWeekAverage).replacingOccurrences(of: ".", with: ","))")
                            .font(.avenir(13, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                    }
                }
            }
        }
    }

    // MARK: Manual entry

    private var manual: some View {
        BSection(label: Fx.manualTitle, stacked: true) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(Fx.quickDoors[0].title).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                    Spacer(minLength: 6)
                    Text(lab.waterText).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                }
                RangeBar(value: lab.waterFraction, top: 1, color: pal.ink, track: pal.hair, bandColor: .clear, filled: true, weight: 4)
                LabQuietButton(title: Fx.waterAdd) { lab.addWater() }
            }
            .accessibilityElement(children: .contain)
            Rectangle().fill(pal.hair).frame(height: 1)
            stepper(Fx.caffeine, value: lab.countText(lab.caffeine, Fx.caffeineUnit), \.caffeine)
            Rectangle().fill(pal.hair).frame(height: 1)
            stepper(Fx.alcohol, value: lab.countText(lab.alcohol, Fx.alcoholUnit), \.alcohol)
            Rectangle().fill(pal.hair).frame(height: 1)
            linkRow(Fx.supplements, value: Fx.supplementsValue) { lab.open(.outside(Fx.supplements)) }
            Rectangle().fill(pal.hair).frame(height: 1)
            linkRow(Fx.sportLog, value: nil) { lab.open(.outside(Fx.sportLog)) }
        }
    }

    private func stepper(_ name: String, value: String, _ key: ReferenceWritableKeyPath<LabState, Int>) -> some View {
        HStack(spacing: 4) {
            Text(name).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
            Spacer(minLength: 6)
            Button { lab.step(key, by: -1) } label: {
                Rectangle().fill(pal.ink).frame(width: 14, height: 1).tapTarget()
            }
            .buttonStyle(.plain).accessibilityLabel("\(name) eggyel kevesebb")
            Text(value).font(.avenir(15, relativeTo: .subheadline)).monospacedDigit().foregroundStyle(pal.ink)
                .frame(minWidth: 62).multilineTextAlignment(.center)
            Button { lab.step(key, by: 1) } label: { BGlyph(kind: .plus).frame(width: 14, height: 14).tapTarget() }
                .buttonStyle(.plain).accessibilityLabel("\(name) eggyel több")
        }
        .frame(minHeight: 48)
        .accessibilityElement(children: .contain)
    }

    private func linkRow(_ title: String, value: String?, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                Spacer(minLength: 6)
                if let value { Text(value).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(pal.graphite) }
                BGlyph(kind: .arrow).frame(width: 14, height: 14)
            }
            .frame(minHeight: 48).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    // MARK: Journal

    private var journal: some View {
        BSection(label: Fx.journalTitle, stacked: true) {
            TextField(Fx.journalPlaceholder, text: $lab.journalDraft, axis: .vertical)
                .font(.serif(18, relativeTo: .body)).foregroundStyle(pal.ink).lineLimit(2...6)
                .focused($journalFocus)
                .padding(.vertical, 8)
                .overlay(alignment: .bottom) { Rectangle().fill(journalFocus ? pal.ink : pal.hair).frame(height: 1) }
                .accessibilityLabel(Fx.journalPlaceholder)
            HStack(spacing: 18) {
                LabQuietButton(title: Fx.journalSave) { lab.saveJournal(); journalFocus = false }
                BLink(title: Fx.journalOtherDay) { lab.open(.calendar(.naplo)) }
            }
            if lab.journal.isEmpty {
                Text(Fx.journalEmpty).font(.serif(16, relativeTo: .body)).italic().foregroundStyle(pal.graphite)
            } else {
                ForEach(Array(lab.journal.enumerated()), id: \.offset) { _, line in
                    Rectangle().fill(pal.hair).frame(height: 1)
                    Text(line).font(.serif(17, relativeTo: .body)).foregroundStyle(pal.ink)
                }
            }
        }
    }

    // MARK: Automatic rows

    private var auto: some View {
        BSection(label: Fx.autoTitle, stacked: true) {
            ForEach(Array(Fx.autoRows.enumerated()), id: \.offset) { i, row in
                if i > 0 { Rectangle().fill(pal.hair).frame(height: 1) }
                let content = VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(row.title).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                        Spacer(minLength: 6)
                        Text(row.value).font(.avenir(14.5, relativeTo: .subheadline)).foregroundStyle(pal.graphite).multilineTextAlignment(.trailing)
                        if row.link { BGlyph(kind: .arrow).frame(width: 14, height: 14) }
                    }
                    if let f = row.fraction {
                        RangeBar(value: f, top: 1, color: pal.ink, track: pal.hair, bandColor: .clear, filled: true, weight: 3)
                    }
                }
                .frame(minHeight: 44).contentShape(Rectangle())
                if row.link {
                    Button { lab.tab = .edzes } label: { content }.buttonStyle(.plain).accessibilityElement(children: .combine)
                } else {
                    content.accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// Topographic flow as a 16-pt strip: a few hairline contours drifting across the top of the page.
struct BFlowStrip: View {
    @Environment(\.pal) private var pal
    var body: some View {
        Canvas { ctx, size in
            for k in 0..<5 {
                var p = Path()
                let base = size.height * (0.12 + 0.19 * CGFloat(k))
                var x: CGFloat = 0
                while x <= size.width {
                    let t = Double(x / size.width)
                    let y = base + CGFloat(sin(t * 9 + Double(k) * 0.7) * 2.2 + sin(t * 3.4 + Double(k)) * 2.6)
                    if x == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
                    x += 3
                }
                ctx.stroke(p, with: .color(pal.ink.opacity(k == 2 ? 0.6 : 0.3)), lineWidth: k == 2 ? 0.9 : 0.6)
            }
        }
    }
}
