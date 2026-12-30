import SwiftUI
import BoopCore
import BoopDesign

/// The noticed movement on Ma (mezo-r36n9.547): Atlas saw a stretch of movement and asks once. The day's thin line leads,
/// this movement bright on it; the day and the clock times are the only coloured words, energy, length and pulse stand bare
/// in one row, one quiet button runs across the foot and the corner's x says it was no movement (owner, 2026-12-28).
struct PMaMozgasCard: View {
    let movement: DetectedMovement
    /// Every movement still waiting, this one first; the next shows as soon as this is answered.
    var waiting: [DetectedMovement] = []
    let onAnswer: () -> Void
    let onDismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let now = BoopClock.now(), big = typeSize.isAccessibilitySize, more = max(waiting.count - 1, 0)
        PCTile(padding: 20) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 12) {
                    when(now, big)
                        .font(PCFont.bodyStrong).foregroundStyle(PCHue.load.text).monospacedDigit()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Mozgást észleltem, \(movement.spokenWhen(now: now)), \(movement.spokenFacts)"
                            + (more > 0 ? ". Ezután még \(more) mozgásról kérdezek" : ""))
                    Button(action: onDismiss) {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .medium)).foregroundStyle(PC.ink3)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(PCPress())
                    .padding(.vertical, -12).padding(.trailing, -14)
                    .accessibilityLabel("Nem mozgás volt")
                    .accessibilityHint("Elteszi a kérdést, nem kérdezi újra")
                }
                PMaMozgasDayLine(movement: movement,
                                 others: waiting.filter { $0.id != movement.id && Calendar.current.isDate($0.start, inSameDayAs: movement.start) })
                    .accessibilityHidden(true)
                facts(big).accessibilityHidden(true)
                Button(action: onAnswer) {
                    Text("Logolom a mozgást").font(.system(.body, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 50)
                        .background(Capsule().fill(.white.opacity(0.10)))
                        .contentShape(Capsule())
                }
                .buttonStyle(PCPress())
                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                .accessibilityHint("Megadod, mit mozogtál")
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Energy, length, pulse (his order); what was not measured is left out.
    private func facts(_ big: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            if !big { HStack(spacing: 22) { factList }.fixedSize() }
            VStack(alignment: .leading, spacing: 6) { factList }
        }
    }

    @ViewBuilder private var factList: some View {
        if let kcal = movement.kcal { fact("flame", "\(kcal) kcal") }
        fact("clock", "\(movement.minutes) perc")
        if let hr = movement.avgHr { fact("heart", "\(hr) pulzus") }
    }

    /// Day and clock times in one line, or the times on their own line where that does not fit.
    private func when(_ now: Date, _ big: Bool) -> some View {
        let day = movement.shownDay(now: now), clock = movement.shownClock()
        return ViewThatFits(in: .horizontal) {
            if !big { Text(day + " · " + clock).fixedSize() }
            Text(day + "\n" + clock).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func fact(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: symbol).font(.system(.subheadline).weight(.medium)).foregroundStyle(PC.ink3)
            Text(text).font(PCFont.bodyStrong).foregroundStyle(PC.ink).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6)
        }
    }
}

/// The day as one thin line: this movement bright on its own time, the ones still to be asked about dim beside it.
private struct PMaMozgasDayLine: View {
    let movement: DetectedMovement
    let others: [DetectedMovement]

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.14)).frame(height: 3)
                    ForEach(others) { mark($0, g.size.width, .white.opacity(0.42)) }
                    mark(movement, g.size.width, PCHue.load.text)
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 8)
            ViewThatFits(in: .horizontal) {
                HStack { Text(clock(span.0)); Spacer(minLength: 8); Text(clock(span.1)) }
            }
            .font(PCFont.footnote).foregroundStyle(PC.ink3).monospacedDigit()
        }
    }

    /// The line runs between whole hours, with some room before the first movement and after the last.
    private var span: (Date, Date) {
        let all = [movement] + others
        let from = all.map(\.start).min()!.addingTimeInterval(-1800), to = all.map(\.end).max()!.addingTimeInterval(1800)
        let hour = Calendar.current.dateInterval(of: .hour, for: from)?.start ?? from
        return (hour, Calendar.current.dateInterval(of: .hour, for: to)?.end ?? to)
    }

    private func mark(_ m: DetectedMovement, _ width: CGFloat, _ color: Color) -> some View {
        let (from, to) = span, whole = to.timeIntervalSince(from)
        let x = m.start.timeIntervalSince(from) / whole, w = m.end.timeIntervalSince(m.start) / whole
        return Capsule().fill(color).frame(width: max(width * w, 6), height: 6).offset(x: width * x)
    }

    private func clock(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}

/// Under the card: tells the notifier that he has the question in front of him. Ma stays mounted behind the other tabs and
/// the pages pushed over it, so „drawn" is not „seen" (`mezo-r36n9.587`).
struct PMaMozgasSeen: View {
    let waiting: [DetectedMovement]
    @Environment(\.pcInView) private var inView
    @Environment(\.scenePhase) private var scenePhase

    private struct Look: Equatable { var seen: Bool, waiting: [DetectedMovement] }

    var body: some View {
        Color.clear.task(id: Look(seen: inView && scenePhase == .active, waiting: waiting)) {
            guard inView, scenePhase == .active, let user = BackgroundSyncHost.lastUserId else { return }
            MovementNotifier(userId: user).seen(waiting)
        }
    }
}
