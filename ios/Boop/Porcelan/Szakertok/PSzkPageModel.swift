import Foundation
import BoopCore

/// What the Porcelán Szakértők page reads out of the page data and today's cards — the old page's own rules, pure so
/// they are testable: the summary line, the waiting card of the experiment group, and the opinions in council order.
struct PSzkPageModel {
    let page: SzakertokPageData
    let todayCards: [SzCardData]

    /// „1 futó kísérlet · 2 jóslat vár · 7 vélemény" (or „Még csendben figyelnek").
    var summary: String {
        var parts: [String] = []
        if page.running != nil { parts.append("1 futó kísérlet") }
        else if statusCard?.ready == true { parts.append("kísérlet úton") }
        let pending = page.predictions.filter { $0.status == .pending }.count
        if pending > 0 { parts.append("\(pending) jóslat vár") }
        if !page.opinions.isEmpty { parts.append("\(page.opinions.count) vélemény") }
        return parts.isEmpty ? "Még csendben figyelnek" : parts.joined(separator: " · ")
    }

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
