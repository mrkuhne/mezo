import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Fényasztal (mezo-r36n9.434): the frame all five main pages share. The header is one short row (the Atlas
/// name, the page's own controls, the calendar, the settings) and stays at the top; the week strip comes right under
/// it and leads the scroll; the page's stage and panels follow. The scroll drives the dock's fold.
struct FAPage<Controls: View, Content: View>: View {
    /// Spoken only (the dock shows which page this is).
    let page: String
    /// The selected day.
    let day: Date
    let week: [FAWeekDay]
    let onPick: (Date) -> Void
    /// −1 / +1: a week back or forward; `nil` leaves the strip without the swipe.
    var onWeek: ((Int) -> Void)?
    let onCalendar: () -> Void
    /// Pull to refresh: the page's own loads (nil = the page has none).
    var onRefresh: (() async -> Void)?
    @ViewBuilder var controls: () -> Controls
    @ViewBuilder var content: (ScrollViewProxy) -> Content

    @State private var compact = false
    /// Which way the week strip slides when the week changes.
    @State private var weekForward = true
    @Environment(\.openAccount) private var openAccount
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: FA.gap) {
                    weekStrip.id(FAPageAnchor.top)
                    content(proxy)
                }
                .padding(.top, 2)
                .padding(.bottom, FAPageAnchor.dockRoom)
            }
            .scrollIndicators(.hidden)
            .faRefreshable(onRefresh)
            .scrollDismissesKeyboard(.interactively)   // the Napló journal field, as on the old page
            .faTracksScroll(compact: $compact)
            .safeAreaInset(edge: .top, spacing: 0) {
                FAHeader(page: page, dateSpoken: maDateLabel(day), isToday: Calendar.current.isDateInToday(day),
                         onCalendar: onCalendar, onSettings: { openAccount() }, controls: controls)
                    .background {
                        // scrolled: the ground closes behind the header, a hairline under it
                        FA.ground.ignoresSafeArea(edges: .top).opacity(compact ? 1 : 0)
                            .overlay(alignment: .bottom) { Rectangle().fill(FA.lineSoft).frame(height: 1).opacity(compact ? 1 : 0) }
                    }
                    .animation(reduceMotion ? nil : FAMotion.component, value: compact)
            }
            #if DEBUG
            // Simulator review: `-faScroll <anchor>` scrolls a main page to one of its blocks after it settles.
            .task {
                guard let to = UserDefaults.standard.string(forKey: "faScroll") else { return }
                try? await Task.sleep(for: .milliseconds(2500))
                proxy.scrollTo(to, anchor: .top)
            }
            #endif
        }
        .background { FAGround() }
    }

    /// The week slides in from the side it comes from; the day cells keep their place inside one week.
    private var weekStrip: some View {
        let monday = maDayString(faMonday(day))
        return ZStack {
            FAWeekStrip(days: week, selected: maDayString(day),
                        onPick: { id in if let d = faDate(id) { onPick(d) } },
                        onWeek: onWeek.map { step in { dir in weekForward = dir > 0; step(dir) } })
                .id(monday)
                .transition(reduceMotion ? .opacity : .push(from: weekForward ? .trailing : .leading))
        }
        .clipped()
        .animation(reduceMotion ? .easeOut(duration: 0.12) : FAMotion.nav, value: monday)
        .onChange(of: day) { old, new in
            // a pick from the calendar: slide the way time went
            if faMonday(new) != faMonday(old) { weekForward = new > old }
        }
    }
}

private extension View {
    @ViewBuilder func faRefreshable(_ action: (() async -> Void)?) -> some View {
        if let action { refreshable { await action() } } else { self }
    }
}

enum FAPageAnchor {
    static let top = "fa-top"
    /// The room a main page leaves at its bottom for the dock (two tiers + the home indicator).
    static let dockRoom: CGFloat = 176
}

// MARK: - The shared week

