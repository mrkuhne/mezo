import SwiftUI
import BoopCore
import BoopDesign

// The fact's editing sheet and its „Honnan tudom” card (mezo-r36n9.319).

/// „Honnan tudom”: the records behind a fact, loaded when its page shows. Nothing is shown when there is none.
enum TudasEvidenceCard {

    struct Line { let head: String?; let body: String }

    static func lines(_ items: [FactEvidenceItem]) -> [Line] {
        items.prefix(3).compactMap { e in
            if e.type == "record" {
                let head = [e.date.map { TudasShelves.shortDate($0) }, e.source.map(sourceLabel)].compactMap { $0 }.joined(separator: " · ")
                let body = e.quote.map { "„\($0)”" }
                    ?? e.fields.map { $0.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", ") }
                guard let body, !body.isEmpty else { return nil }
                return Line(head: head.isEmpty ? nil : head, body: body)
            }
            guard let t = e.text, !t.isEmpty else { return nil }
            return Line(head: nil, body: t)
        }
    }

    static func sourceLabel(_ s: String) -> String {
        switch s.lowercased() {
        case let x where x.contains("chat"): "beszélgetés"
        case let x where x.contains("journal") || x.contains("napl"): "napló"
        case let x where x.contains("meal") || x.contains("food"): "étkezés"
        case let x where x.contains("sleep"): "alvás"
        case let x where x.contains("workout") || x.contains("train"): "edzés"
        case let x where x.contains("checkin") || x.contains("check_in"): "napi kérdések"
        default: "feljegyzés"
        }
    }
}
