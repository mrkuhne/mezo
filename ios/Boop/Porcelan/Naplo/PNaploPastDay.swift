import SwiftUI
import BoopCore
import BoopDesign

// Map row 11 „Napló aloldalai" (`mezo-r36n9.421.11`). The days list and the day sheet (`NapokTab`, `NaploDayDetail`)
// were dropped with „Korábbi napok" on 2026-12-07 (`mezo-r36n9.288.9`): the Napló page with its calendar is a day's
// details. The closed day's evening summary went with them and is back on the Porcelán Napló's past day (owner,
// 2026-12-19). The past day's gym catch-up („Megvolt") is not: it belongs on the Edzés page (owner, same day).

// MARK: - The evening summary

/// The closed day's summary as the Porcelán Napló shows it: `EsteFlow.summaryRows` (same rows, values and order), each
/// with its icon, and the evening's line unless the writing well already shows it.
@MainActor
enum PNaploEvening {
    struct Row: Equatable {
        let symbol: String
        let label: String
        let value: String
    }

    static func rows(for close: LedgerClose) -> [Row] {
        EsteFlow.summaryRows(for: close).map { r in
            switch r.label {
            // the day's rating 1–5 over the stored 1–10, as the evening close shows it (row 10, owner 2026-12-21)
            case "A nap mérlege": Row(symbol: "star.fill", label: r.label,
                                      value: PEsteText.rating(forBalance: close.dayBalance).map { "\($0) / 5" } ?? r.value)
            case "A nap célja": Row(symbol: "target", label: r.label, value: r.value)
            case "Energia este": Row(symbol: "bolt.fill", label: r.label, value: r.value)
            // „Boop céljai": the companion's visible name is Atlas
            default: Row(symbol: "checklist", label: r.label.replacingOccurrences(of: "Boop", with: "Atlas"), value: r.value)
            }
        }
    }

    /// The evening's line; nil when the same words already stand in the day's writing well.
    static func quote(for close: LedgerClose, in day: DayLedger) -> EsteFlow.Quote? {
        guard let quote = EsteFlow.quote(for: close, in: day, voiceFailed: false) else { return nil }
        if case .text(let text) = quote {
            let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if key.isEmpty { return nil }
            if day.journal.contains(where: { ($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) == key }) { return nil }
        }
        return quote
    }
}

/// The closed day's evening, pressed in (it only shows): the summary rows and the evening's line.
struct PNaploEveningSummary: View {
    let close: LedgerClose
    let day: DayLedger

    var body: some View {
        let rows = PNaploEvening.rows(for: close)
        let quote = PNaploEvening.quote(for: close, in: day)
        PNaploWellList {
            ForEach(Array(rows.enumerated()), id: \.element.label) { k, r in
                if k > 0 { PCRule(inset: 66) }
                PNaploRow(symbol: r.symbol, hue: .sky, title: r.label, value: r.value, valueColor: r.value == "–" ? PC.ink3 : PC.ink)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(r.label): \(r.value == "–" ? "nincs adat" : r.value)")
            }
            if let quote {
                PCRule(inset: 18)
                Group {
                    switch quote {
                    case .text(let t):
                        Text("„\(t)”").font(.system(.body, design: .rounded)).foregroundStyle(PC.ink).lineSpacing(3)
                    case .waitingForTranscript:
                        Text("Hangfelvétel · szöveggé alakítom, amint lesz net").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    case .transcriptFailed:
                        Text("Hangfelvétel · nem sikerült leírni").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18).padding(.vertical, 12)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Az esti zárás")
    }
}
