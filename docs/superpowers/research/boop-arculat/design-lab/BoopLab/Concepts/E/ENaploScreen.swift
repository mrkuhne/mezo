import SwiftUI

// E · Napló — the register: a dated week strip, the four check-ins as four columns, a table of averages, manual entry,
// the journal, the automatic lines.

struct ENaploScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 28) {
                EMasthead(title: Fx.naploTitle, dateline: [lab.dateLine(.naplo), "\(lab.checkinsDone) \(Fx.fourOf)"]) {
                    EIconButton(symbol: "calendar", label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.naplo)) }
                }
                switch lab.dataState {
                case .loading, .empty: EStatePanel(tab: .naplo)
                case .offline, .error: EStatePanel(tab: .naplo); content
                case .normal: content
                }
            }
            .padding(.bottom, 30)
        }
    }

    @ViewBuilder private var content: some View {
        EWeekStrip(tab: .naplo) { i, selected in
            let c = selected ? pal.onInverse : pal.ink
            if i > Fx.todayIndex { Color.clear.frame(width: 12, height: 12) }
            else if Fx.naploMarks[i] { Rectangle().fill(c).frame(width: 12, height: 12) }
            else { Rectangle().strokeBorder(c, lineWidth: 1.2).frame(width: 12, height: 12) }
        }
        if lab.isToday(.naplo) {
            four
            averages
            manual
            journal
            auto
        } else {
            past
        }
    }

    // MARK: Another day

    @ViewBuilder private var past: some View {
        let i = lab.selectedDay(.naplo)
        let day = Fx.pastDays[i]
        ESection(title: Fx.pastTitle, note: lab.dateLine(.naplo)) {
            if let boop = day?.boop {
                Text(boop).font(.serif(20, .regular, relativeTo: .title3)).lineSpacing(4).foregroundStyle(pal.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array((day?.checkins ?? []).enumerated()), id: \.offset) { n, c in
                    if n > 0 { ERule(weight: .hair) }
                    HStack(alignment: .firstTextBaseline) {
                        Text(c.slot).font(.serif(18, .bold, relativeTo: .headline)).foregroundStyle(pal.ink)
                        Text(c.time).font(.sf(14, .regular, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                        Spacer()
                        Text("\(Fx.questions[0]) \(c.energy) / 10").font(.sf(15, .bold, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                    }
                    .padding(.vertical, 10).frame(minHeight: 44)
                    .accessibilityElement(children: .combine)
                }
                ERule(weight: .thin)
            }
            if let journal = day?.journal {
                Text(journal).font(.serif(18, .regular, relativeTo: .body)).italic().foregroundStyle(pal.ink)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(Fx.pastJournalEmpty).font(.serif(18, .regular, relativeTo: .body)).italic().foregroundStyle(pal.graphite)
            }
            LabQuietButton(title: Fx.backToToday) { withAnimation(.snappy(duration: 0.25)) { lab.day[.naplo] = nil } }
        }
    }

    // MARK: The four check-ins

    private var four: some View {
        let acc = typeSize.isAccessibilitySize
        let layout = acc ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return ESection(title: Fx.fourEyebrow, note: "\(lab.checkinsDone) \(Fx.fourOf)") {
            Text(Fx.fourOpenLine).font(.serif(30, .bold, relativeTo: .title)).foregroundStyle(pal.ink)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                ERule(weight: .thin)
                layout {
                    ForEach(Fx.slots) { slot in
                        if slot.id > 0 && !acc { Rectangle().fill(pal.faint.opacity(0.7)).frame(width: 1) }
                        if slot.id > 0 && acc { ERule(weight: .hair) }
                        let state = lab.slotState(slot)
                        Button { lab.open(.checkin(slot.id)) } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ECaps(slot.title, size: 11, color: state == .now ? pal.load : pal.ink)
                                slotMark(state).frame(width: 18, height: 18)
                                Text(lab.slotSub(slot)).font(.sf(13, state == .now ? .bold : .regular, relativeTo: .footnote))
                                    .foregroundStyle(state == .upcoming ? pal.graphite : pal.ink)
                                if state == .missed { Text(Fx.catchUp).font(.serif(16, .semibold, relativeTo: .callout)).underline().foregroundStyle(pal.ink) }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 12).padding(.leading, slot.id > 0 && !acc ? 8 : 0).padding(.trailing, 4)
                            .frame(maxWidth: .infinity, minHeight: acc ? 0 : 118, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(slot.title), \(lab.slotSub(slot))\(state == .missed ? ", " + Fx.catchUp : "")")
                    }
                }
                .fixedSize(horizontal: false, vertical: !acc)
                ERule(weight: .thin)
            }
            LabPrimaryButton(title: Fx.fourFill, sense: .load) { lab.open(.checkin(1)) }
            Text(Fx.fourHint).font(.serif(16, .regular, relativeTo: .callout)).italic().foregroundStyle(pal.graphite)
        }
    }

    @ViewBuilder private func slotMark(_ state: Fx.SlotState) -> some View {
        switch state {
        case .done: ETick(on: true, color: pal.recovery, size: 18)
        case .now: Rectangle().strokeBorder(pal.load, lineWidth: 2.5)
        case .missed: ZStack { Rectangle().strokeBorder(pal.ink, lineWidth: 1.2); Hatch(spacing: 3, color: pal.ink, lineWidth: 1).padding(1) }
        case .upcoming: Rectangle().strokeBorder(pal.graphite, style: StrokeStyle(lineWidth: 1.2, dash: [2, 2]))
        }
    }

    // MARK: Averages table

    private var averages: some View {
        ESection(title: Fx.averageTitle) {
            VStack(alignment: .leading, spacing: 0) {
                ERule(weight: .thin)
                ForEach(Array(Fx.questions.enumerated()), id: \.offset) { q, name in
                    if q > 0 { ERule(weight: .hair) }
                    row(q, name).padding(.vertical, 10)
                }
                ERule(weight: .thin)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                ECaps(Fx.questions[0], color: pal.graphite)
                Text("\(Fx.energyWeekAverage.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "hu_HU")))) \(Fx.averageOf)")
                    .font(.sf(13, .regular, relativeTo: .footnote)).foregroundStyle(pal.graphite)
            }
        }
    }

    @ViewBuilder private func row(_ q: Int, _ name: String) -> some View {
        let values = Fx.slots.map { s in lab.answers[s.id].map { "\($0[q])" } ?? "–" }
        let acc = typeSize.isAccessibilitySize
        let cols = acc ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(name).font(.serif(19, .bold, relativeTo: .headline)).foregroundStyle(pal.ink)
                Spacer(minLength: 8)
                Text(lab.averageText(q)).font(.serif(26, .bold, relativeTo: .title2)).monospacedDigit().foregroundStyle(pal.ink)
                Text(Fx.averageOf).font(.sf(12, .regular, relativeTo: .caption)).foregroundStyle(pal.graphite)
            }
            cols {
                ForEach(Array(Fx.slots.enumerated()), id: \.offset) { n, s in
                    HStack(alignment: .firstTextBaseline, spacing: acc ? 8 : 0) {
                        if acc { ECaps(s.title, size: 11, color: pal.graphite); Spacer() }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(values[n]).font(.sf(17, .semibold, relativeTo: .body)).foregroundStyle(values[n] == "–" ? pal.faint : pal.ink)
                            if !acc { ECaps(s.title, size: 9.5, color: pal.graphite, tracking: 0.4).lineLimit(1).minimumScaleFactor(0.7) }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(lab.averageText(q)) \(Fx.averageOf). " + zip(Fx.slots, values).map { "\($0.title) \($1)" }.joined(separator: ", "))
    }

    // MARK: Manual entry

    private var manual: some View {
        ESection(title: Fx.manualTitle) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    ECaps(Fx.quickDoors[0].title, color: pal.graphite)
                    Spacer()
                    Text(lab.waterText).font(.serif(22, .bold, relativeTo: .title3)).monospacedDigit().foregroundStyle(pal.ink)
                }
                EInkBar(value: lab.waterFraction, color: pal.load, height: 14)
                HStack { Spacer(); LabQuietButton(title: Fx.waterAdd) { lab.addWater() } }
            }
            EGrid(items: [
                AnyView(EStepper(label: Fx.caffeine, value: lab.countText(lab.caffeine, Fx.caffeineUnit),
                                 minus: { lab.step(\.caffeine, by: -1) }, plus: { lab.step(\.caffeine, by: 1) })),
                AnyView(EStepper(label: Fx.alcohol, value: lab.countText(lab.alcohol, Fx.alcoholUnit),
                                 minus: { lab.step(\.alcohol, by: -1) }, plus: { lab.step(\.alcohol, by: 1) })),
            ])
            VStack(spacing: 0) {
                ERule(weight: .thin)
                linkRow(Fx.supplements, Fx.supplementsValue) { lab.open(.outside(Fx.supplements)) }
                ERule(weight: .hair)
                linkRow(Fx.sportLog, nil) { lab.open(.outside(Fx.sportLog)) }
                ERule(weight: .thin)
            }
        }
    }

    private func linkRow(_ title: String, _ value: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.serif(18, .semibold, relativeTo: .headline)).foregroundStyle(pal.ink)
                Spacer(minLength: 8)
                if let value { Text(value).font(.sf(14, .regular, relativeTo: .subheadline)).foregroundStyle(pal.graphite) }
                Image(systemName: "arrow.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(pal.ink)
            }
            .frame(minHeight: 48).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, value].compactMap { $0 }.joined(separator: ", "))
    }

    // MARK: Journal

    private var journal: some View {
        ESection(title: Fx.journalTitle) {
            VStack(alignment: .leading, spacing: 0) {
                TextField("", text: $lab.journalDraft, prompt: Text(Fx.journalPlaceholder).foregroundStyle(pal.faint), axis: .vertical)
                    .font(.serif(19, .regular, relativeTo: .body)).foregroundStyle(pal.ink).lineLimit(2...5)
                    .padding(.vertical, 10).frame(minHeight: 64, alignment: .top)
                    .accessibilityLabel(Fx.journalPlaceholder)
                ERule(weight: .thin)
            }
            HStack(spacing: 20) {
                LabQuietButton(title: Fx.journalSave) { lab.saveJournal() }
                ELink(title: Fx.journalOtherDay) { lab.open(.calendar(.naplo)) }
            }
            if lab.journal.isEmpty {
                Text(Fx.journalEmpty).font(.serif(18, .regular, relativeTo: .body)).italic().foregroundStyle(pal.graphite)
            } else {
                ForEach(Array(lab.journal.enumerated()), id: \.offset) { _, entry in
                    HStack(alignment: .top, spacing: 10) {
                        Rectangle().fill(pal.ink).frame(width: 6, height: 6).padding(.top, 10).accessibilityHidden(true)
                        Text(entry).font(.serif(18, .regular, relativeTo: .body)).foregroundStyle(pal.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: Automatic

    private var auto: some View {
        ESection(title: Fx.autoTitle) {
            VStack(spacing: 0) {
                ERule(weight: .thin)
                ForEach(Array(Fx.autoRows.enumerated()), id: \.offset) { i, r in
                    if i > 0 { ERule(weight: .hair) }
                    Button { if r.link { lab.tab = .edzes } } label: {
                        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
                        layout {
                            Text(r.title).font(.serif(18, .semibold, relativeTo: .headline)).foregroundStyle(pal.ink)
                            if let f = r.fraction {
                                EInkBar(value: f, height: 8).frame(width: typeSize.isAccessibilitySize ? nil : 56)
                            }
                            if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                            Text(r.value).font(.sf(14, .regular, relativeTo: .subheadline)).monospacedDigit().foregroundStyle(pal.graphite)
                            if r.link { Image(systemName: "arrow.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(pal.ink) }
                        }
                        .frame(minHeight: 48).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(r.title), \(r.value)")
                    .accessibilityAddTraits(r.link ? .isButton : [])
                }
                ERule(weight: .thin)
            }
        }
    }
}
