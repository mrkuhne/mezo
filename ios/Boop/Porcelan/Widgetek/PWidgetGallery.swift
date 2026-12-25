#if DEBUG
import BoopDesign
import BoopShared
import SwiftUI

/// `-previewWidgets home|states|live|lock` (+ `-pcSex M|F`, `-boop.appearance light|dark`): every Porcelán widget face and workout card state on one page,
/// at the widgets' real sizes, for stills and the review (rebuild row 31, `mezo-r36n9.421.77`). The faces are the very
/// views the widget extension draws (`ios/BoopLive/Porcelan`); only the frame around them is made here. Invented data.
struct PWidgetGallery: View {
    let page: String
    private let sex = UserDefaults.standard.string(forKey: "pcSex")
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

    @ViewBuilder private var states: some View {
        HStack(spacing: 20) {
            small(day(items: [], reminders: [], tomorrow: "Vitamin"))
            small(WidgetDay.make(nil, at: now, calendar: cal))
        }
        medium(day(items: [], reminders: [(-200, "Vitamin", true, true)], tomorrow: "Vitamin"))
        medium(WidgetDay.make(nil, at: now, calendar: cal))
        medium(day(items: [], reminders: [(40, "Fogorvos", false, false), (120, "Magnézium", false, true)]))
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

    private func small(_ d: WidgetDay) -> some View {
        PNextFace(day: d, date: now).padding(16)
            .frame(width: 170, height: 170)
            .background(PNextFace.Ground(day: d))
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func medium(_ d: WidgetDay) -> some View {
        PDayFace(day: d, date: now, sex: sex).padding(16)
            .frame(width: 364, height: 170)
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
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(PC.ground))
            .padding(.horizontal, 12)
    }

    // MARK: invented data

    private func state(_ phase: WorkoutActivityAttributes.ContentState.Phase, rest: TimeInterval?) -> WorkoutActivityAttributes.ContentState {
        .init(phase: phase, exercise: "Fekvenyomás", setIndex: 3, setCount: 4, done: 7, total: 16,
              targetKg: 80, targetReps: 8, restEndsAt: rest.map { now.addingTimeInterval($0) }, restTotal: rest == nil ? nil : 90,
              canLogHere: true, porcelan: true)
    }

    /// Items: (minutes from now, title, the snapshot's hue number). Reminders: (minutes from now, title, done, supplement).
    private func day(items: [(Double, String, Int)], reminders: [(Double, String, Bool, Bool)] = [], tomorrow: String? = nil) -> WidgetDay {
        let today = WidgetDay.dayString(now, cal)
        var rows = reminders.enumerated().map { i, r in
            WidgetSnapshot.ReminderRow(key: "r\(i)", day: today, at: now.addingTimeInterval(r.0 * 60), title: r.1, done: r.2, supplement: r.3)
        }
        if let tomorrow, let next = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)),
           let at = cal.date(bySettingHour: 7, minute: 30, second: 0, of: next) {
            rows.append(.init(key: "t", day: WidgetDay.dayString(next, cal), at: at, title: tomorrow, done: false, supplement: true))
        }
        let s = WidgetSnapshot(writtenAt: now, day: today, hasPlan: true,
                               items: items.map { .init(at: now.addingTimeInterval($0.0 * 60), title: $0.1, hue: $0.2) },
                               reminders: rows)
        return WidgetDay.make(s, at: now, calendar: cal)
    }
}
#endif
