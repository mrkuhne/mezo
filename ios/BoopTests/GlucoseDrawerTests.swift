import Foundation
import Testing
import BoopCore
@testable import Boop

/// The web drawer's own tests (`GlycemicGlass.test.tsx`, mezo-6mi43) for the meal page's blood-sugar drawer
/// (mezo-r36n9.227). Not ported because they have no counterpart here: the light sheet and its native-dialog check, the
/// svg gradient ids, the curve's point labels, the JS-drawn curve, and the Ma row's mini curve.
struct GlucoseDrawerTests {
    private let high = glucoseResponse(c: 100, sugarG: 60, fiberG: 0, p: 0, f: 0)!
    private let mid = glucoseResponse(c: 50, sugarG: 0, fiberG: 2, p: 10, f: 12)!
    private let low = glucoseResponse(c: 20, sugarG: 2, fiberG: 8, p: 30, f: 20)!
    private let estimated = glucoseResponse(c: 64, sugarG: nil, fiberG: 7, p: 22, f: 9)!
    private var all: [GlucoseResponse] { [low, mid, high, estimated] }

    private func text(_ r: GlucoseResponse, tips: [GlucoseTip]? = nil) -> GlucoseDrawerText { GlucoseDrawerText(r, coachTips: tips) }

    @Test func theBandsWordIsTheTitle_andTheHeadHasNoDigit() {
        #expect(text(high).title == "Magas")
        #expect(text(high).headline == "Ez most megdobja.")
        #expect(text(high).eyebrow == "VÉRCUKOR-VÁLASZ · VÁRHATÓ HATÁS")
        for r in all {
            let head = text(r).eyebrow + text(r).title + text(r).headline
            #expect(head.rangeOfCharacter(from: .decimalDigits) == nil)
        }
    }

    @Test func theAxisIsTimeOnly() {
        #expect(GlucoseCurve.axis == ["evés", "+1 ó", "+2 ó", "+3 ó"])
    }

    @Test func noIndexWordAndNoBareNumber_onAnyBand() throws {
        let number = try Regex(#"(\d+(?:[.,]\d+)?)(?![\d.,])\s*([^\s]{0,12})"#)
        let unit = try Regex(#"^(g|gramm|óra|órára|ó|perc|%|[-–]\d|,\d|\d|\.)"#)
        for r in all {
            let drawer = text(r)
            let copy = drawer.all.map { $0.replacing(try! Regex(#"^[12]\. "#), with: "") }.joined(separator: "\n").lowercased()
            for word in ["glikémiás", "glikemias", "index", "glycemic"] { #expect(!copy.contains(word)) }
            // the steps' own „1." and „2." are numbering, so the numbers are read without them
            let bare = copy.matches(of: number).compactMap { match -> String? in
                let after = match.output[2].substring.map(String.init) ?? ""
                return after.firstMatch(of: unit) == nil ? "\(match.output[0].substring ?? "")" : nil
            }
            #expect(bare.isEmpty, "\(bare)")
        }
    }

    @Test func anEstimatedSugarIsSaid_aKnownOneIsNot() throws {
        let note = try #require(text(estimated).estimate)
        #expect(note.contains("nem tudjuk") && note.contains("becslés"))
        #expect(text(high).estimate == nil)
        #expect(!text(high).all.contains { $0.contains("nem tudjuk") })
    }

    @Test func everyFactAndTheThreeExpectationsAreThere() {
        let drawer = text(estimated)
        #expect(estimated.facts.count == 4)
        #expect(drawer.facts == estimated.facts.map { "\($0.label) \($0.value)" })
        #expect(drawer.feel.map(\.title) == ["Energia", "Alapszint", "Éhség"])
        #expect(drawer.feel.map(\.body) == [estimated.expect.energy, estimated.expect.back, estimated.expect.hunger])
        #expect(drawer.now.title == estimated.tip.title)
    }

    @Test func theCurveSaysItsShape_neverANumber() {
        #expect(GlucoseCurve.spoken(.high) == "A várható vércukor-válasz alakja három órán át: csúcs")
        #expect(GlucoseCurve.spoken(.low) == "A várható vércukor-válasz alakja három órán át: lapos domb")
    }

    @Test func noBandBlames() {
        for r in all {
            let copy = text(r).all.joined(separator: "\n").lowercased()
            for word in ["elrontott", "hiba", "rossz", "túllépt", "kudarc", "szégyen", "bűn", "tilos"] { #expect(!copy.contains(word)) }
        }
    }

    @Test func withoutCoachTips_twoNumberedSwapsAndTheResult_noneOnLow() throws {
        let next = try #require(text(high).next)
        #expect(next.steps.count == 2)
        #expect(next.steps[0].title.hasPrefix("1. ") && next.steps[1].title.hasPrefix("2. "))
        #expect(next.closing.hasPrefix("A kettővel együtt"))
        #expect(text(low).next == nil)
    }

    @Test func coachTipsWinOverTheSwaps_andPromiseNoBand() throws {
        let tips = [GlucoseTip(title: "A mézből elég a fele", body: "A méz a leggyorsabb rész."),
                    GlucoseTip(title: "Dió a banán mellé", body: "A zsír lassít.")]
        let next = try #require(text(high, tips: tips).next)
        #expect(next.steps.map(\.title) == ["1. A mézből elég a fele", "2. Dió a banán mellé"])
        #expect(next.closing == "Javaslat a tányérod tételeiből.")
        #expect(text(low, tips: tips).next == nil)
    }

    @Test func anEmptyCoachList_hidesTheSection() {
        #expect(text(high, tips: []).next == nil)
    }

    @Test func theResultLine_saysTheNewBand_orThatItStays() throws {
        var moved = 0, stayed = 0
        for sugar in stride(from: 0.0, through: 100, by: 10) {
            for c in stride(from: max(sugar, 30), through: 150, by: 10) {
                guard let r = glucoseResponse(c: c, sugarG: sugar, fiberG: 1, p: 5, f: 5), let improve = r.improve else { continue }
                let line = glucoseResultLine(improve, from: r.level)
                if improve.result == r.level {
                    stayed += 1
                    #expect(line == "A kettővel együtt laposabb lesz a domb, de még a \(r.level.word) sávban marad.")
                } else {
                    moved += 1
                    #expect(line == "A kettővel együtt: \(improve.result.word) vércukor-válasz.")
                }
            }
        }
        #expect(moved > 0 && stayed > 0)   // both sentences were really reached
    }
}
