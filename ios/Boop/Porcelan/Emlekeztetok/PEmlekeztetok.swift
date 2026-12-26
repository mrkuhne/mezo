import SwiftUI
import BoopCore
import BoopDesign

// Emlékeztetők in Atlas · Porcelán (`mezo-r36n9.421.78`): the area came back from the hidden ones (owner, 2026-12-25).
// The store, the scheduler, the planner and every builder are the old screens' (`ios/Boop/Emlekeztetok/`); only the
// faces are new: the page, the editor, Atlas's own nudges, the notes sheet and Ma's card.

/// **The Emlékeztetők door**: the shell's cover and sheet open through here (the „+" panel, a reminder's
/// notification, Ma's card), so the switch picks the screen in one place.
enum EmlekeztetokDoor {
    @MainActor @ViewBuilder
    static func page(onClose: @escaping () -> Void) -> some View {
        // a cover is its own presentation: it takes the app's light / dark choice like every other cover root
        if PorcelanLook.on {
            PEmlekeztetokPage(onClose: onClose).vkScheme()
        } else {
            EmlekeztetokPage(onClose: onClose).vkScheme()
        }
    }

    /// The editor alone, for a new reminder.
    @MainActor @ViewBuilder
    static func newSheet(store: ReminderStore, onDone: @escaping () -> Void) -> some View {
        if PorcelanLook.on {
            PReminderEditSheet(draft: ReminderDraft(), store: store, onDone: onDone).pcSheetStyle([.large])
        } else {
            ReminderEditSheet(draft: ReminderDraft(), store: store, onDone: onDone).vkSheetStyle([.large])
        }
    }
}

/// The area's colours and symbols in Porcelán.
enum PEml {
    /// The page wears Ma's teal: the day's card opens it from Ma, as its siblings in the daily rhythm (Szokások,
    /// Bejelentkezés). `-pEmlHue neutral` shows the other candidate of the look round: no area hue (`kanon.md` §9).
    static var lead: PCHue? {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "pEmlHue") == "neutral" { return nil }
        #endif
        return .recovery
    }

    /// A reminder's mark: a supplement group's wears Étel's honey, everything else the page's (`kanon.md` §2.4).
    static func hue(_ r: Reminder) -> PCHue {
        if case .supplement = r.link { return .food }
        return lead ?? .action
    }

    /// How loud it is, as an icon: the clay clock for an alarm, the clay bell for a notification.
    static func symbol(_ s: ReminderStrength) -> String { s == .alarm ? "alarm.fill" : "bell.fill" }
    static func spoken(_ s: ReminderStrength) -> String { s == .alarm ? "ébresztő" : "értesítés" }

    /// A reminder's own icon: the pills of a supplement group, else its strength.
    static func symbol(_ r: Reminder) -> String {
        if case .supplement = r.link { return "pills.fill" }
        return symbol(r.strength)
    }
}

extension PEml {
    /// The removed-notice of this look, in whole sentences (the old page's has a dash in the middle).
    static func removedNotice(_ titles: [String]) -> String {
        let names = titles.map { "„\($0)”" }.joined(separator: ", ")
        return titles.count == 1
            ? "Töröltem ezt az emlékeztetőt: \(names). A kiegészítő-csoportja már nincs meg."
            : "Töröltem ezeket az emlékeztetőket: \(names). A kiegészítő-csoportjuk már nincs meg."
    }

    /// „Mind a 4 mai" / „Mind az 5 mai": the foot of Ma's card.
    static func allToday(_ count: Int) -> String { "Mind \(PCWaitWords.article(count)) \(count) mai" }

    /// Ma's card in one spoken sentence.
    static func cardSpoken(total: Int, done: Int) -> String { "Emlékeztetők, ma \(total) emlékeztetőből \(done) kész" }
}

/// What the page's lead card says about today. Pure.
enum ReminderLead: Equatable {
    /// No reminder exists yet.
    case empty
    /// Reminders exist, none rings today.
    case nothingToday
    /// The open one that rings next today, and how many of today's are done. `late`: every open one's time has
    /// passed, so this is the earliest still open, not one that will ring.
    case next(TodayRow, late: Bool, done: Int, total: Int)
    case allDone(total: Int)

    static func of(_ s: ReminderSections, hasAny: Bool, now: Date, calendar: Calendar) -> ReminderLead {
        guard hasAny else { return .empty }
        guard !s.today.isEmpty else { return .nothingToday }
        let open = s.today.filter { !$0.done }.sorted { minutes($0) < minutes($1) }
        guard let earliest = open.first else { return .allDone(total: s.today.count) }
        let clock = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        let ahead = open.first { minutes($0) >= clock }
        return .next(ahead ?? earliest, late: ahead == nil, done: s.doneCount, total: s.today.count)
    }

    private static func minutes(_ row: TodayRow) -> Int { row.reminder.hour * 60 + row.reminder.minute }

    /// The card in one spoken sentence (its beads and icons are hidden from VoiceOver).
    static func spoken(_ lead: ReminderLead) -> String {
        switch lead {
        case .empty: "Még nincs emlékeztetőd."
        case .nothingToday: "Mára nincs emlékeztetőd."
        case .allDone(let total): "Mára mind megvan, \(total) emlékeztető."
        case .next(let row, let late, let done, let total):
            "\(late ? "Még nyitva" : "Következik"): \(clockLabel(hour: row.reminder.hour, minute: row.reminder.minute)), "
                + "\(row.reminder.title), \(PEml.spoken(row.reminder.strength)). Ma \(total) emlékeztetőből \(done) kész."
        }
    }
}

/// A Porcelán page of the area: the round back, the title in the head when no figure leads, round actions on the
/// right, and the title big with the figure on top when it has one.
struct PEmlBackPage<Content: View, Trailing: View>: View {
    let title: String
    var scene: String? = nil
    let onClose: () -> Void
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content

    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize
    private var leads: Bool { scene.map { PCFigure.shows($0, sex: sex, typeSize: typeSize) } ?? false }

    var body: some View {
        PCPage(tab: .ma) {
            HStack(spacing: 10) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: onClose)
                if !leads, !typeSize.isAccessibilitySize {
                    Text(title).font(PCFont.group).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
                trailing
            }
            .frame(height: 48)
        } content: {
            if leads, let scene {
                PCPageLead(title, scene: scene, height: 128)
            } else if typeSize.isAccessibilitySize {
                // the bar cannot hold the title at the largest sizes: it gets its own line (one word: it shrinks, never breaks)
                Text(title).font(PCFont.group).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
            }
            content
        }
    }
}

/// Today's reminders as beads, one each: a done one filled in the hue.
struct PEmlBeads: View {
    let rows: [TodayRow]
    let hue: PCHue
    var body: some View {
        HStack(spacing: rows.count > 12 ? 2 : 5) {
            // the done ones first: the row fills from the left as the day goes
            ForEach(rows.filter(\.done) + rows.filter { !$0.done }) { row in
                // a bead narrows when there are many: the row never pushes its card wider
                Capsule().fill(row.done ? hue.strong : PC.ink3.opacity(0.28)).frame(minWidth: 3, maxWidth: 18).frame(height: 6)
            }
        }
        .accessibilityHidden(true)
    }
}
