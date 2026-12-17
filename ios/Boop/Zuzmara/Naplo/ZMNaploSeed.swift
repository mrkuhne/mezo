#if DEBUG
import Foundation
import BoopCore

extension ZMNaploPage {
    /// Simulator review only (`-preview shell -naploSeed 1|2|4`): today's throwaway preview ledger gets that many
    /// check-ins (1: the morning; 2: morning and noon with a journal line; 4: all four, two lines and the close), so
    /// the hero's arc can be seen with 0, 1, 2 and 4 discs. Never touches a real ledger.
    /// The preview server's day replaces past check-ins on every read; re-seed for a few seconds after launch.
    @MainActor static func seedForReviewKeep(_ env: RitmusEnvironment) async {
        for _ in 0..<12 {
            seedForReview(env)
            try? await Task.sleep(for: .milliseconds(700))
        }
    }

    @MainActor static func seedForReview(_ env: RitmusEnvironment) {
        guard UserDefaults.standard.string(forKey: "preview") == "shell",
              let raw = UserDefaults.standard.string(forKey: "naploSeed"), let n = Int(raw), n > 0 else { return }
        let today = env.today
        let day = env.ledger.ledger(for: today)
        let now = BoopClock.now()
        let at = { (h: Int, m: Int) in Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: now) ?? now }
        let rows: [(String, Int, Int, [String: Int])] = [
            ("06:30", 7, 5, ["energy": 7, "mood": 8, "stress": 3, "body": 7]),
            ("10:00", 9, 40, ["energy": 6, "mood": 7, "stress": 5, "body": 6]),
            ("14:00", 15, 10, ["energy": 5, "mood": 6, "stress": 6, "body": 5]),
            ("20:00", 20, 45, ["energy": 4, "mood": 7, "stress": 3, "body": 5]),
        ]
        for (slot, h, m, values) in rows.prefix(n) where !day.checkIns.contains(where: { $0.slot == slot }) {
            try? env.ledger.saveCheckIn(LedgerCheckIn(id: UUID(), slot: slot, capturedAt: at(h, m), values: values,
                                                      askedItems: Array(values.keys)), date: today)
        }
        guard day.journal.isEmpty else { return }
        if n >= 2 {
            try? env.ledger.addJournal(LedgerJournal(id: UUID(), capturedAt: at(9, 55),
                                                     text: "Reggel futás a parton, utána jól ment a munka."), date: today)
        }
        if n >= 4 {
            try? env.ledger.addJournal(LedgerJournal(id: UUID(), capturedAt: at(20, 50),
                                                     text: "Nyugodt este, korán lefekszem."), date: today)
            try? env.ledger.setClose(LedgerClose(id: UUID(), capturedAt: at(21, 5), eveningEnergy: 4, dayRating: 4,
                                                 goalText: nil, goalOutcome: nil, journalId: nil, pending: false), date: today)
        }
    }
}
#endif
