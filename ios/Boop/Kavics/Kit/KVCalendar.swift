import SwiftUI
import BoopDesign

/// The one calendar of all five pages (spec §5): a month, Monday first, the page's own marks as dots, the picked day
/// as an inlaid disc in the page's hue, „Ma” as the way back. Days after `latest` cannot be picked.
/// Same contract as the kit's `VKCalendarSheet`, so a page only swaps the type.
struct KVCalendarSheet: View {
    let selected: Date
    var hue: KVHue = .sage
    /// Days with something on them, `yyyy-MM-dd`.
    var marks: Set<String> = []
    var latest: Date? = nil
    let onPick: (Date) -> Void

    @State private var month: Date
    @State private var forward = true
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(selected: Date, hue: KVHue = .sage, marks: Set<String> = [], latest: Date? = nil,
         onPick: @escaping (Date) -> Void) {
        self.selected = selected
        self.hue = hue
        self.marks = marks
        self.latest = latest
        self.onPick = onPick
        let cal = KVDates.calendar
        _month = State(initialValue: cal.date(from: cal.dateComponents([.year, .month], from: selected)) ?? selected)
    }

    private var cal: Calendar { KVDates.calendar }
    private var today: String { KVDates.ymd(Date()) }
    private var latestDay: String? { latest.map(KVDates.ymd) }

    /// The month's grid: leading blanks, then every day.
    private var cells: [Date?] {
        guard let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let lead = (cal.component(.weekday, from: month) + 5) % 7
        return Array(repeating: nil, count: lead) + range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: month) }
    }

    private var title: String {
        let s = month.formatted(.dateTime.year().month(.wide).locale(KVDates.hu))
        return s.prefix(1).uppercased(with: KVDates.hu) + s.dropFirst()
    }

    private var canGoForward: Bool {
        guard let latest, let next = cal.date(byAdding: .month, value: 1, to: month) else { return true }
        return next <= latest
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Naptár").kvLabel(hue.ink)
                    Text(title).font(KVType.title).foregroundStyle(KV.ink)
                        .contentTransition(.opacity).accessibilityAddTraits(.isHeader)
                }
                Spacer()
                KVRoundButton(symbol: "chevron.left", label: "Előző hónap") { step(-1) }
                KVRoundButton(symbol: "chevron.right", label: "Következő hónap") { step(1) }
                    .disabled(!canGoForward).opacity(canGoForward ? 1 : 0.4)
            }

            HStack(spacing: 0) {
                ForEach(KVDates.letters, id: \.self) { l in
                    Text(l).font(KVType.label).tracking(0.6).foregroundStyle(KV.ink3).frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)

            ZStack(alignment: .top) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
                    ForEach(Array(cells.enumerated()), id: \.offset) { _, d in
                        if let d { day(d) } else { Color.clear.frame(height: 46) }
                    }
                }
                .id(month)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
            }
            .frame(minHeight: 46 * 6 + 30, alignment: .top)
            .clipped()
            .gesture(DragGesture(minimumDistance: 24).onEnded { g in
                guard abs(g.translation.width) > 50, abs(g.translation.width) > abs(g.translation.height) else { return }
                if g.translation.width > 0 { step(-1) } else if canGoForward { step(1) }
            })

            HStack {
                KVPillButton(title: "Ma", kind: .secondary, symbol: "arrow.uturn.backward") {
                    onPick(Date())
                    dismiss()
                }
                .accessibilityLabel("Vissza a mai napra")
                Spacer()
                KVPillButton(title: "Kész", kind: .quiet, hue: hue) { dismiss() }
            }
        }
        .padding(.horizontal, KV.margin)
        .padding(.top, 26)
        .padding(.bottom, 12)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(KV.ground.ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: month)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func step(_ months: Int) {
        guard let next = cal.date(byAdding: .month, value: months, to: month) else { return }
        forward = months > 0
        withAnimation(KVMotion.pick(KVMotion.nav, reduce: reduceMotion)) { month = next }
    }

    private func day(_ d: Date) -> some View {
        let id = KVDates.ymd(d)
        let isSelected = id == KVDates.ymd(selected)
        let isToday = id == today
        let off = latestDay.map { id > $0 } ?? false
        return Button {
            onPick(d)
            dismiss()
        } label: {
            VStack(spacing: 3) {
                ZStack {
                    if isSelected {
                        Circle().fill(hue.strong).shadow(color: KV.liftShade, radius: 4, x: 2, y: 3)
                    } else if isToday {
                        Circle().strokeBorder(hue.strong, lineWidth: 1.5)
                    }
                    Text(String(cal.component(.day, from: d))).font(KVType.numS)
                        .foregroundStyle(isSelected ? hue.onStrong : (off ? KV.ink3.opacity(0.5) : KV.ink))
                }
                .frame(width: 36, height: 36)
                Circle().fill(marks.contains(id) ? hue.strong : .clear).frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .contentShape(.rect)
        }
        .buttonStyle(.kvPress)
        .disabled(off)
        .accessibilityLabel([isToday ? "Ma" : nil,
                             d.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(KVDates.hu)),
                             marks.contains(id) ? "van rajta bejegyzés" : nil].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension View {
    /// The Kavics bottom sheet: paper ground, a soft large corner, the grabber, and the app's own light / dark choice.
    func kvSheetStyle(_ detents: Set<PresentationDetent> = [.medium, .large]) -> some View {
        presentationDetents(detents)
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(34)
            .presentationBackground(KV.ground)
            .vkScheme()
    }
}
