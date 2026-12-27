import SwiftUI
import BoopCore
import BoopDesign

/// **Connecting Health and the calendar outside the first-run flow**, in Atlas · Porcelán (Zárás Z4,
/// `mezo-r36n9.421.76`): the page before the system's question, then the 60-day backfill. Opened from a waiting
/// room's Health row and after the first weigh-in (`ConnectFlow`). Same rules as the old two steps: `HealthLink`
/// asks, syncs and reports; a lost sign-in signs out.
struct PPermissionsStep: View {
    let link: HealthLink
    let showsBack: Bool
    let onSkip: () -> Void
    let onAllowed: () -> Void
    @State private var busy = false

    var body: some View {
        PCStepPage("Kössük össze", why: "Ebből tudom, milyen napod lesz.", scene: "osszekotes",
                   onBack: showsBack ? onSkip : nil) {
            VStack(alignment: .leading, spacing: 18) {
                PIFactRow(symbol: "heart.fill", hue: .load, title: "Apple Egészség", line: "Alvás, mozgás, pulzus.")
                PIFactRow(symbol: "calendar", hue: .lavender, title: "Naptár", line: Self.calendarLine(link.calendarAccess))
            }
            if link.calendarAccess == .denied {
                Text("A naptárat itt kapcsolhatod be: Beállítások › Atlas › Naptárak.")
                    .font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            PCAtlasNote(text: "Amikor az iPhone megkérdezi, mennyi adatot adjon, a teljeset válaszd: így látom mind a 60 napot.")
        } foot: {
            PCStepFoot("Engedélyezem", busy: busy, quiet: "Most kihagyom", onQuiet: onSkip) { if !busy { allow() } }
        }
        .task { await link.refreshCalendarAccess() }
    }

    static func calendarLine(_ access: CalendarAccess) -> String {
        access == .denied ? "Ma és holnap. Most nincs engedély." : "Ma és holnap."
    }

    private func allow() {
        busy = true
        Task {
            await link.requestPermissions()
            busy = false
            onAllowed()
        }
    }
}

struct PBackfillStep: View {
    let link: HealthLink
    let onDone: () -> Void
    @Environment(Session.self) private var session

    /// What the page shows, from the sync's phase (pure, tested).
    enum Face: Equatable { case running(Double), done(HealthSync.Summary), empty, failed(HealthSync.SyncError) }
    static func face(_ phase: HealthSync.Phase) -> Face {
        switch phase {
        case .idle: .running(0)
        case .running(let p): .running(p)
        case .done(let s): summaryLine(s) == nil ? .empty : .done(s)
        case .failed(let e): .failed(e)
        }
    }
    static func why(_ f: Face) -> String? {
        if case .running = f { return "Pár perc, közben használhatod a telefont." }
        return nil
    }
    static func title(_ f: Face) -> String {
        switch f {
        case .running: "Behúzom az elmúlt 60 napot"
        case .done: "Megvan az elmúlt 60 nap"
        case .empty: "Nem látok adatot az Egészségből"
        case .failed: "Megakadtam"
        }
    }

    var body: some View {
        let face = Self.face(link.sync.phase)
        PCStepPage(Self.title(face), why: Self.why(face),
                   scene: "kave") {
            switch face {
            case .running(let p):
                PCDial(value: max(0.02, p) * 100, hue: .action, size: 150, valueText: "\(Int((p * 100).rounded()))", unit: "%",
                       accessibilityName: "Behúzás")
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
                Text(countsLine).font(PCFont.body).foregroundStyle(PC.ink2).monospacedDigit()
                    .contentTransition(.numericText()).frame(maxWidth: .infinity)
            case .done(let s):
                if let line = summaryLine(s) {
                    PCAtlasNote(text: line.0 + line.1 + line.2)
                }
                notes
            case .empty:
                well("Nézd meg: Egészség app › Megosztás › Appok › Atlas, és kapcsold be.")
                notes
            case .failed(let e):
                well(syncErrorText(e))
            }
        } foot: {
            switch face {
            case .running: PCStepFoot("Tovább", disabled: true) {}
            case .done: PCStepFoot("Tovább", action: onDone)
            case .empty: PCStepFoot("Újra próbálom", quiet: "Tovább", onQuiet: onDone) { Task { await link.syncNow() } }
            case .failed: PCStepFoot("Újra próbálom", quiet: "Most kihagyom", onQuiet: onDone) { Task { await link.syncNow() } }
            }
        }
        .animation(.easeInOut(duration: 0.4), value: progress)
        .onChange(of: link.sync.phase) { _, p in if p == .failed(.unauthorized) { session.signOut() } }
    }

    private var progress: Double {
        if case .running(let p) = link.sync.phase { return p }
        return 0
    }

    private var countsLine: String {
        guard let p = link.sync.pending else { return "Éjszakák · napok · edzések" }
        return "\(p.nights) éjszaka · \(p.days) nap · \(p.workouts) edzés"
    }

    /// The calendar's two quiet problems, as on the old page.
    @ViewBuilder private var notes: some View {
        if link.sync.calendarFailed { note("A naptáradat most nem tudtam elküldeni. A következő megnyitáskor újra próbálom.") }
        if link.calendarAccess == .denied { note("A naptárhoz nincs engedélyem. Itt kapcsolhatod be: Beállítások › Atlas › Naptárak.") }
    }

    private func note(_ t: String) -> some View {
        Text(t).font(PCFont.footnote).foregroundStyle(PC.worseText)
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func well(_ text: String) -> some View {
        PCWell(padding: 18, radius: PC.tileRadius) {
            Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
