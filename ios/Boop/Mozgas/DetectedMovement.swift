import Foundation
import BoopCore

/// A stretch Atlas noticed in the Health data and asks about once („Mozgást észleltem", mezo-r36n9.547): a detected one
/// (pulse and steps) or a Health workout nobody logged. The guess is only preselected; nothing is saved without a tap.
struct DetectedMovement: Equatable, Identifiable {
    var start: Date
    var end: Date
    var guess: SportKind
    var avgHr: Int?
    var kcal: Int?
    var id: Date { start }

    var minutes: Int { max(1, Int((end.timeIntervalSince(start) / 60).rounded())) }

    /// The measured energy, scaled to the length he sets: what the sheet says is what gets saved.
    func kcal(for minutes: Int) -> Int? {
        kcal.map { Int((Double($0) * Double(minutes) / Double(self.minutes) / 10).rounded()) * 10 }
    }

    /// The effort the sheet suggests until he picks one.
    static func effort(for kind: SportKind) -> Int { kind == .walking ? 3 : 6 }

    /// „ma 17 óra 10 és 17 óra 52 között", for VoiceOver.
    func spokenWhen(now: Date, calendar: Calendar = .current) -> String {
        "\(day(now: now, calendar: calendar).lowercased()) \(Self.spoken(start, calendar)) és \(Self.spoken(end, calendar)) között"
    }

    /// The card's three pills in words.
    var spokenFacts: String {
        ([ "\(minutes) perc" ] + [avgHr.map { "átlagpulzus \($0)" }, kcal.map { "\($0) kilokalória" }].compactMap { $0 })
            .joined(separator: ", ")
    }

    func isToday(now: Date, calendar: Calendar = .current) -> Bool { calendar.isDate(start, inSameDayAs: now) }

    private func day(now: Date, calendar: Calendar) -> String { isToday(now: now, calendar: calendar) ? "Ma" : "Tegnap" }

    private static func spoken(_ d: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: d)
        return c.minute == 0 ? "\(c.hour ?? 0) óra" : "\(c.hour ?? 0) óra \(c.minute ?? 0)"
    }
}

#if DEBUG
/// SPIKE: invented movements for the look. `-pMaMozgas detected|imported|tegnap` shows the card, `-pMaOpen mozgas`
/// opens its sheet too. The real source (the detector) replaces this in step 3 of the plan.
enum MozgasPreview {
    static var movement: DetectedMovement? {
        guard let state = UserDefaults.standard.string(forKey: "pMaMozgas") else { return nil }
        func at(_ h: Int, _ m: Int, back: Int = 0) -> Date {
            let c = Calendar.current, d = c.date(byAdding: .day, value: -back, to: BoopClock.now())!
            return c.date(bySettingHour: h, minute: m, second: 0, of: d)!
        }
        switch state {
        case "detected": return DetectedMovement(start: at(17, 10), end: at(17, 52), guess: .walking, avgHr: 118, kcal: 210)
        case "imported": return DetectedMovement(start: at(7, 5), end: at(7, 50), guess: .bike, avgHr: 131, kcal: 340)
        case "tegnap": return DetectedMovement(start: at(18, 20, back: 1), end: at(19, 0, back: 1), guess: .walking, avgHr: 112, kcal: 190)
        default: return nil
        }
    }
}
#endif
