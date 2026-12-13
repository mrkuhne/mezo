import SwiftUI

/// **The one header of the five main pages** (addendum §20, owner 2026-12-13: „a header legyen nagyon rövid, egy
/// sor kb.: app név, naptár ikon és beállítások, és egyből jöjjön alatta a tartalom vagy nap választó”): one row —
/// the ATLAS wordmark, the page's own controls (`trailing`), the way back to today when another day is picked, the
/// calendar and the settings — and the week strip right under it. No page title and no date line: the selected
/// capsule of the strip is the date. VoiceOver still hears the page's name on the wordmark.
struct MTHeader<Trailing: View>: View {
    let tab: MTTab
    /// "yyyy-MM-dd" → the dot under that day (the page says what a dot means: logged, trained, weighed).
    var marks: [String: MTInk] = [:]
    var allowsFuture: Bool = false
    var showsWeek: Bool = true
    let onCalendar: () -> Void
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            MTHeaderRow(tab: tab, onCalendar: onCalendar, trailing: trailing)
            if showsWeek {
                MTWeekStrip(marks: marks, allowsFuture: allowsFuture)
            }
        }
        .mtMargin()
        .padding(.top, MT.s1)
    }
}

/// The header's one row, shared by the full header and the frosted one that stays after scrolling.
struct MTHeaderRow<Trailing: View>: View {
    let tab: MTTab
    var compact: Bool = false
    let onCalendar: () -> Void
    var onWordmark: (() -> Void)? = nil
    @ViewBuilder var trailing: () -> Trailing

    @Environment(MentaDay.self) private var day
    @Environment(\.openAccount) private var openAccount
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: MT.s2) {
            Group {
                if let onWordmark {
                    Button(action: onWordmark) { MTWordmark(compact: compact).frame(minHeight: 44).contentShape(.rect) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Az oldal tetejére")
                } else {
                    MTWordmark(compact: compact)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Atlas, \(tab.title)")
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: MT.s2)
            trailing()
            if !day.isToday {
                MTRoundButton(symbol: "arrow.uturn.backward", label: "Vissza a mai napra") {
                    withAnimation(MTMotion.pick(MTMotion.component, reduce: reduce)) { day.pick(nil) }
                }
                .transition(.scale(scale: 0.7).combined(with: .opacity))
            }
            MTRoundButton(symbol: "calendar", label: "Naptár, kiválasztva: \(day.isToday ? "ma, " : "")\(day.longLine)") { onCalendar() }
            MTRoundButton(symbol: "gearshape", label: "Beállítások és fiók") { openAccount() }
        }
        .animation(MTMotion.pick(MTMotion.component, reduce: reduce), value: day.isToday)
    }
}

/// **The week strip** — Monday to Sunday of the selected day's week. The selected day is a filled leaf capsule,
/// today (when another day is picked) wears a ring, a dot under a day is the page's own mark. A horizontal swipe
/// moves a week; the strip slides the way time moved.
struct MTWeekStrip: View {
    var marks: [String: MTInk] = [:]
    var allowsFuture: Bool = false

