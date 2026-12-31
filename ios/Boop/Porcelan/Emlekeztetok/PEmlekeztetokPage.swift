import SwiftUI
import BoopCore
import BoopDesign

/// **The Emlékeztetők page in Porcelán** (`mezo-r36n9.421.78`): the same store, ticks, switches, routes and states as
/// `EmlekeztetokPage`. The lead says what rings next today; today's reminders are a tray of rows with round ticks; the
/// repeating ones and the one-offs are trays with their switches; Atlas's own nudges and the notes went behind doors
/// (a tile, and the „i" in the head). The „+" in the head makes a new one.
struct PEmlekeztetokPage: View {
    let onClose: () -> Void
    @State private var editing: ReminderDraft?
    @State private var atlasOpen = false
    @State private var infoOpen = false
    @State private var expiry: Date?
    /// Counts his own ticks: the success haptic answers his tap.
    @State private var ticked = 0
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    #if DEBUG
    @State private var debugOpened = false
    #endif

    private var calendar: Calendar { .current }
    private var store: ReminderStore? {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "pEmlState") == "signedout" { return nil }
        #endif
        return ReminderHub.store
    }

    var body: some View {
        Group {
            if let store {
                page(store)
            } else {
                PEmlBackPage(title: "Emlékeztetők", scene: "ebredes", onClose: onClose, trailing: { EmptyView() }) {
                    PCWell { quiet("Az emlékeztetőid bejelentkezés után itt vannak.") }
                }
            }
        }
        .environment(\.pcSkin, .ma)
        .pcWidePage()
    }

    private func page(_ store: ReminderStore) -> some View {
        let now = Date()
        let sections = reminderSections(store.file, now: now, calendar: calendar)
        let today = ReminderPlanner.dayString(now, calendar: calendar)
        return PEmlBackPage(title: "Emlékeztetők", scene: "ebredes", onClose: onClose, trailing: {
            PCRoundButton("plus", label: "Új emlékeztető", filled: true, size: 40) { editing = ReminderDraft() }
        }) {
            lead(ReminderLead.of(sections, hasAny: !store.file.reminders.isEmpty, now: now, calendar: calendar), sections: sections)
            if let gone = store.file.notices, !gone.isEmpty {
                PCAtlasNote(text: PEml.removedNotice(gone))
            }
            if !sections.today.isEmpty { todayTray(sections, today: today, store: store) }
            if !sections.repeating.isEmpty { list("Ismétlődő", icon: "bell.fill", sections.repeating, today: today, store: store) }
            if !sections.once.isEmpty { list("Egyszeri", icon: "clock.fill", sections.once, today: today, store: store) }
            doors
        }
        .pcHaptic(.success, trigger: ticked)
        .sheet(item: $editing) { draft in
            PReminderEditSheet(draft: draft, store: store) { editing = nil }.pcSheetStyle([.large])
        }
        .sheet(isPresented: $atlasOpen) { PAtlasEmlekeztetoiSheet(store: store) { atlasOpen = false }.pcSheetStyle([.large]) }
        .sheet(isPresented: $infoOpen) {
            PEmlekeztetoInfoSheet(footer: footer(now: now)) { infoOpen = false }.pcSheetStyle([.medium, .large])
        }
        .task {
            expiry = InstallExpiry.date()
            #if DEBUG
            await openDebug(store)
            #endif
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { expiry = InstallExpiry.date() } }
        .onDisappear { store.clearNotices() }      // said once: gone when the page closes
    }

    // MARK: The lead: what rings next today

    private func lead(_ lead: ReminderLead, sections: ReminderSections) -> some View {
        let hue = PEml.lead
        return PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: hue, lead: hue != nil) {
            VStack(alignment: .leading, spacing: 12) {
                switch lead {
                case .empty:
                    HStack(spacing: 12) {
                        PCGlyphSeat("bell.fill", hue: hue ?? .action, size: 40)
                        Text("Még nincs emlékeztetőd.").font(PCFont.tile).foregroundStyle(PC.ink)
                    }
                    quiet("A jobb felső pluszjellel adsz hozzá egyet. Lehet ébresztő is, ami némítva is szól.")
                case .nothingToday:
                    HStack(spacing: 12) {
                        PCGlyphSeat("bell.fill", hue: hue ?? .action, size: 40)
                        Text("Mára nincs emlékeztetőd.").font(PCFont.tile).foregroundStyle(PC.ink)
                    }
                case .allDone:
                    HStack(spacing: 12) {
                        PCGlyphSeat("checkmark", hue: hue ?? .action, size: 40)
                        Text("Mára mind megvan.").font(PCFont.tile).foregroundStyle(PC.ink)
                    }
                    PEmlBeads(rows: sections.today, hue: hue ?? .action)
                case .next(let row, _, _, _):
                    let time = Text(clockLabel(hour: row.reminder.hour, minute: row.reminder.minute))
                        .font(PCFont.number(38, .semibold, relativeTo: .largeTitle)).monospacedDigit()
                        .foregroundStyle((hue ?? .action).text)
                    let name = Text(row.reminder.title).font(PCFont.tile).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    let mark = PCSymbol(PEml.symbol(row.reminder), size: 22).foregroundStyle((hue ?? .action).text)
                    if typeSize.isAccessibilitySize {
                        // at the largest sizes the time and the name each get a line: a name never breaks mid-word
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .center, spacing: 10) { time; Spacer(minLength: 4); mark }
                            name
                        }
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 10) { time; name; Spacer(minLength: 4); mark }
                    }
                    PEmlBeads(rows: sections.today, hue: hue ?? .action)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ReminderLead.spoken(lead))
    }

    private func quiet(_ text: String) -> some View {
        Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Today

    private func todayTray(_ s: ReminderSections, today: String, store: ReminderStore) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard("Ma", icon: "calendar", hue: .sky) {
                ForEach(Array(s.today.enumerated()), id: \.element.id) { i, row in
                    if i > 0 { PCRule(inset: 68) }
                    PEmlTodayRow(row: row, today: today, arm: reminderArmState(row.reminder), onTick: {
                        if !row.done { ticked += 1 }
                        ReminderActions.toggleTick(row, store: store)
                    }, onOpen: { edit(row.reminder) })
                }
            }
            if overflow {
                Text(ReminderFooter.overflowWarning.replacingOccurrences(of: " — ", with: ": "))
                    .font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var overflow: Bool {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "reminders") == "denied" { return true }
        #endif
        return ReminderHub.scheduler?.todayOverflow ?? false
    }

    // MARK: The lists

    private func list(_ title: String, icon: String, _ reminders: [Reminder], today: String, store: ReminderStore) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard(title, icon: icon, hue: .sky) {
                ForEach(Array(reminders.enumerated()), id: \.element.id) { i, r in
                    if i > 0 { PCRule(inset: 16) }
                    PEmlListRow(reminder: r, today: today, arm: reminderArmState(r), onOpen: { edit(r) },
                                onSwitch: { on in var n = r; n.enabled = on; store.upsert(n) })
                }
            }
        }
    }

    // MARK: Doors

    /// Two doors at the foot: Atlas's own nudges (the check-ins, the day's close, bedtime) and what to know about
    /// ringing (the figure owns the head's corner, so "i" is not a head button here).
    private var doors: some View {
        PCTray {
            door("sparkles", "Atlas emlékeztetői", hint: "A bejelentkezések, a nap zárása és a lefekvés ideje") { atlasOpen = true }
            PCRule(inset: 68)
            door("info", "Tudnivalók", hint: "Mikor szól, és meddig van előre beállítva") { infoOpen = true }
        }
    }

    private func door(_ symbol: String, _ title: String, hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                PCGlyphSeat(symbol, hue: PEml.lead ?? .action, size: 40)
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityHint(hint)
    }

    private func footer(now: Date) -> ReminderFooter {
        ReminderFooter.build(expiry: expiry, horizon: armedHorizon(now: now), now: now, calendar: calendar)
    }

    /// How far ahead alarms and notifications are set right now (each kind its own day).
    private func armedHorizon(now: Date) -> ArmHorizon {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "reminders") != nil || UserDefaults.standard.bool(forKey: "previewMaReminders") {
            return ArmHorizon(alarms: calendar.date(byAdding: .day, value: 6, to: now), notifications: calendar.date(byAdding: .day, value: 2, to: now))
        }
        #endif
        return ReminderHub.scheduler?.horizon ?? ArmHorizon()
    }

    private func edit(_ r: Reminder) { editing = ReminderDraft(r, calendar: calendar) }

    #if DEBUG
    /// Stills: `-reminders edit|edit-linked` open the editor as on the old page; `-pEmlOpen atlas|info|new` the sheets;
    /// `-pEmlState empty|signedout` the states.
    private func openDebug(_ store: ReminderStore) async {
        guard !debugOpened else { return }
        debugOpened = true
        // only on the preview's sample store: this empties it
        if UserDefaults.standard.string(forKey: "preview") != nil, UserDefaults.standard.string(forKey: "pEmlState") == "empty" {
            for r in store.file.reminders { store.delete(r.id) }
        }
        try? await Task.sleep(for: .seconds(0.8))
        switch UserDefaults.standard.string(forKey: "reminders") {
        case "edit":
            var d = ReminderDraft()
            d.title = "Esti magnézium"; d.hour = 21; d.minute = 0; d.note = "Lefekvés előtt, egy pohár vízzel"
            editing = d
        case "edit-linked":
            if let r = store.file.reminders.first(where: { $0.link != .none }) { editing = ReminderDraft(r, calendar: calendar) }
        default: break
        }
        switch UserDefaults.standard.string(forKey: "pEmlOpen") {
        case "atlas": atlasOpen = true
        case "info": infoOpen = true
        case "new": editing = ReminderDraft()
        case "days":
            var d = ReminderDraft()
            d.title = "Nyújtás"; d.hour = 18; d.minute = 30; d.mode = .weekdays; d.days = [2, 4]; d.strength = .notification
            editing = d
        default: break
        }
    }
    #endif
}
