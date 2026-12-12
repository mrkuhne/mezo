import SwiftUI

// A · Napló — the journal is the ledger's home: the four check-ins as a table, the day's averages as a 4 × 4 grid,
// manual entries as stepper rows, automatic data as plain rows.

struct ANaploScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState private var journalFocus: Bool

    private let slotNames = ["Reggel", "Délben", "Délután", "Este"]

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 0) {
                AHeader(title: Fx.naploTitle, sub: lab.dateLine(.naplo)) {
                    AIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.naplo)) }
                }
                AWeekStrip(tab: .naplo) { i in
                    AMarkView(mark: Fx.naploMarks[i] ? .filled : (i > Fx.todayIndex ? .none : .hollow), color: pal.ink, size: 8)
                }
                switch lab.dataState {
                case .loading, .empty:
                    AStatePanel(tab: .naplo)
                case .offline, .error:
                    AStatePanel(tab: .naplo)
                    dayContent(for: lab.selectedDay(.naplo))
                case .normal:
                    dayContent(for: lab.selectedDay(.naplo))
                }
            }
            .padding(.bottom, 36)
        }
    }

    @ViewBuilder private func dayContent(for day: Int) -> some View {
        if !lab.isToday(.naplo) {
            past(day)
        } else {
            four
            averages
            manual
            journal
            auto
        }
    }

    // MARK: Another day

    private func past(_ day: Int) -> some View {
        let data = Fx.pastDays[day]
        return ASection(label: Fx.pastTitle, summary: lab.dateLine(.naplo)) {
            VStack(alignment: .leading, spacing: 0) {
                if let line = data?.boop {
                    Text(line).font(.aText(15.5)).lineSpacing(3).foregroundStyle(pal.ink).padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .bottom) { ARule() }
                }
                ForEach(Array((data?.checkins ?? []).enumerated()), id: \.offset) { _, c in
                    ASplit(alignment: .firstTextBaseline) {
                        HStack(spacing: 10) {
                            Text(c.time).font(.aSmall(13)).foregroundStyle(pal.graphite).frame(width: 44, alignment: .leading)
                            Text(c.slot).font(.aText(15)).foregroundStyle(pal.ink)
                        }
                    } trail: {
                        Text("Energia \(c.energy) / 10").font(.aFig(15)).foregroundStyle(pal.ink)
                    }
                    .aRow(minHeight: 44)
                    .accessibilityElement(children: .combine)
                }
                Text(data?.journal ?? Fx.pastJournalEmpty).font(.aText(15)).foregroundStyle(data?.journal == nil ? pal.graphite : pal.ink)
                    .padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
                ALink(title: Fx.backToToday) { lab.day[.naplo] = nil }
            }
        }
    }

    // MARK: Four check-ins

    private var four: some View {
        ASection(label: Fx.fourEyebrow, summary: "\(lab.checkinsDone) \(Fx.fourOf)") {
            Text(Fx.fourOpenLine).font(.aText(14.5)).foregroundStyle(pal.ink).padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .bottom) { ARule() }
            ForEach(Fx.slots) { slot in
                let state = lab.slotState(slot)
                Button { lab.open(.checkin(slot.id)) } label: {
                    HStack(spacing: 12) {
                        AMarkView(mark: mark(state), color: pal.ink, size: 11)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(slot.title).font(.aText(15.5)).foregroundStyle(state == .upcoming ? pal.graphite : pal.ink)
                            Text(lab.slotSub(slot)).font(.aSmall()).foregroundStyle(pal.graphite)
                        }
                        Spacer(minLength: 8)
                        if state == .missed {
                            Text(Fx.catchUp).font(.aHead(14)).foregroundStyle(pal.ink)
                        }
                        AGlyph(kind: .chevron).frame(width: 9, height: 9)
                    }
                    .aRow(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(slot.title), \(lab.slotSub(slot))\(state == .missed ? ", " + Fx.catchUp : "")")
            }
            VStack(alignment: .leading, spacing: 8) {
                LabPrimaryButton(title: Fx.fourFill) { lab.open(.checkin(1)) }
                Text(Fx.fourHint).font(.aSmall()).foregroundStyle(pal.graphite)
            }
            .padding(.top, 12)
        }
    }

    private func mark(_ s: Fx.SlotState) -> AMark {
        switch s {
        case .done: .filled
        case .now: .dot
        case .missed: .cross
        case .upcoming: .hollow
        }
    }

    // MARK: Averages — the 4 × 4 grid

    private var averages: some View {
        let compact = !typeSize.isAccessibilitySize
        return ASection(label: Fx.averageTitle) {
            if compact {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Text("Átlag").font(.aSmall(11)).foregroundStyle(pal.ink).frame(width: 46).lineLimit(1)
                    ForEach(slotNames, id: \.self) { n in
                        Text(n).font(.aSmall(11)).foregroundStyle(pal.graphite).frame(width: 46).lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                .padding(.vertical, 6).overlay(alignment: .bottom) { ARule() }
                .accessibilityHidden(true)
            }
            ForEach(Array(Fx.questions.enumerated()), id: \.offset) { qi, q in
                VStack(alignment: .leading, spacing: 4) {
                    if compact {
                        HStack(spacing: 0) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(q).font(.aText(14.5)).foregroundStyle(pal.ink)
                                Text(qi == 0 ? "\(Fx.averageOf) · Heti átlag \(weekAvg)" : Fx.averageOf).font(.aSmall(11)).foregroundStyle(pal.graphite)
                                    .lineLimit(2).minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text(lab.averageText(qi)).font(.aFig(21)).foregroundStyle(pal.ink).frame(width: 46)
                            ForEach(0..<4, id: \.self) { s in
                                cell(qi, s).frame(width: 46)
                            }
                        }
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(lab.averageText(qi)).font(.aFig(24)).foregroundStyle(pal.ink)
                            Text(q).font(.aText(15)).foregroundStyle(pal.ink)
                        }
                        Text(qi == 0 ? "\(Fx.averageOf) · Heti átlag \(weekAvg)" : Fx.averageOf).font(.aSmall()).foregroundStyle(pal.graphite)
                        ForEach(0..<4, id: \.self) { s in
                            HStack { Text(slotNames[s]).font(.aText(14)).foregroundStyle(pal.graphite); Spacer(); cell(qi, s) }
                        }
                    }
                }
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { ARule() }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var weekAvg: String { String(format: "%.1f", Fx.energyWeekAverage).replacingOccurrences(of: ".", with: ",") }

    private func cell(_ question: Int, _ slot: Int) -> some View {
        let value = lab.answers[slot]?[question]
        return Text(value.map { "\($0)" } ?? "–").font(.aFig(16))
            .foregroundStyle(value == nil ? pal.faint : pal.ink)
    }

    // MARK: Manual

    private var manual: some View {
        ASection(label: Fx.manualTitle) {
            ASplit {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Víz").font(.aText(15)).foregroundStyle(pal.ink)
                        Spacer(minLength: 8)
                        Text(lab.waterText).font(.aFig(15)).foregroundStyle(pal.ink)
                    }
                    RangeBar(value: lab.waterFraction, top: 1, color: pal.recovery, track: pal.hair, bandColor: .clear, weight: 4)
                }
            } trail: {
                Button { lab.addWater() } label: {
                    Text(Fx.waterAdd).font(.aHead(14)).foregroundStyle(pal.ink).frame(minWidth: 64).frame(height: 44)
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(pal.ink.opacity(0.5), lineWidth: 1)).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("Víz \(Fx.waterAdd)")
            }
            .aRow(minHeight: 56)
            stepperRow(Fx.caffeine, Fx.caffeineUnit, \.caffeine, lab.caffeine)
            stepperRow(Fx.alcohol, Fx.alcoholUnit, \.alcohol, lab.alcohol)
            ATapRow(title: Fx.supplements, value: Fx.supplementsValue) { lab.open(.outside(Fx.supplements)) }
            ATapRow(title: Fx.sportLog) { lab.open(.outside(Fx.sportLog)) }
        }
    }

    private func stepperRow(_ title: String, _ unit: String, _ key: ReferenceWritableKeyPath<LabState, Int>, _ value: Int) -> some View {
        ASplit {
            Text(title).font(.aText(15)).foregroundStyle(pal.ink)
        } trail: {
            AStepper(label: title, value: lab.countText(value, unit), dec: { lab.step(key, by: -1) }, inc: { lab.step(key, by: 1) })
        }
        .aRow(minHeight: 56)
    }

    // MARK: Journal

    private var journal: some View {
        ASection(label: Fx.journalTitle) {
            VStack(alignment: .leading, spacing: 10) {
                TextField(Fx.journalPlaceholder, text: $lab.journalDraft, axis: .vertical)
                    .font(.aText(15.5)).foregroundStyle(pal.ink).lineLimit(2...5).focused($journalFocus)
                    .padding(10).frame(minHeight: 64, alignment: .topLeading)
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(pal.ink.opacity(0.5), lineWidth: 1))
                    .accessibilityLabel(Fx.journalPlaceholder)
                HStack(spacing: 18) {
                    LabPrimaryButton(title: Fx.journalSave) { journalFocus = false; lab.saveJournal() }
                        .frame(width: typeSize.isAccessibilitySize ? nil : 150)
                    ALink(title: Fx.journalOtherDay) { lab.open(.calendar(.naplo)) }
                }
            }
            .padding(.vertical, 12).overlay(alignment: .bottom) { ARule() }
            if lab.journal.isEmpty {
                Text(Fx.journalEmpty).font(.aText(14.5)).foregroundStyle(pal.graphite).padding(.vertical, 12)
            } else {
                ForEach(Array(lab.journal.enumerated()), id: \.offset) { _, entry in
                    Text(entry).font(.aText(15)).foregroundStyle(pal.ink).aRow()
                }
            }
        }
    }

    // MARK: Automatic

    private var auto: some View {
        ASection(label: Fx.autoTitle) {
            ForEach(Array(Fx.autoRows.enumerated()), id: \.offset) { _, row in
                if row.link {
                    ATapRow(title: row.title, value: row.value) { lab.tab = .edzes }
                } else {
                    VStack(alignment: .leading, spacing: 5) {
                        ASplit(alignment: .firstTextBaseline) {
                            Text(row.title).font(.aText(15)).foregroundStyle(pal.ink)
                        } trail: {
                            Text(row.value).font(.aFig(15)).foregroundStyle(pal.ink)
                        }
                        if let f = row.fraction {
                            RangeBar(value: f, top: 1, color: pal.ink, track: pal.hair, bandColor: .clear, weight: 4)
                        }
                    }
                    .aRow(minHeight: 44)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
