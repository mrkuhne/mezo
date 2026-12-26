import SwiftUI
import BoopCore
import BoopDesign

/// **Atlas's own nudges** (`mezo-r36n9.421.78`): the three check-ins, the day's close and bedtime, each with its
/// switch and its time or lead. The same settings and ranges as the last section of `EmlekeztetokPage`; every change
/// is stored at once (`ReminderStore.setBuiltIn`), so the sheet has no save.
struct PAtlasEmlekeztetoiSheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let store: ReminderStore
    let onClose: () -> Void
    private var calendar: Calendar { .current }

    private func set(_ change: (inout BoopReminderSettings) -> Void) {
        var n = store.file.builtIn
        change(&n)
        store.setBuiltIn(n)
    }

    var body: some View {
        let b = store.file.builtIn
        PCSheetPage("Atlas emlékeztetői", scene: "naptar", onClose: onClose) {
            PCTray {
                slot("Reggeli kitöltés", "sunrise.fill", b.morning) { s in set { $0.morning = s } }
                PCRule(inset: 66)
                slot("Déli kitöltés", "sun.max.fill", b.noon) { s in set { $0.noon = s } }
                PCRule(inset: 66)
                slot("Délutáni kitöltés", "sun.haze.fill", b.afternoon) { s in set { $0.afternoon = s } }
            }
            PCTray {
                lead("Zárjuk le a napot", "moon.fill", stepper: "Perc lefekvés előtt", on: b.closeEnabled,
                     minutes: b.closeMinutesBeforeBed, range: 15...180, step: 5,
                     setOn: { on in set { $0.closeEnabled = on } }, setMinutes: { m in set { $0.closeMinutesBeforeBed = m } })
                PCRule(inset: 66)
                lead("Lefekvés", "bed.double.fill", stepper: "Perc a célidő előtt", on: b.bedtimeEnabled,
                     minutes: b.bedtimeMinutesBefore, range: 5...120, step: 5,
                     setOn: { on in set { $0.bedtimeEnabled = on } }, setMinutes: { m in set { $0.bedtimeMinutesBefore = m } })
            }
        }
        .environment(\.pcSkin, .ma)
    }

    /// A nudge at a clock time: its switch and its time. The time stays in reach while the nudge is off (fainter),
    /// as on the old page.
    private func slot(_ title: String, _ symbol: String, _ slot: BoopReminderSettings.Slot,
                      _ change: @escaping (BoopReminderSettings.Slot) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(get: { slot.enabled }, set: { on in var n = slot; n.enabled = on; change(n) })) {
                HStack(spacing: 12) {
                    PCGlyphSeat(symbol, hue: PEml.lead ?? .action, size: 38)
                    Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(PC.action)
            .accessibilityLabel("\(title) be- és kikapcsolva")
            .sensoryFeedback(.selection, trigger: slot.enabled)
            DatePicker("\(title) ideje", selection: Binding(get: { clockDate(slot.hour, slot.minute) }, set: { d in
                let c = calendar.dateComponents([.hour, .minute], from: d)
                var n = slot; n.hour = c.hour ?? n.hour; n.minute = c.minute ?? n.minute; change(n)
            }), displayedComponents: .hourAndMinute)
                .labelsHidden().tint(PC.action).environment(\.locale, Locale(identifier: "hu_HU"))
                .padding(.leading, 50)
                .opacity(slot.enabled ? 1 : 0.5)
                .accessibilityLabel("\(title) ideje")
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    /// A nudge some minutes before a moment of the evening: its switch and the minutes (fainter while it is off).
    private func lead(_ title: String, _ symbol: String, stepper: String, on: Bool, minutes: Int, range: ClosedRange<Int>, step: Int,
                      setOn: @escaping (Bool) -> Void, setMinutes: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(get: { on }, set: setOn)) {
                HStack(spacing: 12) {
                    PCGlyphSeat(symbol, hue: PEml.lead ?? .action, size: 38)
                    Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(PC.action)
            .accessibilityLabel("\(title) be- és kikapcsolva")
            .sensoryFeedback(.selection, trigger: on)
            // the unit is in the label, the value is the bare number: the row holds on the narrowest iPhone;
            // at the largest text sizes the label takes its own line
            let down = max(range.lowerBound, minutes - step), up = min(range.upperBound, minutes + step)
            VStack(alignment: .leading, spacing: 0) {
                if typeSize.isAccessibilitySize {
                    Text(stepper).font(PCFont.bodyStrong).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 16).padding(.top, 12)
                }
                PCStepper(label: typeSize.isAccessibilitySize ? "" : stepper, value: "\(minutes)",
                          onDown: { if down != minutes { setMinutes(down) } },
                          onUp: { if up != minutes { setMinutes(up) } })
            }
            .opacity(on ? 1 : 0.5)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("\(title): \(minutes) perccel korábban")
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    private func clockDate(_ h: Int, _ m: Int) -> Date {
        calendar.date(bySettingHour: h, minute: m, second: 0, of: Date()) ?? Date()
    }
}

/// **The notes behind the „i"** (`mezo-r36n9.421.78`): the old page's footer lines (alarms ring through silent mode,
/// the install's expiry, how far ahead everything is set), each a row with its icon in one pressed-in well.
struct PEmlekeztetoInfoSheet: View {
    let footer: ReminderFooter
    let onClose: () -> Void

    var body: some View {
        PCSheetPage("Tudnivalók", onClose: onClose) {
            PCWell(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(footer.lines.enumerated()), id: \.offset) { i, line in
                        if i > 0 { PCRule(inset: 62) }
                        HStack(spacing: 12) {
                            PCGlyphSeat(Self.symbol(line), hue: PEml.lead ?? .action, size: 36)
                            Text(Self.sentence(line)).font(PCFont.body).foregroundStyle(PC.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 12)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .environment(\.pcSkin, .ma)
    }

    /// The icon of a footer line, by what it is about.
    static func symbol(_ line: String) -> String {
        // three different pictures: the clay clock would otherwise stand on two rows
        if line.hasPrefix("A telepítés") { return "info" }
        if line.hasPrefix("Előre beállítva") { return "calendar" }
        return "bell.fill"
    }

    /// The footer's words as a whole sentence: no dash in the middle, a full stop at the end.
    static func sentence(_ line: String) -> String {
        var s = line.replacingOccurrences(of: " — ", with: ", ")
        if s.hasPrefix("Előre beállítva: ") { s = "Előre beállítva eddig: " + s.dropFirst("Előre beállítva: ".count) }
        return s.hasSuffix(".") ? s : s + "."
    }
}

/// **Today's reminders on Ma** (`mezo-r36n9.421.78`): the old fold in Porcelán. Shown only when something rings
/// today (`maSections(hasReminders:)`); at most three rows, the open ones first, each with its tick; the head and
/// every row open the page.
struct PMaEmlekeztetokCard: View {
    let now: Date
    let onOpen: () -> Void
    @State private var ticked = 0
    @Environment(\.dynamicTypeSize) private var typeSize
    private var calendar: Calendar { .current }

    /// Whether Ma shows the card today.
    @MainActor static func visible(now: Date, calendar: Calendar = .current) -> Bool {
        guard let store = ReminderHub.store else { return false }
        return reminderSections(store.file, now: now, calendar: calendar).foldVisible
    }

    var body: some View {
        if let store = ReminderHub.store {
            let sections = reminderSections(store.file, now: now, calendar: calendar)
            let today = ReminderPlanner.dayString(now, calendar: calendar)
            let rest = sections.today.count - 3
            PCTile(padding: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Button(action: onOpen) {
                        HStack(spacing: 10) {
                            // the title keeps its width: the beads narrow, and leave at the largest text sizes
                            Text("Emlékeztetők").font(PCFont.tile).foregroundStyle(PC.ink)
                                .lineLimit(1).minimumScaleFactor(0.6).layoutPriority(1)
                            Spacer(minLength: 4)
                            if !typeSize.isAccessibilitySize { PEmlBeads(rows: sections.today, hue: PEml.lead ?? .action) }
                            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                        }
                        .padding(.horizontal, PC.tilePadding).padding(.top, 16).padding(.bottom, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PCPress())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(PEml.cardSpoken(total: sections.today.count, done: sections.doneCount))
                    .accessibilityHint("Megnyitja az emlékeztetők oldalát")
                    ForEach(Array(sections.today.prefix(3).enumerated()), id: \.element.id) { i, row in
                        if i > 0 { PCRule(inset: 68) }
                        PEmlTodayRow(row: row, today: today, arm: reminderArmState(row.reminder), onTick: {
                            if !row.done { ticked += 1 }
                            ReminderActions.toggleTick(row, store: store)
                        }, onOpen: onOpen, openHint: "Megnyitja az emlékeztetők oldalát")
                    }
                    if rest > 0 {
                        PCRule(inset: 16)
                        Button(action: onOpen) {
                            // the rows past the third may be done ones: "még N" would read as N left to do
                            Text(PEml.allToday(sections.today.count)).font(PCFont.label).foregroundStyle(PC.actionText)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .padding(.horizontal, PC.tilePadding)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PCPress())
                    }
                }
                .padding(.bottom, rest > 0 ? 2 : 8)
            }
            .sensoryFeedback(.success, trigger: ticked)
        }
    }
}
