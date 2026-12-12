import SwiftUI

/// The calendar button of a page's top-left corner (owner 2026-12-07: „bal felső sarokban egy naptár gomb"): a glass
/// circle that opens `VKCalendarSheet`. Every tab may put one there; the page decides what a picked day shows.
public struct VKCalendarButton: View {
    let action: () -> Void
    public init(action: @escaping () -> Void) { self.action = action }
    public var body: some View {
        Button(action: action) {
            Image(systemName: "calendar").font(.title3.weight(VKLook.current.atlas ? .regular : .semibold)).foregroundStyle(VK.ink)
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Naptár")
        .accessibilityHint("Nap választása")
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A month calendar to pick a day: Monday-first, Hungarian weekday letters, the picked day lit in the page's hue, today
/// ringed, a small dot under days the page marks (e.g. a workout), days after `latest` dimmed and not pickable.
/// Months move with the chevrons. „Ma" jumps back to today.
public struct VKCalendarSheet: View {
    let selected: Date
    let hue: VKHue
    let marks: Set<String>
    let latest: Date?
    let onPick: (Date) -> Void
    @State private var month: Date
    @Environment(\.dismiss) private var dismiss

    private static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.locale = Locale(identifier: "hu_HU")
        return c
    }

    /// `marks` are `yyyy-MM-dd` days; `latest` nil = the future is pickable too.
    public init(selected: Date, hue: VKHue, marks: Set<String> = [], latest: Date? = nil, onPick: @escaping (Date) -> Void) {
        self.selected = selected; self.hue = hue; self.marks = marks; self.latest = latest; self.onPick = onPick
        _month = State(initialValue: Self.cal.dateInterval(of: .month, for: selected)?.start ?? selected)
    }

    public var body: some View {
        VStack(spacing: 18) {
            header
            HStack(spacing: 0) {
                ForEach(["H", "K", "Sze", "Cs", "P", "Szo", "V"], id: \.self) { d in
                    Text(d).font(.caption.weight(.semibold)).foregroundStyle(VK.ink3).frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day { cell(day) } else { Color.clear.frame(height: 46) }
                }
            }
            Button {
                onPick(Date()); dismiss()
            } label: {
                Text("Ma").font(.headline).foregroundStyle(VK.ink)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .glassEffect(.regular.interactive(), in: .capsule)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .background(VK.ground.ignoresSafeArea())
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var header: some View {
        HStack {
            Button { shift(-1) } label: { chevron("chevron.left") }.accessibilityLabel("Előző hónap")
            Spacer()
            Text(monthTitle).font(.title3.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
            Spacer()
            Button { shift(1) } label: { chevron("chevron.right") }.accessibilityLabel("Következő hónap")
        }
    }

    private func chevron(_ name: String) -> some View {
        Image(systemName: name).font(.headline).foregroundStyle(VK.ink)
            .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
    }

    private var monthTitle: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "y. LLLL"
        return f.string(from: month)
    }

    private var cells: [Date?] {
        let cal = Self.cal
        guard let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let lead = (cal.component(.weekday, from: month) + 5) % 7
        return Array(repeating: nil, count: lead) + range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: month) }
    }

    private func cell(_ day: Date) -> some View {
        let cal = Self.cal
        let picked = cal.isDate(day, inSameDayAs: selected)
        let today = cal.isDateInToday(day)
        let locked = latest.map { cal.startOfDay(for: day) > cal.startOfDay(for: $0) } ?? false
        let marked = marks.contains(Self.ymd(day))
        return Button {
            onPick(day); dismiss()
        } label: {
            VStack(spacing: 3) {
                Text("\(cal.component(.day, from: day))")
                    .font(.body.weight(picked || today ? .bold : .regular)).monospacedDigit()
                    .foregroundStyle(picked ? Color.black.opacity(0.85) : (locked ? VK.ink3 : VK.ink))
                    .frame(width: 38, height: 38)
                    .background {
                        if picked {
                            Circle().fill(LinearGradient(colors: [hue.light, hue.strong], startPoint: .top, endPoint: .bottom))
                                .shadow(color: hue.strong.opacity(0.6), radius: 8)
                        } else if today {
                            Circle().strokeBorder(hue.strong.opacity(0.9), lineWidth: 1.5)
                        }
                    }
                Circle().fill(marked ? hue.strong : .clear).frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .accessibilityLabel(Self.spoken(day) + (marked ? ", van bejegyzés" : ""))
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    private func shift(_ by: Int) {
        if let m = Self.cal.date(byAdding: .month, value: by, to: month) { month = m }
    }

    static func ymd(_ d: Date) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func spoken(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMMM d., EEEE"
        return f.string(from: d)
    }
}
