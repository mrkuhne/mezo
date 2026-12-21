import Foundation
import BoopCore

/// What the Porcelán Szakértők screens read out of the page data and today's cards, pure so it is testable: the one
/// line of the Ma card and of each door card (Kísérletek, Jóslatok, Vélemények rólad), the experiment group's waiting
/// card, and the opinions in council order. Owner round 2026-12-21: few words, one plain sentence, no data dump.
struct PSzkPageModel {
    let page: SzakertokPageData
    let todayCards: [SzCardData]

    // MARK: Ma card

    /// The Ma card's one line: what waits on him today, in words („Egy kérdés vár rád a kísérletről", „Ma 3 dolog vár
    /// rád"), else „Ma nincs új hír".
    static func maLine(_ cards: [SzCardData]) -> String {
        let open = cards.filter { c in
            switch c.kind {
            // a tick stays open while its measurement is still due (the old `SzMaDigest.isOpen`)
            case .tick: !c.answered || c.ask != nil
            case .confirm, .experimentOffer, .experimentResult: !c.answered
            case .predictionNew, .predictionResult, .weekly: true
            case .waiting, .record: false
            }
        }
        if open.count > 1 { return "Ma \(open.count) dolog vár rád" }
        if let c = open.first {
            switch c.kind {
            case .tick: return "Egy kérdés vár rád a kísérletről"
            case .confirm: return "Egy vélemény vár a válaszodra"
            case .experimentOffer: return "Új kísérletet javasolnak"
            case .experimentResult: return "Megjött a kísérlet eredménye"
            case .predictionNew: return "Új jóslat érkezett"
            case .predictionResult: return "Kiderült egy jóslat"
            case .weekly: return "Megjött a heted jóslata"
            case .waiting, .record: break
            }
        }
        if let w = cards.first(where: { $0.kind == .waiting }) {
            return w.ready ? PSzk.voice(w.value ?? "Úton van a következő kísérlet") : "Még gyűjtöm hozzá az adatot"
        }
        return "Ma nincs új hír"
    }

    // MARK: Door cards

    /// „Képernyő nélküli esték · 6. nap a 14-ből", or what the group has instead.
    var experimentsLine: String {
        if let r = page.running { return "\(r.title) · \(PSzk.dayLine(r.dayIndex, of: r.totalDays))" }
        if let s = statusCard { return s.ready ? PSzk.voice(s.value ?? "Úton van a következő kísérlet") : "Még gyűjtöm hozzá az adatot" }
        if !page.closed.isEmpty { return "\(page.closed.count) lezárt kísérlet" }
        return "Még nem próbáltunk ki semmit"
    }

    /// „2 jóslat fut · eddig 12-ből 9 bejött".
    var predictionsLine: String {
        var parts: [String] = []
        let pending = page.predictions.filter { $0.status == .pending }.count
        if pending > 0 { parts.append("\(pending) jóslat fut") }
        let total = page.records.reduce(0) { $0 + $1.total }, hits = page.records.reduce(0) { $0 + $1.hits }
        if total > 0 { parts.append("eddig \(szBol(total)) \(hits) bejött") }
        if parts.isEmpty { return page.predictions.isEmpty ? "Még senki nem jósolt" : "Mind kiderült" }
        return parts.joined(separator: " · ")
    }

    /// „3 vélemény vár a válaszodra" (the ones he answered in this run do not count).
    func opinionsLine(answered: Set<String>) -> String {
        let open = page.opinions.filter { !answered.contains($0.claimId) }.count
        if open > 0 { return "\(open) vélemény vár a válaszodra" }
        return page.opinions.isEmpty ? "Most nincs nyitott vélemény" : "Mindegyikre válaszoltál"
    }

    // MARK: Groups

    /// With no running experiment: Ma's waiting / ready card when the day has it, else one drawn from the page's
    /// data status while it still waits.
    var statusCard: SzCardData? {
        guard page.running == nil else { return nil }
        if let c = todayCards.first(where: { $0.kind == .waiting }) { return c }
        guard let s = page.dataStatus, s.waiting else { return nil }
        let best = s.metrics.max { $0.covered < $1.covered }
        return SzCardData(kind: .waiting, expertKey: "boop", title: "A kísérlet és a jóslat adatra vár",
                          body: s.line, value: "\(best?.covered ?? 0)/\(s.needed)", dataStatus: s)
    }

    /// The opinions ordered by the council (the old page's order), stable within one expert.
    var opinions: [SzOpinionData] {
        let order = SzExpertKey.council
        return page.opinions.enumerated().sorted { a, b in
            let ia = order.firstIndex(of: a.element.expert) ?? order.count
            let ib = order.firstIndex(of: b.element.expert) ?? order.count
            return ia == ib ? a.offset < b.offset : ia < ib
        }.map(\.element)
    }

    /// An opinion as the day's confirm card, answered when he answered it in this run.
    static func card(_ o: SzOpinionData, answered: Bool) -> SzCardData {
        SzCardData(kind: .confirm, expertKey: o.expertKey, answered: answered, claimId: o.claimId,
                   title: "\(o.expert.yours) szerint", body: o.text)
    }
}
