import SwiftUI
import BoopCore
import BoopDesign

// The blood-sugar response on the logged meal's page (mezo-r36n9.227, decision #156): the card with the band's word and
// its curve, and the drawer that explains it. The rule and its texts are in `BoopCore/Etel/GlucoseResponse.swift`; the
// drawer's other texts are the web app's, word for word. A band only: never a number or a value axis. "Magas" is lilac,
// not an error.

private extension GlucoseLevel {
    var color: Color {
        switch self { case .low: EtelPalette.main; case .mid: EtelPalette.honey; case .high: Color(red: 0.73, green: 0.65, blue: 0.96) }
    }
}

/// The expected shape over three hours (the web's own 240 × 110 paths). The only axis is time.
enum GlucoseCurve {

    static let axis = ["evés", "+1 ó", "+2 ó", "+3 ó"]
    static func spoken(_ level: GlucoseLevel) -> String { "A várható vércukor-válasz alakja három órán át: \(level.shape)" }

    private static let size = CGSize(width: 240, height: 110)
    private static let baseline: CGFloat = 78

}

/// The result line under the computed swaps: the band the two reach together.
func glucoseResultLine(_ improve: GlucoseImprove, from level: GlucoseLevel) -> String {
    improve.result == level ? "A kettővel együtt laposabb lesz a domb, de még a \(level.word) sávban marad."
                            : "A kettővel együtt: \(improve.result.word) vércukor-válasz."
}

/// Every sentence the drawer shows, in order: the view only lays them out, so the web drawer's copy rules are testable.
struct GlucoseDrawerText {
    struct Next { let steps: [GlucoseTip], closing: String }

    let eyebrow = "VÉRCUKOR-VÁLASZ · VÁRHATÓ HATÁS"
    let title: String, headline: String
    let facts: [String]
    /// Only when the sugar is an estimate.
    let estimate: String?
    let feel: [GlucoseTip]
    let meaning = "Minél laposabb a domb, annál egyenletesebb az energiád; a magas, hegyes csúcs gyors visszaesést és korai éhséget hoz."
    let now: GlucoseTip
    /// The numbered steps and the line under them.
    let next: Next?
    let disclaimer = "Becslés az étkezés összetételéből, nem mérés és nem orvosi előrejelzés. Sávot mutatunk, számot nem: egy vegyes tányér pontos vércukor-csúcsát senki nem tudja kiszámolni."

    /// `coachTips`: nil = Boop has not written any (the computed swaps stand in); empty = nothing to smooth.
    init(_ r: GlucoseResponse, coachTips: [GlucoseTip]?) {
        title = r.level.word.prefix(1).uppercased() + r.level.word.dropFirst()
        headline = r.level.headline
        facts = r.facts.map { "\($0.label) \($0.value)" }
        estimate = r.sugarEstimated
            ? "A cukor mennyiségét nem tudjuk: a szénhidrát 30%-át vettük finomítottnak. Ez becslés, nem mért adat; a sáv ezért is sáv, nem szám."
            : nil
        feel = [GlucoseTip(title: "Energia", body: r.expect.energy), GlucoseTip(title: "Alapszint", body: r.expect.back),
                GlucoseTip(title: "Éhség", body: r.expect.hunger)]
        now = r.tip
        func numbered(_ tips: [GlucoseTip]) -> [GlucoseTip] {
            tips.enumerated().map { GlucoseTip(title: "\($0.offset + 1). \($0.element.title)", body: $0.element.body) }
        }
        next = glucoseNext(r, coachTips: coachTips).map {
            switch $0 {
            case .coach(let tips): Next(steps: numbered(tips), closing: "Javaslat a tányérod tételeiből.")
            case .computed(let improve): Next(steps: numbered(improve.steps), closing: glucoseResultLine(improve, from: r.level))
            }
        }
    }

    #if DEBUG
    /// Everything at once, for the copy rules.
    var all: [String] {
        let tips = feel + [now] + (next?.steps ?? [])
        return [eyebrow, title, headline] + facts + [estimate, meaning, next?.closing, disclaimer].compactMap { $0 }
            + tips.flatMap { [$0.title, $0.body] }
    }
    #endif
}