private let faLetters = ["H", "K", "Sz", "Cs", "P", "Sz", "V"]

private var faCalendar: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = .current
    c.firstWeekday = 2   // Monday
    return c
}

/// "yyyy-MM-dd" → the day's start in the device's zone.
func faDate(_ ymd: String) -> Date? {
    let p = ymd.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    return faCalendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
}

/// The Monday of the week `day` is in.
func faMonday(_ day: Date) -> Date {
    let c = faCalendar
    let start = c.startOfDay(for: day)
    let back = (c.component(.weekday, from: start) + 5) % 7
    return c.date(byAdding: .day, value: -back, to: start) ?? start
}

/// The seven cells (Monday first) of the week `day` is in. A future day is off unless the page plans ahead.
func faWeek(of day: Date, today: Date = Date(), future: Bool = false,
            mark: (String) -> FADayMark = { _ in .none }, second: (String) -> FADayMark = { _ in .none }) -> [FAWeekDay] {
    let c = faCalendar
    let monday = faMonday(day), now = c.startOfDay(for: today)
    return (0..<7).compactMap { i in
        guard let d = c.date(byAdding: .day, value: i, to: monday) else { return nil }
        let id = maDayString(d)
        let isToday = c.isDate(d, inSameDayAs: now)
        return FAWeekDay(id: id, letter: faLetters[i], number: "\(c.component(.day, from: d))", mark: mark(id),
                         second: second(id), isToday: isToday, enabled: future || d <= now,
                         spoken: isToday ? "Ma, \(maDateLabel(d))" : maDateLabel(d))
    }
}

/// The day a week step lands on: the same weekday a week away, never past today.
func faWeekStep(from day: Date, by step: Int, today: Date = Date(), future: Bool = false) -> Date {
    let c = faCalendar
    let to = c.date(byAdding: .day, value: 7 * step, to: c.startOfDay(for: day)) ?? day
    return future ? to : min(to, c.startOfDay(for: today))
}

/// A picture from the look's own asset catalogue, or nothing when it is not there (the tile then draws its glyph).
func faImage(_ name: String) -> Image? {
    UIImage(named: name) == nil ? nil : Image(name)
}

/// A door on a main page's tile row: a room behind it, one tap away.
struct FADoor: Identifiable {
    let id: String
    let title: String
    let icon: String
    var value: String?
    var note: String?
    var image: String?
    var hint: String?
    let action: () -> Void
}

/// The module row under the stage (second round): each door a small hologram of its room's object, up to four side
/// by side, more than four scroll sideways; at the accessibility text sizes two to a row.
struct FADoors: View {
    let doors: [FADoor]
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        if typeSize.isAccessibilitySize, !doors.isEmpty {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(doors) { tile($0) }
            }
            .padding(.horizontal, FA.margin)
        } else if doors.count > 4 {
            ScrollView(.horizontal) {
                HStack(spacing: 8) { ForEach(doors) { tile($0).frame(width: 96) } }.padding(.horizontal, FA.margin)
            }
            .scrollIndicators(.hidden)
        } else if !doors.isEmpty {
            HStack(spacing: 8) { ForEach(doors) { tile($0) } }.padding(.horizontal, FA.margin)
        }
    }

    private func tile(_ d: FADoor) -> some View {
        Button { FAHaptics.tap(); d.action() } label: {
            FAModule(d.title, icon: d.icon, value: d.value, note: d.note, image: d.image.flatMap { faImage(faIcon($0)) })
        }
        .buttonStyle(FAPressStyle())
        .accessibilityHint(d.hint ?? "Megnyitja")
    }
}

/// A door's hologram object: the first round's photo name mapped to its hologram icon ("fa-tile-x" → "fa-ico-x").
func faIcon(_ name: String) -> String {
    name.hasPrefix("fa-tile-") ? "fa-ico-" + name.dropFirst("fa-tile-".count) : name
}
