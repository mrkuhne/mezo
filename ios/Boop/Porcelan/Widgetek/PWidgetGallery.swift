#if DEBUG
import BoopDesign
import BoopShared
import SwiftUI

/// `-previewWidgets home|states|live|lock`: every Porcelán widget face and workout card state on one page,
/// at the widgets' real sizes, for stills and the review (rebuild row 31, `mezo-r36n9.421.77`). The faces are the very
/// views the widget extension draws (`ios/BoopLive/Porcelan`); only the frame around them is made here. Invented data.
struct PWidgetGallery: View {
    let page: String
    private let now = Date()
    private let cal = Calendar.current

    var body: some View {
        ZStack {
            // a quiet wallpaper, so the widgets' own grounds can be judged
            LinearGradient(colors: [Color(red: 0.42, green: 0.52, blue: 0.62), Color(red: 0.25, green: 0.30, blue: 0.40)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    switch page {
                    case "live": live
                    case "lock": lock
                    case "states": states
                    case "zaras": zaras
                    default: home
                    }
                }
                .padding(.vertical, 24)
            }
        }
    }

    // MARK: pages

    @ViewBuilder private var home: some View {
        HStack(spacing: 20) {
            small(day(items: [(80, "Ebéd", 3), (240, "Push nap", 2)]))
            small(day(items: [(35, "Push nap", 2)]))
        }
        medium(day(items: [(80, "Ebéd", 3), (240, "Push nap", 2), (560, "Lefekvés", 1)],
                   reminders: [(-10, "Vitamin", true, true), (110, "Fogorvos", false, false), (300, "Magnézium", false, true)]))
        medium(day(items: [(80, "Ebéd", 3), (240, "Push nap", 2), (500, "Esti zárás", 4)]))
        HStack(spacing: 20) {
            small(day(items: [(200, "Lefekvés", 1)]))
            small(day(items: [], reminders: [(25, "Magnézium", false, true)]))
        }
    }

    /// `-previewWidgets zaras`: the Mai nap widget with the day open and closed (`mezo-r36n9.635.2`).
    @ViewBuilder private var zaras: some View {
        medium(day(items: [(80, "Ebéd", 3), (240, "Push nap", 2), (500, "Esti zárás", 4)]))
        medium(day(items: [(20, "Lefekvés", 1)], closed: true))
        medium(day(items: [(80, "Vacsora", 3), (240, "Push nap", 2), (560, "Lefekvés", 1)],
                   reminders: [(-10, "Vitamin", true, true), (110, "Fogorvos", false, false), (300, "Magnézium", false, true)]))
        medium(day(items: [], reminders: [(40, "Fogorvos", false, false), (120, "Magnézium", false, true)], closed: true))
        medium(day(items: [], reminders: [], tomorrow: "Vitamin", closed: true))
    }

    @ViewBuilder private var states: some View {
        HStack(spacing: 20) {
            small(day(items: [], reminders: [], tomorrow: "Vitamin"))
            small(WidgetDay.make(nil, at: now, calendar: cal))
        }
        medium(day(items: [], reminders: [(-200, "Vitamin", true, true)], tomorrow: "Vitamin"))
        medium(WidgetDay.make(nil, at: now, calendar: cal))
        medium(day(items: [], reminders: [(40, "Fogorvos", false, false), (120, "Magnézium", false, true)]))
        // the plan is not today's and a reminder is next (every morning before the app is opened), at the
        // smallest phones' widget sizes
        HStack(spacing: 20) {
            small(day(items: [], reminders: [(25, "Magnézium", false, true)], stale: true), side: 158)
            small(day(items: [(80, "Ebéd", 3)]), side: 148)
        }
        medium(day(items: [(80, "Vacsora", 3), (240, "Push nap", 2), (560, "Lefekvés", 1)],
                   reminders: [(-10, "Vitamin", true, true), (110, "Fogorvos", false, false), (300, "Magnézium", false, true)]),
               width: 338, height: 158)
        HStack(spacing: 20) {
            small(day(items: [(15, "Röplabda", 0)]))
            small(day(items: [(95, "Esti zárás", 4)]))
        }
    }

