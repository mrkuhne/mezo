import BoopDesign
import BoopShared
import SwiftUI
import WidgetKit

// Boop's Home and Lock Screen widgets (`mezo-r36n9.172`, spec §7.2, spike shots 08–09). All read one snapshot the app
// writes into the shared Keychain; each timeline entry picks what is still ahead at its moment (`WidgetDay`).

struct DayEntry: TimelineEntry {
    let date: Date
    let day: WidgetDay
    /// The figure (the character's sex), read with the snapshot (`WidgetLookStore`); the faces are in `ios/BoopLive/Porcelan`.
    var look: WidgetLook = .shipping
}

struct DayProvider: TimelineProvider {
    func placeholder(in context: Context) -> DayEntry { DayEntry(date: .now, day: Self.sample, look: WidgetLookStore.load()) }

    func getSnapshot(in context: Context, completion: @escaping (DayEntry) -> Void) {
        let s = WidgetSnapshotStore.load()
        completion(DayEntry(date: .now, day: context.isPreview && s == nil ? Self.sample : WidgetDay.make(s, at: .now, calendar: .current),
                            look: WidgetLookStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DayEntry>) -> Void) {
        let s = WidgetSnapshotStore.load()
        let look = WidgetLookStore.load()
        let entries = WidgetDay.timeline(s, now: .now, calendar: .current)
            .map { DayEntry(date: $0, day: WidgetDay.make(s, at: $0, calendar: .current), look: look) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    /// The widget gallery's example: real-looking, invented.
    static var sample: WidgetDay {
        let cal = Calendar.current, now = Date.now
        let day = WidgetDay.dayString(now, cal)
        let s = WidgetSnapshot(writtenAt: now, day: day, hasPlan: true,
                               items: [WidgetSnapshot.Item(at: now.addingTimeInterval(80 * 60), title: "Ebéd", hue: 3),
                                       WidgetSnapshot.Item(at: now.addingTimeInterval(4 * 3600), title: "Push nap", hue: 2)],
                               reminders: [WidgetSnapshot.ReminderRow(key: "a", day: day, at: now.addingTimeInterval(-600), title: "Vitamin", done: true, supplement: true),
                                           WidgetSnapshot.ReminderRow(key: "b", day: day, at: now.addingTimeInterval(110 * 60), title: "Fogorvos", done: false, supplement: false)])
        return WidgetDay.make(s, at: now, calendar: cal)
    }
}

// MARK: - Következő (small)

struct NextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "boop.next", provider: DayProvider()) { entry in
            PNextFace(day: entry.day, date: entry.date)
                .containerBackground(for: .widget) { PNextFace.Ground(day: entry.day) }
        }
        .configurationDisplayName("Következő")
        .description("A nap következő teendője, és mennyi idő van még addig.")
        .supportedFamilies([.systemSmall])
    }
}

// MARK: - Mai nap (medium)

struct DayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "boop.day", provider: DayProvider()) { entry in
            PDayFace(day: entry.day, date: entry.date, sex: entry.look.sex)
                .containerBackground(for: .widget) { PDayFace.Ground() }
        }
        .configurationDisplayName("Mai nap")
        .description("A nap következő teendői és a mai emlékeztetők — pipálni is lehet.")
        .supportedFamilies([.systemMedium])
    }
}

// MARK: - Zárolt képernyő (accessory)

struct LockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "boop.lock", provider: DayProvider()) { entry in
            PLockWidgetFace(entry: entry)
        }
        .configurationDisplayName("Atlas · Következő")
        .description("A következő teendő és a következő emlékeztető a zárolt képernyőn.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}

/// The Lock Screen line in Atlas · Porcelán: the family picks the one-line or the three-line form.
struct PLockWidgetFace: View {
    let entry: DayEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        PLockFace(day: entry.day, inline: family == .accessoryInline)
            .containerBackground(for: .widget) { AccessoryWidgetBackground() }
    }
}
