import SwiftUI

// D · Napló — the field diary: a vertical time axis with the four check-ins as signs on it, entries left and right
// like margin notes; then the averages, the manual entries, the journal and the automatic readings.

struct DNaploScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 26) {
                DHeader(title: Fx.naploTitle, sub: lab.dateLine(.naplo)) {
                    DIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.naplo)) }
                }
                DWeekStrip(tab: .naplo, spoken: { i in
                    "\(LabState.dayNames[i]) \(Fx.weekNumbers[i]), \(Fx.naploMarks[i] ? "van bejegyzés" : "nincs bejegyzés")"
                }) { i in
                    Circle().fill(Fx.naploMarks[i] ? pal.recovery : .clear)
                        .overlay(Circle().strokeBorder(Fx.naploMarks[i] ? pal.recovery : pal.faint, lineWidth: 1))
                        .frame(width: 7, height: 7)
                }
                switch lab.dataState {
                case .loading, .empty:
                    DStatePanel(tab: .naplo)
                case .offline, .error:
                    DNotice(tab: .naplo)
                    content
                case .normal:
                    content
                }
            }
            .padding(.bottom, 36)
        }
    }

    @ViewBuilder private var content: some View {
        if lab.isToday(.naplo) {
            fourCheckins
            averages
            manual
            journal
            automatic
        } else {
            pastDay
        }
    }

    // MARK: Four check-ins — the vertical axis

    private var fourCheckins: some View {
        DSection(index: "01", title: Fx.fourEyebrow, trailing: "\(lab.checkinsDone) \(Fx.fourOf)") {
            VStack(alignment: .leading, spacing: 12) {
                Text(Fx.fourOpenLine).font(.avenir(16, .medium, relativeTo: .callout)).foregroundStyle(pal.ink)
                if typeSize >= .xxLarge {
                    VStack(spacing: 0) {
                        ForEach(Fx.slots) { slot in
                            slotRow(slot)
                            if slot.id != 3 { Rectangle().fill(pal.hair).frame(height: 1) }
                        }
                    }
                    .dPlate()
                } else {
                    axis.dPlate(padding: 0)
                }
                DCaption(number: 2, text: "A nap tengelye", trailing: "06–22 ó").padding(.horizontal, -22)
                LabPrimaryButton(title: Fx.fourFill) { lab.open(.checkin(1)) }
                Text(Fx.fourHint).font(.avenir(13.5, relativeTo: .footnote)).foregroundStyle(pal.graphite)
            }
        }
    }

    private let axisFrom = 6.0, axisTo = 22.0, axisHeight: CGFloat = 330
    private static let slotHours: [Double] = [8.0, 13.0, 14.5, 18.0]

    private func yFor(_ hour: Double) -> CGFloat {
        20 + CGFloat((hour - axisFrom) / (axisTo - axisFrom)) * (axisHeight - 40)
    }

    private var axis: some View {
        GeometryReader { geo in
            let w = geo.size.width, mid = w / 2
            let blockW = mid - 34
            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in
                    var spine = Path()
                    spine.move(to: CGPoint(x: mid, y: yFor(axisFrom) - 10)); spine.addLine(to: CGPoint(x: mid, y: yFor(axisTo) + 10))
                    ctx.stroke(spine, with: .color(pal.ink.opacity(0.5)), lineWidth: 1)
                    for h in Int(axisFrom)...Int(axisTo) {
                        let y = yFor(Double(h)), major = h % 2 == 0
                        var tick = Path()
                        tick.move(to: CGPoint(x: mid - (major ? 6 : 3), y: y)); tick.addLine(to: CGPoint(x: mid + (major ? 6 : 3), y: y))
                        ctx.stroke(tick, with: .color(pal.ink.opacity(major ? 0.6 : 0.3)), lineWidth: 1)
                    }
                    // the hour numbers hang on the spine
                    for h in [6, 10, 16, 20, 22] {
                        let text = Text(String(format: "%02d", h)).font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundColor(pal.faint)
                        ctx.draw(text, at: CGPoint(x: mid - 10, y: yFor(Double(h))), anchor: .trailing)
                    }
                    // now
                    let ny = yFor(Self.hours(Fx.clock))
                    var now = Path()
                    now.move(to: CGPoint(x: mid - 16, y: ny)); now.addLine(to: CGPoint(x: mid + 16, y: ny))
                    ctx.stroke(now, with: .color(pal.recovery), lineWidth: 1.5)
                    // leaders from the signs to their notes
                    for slot in Fx.slots {
                        let left = slot.id % 2 == 0
                        let y = yFor(Self.slotHours[slot.id])
                        var leader = Path()
                        leader.move(to: CGPoint(x: mid + (left ? -10 : 10), y: y))
                        leader.addLine(to: CGPoint(x: left ? mid - 26 : mid + 26, y: y))
                        ctx.stroke(leader, with: .color(pal.ink.opacity(0.5)), lineWidth: 1)
                    }
                }
                .accessibilityHidden(true)
                Text(Fx.clock).dMono(9.5, .medium).foregroundStyle(pal.recovery)
                    .position(x: mid + 40, y: yFor(Self.hours(Fx.clock)) - 9)
                ForEach(Fx.slots) { slot in
                    let left = slot.id % 2 == 0
                    let y = yFor(Self.slotHours[slot.id])
                    sign(slot).position(x: mid, y: y)
                    slotNote(slot, left: left).frame(width: blockW, alignment: left ? .trailing : .leading)
                        .position(x: left ? mid - 28 - blockW / 2 : mid + 28 + blockW / 2, y: y)
                }
            }
        }
        .frame(height: axisHeight)
    }

    private static func hours(_ time: String) -> Double {
        let p = time.split(separator: ":").compactMap { Double($0) }
        return p.count == 2 ? p[0] + p[1] / 60 : 0
    }

    /// The sign on the axis: filled = done, ring = open now, dashed = missed, hollow = coming.
    private func sign(_ slot: Fx.Slot) -> some View {
        let state = lab.slotState(slot)
        return ZStack {
            Circle().fill(pal.paper).frame(width: 16, height: 16)
            switch state {
            case .done: Circle().fill(pal.recovery).frame(width: 14, height: 14)
            case .now:
                Circle().strokeBorder(pal.recovery, lineWidth: 2).frame(width: 16, height: 16)
                Circle().fill(pal.recovery).frame(width: 5, height: 5)
            case .missed: Circle().strokeBorder(pal.ink, style: StrokeStyle(lineWidth: 1.2, dash: [2, 2])).frame(width: 14, height: 14)
            case .upcoming: Circle().strokeBorder(pal.ink.opacity(0.6), lineWidth: 1.2).frame(width: 14, height: 14)
            }
        }
        .accessibilityHidden(true)
    }

    private func slotNote(_ slot: Fx.Slot, left: Bool) -> some View {
        let state = lab.slotState(slot)
        return VStack(alignment: left ? .trailing : .leading, spacing: 2) {
            Button { lab.open(.checkin(slot.id)) } label: {
                VStack(alignment: left ? .trailing : .leading, spacing: 1) {
                    Text(slot.title).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                    Text(lab.slotSub(slot)).dMono(10, tracking: 0.3).foregroundStyle(state == .now ? pal.recovery : pal.graphite)
                }
                .frame(minHeight: 40).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(slot.title), \(lab.slotSub(slot))")
            if state == .missed {
                Button { lab.open(.checkin(slot.id)) } label: {
                    Text(Fx.catchUp).font(.avenir(13, .demi, relativeTo: .footnote)).foregroundStyle(pal.ink)
                        .padding(.horizontal, 10).frame(minHeight: 32)
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(pal.ink.opacity(0.5), lineWidth: 1))
                        .padding(.vertical, 6).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(Fx.catchUp), \(slot.title)")
            }
        }
    }

    private func slotRow(_ slot: Fx.Slot) -> some View {
        HStack(spacing: 14) {
            sign(slot)
            Button { lab.open(.checkin(slot.id)) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(slot.title).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(pal.ink)
                    Text(lab.slotSub(slot)).dMono(11).foregroundStyle(pal.graphite)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(slot.title), \(lab.slotSub(slot))")
            Spacer(minLength: 0)
            if lab.slotState(slot) == .missed { LabQuietButton(title: Fx.catchUp) { lab.open(.checkin(slot.id)) } }
        }
        .padding(.vertical, 4)
    }

    // MARK: Averages

    private var averages: some View {
        DSection(index: "03", title: Fx.averageTitle) {
            // One plate, four rows: four separate plates were mostly empty space while the day has no answers yet.
            VStack(spacing: 0) {
                ForEach(Array(Fx.questions.enumerated()), id: \.offset) { q, name in
                    if q > 0 { Rectangle().fill(pal.hair).frame(height: 1) }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(name).dMono(11, .semibold).foregroundStyle(pal.ink)
                            Spacer(minLength: 8)
                            Text(lab.averageText(q)).font(.avenir(26, .regular, relativeTo: .title2)).foregroundStyle(pal.ink)
                            Text(Fx.averageOf).font(.mono(11)).foregroundStyle(pal.graphite).fixedSize(horizontal: false, vertical: true)
                        }
                        RangeBar(value: lab.average(q) ?? 0, top: 10, color: q == 0 ? pal.recovery : pal.ink, track: pal.hair, bandColor: .clear, filled: lab.average(q) != nil, weight: 4)
                            .frame(height: 12)
                        HStack(spacing: 0) {
                            ForEach(Array(Fx.slots.enumerated()), id: \.offset) { i, slot in
                                VStack(spacing: 2) {
                                    Text(answerText(i, q)).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                                    Text(slot.title).font(.mono(10)).foregroundStyle(pal.graphite).lineLimit(1).minimumScaleFactor(0.7)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        if q == 0 {
                            Text(weekAverageText)
                                .dMono(10.5).foregroundStyle(pal.graphite)
                        }
                    }
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.vertical, -12)
            .dPlate()
        }
    }

    private func answerText(_ slot: Int, _ q: Int) -> String {
        guard let values = lab.answers[slot] else { return "–" }
        return String(values[q])
    }
    private var weekAverageText: String {
        let number: String = String(Fx.energyWeekAverage).replacingOccurrences(of: ".", with: ",")
        return "heti átlag " + number
    }

    // MARK: Manual

    private var manual: some View {
        DSection(index: "04", title: Fx.manualTitle) {
            VStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Víz").dMono(11, .semibold).foregroundStyle(pal.ink)
                        Spacer()
                        Text(lab.waterText).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                    }
                    RangeBar(value: lab.waterFraction, top: 1, color: pal.ink, track: pal.hair, bandColor: .clear, weight: 5)
                    LabQuietButton(title: Fx.waterAdd) { lab.addWater() }
                }
                .dPlate()
                stepper(Fx.caffeine, lab.countText(lab.caffeine, Fx.caffeineUnit), \.caffeine)
                stepper(Fx.alcohol, lab.countText(lab.alcohol, Fx.alcoholUnit), \.alcohol)
                VStack(spacing: 0) {
                    linkRow(Fx.supplements, value: Fx.supplementsValue) { lab.open(.outside(Fx.supplements)) }
                    Rectangle().fill(pal.hair).frame(height: 1)
                    linkRow(Fx.sportLog, value: nil) { lab.open(.outside(Fx.sportLog)) }
                }
                .dPlate(padding: 12)
            }
        }
    }

    private func stepper(_ name: String, _ value: String, _ key: ReferenceWritableKeyPath<LabState, Int>) -> some View {
        HStack(spacing: 10) {
            Text(name).dMono(11, .semibold).foregroundStyle(pal.ink)
            Spacer(minLength: 6)
            Button { lab.step(key, by: -1) } label: {
                DGlyph(kind: .minus).frame(width: 18, height: 18).frame(width: 44, height: 44)
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(pal.hair, lineWidth: 1)).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("\(name) kevesebb")
            Text(value).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink).frame(minWidth: 70)
            Button { lab.step(key, by: 1) } label: {
                DGlyph(kind: .plus).frame(width: 18, height: 18).frame(width: 44, height: 44)
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(pal.hair, lineWidth: 1)).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("\(name) több")
        }
        .dPlate(padding: 12)
        .padding(.vertical, 0)
    }

    private func linkRow(_ title: String, value: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.avenir(16, .medium, relativeTo: .callout)).foregroundStyle(pal.ink)
                Spacer(minLength: 8)
                if let value { Text(value).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(pal.graphite) }
                DGlyph(kind: .arrow).frame(width: 14, height: 14)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Journal

    private var journal: some View {
        DSection(index: "05", title: Fx.journalTitle) {
            VStack(alignment: .leading, spacing: 12) {
                TextField(Fx.journalPlaceholder, text: $lab.journalDraft, axis: .vertical)
                    .font(.avenir(16, relativeTo: .body)).foregroundStyle(pal.ink).lineLimit(2...5)
                    .padding(12).frame(minHeight: 70, alignment: .topLeading)
                    .background(pal.plate, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(pal.ink.opacity(0.4), lineWidth: 1))
                    .accessibilityLabel(Fx.journalPlaceholder)
                HStack(spacing: 12) {
                    LabPrimaryButton(title: Fx.journalSave) { lab.saveJournal() }.frame(maxWidth: 160)
                    LabQuietButton(title: Fx.journalOtherDay) { lab.open(.calendar(.naplo)) }
                }
                if lab.journal.isEmpty {
                    Text(Fx.journalEmpty).font(.avenir(14.5, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                } else {
                    ForEach(Array(lab.journal.enumerated()), id: \.offset) { i, entry in
                        HStack(alignment: .top, spacing: 12) {
                            Text(String(format: "%02d", i + 1)).dMono(10.5).foregroundStyle(pal.recovery).padding(.top, 3)
                            Text(entry).font(.avenir(16, relativeTo: .body)).foregroundStyle(pal.ink)
                        }
                        .dPlate(padding: 12)
                    }
                }
            }
        }
    }

    // MARK: Automatic

    private var automatic: some View {
        DSection(index: "06", title: Fx.autoTitle) {
            VStack(spacing: 0) {
                ForEach(Array(Fx.autoRows.enumerated()), id: \.offset) { i, row in
                    if i > 0 { Rectangle().fill(pal.hair).frame(height: 1) }
                    Button { if row.link { lab.tab = .edzes } } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(row.title).font(.avenir(16, .medium, relativeTo: .callout)).foregroundStyle(pal.ink)
                                Spacer(minLength: 8)
                                Text(row.value).font(.mono(13)).foregroundStyle(pal.graphite).multilineTextAlignment(.trailing)
                                if row.link { DGlyph(kind: .arrow).frame(width: 14, height: 14) }
                            }
                            if let f = row.fraction {
                                RangeBar(value: f, top: 1, color: row.title == "Lépés" ? pal.load : pal.ink, track: pal.hair, bandColor: .clear, weight: 3)
                                    .frame(height: 12)
                            }
                        }
                        .padding(.vertical, 8).frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                }
            }
            .dPlate(padding: 12)
        }
    }

    // MARK: Another day

    @ViewBuilder private var pastDay: some View {
        let i = lab.selectedDay(.naplo)
        let day = Fx.pastDays[i]
        DSection(index: "01", title: day?.boop != nil ? Fx.pastTitle : lab.dateLine(.naplo), trailing: day?.boop != nil ? lab.dateLine(.naplo) : nil) {
            VStack(alignment: .leading, spacing: 12) {
                if let boop = day?.boop {
                    Text(boop).font(.avenir(16.5, relativeTo: .body)).lineSpacing(4).foregroundStyle(pal.ink).dPlate()
                }
                // the day's check-ins on a small axis
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array((day?.checkins ?? []).enumerated()), id: \.offset) { idx, c in
                        HStack(alignment: .top, spacing: 12) {
                            Text(c.time).font(.mono(12, .medium)).foregroundStyle(pal.graphite).frame(width: 46, alignment: .leading)
                            ZStack(alignment: .top) {
                                Rectangle().fill(pal.hair).frame(width: 1)
                                Circle().fill(pal.recovery).frame(width: 10, height: 10).padding(.top, 3)
                            }
                            .frame(width: 10)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.slot).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                                Text("Energia \(c.energy) / 10").font(.mono(12)).foregroundStyle(pal.graphite)
                            }
                            .padding(.bottom, 14)
                            Spacer(minLength: 0)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 4)
                Text(day?.journal ?? Fx.pastJournalEmpty).font(.avenir(16, relativeTo: .body)).foregroundStyle(day?.journal == nil ? pal.graphite : pal.ink)
                    .dPlate()
                LabQuietButton(title: Fx.backToToday) { withAnimation { lab.day[.naplo] = nil } }
            }
        }
    }
}