    /// The Lock Screen line (drawn by the system in one colour) and the Dynamic Island (always black).
    @ViewBuilder private var lock: some View {
        let d = day(items: [(80, "Ebéd", 3)], reminders: [(110, "Fogorvos", false, false)])
        PLockFace(day: d, inline: true).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
        lock(d)
        lock(day(items: [], reminders: [], tomorrow: "Vitamin"))
        island
    }

    @ViewBuilder private var live: some View {
        card(.rest, rest: 82)
        card(.set)
        card(.rest, rest: -5, stale: true)
        card(.technique, rest: 40)
        card(.debrief)
    }

    @ViewBuilder private var island: some View {
        // the Dynamic Island, opened: always black
        PWorkoutCard(attributes: .init(ref: "p", dayName: "Push nap"), state: state(.rest, rest: 82), stale: false)
            .environment(\.colorScheme, .dark)
            .padding(.horizontal, 18).padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(.black))
            .padding(.horizontal, 12)
        HStack(spacing: 10) {
            PWIcon(key: "edzes", size: 22)
            Spacer().frame(width: 90)
            PWorkoutCompactTrailing(state: state(.rest, rest: 82), stale: false).environment(\.colorScheme, .dark)
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Capsule().fill(.black))
    }

    // MARK: frames

    private func small(_ d: WidgetDay, side: CGFloat = 170) -> some View {
        PNextFace(day: d, date: now).padding(16)
            .frame(width: side, height: side)
            .background(PNextFace.Ground(day: d))
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func medium(_ d: WidgetDay, width: CGFloat = 364, height: CGFloat = 170) -> some View {
        PDayFace(day: d, date: now).padding(16)
            .frame(width: width, height: height)
            .background(PDayFace.Ground())
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func lock(_ d: WidgetDay) -> some View {
        PLockFace(day: d, inline: false).foregroundStyle(.white)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(width: 172, height: 76)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.14)))
    }

    private func card(_ phase: WorkoutActivityAttributes.ContentState.Phase, rest: TimeInterval? = nil, stale: Bool = false) -> some View {
        PWorkoutCard(attributes: .init(ref: "p", dayName: "Push nap"), state: state(phase, rest: rest), stale: stale)
            .padding(.horizontal, 16).padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(PC.ground))
            // the Lock Screen's limit: a card taller than 160 pt shows the red line under it
            .overlay(alignment: .top) { Color.red.frame(height: 1).offset(y: 160).accessibilityHidden(true) }
            .padding(.horizontal, 12)
    }

    // MARK: invented data

    private func state(_ phase: WorkoutActivityAttributes.ContentState.Phase, rest: TimeInterval?) -> WorkoutActivityAttributes.ContentState {
        .init(phase: phase, exercise: "Fekvenyomás", setIndex: 3, setCount: 4, done: 7, total: 16,
              targetKg: 80, targetReps: 8, restEndsAt: rest.map { now.addingTimeInterval($0) }, restTotal: rest == nil ? nil : 90,
              canLogHere: true)
    }

    /// Items: (minutes from now, title, the snapshot's hue number). Reminders: (minutes from now, title, done, supplement).
    private func day(items: [(Double, String, Int)], reminders: [(Double, String, Bool, Bool)] = [], tomorrow: String? = nil,
                     stale: Bool = false, closed: Bool = false) -> WidgetDay {
        let today = WidgetDay.dayString(now, cal)
        var rows = reminders.enumerated().map { i, r in
            WidgetSnapshot.ReminderRow(key: "r\(i)", day: today, at: now.addingTimeInterval(r.0 * 60), title: r.1, done: r.2, supplement: r.3)
        }
        if let tomorrow, let next = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)),
           let at = cal.date(bySettingHour: 7, minute: 30, second: 0, of: next) {
            rows.append(.init(key: "t", day: WidgetDay.dayString(next, cal), at: at, title: tomorrow, done: false, supplement: true))
        }
        let s = WidgetSnapshot(writtenAt: now, day: today, hasPlan: !stale,
                               items: items.map { .init(at: now.addingTimeInterval($0.0 * 60), title: $0.1, hue: $0.2) },
                               reminders: rows, closedDay: closed ? today : nil)
        return WidgetDay.make(s, at: now, calendar: cal)
    }
}
#endif
