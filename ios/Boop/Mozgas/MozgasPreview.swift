import Foundation
import BoopCore

#if DEBUG
/// Invented movements for stills and walk-throughs: `-pMaMozgas detected|imported|tegnap|sieles` (five in a day) shows the
/// card through the real store (it stays gone once answered, until the next launch); `-pMaOpen mozgas` opens its sheet too.
enum MozgasPreview {
    @MainActor static var store: MovementStore? {
        let blocks = blocks
        guard !blocks.isEmpty else { return nil }
        return MovementStore(health: PreviewHealthReader(), answers: MovementAnswers(userId: UUID()), clock: BoopClock.now) { day in
            blocks.filter { $0.startAt.map(maDayString) == day }
        }
    }

    private static var blocks: [MovementBlock] {
        func made(_ activity: String, _ from: (Int, Int), _ minutes: Int, hr: Int, kcal: Int, back: Int = 0) -> MovementBlock {
            let c = Calendar.current, d = c.date(byAdding: .day, value: -back, to: BoopClock.now())!
            let start = c.date(bySettingHour: from.0, minute: from.1, second: 0, of: d)!
            return MovementBlock(id: "preview-\(from.0)", kind: .health, activity: activity, startAt: start,
                                 endAt: start.addingTimeInterval(Double(minutes) * 60), minutes: minutes,
                                 energy: .init(kcal: kcal, source: .watch), avgHr: hr)
        }
        switch UserDefaults.standard.string(forKey: "pMaMozgas") {
        case "detected": return [made("walking", (17, 10), 42, hr: 118, kcal: 210)]
        case "imported": return [made("cycling", (7, 5), 45, hr: 131, kcal: 340)]
        case "tegnap": return [made("walking", (18, 20), 40, hr: 112, kcal: 190, back: 1)]
        case "sieles":
            return [(9, 10, 55), (10, 30, 48), (12, 5, 62), (14, 0, 70), (15, 40, 35)].enumerated().map { i, r in
                made("skiing", (r.0, r.1), r.2, hr: 104 + i * 4, kcal: 180 + i * 35, back: 1)
            }
        default: return []
        }
    }
}
#endif
