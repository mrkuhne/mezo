import Foundation
import BoopCore

// ATLAS · Porcelán — what the closing page's cards say, worked out once (pure, tested in `PZarasFactsTests`).

/// One number of a card: an icon, the value and what it is. `count` is the number that counts up with the pass.
struct PZarasCell: Equatable {
    enum Tone { case plain, better, worse }
    var symbol: String? = nil
    var value: String
    var count: Int? = nil
    /// Written after the counted number („ kg").
    var unit = ""
    let label: String
    var tone = Tone.plain

    var spoken: String { value.replacingOccurrences(of: "kcal", with: "kilokalória") + ", " + label }
}

enum PZarasFacts {
    /// The day's numbers: reps and moved weight first (the owner, 2026-12-22), then the kcal and the active time once
    /// the server has them. The sentence on the lead card already counts the sets and the eyebrow the minutes, so
    /// „szett" comes only when the sentence does not say it, and the whole time only to fill an odd card.
    static func numbers(totals: [WorkoutTotal], sentenceSaysSets: Bool, block: MovementBlock) -> [PZarasCell] {
        var out: [PZarasCell] = totals.compactMap { t in
            switch t.label {
            case "szett":
                sentenceSaysSets ? nil
                    : PZarasCell(symbol: "checklist", value: ceremonyNumber(t.value), count: t.value, label: "szett")
            case "ismétlés":
                PZarasCell(symbol: "square.stack.fill", value: ceremonyNumber(t.value), count: t.value, label: "ismétlés")
            default:
                PZarasCell(symbol: "dumbbell.fill", value: ceremonyNumber(t.value) + " kg", count: t.value, unit: " kg",
                           label: "megmozgatott súly")
            }
        }
        if let e = block.energy {
            out.append(PZarasCell(symbol: "flame.fill", value: "\(e.source == .estimate ? "kb. " : "")\(e.kcal) kcal",
                                  label: MovementCopy.energyLabel(e, device: block.device)))
        }
        if let s = block.activeSeconds, s > 0 {
            out.append(PZarasCell(symbol: "stopwatch.fill", value: MovementCopy.clock(seconds: s), label: "aktív idő"))
        }
        if !out.count.isMultiple(of: 2) {
            if let s = block.startAt, let e = block.endAt {
                out.append(PZarasCell(symbol: "clock.fill", value: MovementCopy.clock(seconds: Int(e.timeIntervalSince(s))),
                                      label: "teljes idő"))
            } else {
                out.append(PZarasCell(symbol: "clock.fill", value: MovementCopy.duration(minutes: block.minutes),
                                      label: "időtartam"))
            }
        }
        return out
    }

    /// Against the last time, in words: no sign, the label says which way.
    static func comparison(_ c: MovementBlock.Comparison) -> [PZarasCell] {
        func cell(_ n: Int, _ value: String, more: String, less: String, same: String, good: Bool) -> PZarasCell {
            n == 0 ? PZarasCell(value: "Ugyanannyi", label: same)
                : PZarasCell(value: value, label: n > 0 ? more : less, tone: good ? .better : .worse)
        }
        var out: [PZarasCell] = []
        if let p = c.volumePct {
            out.append(cell(p, "\(abs(p))%", more: "több súly", less: "kevesebb súly", same: "súly", good: p > 0))
        }
        out.append(cell(c.repsDelta, "\(abs(c.repsDelta))", more: "több ismétlés", less: "kevesebb ismétlés",
                        same: "ismétlés", good: c.repsDelta > 0))
        if let m = c.minutesDelta {
            out.append(cell(m, "\(abs(m)) perc", more: "hosszabb", less: "rövidebb", same: "idő", good: m < 0))
        }
        return out
    }

    /// The close's own records; the server's only when the phone knows of none (a result opened again).
    static func records(_ own: [WorkoutRecord], block: MovementBlock) -> [WorkoutRecord] {
        guard own.isEmpty else { return own }
        return block.records.map { r in
            let v = r.value.formatted(.number.precision(.fractionLength(0...1)))
            let value = switch r.unit.uppercased() {
            case "KG": "\(v) kg"
            case "REPS": "\(v) ismétlés"
            default: v
            }
            return WorkoutRecord(name: r.exerciseName, value: value, before: nil)
        }
    }

    static func set(_ s: MovementBlock.Exercise.Set) -> String {
        guard let w = s.weightKg, w > 0 else { return "\(s.reps) ism." }
        return "\(w.formatted(.number.precision(.fractionLength(0...1)))) kg × \(s.reps)"
    }

    static func effortLine(_ e: MovementBlock.Effort) -> String {
        let rir = e.meanRir.formatted(.number.precision(.fractionLength(0...1)))
        let base = "A hagyott ismétlésekből (átlag \(rir))"
        switch e.nudge {
        case 1: return base + ", és a visszajelzéseid szerint sok volt."
        case -1: return base + ", és a visszajelzéseid szerint kevés volt."
        default: return base + "."
        }
    }
}

#if DEBUG
enum PZaras {
    /// `-pzarasNote YES`: the page opens the note sheet by itself, for the keyboard still.
    static var opensNote: Bool {
        UserDefaults.standard.bool(forKey: "pzarasNote") && UserDefaults.standard.string(forKey: "preview") != nil
    }

    /// `-pzarasDay YES`: the preview's sample day with this session's block in it (comparison, effort, loads, heart),
    /// which the preview transport cannot know. Only in the preview app.
    static func sampleDay(_ session: WorkoutSession, closedAt: Date) -> DayMovement? {
        guard UserDefaults.standard.bool(forKey: "pzarasDay"), UserDefaults.standard.string(forKey: "preview") != nil
        else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard var day = try? decoder.decode(DayMovement.self, from: Data(NapiMozgasFixtures.gymAndRun(date: "2026-12-08").utf8)),
              let i = day.blocks.firstIndex(where: { $0.kind == .gym }) else { return nil }
        day.blocks[i].startAt = session.startedAt
        day.blocks[i].endAt = closedAt
        day.blocks[i].heart = day.blocks.first { $0.heart != nil }?.heart
        return day
    }
}
#endif
