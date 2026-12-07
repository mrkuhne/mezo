import SwiftUI
import BoopCore
import BoopDesign

// The Napló tab's week strip and one-line rows (owner feedback 2026-12-07 on S3, `mezo-r36n9.288.5`): the week's days
// on top to jump between, then the day's manual entries and the automatic numbers, one row each.

// MARK: - Week

/// One day of the Napló's week strip.
struct NaploWeekDay: Equatable, Identifiable {
    let id: String          // yyyy-MM-dd
    let letter: String      // „H", „K", „Sze" …
    let number: String      // „7"
    let isToday: Bool
    let isSelected: Bool
    let isFuture: Bool
    /// Something was written that day (a check-in, a journal line or the day's close).
    let hasEntry: Bool

    var accessibility: String {
        var parts = ["\(letter) \(number)."]
        if isToday { parts.append("Ma.") }
        parts.append(isFuture ? "Még nem jött el." : (hasEntry ? "Van bejegyzés." : "Nincs bejegyzés."))
        return parts.joined(separator: " ")
    }
}

enum NaploWeek {
    static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    /// The Mon–Sun week of `selected` (today's week by default), with each day's mark.
    static func days(today: String, selected: String, hasEntry: (String) -> Bool) -> [NaploWeekDay] {
        let week = NaploDays.week(containing: selected)
        return NaploDays.days(from: week.from, to: week.to).enumerated().map { i, day in
            NaploWeekDay(id: day, letter: letters[min(i, 6)], number: String(Int(day.suffix(2)) ?? 0),
                         isToday: day == today, isSelected: day == selected, isFuture: day > today,
                         hasEntry: day <= today && hasEntry(day))
        }
    }

    /// A day has an entry when the phone's ledger holds a check-in, a non-empty journal line or the close.
    static func hasEntry(_ ledger: DayLedger) -> Bool {
        !ledger.checkIns.isEmpty || ledger.close != nil
            || ledger.journal.contains { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

struct NaploWeekStrip: View {
    let days: [NaploWeekDay]
    let onPick: (String) -> Void
    private let gold = VKHue.terheles

    var body: some View {
        HStack(spacing: 4) {
            ForEach(days) { day in
                Button { onPick(day.id) } label: {
                    VStack(spacing: 8) {
                        Text(day.letter).font(.caption.weight(.semibold))
                            .foregroundStyle(day.isSelected ? VK.ink : VK.ink3)
                        Text(day.number).font(.subheadline.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(day.isFuture ? VK.ink3 : (day.isSelected ? VK.ink : VK.ink2))
                        mark(day)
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
                            Capsule().fill(gold.light).frame(width: 14, height: 3)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(day.isFuture)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.accessibility)
                .accessibilityAddTraits(day.isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    @ViewBuilder private func mark(_ day: NaploWeekDay) -> some View {
        ZStack {
            if day.hasEntry {
                Circle().fill(LinearGradient(colors: [gold.light, gold.strong], startPoint: .top, endPoint: .bottom))
                    .shadow(color: gold.strong.opacity(0.6), radius: 7)
                Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.black.opacity(0.75))
            } else {
                Circle().strokeBorder(Color.white.opacity(day.isFuture ? 0.08 : 0.18), lineWidth: 2)
            }
        }
        .frame(width: 30, height: 30)
    }
}

// MARK: - Rows

/// What sits at a row's right end.
enum NaploRowAccessory {
    /// − and + buttons (minus hidden at zero).
    case stepper(minus: (() -> Void)?, plus: () -> Void, plusLabel: String, minusLabel: String)
    /// One + button with its own label („+2 dl").
    case add(String, a11y: String, () -> Void)
    /// The row opens something.
    case arrow
    /// A ring filled to a goal, 0…1.
    case ring(Double)
    case none
}

/// One line: a tinted glyph, the title, the value and the accessory — Napló's manual and automatic rows alike.
struct NaploRow: View {
    let icon: String
    let hue: Color
    let title: String
    let value: String?
    var valueColor: Color = VK.ink2
    var accessory: NaploRowAccessory = .none
    var a11y: String? = nil
    var onTap: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let content = HStack(spacing: 12) {
            Image(systemName: icon).font(.subheadline.weight(.semibold)).foregroundStyle(hue)
                .frame(width: 32, height: 32)
                .background(hue.opacity(0.16), in: .circle)
                .accessibilityHidden(true)
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) { titleText; valueText }
                Spacer(minLength: 6)
            } else {
                titleText
                Spacer(minLength: 8)
                valueText
            }
            accessoryView
        }
        .padding(.leading, 14).padding(.trailing, 10)
        .frame(minHeight: 58)
        .background { VKCardBackground(radius: 18) }

        Group {
            if let onTap {
                Button(action: onTap) { content.contentShape(.rect) }.buttonStyle(PressStyle())
            } else {
                content
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y ?? [title, value].compactMap { $0 }.joined(separator: ": "))
        .accessibilityAddTraits(onTap == nil ? [] : .isButton)
        .accessibilityActions { actions }
    }

    private var titleText: some View {
        Text(title).font(.body.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(2)
    }

    @ViewBuilder private var valueText: some View {
        if let value {
            Text(value).font(.subheadline).monospacedDigit().foregroundStyle(valueColor)
                .lineLimit(1).minimumScaleFactor(0.75).contentTransition(.numericText())
        }
    }

    @ViewBuilder private var accessoryView: some View {
        switch accessory {
        case .stepper(let minus, let plus, _, _):
            HStack(spacing: 0) {
                smallButton("minus", enabled: minus != nil) { minus?() }
                Rectangle().fill(VK.hairline).frame(width: 1, height: 22)
                smallButton("plus", enabled: true, action: plus)
            }
            .background(Color.white.opacity(0.07), in: .capsule)
            .accessibilityHidden(true)
        case .add(let label, _, let action):
            Button(action: action) {
                Text(label).font(.footnote.weight(.bold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 12).frame(minHeight: 36)
                    .background(Color.white.opacity(0.10), in: .capsule)
            }
            .buttonStyle(PressStyle())
            .accessibilityHidden(true)
        case .arrow:
            Image(systemName: "arrow.right").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3)
                .frame(width: 36, height: 36)
                .overlay(Circle().strokeBorder(VK.hairline, lineWidth: 1))
                .accessibilityHidden(true)
        case .ring(let fraction):
            ZStack {
                Circle().stroke(VK.track, lineWidth: 4)
                Circle().trim(from: 0, to: max(0, min(fraction, 1)))
                    .stroke(hue, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 26, height: 26).padding(5)
            .accessibilityHidden(true)
        case .none:
            EmptyView()
        }
    }

    @ViewBuilder private var actions: some View {
        switch accessory {
        case .stepper(let minus, let plus, let plusLabel, let minusLabel):
            Button(plusLabel, action: plus)
            if let minus { Button(minusLabel, action: minus) }
        case .add(_, let a11y, let action):
            Button(a11y, action: action)
        default:
            EmptyView()
        }
    }

    private func smallButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.footnote.weight(.bold))
                .foregroundStyle(enabled ? VK.ink : VK.ink3.opacity(0.5))
                .frame(width: 40, height: 36)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled)
    }
}

/// „1,2 l" / „600 ml".
func naploWater(_ ml: Int) -> String {
    ml >= 1000 ? String(format: "%.1f l", Double(ml) / 1000).replacingOccurrences(of: ".", with: ",") : "\(ml) ml"
}

/// „8 000" in Hungarian grouping.
func naploGrouped(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "hu_HU"))) }
