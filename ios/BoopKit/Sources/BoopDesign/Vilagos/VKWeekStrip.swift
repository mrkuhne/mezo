import SwiftUI

/// One day of a `VKWeekStrip`.
public struct VKWeekDay: Identifiable, Equatable, Sendable {
    /// What the day's mark shows.
    public enum Mark: Equatable, Sendable {
        /// Done: a lit disc with a tick.
        case done
        /// Planned: a ring (stronger on today).
        case planned
        /// Missed: a dashed red ring.
        case missed
        /// Nothing: a quiet dot.
        case none
        /// A progress ring, 0…1 (for example a day's goal).
        case ring(Double)
    }

    public var id: String { date }
    /// `yyyy-MM-dd`.
    public var date: String
    /// „H", „K", „Sze" …
    public var letter: String
    /// The day of the month.
    public var number: String
    public var isToday: Bool
    public var isSelected: Bool
    public var mark: Mark
    /// An optional second lane under the mark (for example a sport session), nil = none.
    public var dot: Color?
    public var accessibility: String

    public init(date: String, letter: String, number: String, isToday: Bool, isSelected: Bool, mark: Mark,
                dot: Color? = nil, accessibility: String) {
        self.date = date; self.letter = letter; self.number = number; self.isToday = isToday
        self.isSelected = isSelected; self.mark = mark; self.dot = dot; self.accessibility = accessibility
    }
}

/// **The week's days at the top of a tab** (owner 2026-12-07, the Edzés spike: „a mostani nap választó jó lesz
/// fentre"). Seven tappable days: the selected one in a glass pill, today underlined in the hue, each with its mark and
/// an optional dot under it. Pair it with `VKCalendarButton` for days outside the week.
public struct VKWeekStrip: View {
    let days: [VKWeekDay]
    let hue: VKHue
    let onPick: (String) -> Void

    public init(days: [VKWeekDay], hue: VKHue, onPick: @escaping (String) -> Void) {
        self.days = days; self.hue = hue; self.onPick = onPick
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(days) { day in
                Button { onPick(day.date) } label: {
                    VStack(spacing: 8) {
                        Text(day.letter).font(.caption.weight(.semibold))
                            .foregroundStyle(day.isSelected ? VK.ink : VK.ink3)
                        Text(day.number).font(.subheadline.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(day.isSelected ? VK.ink : VK.ink2)
                        VKWeekDayMark(mark: day.mark, isToday: day.isToday, hue: hue)
                        Circle().fill(day.dot ?? .clear).frame(width: 6, height: 6)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if day.isSelected {
                            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.12))
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(.white.opacity(0.18), lineWidth: 1))
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if day.isToday && !day.isSelected {
                            Capsule().fill(hue.light).frame(width: 14, height: 3)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.accessibility)
                .accessibilityAddTraits(day.isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A day's mark: done = a lit disc with a tick, planned = a ring, missed = a dashed red ring, none = a quiet dot,
/// ring = a progress ring in the hue.
public struct VKWeekDayMark: View {
    let mark: VKWeekDay.Mark
    let isToday: Bool
    let hue: VKHue
    private let size: CGFloat = 30

    public init(mark: VKWeekDay.Mark, isToday: Bool, hue: VKHue) {
        self.mark = mark; self.isToday = isToday; self.hue = hue
    }

    public var body: some View {
        ZStack {
            switch mark {
            case .done:
                Circle().fill(LinearGradient(colors: [hue.light, hue.strong], startPoint: .top, endPoint: .bottom))
                    .shadow(color: hue.strong.opacity(0.7), radius: 8)
                Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.black.opacity(0.75))
            case .planned:
                Circle().strokeBorder(hue.strong.opacity(isToday ? 1 : 0.7), lineWidth: 2.5)
                if isToday { Circle().fill(hue.strong.opacity(0.18)).padding(4) }
            case .missed:
                Circle().strokeBorder(VK.worse.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
            case .none:
                Circle().fill(VK.track).frame(width: 8, height: 8)
            case .ring(let f):
                Circle().stroke(VK.track, lineWidth: 3)
                Circle().trim(from: 0, to: max(0, min(1, f)))
                    .stroke(LinearGradient(colors: [hue.light, hue.strong], startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
