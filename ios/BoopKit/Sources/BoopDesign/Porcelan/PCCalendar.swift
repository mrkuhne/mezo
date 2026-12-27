import SwiftUI

/// **The day picker of the Porcelán look** (owner, 2026-12-18: „felesleges mindegyik oldalon a hétváltó sor … a naptár
/// kapja meg az indent stílust"). The week strip left the main pages; a day is chosen here, and the chosen day is
/// pressed into the ground in the page's hue, exactly as it was on the strip: today a thin ring, the page's marks as
/// small dots, days after `latest` dimmed and closed. Monday-first, Hungarian; the chevrons or a sideways drag move
/// the month, „Ma" jumps back to today. Same inputs as the shipping `VKCalendarSheet`.
public struct PCCalendarSheet: View {
    let selected: Date
    let hue: PCHue
    let marks: Set<String>
    let latest: Date?
    let onPick: (Date) -> Void
    @State private var month: Date
    @State private var forward = true
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.locale = Locale(identifier: "hu_HU")
        return c
    }

    /// `marks` are `yyyy-MM-dd` days; `latest` nil = the future is open too (Edzés plans ahead).
    public init(selected: Date, hue: PCHue, marks: Set<String> = [], latest: Date? = nil, onPick: @escaping (Date) -> Void) {
        self.selected = selected; self.hue = hue; self.marks = marks; self.latest = latest; self.onPick = onPick
        _month = State(initialValue: Self.firstDay(of: selected))
    }

    /// The dip's glaze. In light the ground is near white, so the tint is mixed a little deeper (as on the old strip).
    private var seatHue: PCHue {
        guard scheme == .light else { return hue }
        return PCHue(strong: hue.strong, soft: hue.soft, text: hue.text, tint: hue.tint.mix(with: hue.strong, by: 0.15))
    }

    public var body: some View {
        VStack(spacing: 16) {
            header
            HStack(spacing: 0) {
                ForEach(["H", "K", "Sze", "Cs", "P", "Szo", "V"], id: \.self) { d in
                    Text(d).font(.system(.caption2, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink3)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 4) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day { cell(day) } else { Color.clear.frame(height: 50) }
                }
            }
            .id(month)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 24).onEnded { g in
                guard abs(g.translation.width) > 60, abs(g.translation.width) > abs(g.translation.height) * 1.5 else { return }
                shift(g.translation.width < 0 ? 1 : -1)
            })
            PCSecondaryButton("Ma") { onPick(Date()); dismiss() }
                .accessibilityHint("Vissza a mai napra")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .background { if PCGlass.cards { PCGround(lean: .pale) } else { PC.ground.ignoresSafeArea() } }
        .sensoryFeedback(.selection, trigger: month)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var header: some View {
        HStack {
            PCRoundButton("chevron.left", label: "Előző hónap", size: 40, weight: .regular) { shift(-1) }
            Spacer()
            Text(monthTitle).font(PCFont.display(19, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            PCRoundButton("chevron.right", label: "Következő hónap", size: 40, weight: .regular) { shift(1) }
        }
    }

    private var monthTitle: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "y. LLLL"
        return f.string(from: month)
    }

    private var cells: [Date?] { Self.cells(of: month) }

    /// The month's grid, Monday first: empty cells up to the first day's weekday, then every day. `month` is its first day.
    static func cells(of month: Date) -> [Date?] {
        guard let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let lead = (cal.component(.weekday, from: month) + 5) % 7
        return Array(repeating: nil, count: lead) + range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: month) }
    }

    static func firstDay(of day: Date) -> Date { cal.dateInterval(of: .month, for: day)?.start ?? day }

    private func cell(_ day: Date) -> some View {
        let cal = Self.cal
        let picked = cal.isDate(day, inSameDayAs: selected)
        let today = cal.isDateInToday(day)
        let closed = Self.closed(day, latest: latest)
        let marked = marks.contains(Self.ymd(day))
        return Button {
            onPick(day); dismiss()
        } label: {
            VStack(spacing: 2) {
                Text("\(cal.component(.day, from: day))").font(PCFont.number(17, .semibold, relativeTo: .body))
                    .foregroundStyle(picked ? hue.text : closed ? PC.ink3.opacity(0.6) : PC.ink)
                    .frame(width: 34, height: 34)
                    .background { if today && !picked { Circle().strokeBorder(hue.strong, lineWidth: 1.5) } }
                Circle().fill(marked ? hue.strong : .clear).frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            // the chosen day sinks into the ground in the page's hue, as the chosen page does in the bottom menu
            .background { if picked { PCPressed(radius: 18, tint: seatHue).padding(.horizontal, 3) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
        .disabled(closed)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(day) + (today ? ", ma" : "") + (marked ? ", van bejegyzés" : ""))
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
    }

    private func shift(_ by: Int) {
        guard let m = Self.cal.date(byAdding: .month, value: by, to: month) else { return }
        forward = by > 0
        withAnimation(reduceMotion ? PCMotion.fade : PCMotion.navigate) { month = m }
    }

    /// A day after `latest` is closed; nil keeps every day open.
    static func closed(_ day: Date, latest: Date?) -> Bool {
        latest.map { cal.startOfDay(for: day) > cal.startOfDay(for: $0) } ?? false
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

public extension View {
    /// A Porcelán sheet's frame: the two detents, the porcelain ground, the app's own light or dark choice.
    func pcSheetStyle(_ detents: Set<PresentationDetent> = [.medium, .large]) -> some View {
        presentationDetents(detents)
            .presentationBackground { if PCGlass.cards { PCGround(lean: .pale) } else { PC.ground } }
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
            .pcNarrow()   // cards of a sheet keep the margin, whatever page presented it (`PCWide`)
            .vkScheme()
    }
}