    @Environment(MentaDay.self) private var day
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Namespace private var ns
    @GestureState private var drag: CGFloat = 0

    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    var body: some View {
        let week = day.week
        let weekId = week.first.map { MentaDay.key($0, day.calendar) } ?? ""
        HStack(spacing: 4) {
            ForEach(Array(week.enumerated()), id: \.offset) { i, date in
                cell(date, letter: Self.letters[i])
            }
        }
        .id(weekId)
        .transition(reduce ? .opacity : .asymmetric(
            insertion: .move(edge: day.direction >= 0 ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: day.direction >= 0 ? .leading : .trailing).combined(with: .opacity)))
        .offset(x: reduce ? 0 : drag * 0.35)
        .padding(6)
        .mtMilk(radius: 26, shadow: false)
        .clipShape(.rect(cornerRadius: 26, style: .continuous))
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 18)
                .updating($drag) { v, s, _ in if abs(v.translation.width) > abs(v.translation.height) { s = v.translation.width } }
                .onEnded { v in
                    guard abs(v.translation.width) > 50, abs(v.translation.width) > abs(v.translation.height) else { return }
                    MTHaptic.select()
                    withAnimation(MTMotion.pick(MTMotion.nav, reduce: reduce)) {
                        day.shiftWeek(v.translation.width < 0 ? 1 : -1, allowsFuture: allowsFuture)
                    }
                }
        )
        .animation(MTMotion.pick(MTMotion.component, reduce: reduce), value: drag == 0)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("A hét napjai")
    }

    private func cell(_ date: Date, letter: String) -> some View {
        let key = MentaDay.key(date, day.calendar)
        let selected = key == day.key
        let isToday = date == day.today
        let future = date > day.today
        let locked = future && !allowsFuture
        return Button {
            guard !selected, !locked else { return }
            MTHaptic.select()
            withAnimation(MTMotion.pick(MTMotion.component, reduce: reduce)) { day.pick(date, allowsFuture: allowsFuture) }
        } label: {
            VStack(spacing: 3) {
                Text(letter).font(MT.text(11, .bold, relativeTo: .caption2))
                    .foregroundStyle(selected ? MT.onLeaf.opacity(0.85) : MT.ink3)
                Text("\(day.calendar.component(.day, from: date))")
                    .font(MT.display(17, .semibold, relativeTo: .body))
                    .foregroundStyle(selected ? MT.onLeaf : (locked ? MT.ink3.opacity(0.55) : MT.ink))
                    .monospacedDigit()
                Circle().fill(selected ? MT.onLeaf : (marks[key]?.fill ?? .clear))
                    .frame(width: 5, height: 5)
                    .opacity(marks[key] == nil ? 0 : 1)
            }
            .frame(maxWidth: .infinity, minHeight: 58)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(LinearGradient(colors: [MT.leafHi, MT.leaf], startPoint: .top, endPoint: .bottom))
                        .matchedGeometryEffect(id: "day", in: ns)
                        .shadow(color: MT.leaf.opacity(0.28), radius: 8, y: 4)
                } else if isToday {
                    RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(MT.leaf, lineWidth: 1.5)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel(MentaDay.format("MMMM d., EEEE", date) + (isToday ? ", ma" : "") + (marks[key] != nil ? ", jelölve" : ""))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The header once the page has scrolled: the same one row in a frosted capsule (the wordmark takes you back to
/// the top). Still no page title (owner 2026-12-13).
struct MTCompactHeader: View {
    let tab: MTTab
    let onCalendar: () -> Void
    let onTop: () -> Void

    var body: some View {
        MTHeaderRow(tab: tab, compact: true, onCalendar: onCalendar, onWordmark: onTop) { EmptyView() }
            .padding(.leading, MT.s4).padding(.trailing, 4)
            .frame(height: 54)
            .mtFrost(in: Capsule())
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .mtMargin()
    }
}

/// **The calendar** — the one date picker of the five pages: a month of round days, the page's marks as dots,
/// swipe or the arrows for another month. Picking closes it.
struct MTCalendarSheet: View {
    var marks: [String: MTInk] = [:]
    var allowsFuture: Bool = false
    let onClose: () -> Void

    @Environment(MentaDay.self) private var day
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var month = Date()
    @State private var way = 0

    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    var body: some View {
        VStack(alignment: .leading, spacing: MT.s5) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("NAPTÁR").font(MT.over).tracking(1.6).foregroundStyle(MT.leafText)
                    Text(MentaDay.format("yyyy. MMMM", month)).font(MT.title).foregroundStyle(MT.ink)
                        .contentTransition(.opacity)
                }
                Spacer()
                MTRoundButton(symbol: "chevron.left", label: "Előző hónap") { step(-1) }
                MTRoundButton(symbol: "chevron.right", label: "Következő hónap") { step(1) }
                    .disabled(!canForward).opacity(canForward ? 1 : 0.4)
            }
            HStack(spacing: 0) {
                ForEach(Self.letters, id: \.self) { l in
                    Text(l).font(MT.text(11, .bold, relativeTo: .caption2)).foregroundStyle(MT.ink3).frame(maxWidth: .infinity)
                }
            }
            grid
                .id(MentaDay.format("yyyy-MM", month))
                .transition(reduce ? .opacity : .asymmetric(
                    insertion: .move(edge: way >= 0 ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: way >= 0 ? .leading : .trailing).combined(with: .opacity)))
            MTPill(title: "Ugrás a mai napra", kind: day.isToday ? .quiet : .soft, symbol: "arrow.uturn.backward") {
                day.pick(nil); onClose()
            }
        }
        .padding(MT.s5)
        .padding(.top, MT.s3)
        .frame(maxHeight: .infinity, alignment: .top)
        .background { MTGround(tone: .neutral) }
        .gesture(DragGesture(minimumDistance: 24).onEnded { v in
            guard abs(v.translation.width) > 60, abs(v.translation.width) > abs(v.translation.height) else { return }
            step(v.translation.width < 0 ? 1 : -1)
        })
        .onAppear { month = day.date }
    }

    private var canForward: Bool {
        allowsFuture || !day.calendar.isDate(month, equalTo: day.today, toGranularity: .month)
    }

    private func step(_ by: Int) {
        guard by < 0 || canForward, let m = day.calendar.date(byAdding: .month, value: by, to: month) else { return }
        MTHaptic.select()
        way = by
        withAnimation(MTMotion.pick(MTMotion.nav, reduce: reduce)) { month = m }
    }

    private var days: [Date?] {
        let cal = day.calendar
        guard let first = cal.date(from: cal.dateComponents([.year, .month], from: month)),
              let range = cal.range(of: .day, in: .month, for: first) else { return [] }
        let lead = (cal.component(.weekday, from: first) + 5) % 7
        return Array(repeating: nil, count: lead) + range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: first) }
    }

    private var grid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, date in
                if let date { dayCell(date) } else { Color.clear.frame(height: 46) }
            }
        }
    }

    private func dayCell(_ date: Date) -> some View {
        let key = MentaDay.key(date, day.calendar)
        let selected = key == day.key
        let isToday = date == day.today
        let locked = date > day.today && !allowsFuture
        return Button {
            MTHaptic.select()
            day.pick(date, allowsFuture: allowsFuture)
            onClose()
        } label: {
            VStack(spacing: 2) {
                Text("\(day.calendar.component(.day, from: date))")
                    .font(MT.display(16, .semibold, relativeTo: .body))
                    .foregroundStyle(selected ? MT.onLeaf : (locked ? MT.ink3.opacity(0.5) : MT.ink))
                Circle().fill(selected ? MT.onLeaf : (marks[key]?.fill ?? .clear)).frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .background {
                if selected { Circle().fill(MT.leaf).frame(width: 44, height: 44) }
                else if isToday { Circle().strokeBorder(MT.leaf, lineWidth: 1.5).frame(width: 44, height: 44) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .accessibilityLabel(MentaDay.format("MMMM d., EEEE", date) + (isToday ? ", ma" : ""))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
