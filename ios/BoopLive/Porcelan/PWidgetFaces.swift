import AppIntents
import BoopDesign
import BoopShared
import SwiftUI
import WidgetKit

// The three widgets in Atlas · Porcelán (rebuild row 31, `mezo-r36n9.421.77`). Each face is the content alone; its
// ground is a separate view, because the widget hands it to the system (`containerBackground`) and the debug page
// draws it itself. They show what the shipping faces show, from the same `WidgetDay`, and say the same words.

// MARK: - Következő (small)

/// The next thing as one lead card in its area's hue: the clay icon on its seat, how long until then in a pill, the
/// time large, the name under it.
struct PNextFace: View {
    let day: WidgetDay
    let date: Date
    private var kind: PWKind { PWKind(day) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 6) {
                // a stale day with a reminder still next carries one more line: the seat and the time give it room
                PWSeat(key: kind.icon, hue: kind.hue, size: crowded ? 32 : 42)
                Spacer(minLength: 0)
                if let thing = day.next, day.state != .stale {
                    PWPill(text: WidgetDay.timeLeft(to: thing.at, from: date), hue: kind.hue)
                }
            }
            Spacer(minLength: 4)
            if let thing = day.next {
                Text(WidgetCopy.clock(thing.at)).font(PW.number(crowded ? 30 : 40, .medium)).foregroundStyle(PC.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(thing.title).font(PW.text(17, .semibold)).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                if day.state == .stale {
                    Text(WidgetCopy.stale).font(PW.text(11.5)).foregroundStyle(PC.ink2).lineLimit(2).minimumScaleFactor(0.85)
                }
            } else {
                Text(day.state == .stale ? WidgetCopy.stale : emptyLine)
                    .font(PW.text(16, .semibold)).foregroundStyle(PC.ink).lineLimit(3).minimumScaleFactor(0.8)
                if day.state == .empty, let t = day.tomorrowFirst {
                    Text(WidgetCopy.tomorrow(at: t.at, title: t.title)).font(PW.text(12)).foregroundStyle(PC.ink2)
                        .lineLimit(1).padding(.top, 4)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(spoken)
        .modifier(PWAlwaysDark())
    }

    private var crowded: Bool { day.next != nil && day.state == .stale }
    /// Nothing is left today: once the evening close is done, that is what the card says.
    private var emptyLine: String { day.closed ? WidgetCopy.dayClosed : WidgetCopy.empty }

    /// Everything the card says, the word the icon replaced included.
    private var spoken: String {
        guard let thing = day.next else {
            var parts = [day.state == .stale ? WidgetCopy.stale : emptyLine]
            if day.state == .empty, let t = day.tomorrowFirst { parts.append(WidgetCopy.tomorrow(at: t.at, title: t.title)) }
            return parts.joined(separator: ", ")
        }
        let tail = day.state == .stale ? WidgetCopy.stale : WidgetDay.timeLeft(to: thing.at, from: date)
        return "Következő: \(WidgetCopy.clock(thing.at)), \(thing.title), \(tail)"
    }

    struct Ground: View {
        let day: WidgetDay
        var body: some View { PWTint(hue: PWKind(day).hue) }
    }
}

// MARK: - Mai nap (medium)

/// The day on the porcelain ground: what is still ahead on the left, each with its own clay icon in its own hue; the
/// reminders with their round ticks on the right, or the character when there is nothing to tick.
struct PDayFace: View {
    let day: WidgetDay
    let date: Date
    @Environment(\.widgetRenderingMode) private var mode

    private var reminders: [WidgetSnapshot.ReminderRow] { day.shownReminders }
    private var rows: [WidgetThing] { Array(day.upcoming.prefix(3)) }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            left.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            if reminders.isEmpty {
                // the figure stands on the card's floor: it runs past the content's margin to the widget's edge. With
                // no figure (a day kind without a picture) the side stays empty: the left side's icon already says it
                if PWFigure.has(PWKind(day)) {
                    PWFigure(kind: PWKind(day)).frame(maxWidth: 124, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, -16).padding(.top, -4)
                }
            } else {
                Rectangle().fill(PC.hairline).frame(width: 1).accessibilityHidden(true)
                // narrower than half: on a 390 pt phone the plan rows' names need the room (seat + time + name)
                VStack(alignment: .leading, spacing: 10) {
                    ticks
                    // only reminders are left: no plan row to stand under, so the day's mark closes this column
                    if day.state == .normal, rows.isEmpty { PWDayMark(closed: day.closed).padding(.leading, 2) }
                }
                .frame(maxWidth: 126, maxHeight: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(PWAlwaysDark())
    }

    @ViewBuilder private var left: some View {
        switch day.state {
        case .normal where rows.isEmpty:
            // only reminders are left today: the picture holds the place, the ticks say the rest
            let standing = PWFigure.has(.reminder)
            PWFigure(kind: .reminder)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: standing ? .bottom : .center)
                .padding(.bottom, standing ? -16 : 0).padding(.top, standing ? -4 : 0)
        case .normal:
            VStack(alignment: .leading, spacing: 9) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, t in
                    let kind = PWKind(t)
                    HStack(spacing: 7) {
                        PWSeat(key: kind.icon, hue: kind.hue, size: 28)
                        Text(WidgetCopy.clock(t.at)).font(PW.number(17, .medium)).lineLimit(1).fixedSize()
                            .frame(minWidth: 43, alignment: .leading)
                        Text(t.title).font(PW.text(15, .medium)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(PC.ink)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(WidgetCopy.clock(t.at)), \(t.title)")
                }
                PWDayMark(closed: day.closed).padding(.leading, 2)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Ma")
        case .stale:
            message(WidgetCopy.stale, kind: .closed, under: nil)
        case .empty where day.closed:
            // the close is done and nothing is left: the message itself says it
            message(WidgetCopy.dayClosed, kind: .done, under: day.tomorrowFirst.map { WidgetCopy.tomorrow(at: $0.at, title: $0.title) })
        case .empty:
            // open and empty: as before, the message alone (a mark under „nincs több teendő” would argue with it)
            message(WidgetCopy.empty, kind: .done, under: day.tomorrowFirst.map { WidgetCopy.tomorrow(at: $0.at, title: $0.title) })
        }
    }

    private func message(_ text: String, kind: PWKind, under: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PWSeat(key: kind.icon, hue: kind.hue, size: 34)
            Text(text).font(PW.text(16, .semibold)).foregroundStyle(PC.ink).lineLimit(3).minimumScaleFactor(0.85)
            if let under { Text(under).font(PW.text(12)).foregroundStyle(PC.ink2).lineLimit(1) }
        }
        .accessibilityElement(children: .combine)
    }

    /// Raised = tappable: every reminder is a round raised tick with its name; a ticked one is filled.
    private var ticks: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(reminders, id: \.key) { r in
                Button(intent: WidgetReminderTickIntent(key: r.key, wasDone: r.done)) {
                    HStack(spacing: 9) {
                        tick(done: r.done)
                        Text(r.title).font(PW.text(15, .medium)).lineLimit(1).minimumScaleFactor(0.8)
                            .foregroundStyle(r.done ? PC.ink3 : PC.ink)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(r.title)
                .accessibilityValue(r.done ? "kész" : "nincs kész")
                .accessibilityHint(r.done ? "Visszanyitja" : (r.supplement ? "Bevettem" : "Kész"))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Emlékeztetők")
    }

    @ViewBuilder private func tick(done: Bool) -> some View {
        ZStack {
            if mode != .fullColor {
                Circle().strokeBorder(.primary, lineWidth: 1.5)
                if done { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)) }
            } else if done {
                Circle().fill(PC.action)
                Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(PC.onAction)
            } else {
                PCRaised(radius: 14)
                Circle().strokeBorder(PC.ink.opacity(0.4), lineWidth: 1)   // an empty tick must read as one on the dark ground
            }
        }
        .frame(width: 28, height: 28)
    }

    struct Ground: View {
        var body: some View { PWGround() }
    }
}

// MARK: - Zárolt képernyő (accessory)

/// The Lock Screen line. The system draws it in one colour over the wallpaper, so the look is the wordmark and the
/// type; the words are the shipping ones.
struct PLockFace: View {
    let day: WidgetDay
    let inline: Bool

    /// The next unticked reminder, when it is not already the next thing.
    private var reminderLine: String? {
        guard let r = day.nextReminder, !(day.next?.isReminder == true && day.next?.at == r.at && day.next?.title == r.title)
        else { return nil }
        return "\(WidgetCopy.clock(r.at))  \(r.title) · még nincs kész"
    }

    var body: some View {
        if inline {
            if let t = day.next { Text("\(WidgetCopy.clock(t.at)) \(t.title)") }
            else { Text(day.state == .stale ? "Atlas" : WidgetCopy.empty) }
        } else {
            VStack(alignment: .leading, spacing: 1) {
                Text("ATLAS").font(PW.display(11, .semibold)).tracking(2.2).opacity(0.8)
                    .accessibilityLabel("Atlas, következő")
                if let t = day.next {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(WidgetCopy.clock(t.at)).font(PW.number(17, .semibold))
                        Text(t.title).font(PW.text(16, .semibold))
                    }
                    .lineLimit(1)
                    if let line = reminderLine { Text(line).font(PW.text(13)).lineLimit(1).opacity(0.85) }
                } else {
                    Text(day.state == .stale ? WidgetCopy.stale : WidgetCopy.empty).font(PW.text(14, .semibold)).lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}
