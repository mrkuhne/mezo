import SwiftUI
import BoopCore
import BoopDesign

// Row 29 of the Atlas · Porcelán rebuild (`mezo-r36n9.421.25`): the Szokások page, one habit's page, the chain editor
// and „Atlas javasol". The wizard is row 29b: until then every „Új szokás" / „Szerkesztem" opens `SzokasVarazslo`.

/// **The Szokások door**: every caller opens the page through here (the Ma card in both looks, a chain reminder's tap
/// through Ma, the Rutin page), so the switch picks the screen in one place.
enum SzokasokDoor {
    @MainActor @ViewBuilder
    static func room(store: HabitStore, onOpenLog: @escaping (SzLogTarget) -> Void = { _ in }) -> some View {
        if PorcelanLook.on {
            PSzokasokPage(store: store, onOpenLog: onOpenLog).vkPage()
        } else {
            SzokasokRoom(store: store, onOpenLog: onOpenLog).vkPage()
        }
    }
}

/// The area's colours and symbols in Porcelán.
enum PSz {
    /// The page wears Ma's teal (its parent page: the card and the reminders open it from Ma). DEBUG
    /// `-pSzNeutral YES` shows the neutral candidate (#274) for the look round.
    static var tab: PCTab { .ma }
    static var lead: PCHue? {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "pSzNeutral") { return nil }
        #endif
        return .recovery
    }

    /// A chain's own mark, as on Ma's card (A2): the morning rose, the evening violet.
    static func hue(_ h: SzHue) -> PCHue { h == .evening ? .lavender : .load }

    static func symbol(_ h: SzHue) -> String { h == .evening ? "moon.fill" : "sunrise.fill" }
}

extension SzHabitView {
    /// The clay icon of a habit: by what it measures, then by its words, then by its chain (the old `art`).
    func pcSymbol(_ hue: SzHue) -> String {
        switch metric {
        case "sleep_wake_window": return "sun.horizon.fill"
        case "bedtime_next_day": return "bed.double.fill"
        case "weight_logged_today": return "scalemass.fill"
        case "no_stim_after", "stim_intake_today": return "cup.and.saucer.fill"
        case "breakfast_protein": return "fork.knife"
        case "last_meal_before": return "clock"
        case "training_done_today": return "dumbbell.fill"
        case "ritual_closed", "intention_reflected", "intention_focus_set": return "book.closed.fill"
        default: break
        }
        let t = title.lowercased()
        if t.contains("víz") { return "drop.fill" }
        if t.contains("reggeli") || t.contains("étel") { return "fork.knife" }
        if t.contains("fény") || t.contains("nap") && hue == .morning { return "sun.max.fill" }
        if t.contains("képernyő") || t.contains("olvas") || t.contains("napló") { return "book.closed.fill" }
        if t.contains("lefekv") || t.contains("alv") { return "bed.double.fill" }
        return PSz.symbol(hue)
    }
}

/// A Porcelán sub-page of the area: the round back, the title in the head when no figure leads, an optional round
/// action on the right, and the title big with the figure on the first card when it has one.
struct PSzBackPage<Content: View, Trailing: View>: View {
    let title: String
    var scene: String? = nil
    let onClose: () -> Void
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content

    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize
    private var leads: Bool { scene.map { PCFigure.shows($0, sex: sex, typeSize: typeSize) } ?? false }

    var body: some View {
        PCPage(tab: PSz.tab) {
            HStack(spacing: 10) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: onClose)
                if !leads {
                    Text(title).font(PCFont.group).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
                trailing
            }
            .frame(height: 48)
        } content: {
            if leads, let scene { PCPageLead(title, scene: scene) }
            content
        }
        .navigationBarBackButtonHidden()
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
    }
}

extension PSzBackPage where Trailing == EmptyView {
    init(title: String, scene: String? = nil, onClose: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.init(title: title, scene: scene, onClose: onClose, trailing: { EmptyView() }, content: content)
    }
}

/// The forgiving week as seven beads, Monday first: done filled, forgiven a ring, missed a soft red, the rest quiet.
struct PSzWeekBeads: View {
    let streak: SzStreak?
    let hue: PCHue
    var size: CGFloat = 8

    var body: some View {
        let w = streak?.week.map(\.state) ?? []
        let week = w.count == 7 ? w : Array(repeating: SzWeekState.ahead, count: 7)
        HStack(spacing: size * 0.55) {
            ForEach(Array(week.enumerated()), id: \.offset) { _, s in
                switch s {
                case .done: Circle().fill(hue.strong).frame(width: size, height: size)
                case .forgiven: Circle().strokeBorder(hue.strong, lineWidth: 1.5).frame(width: size, height: size)
                case .missed: Circle().fill(PC.worse.opacity(0.55)).frame(width: size, height: size)
                case .skipped, .ahead: Circle().fill(PC.ink3.opacity(0.25)).frame(width: size, height: size)
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// What the streak and the beads say, for VoiceOver (the old `SzStreakView` label).
    static func spoken(_ streak: SzStreak?) -> String {
        let days = streak?.streakDays ?? 0
        var s = days == 0 ? ((streak?.bestStreakDays ?? 0) > 0 ? "Kezdjük újra" : "Még nincs sorozat") : "\(days) napos sorozat"
        if let best = streak?.bestStreakDays, best > 0 { s += ", a legjobb \(best) nap" }
        if streak?.forgivenThisWeek == true { s += ", egy kihagyást ezen a héten elengedtünk" }
        return s
    }
}

/// The same „Miután …" line the old room and editor show.
enum PSzLines {
    static func anchor(_ h: SzHabitView, index i: Int, in c: SzChainView) -> String {
        if let a = h.anchorCopy, !a.isEmpty { return a }
        if let k = h.anchorKey, let anchor = c.habits.first(where: { $0.key == k }) { return "miután: \(anchor.title.lowercased())" }
        return i == 0 ? "a lánc eleje" : "miután: \(c.habits[i - 1].title.lowercased())"
    }

    /// The room's caption: a habit that decides later says when; otherwise what it follows.
    static func caption(_ h: SzHabitView, index i: Int, in c: SzChainView) -> String {
        if let s = h.sourceLine, h.timing != .now { return s }
        return anchor(h, index: i, in: c)
    }
}
