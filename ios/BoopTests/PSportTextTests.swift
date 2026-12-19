import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Porcelán Sport page's derived values (row 23, `mezo-r36n9.421.21`). Invented values only.
@Suite struct PSportTextTests {
    private func week(_ days: [SportWeekDay], count: SportWeekCount? = nil, tonight: SportTonight? = nil) -> SportOverview {
        SportOverview(weekStart: "2026-12-14", weekEnd: "2026-12-20", today: "2026-12-16", days: days,
                      weekCount: count, tonight: tonight)
    }

    private func sport(_ kind: String, state: String = "PLANNED") -> SportLaneItem {
        SportLaneItem(layer: "sport", sport: kind, time: "18:00", durationMin: 90, state: state)
    }

    @Test func sceneFollowsTodayThenTheNextThenTheLast() {
        let w = week([SportWeekDay(date: "2026-12-14", sport: [sport("running", state: "DONE")]),
                      SportWeekDay(date: "2026-12-16", sport: [sport("volleyball")]),
                      SportWeekDay(date: "2026-12-18", sport: [sport("swim")])])
        #expect(PSportText.scene(w, today: "2026-12-16") == TrainScene.sport(.volleyball))
        #expect(PSportText.scene(w, today: "2026-12-17") == TrainScene.sport(.swim))
        #expect(PSportText.scene(w, today: "2026-12-19") == TrainScene.sport(.swim))
    }

    @Test func aSkippedSportIsNotTheSceneAndNothingKnownGetsReady() {
        let w = week([SportWeekDay(date: "2026-12-16", sport: [sport("volleyball", state: "SKIPPED")])])
        #expect(PSportText.scene(w, today: "2026-12-16") == TrainScene.anySport)
        #expect(PSportText.scene(nil, today: "2026-12-16") == TrainScene.anySport)
    }

    @Test func theWeeksCountLeavesTheNumbersForTheDial() {
        let w = week([SportWeekDay(date: "2026-12-16", sport: [sport("volleyball")])],
                     count: SportWeekCount(done: 1, planned: 3),
                     tonight: SportTonight(sport: "volleyball", time: "18:00", durationMin: 90, moment: "BEFORE", startsInMinutes: 200))
        let hero = sportHero(w)
        #expect(hero.figures.contains { $0.value == "1/3" })
        let left = PSportText.leadFigures(hero, count: w.weekCount)
        #expect(!left.contains { $0.value == "1/3" })
        #expect(left.count == hero.figures.count - 1)
    }

    @Test func withoutARhythmEveryNumberStays() {
        let w = week([SportWeekDay(date: "2026-12-16", sport: [sport("volleyball")])],
                     tonight: SportTonight(sport: "volleyball", time: "18:00", moment: "BEFORE", startsInMinutes: 30))
        let hero = sportHero(w)
        #expect(PSportText.leadFigures(hero, count: nil) == hero.figures)
    }

    @Test func theRemovedEyebrowIsSpoken() {
        let w = week([SportWeekDay(date: "2026-12-16", sport: [sport("volleyball")])],
                     tonight: SportTonight(sport: "volleyball", time: "18:00", durationMin: 90, kind: "match",
                                           location: "Sportcsarnok", moment: "BEFORE"))
        let spoken = PSportText.leadSpoken(sportHero(w), head: sportHead(w))
        #expect(spoken.hasPrefix("Ma este, 18:00. "))
        #expect(spoken.contains(sportHead(w).headline))
        #expect(spoken.hasSuffix("meccs · Sportcsarnok"))
    }

    @Test func withNoSportTodayTheNextOneIsNamedOnceAndSpokenOnce() {
        let w = week([SportWeekDay(date: "2026-12-18", sport: [sport("volleyball")])])
        let hero = sportHero(w), head = sportHead(w)
        #expect(hero.moment == .none)
        let line = PSportText.leadLine(hero)
        #expect(line?.hasPrefix("Legközelebb: \(hero.title)") == true)
        let spoken = PSportText.leadSpoken(hero, head: head)
        #expect(spoken.components(separatedBy: "Ma nincs sport").count == 2)
        #expect(spoken.contains(hero.title))
    }

    @Test func aDayLineKeepsItsOwnLine() {
        let w = week([SportWeekDay(date: "2026-12-16", sport: [sport("volleyball")])],
                     tonight: SportTonight(sport: "volleyball", time: "18:00", durationMin: 90, kind: "match",
                                           location: "Sportcsarnok", moment: "BEFORE"))
        #expect(PSportText.leadLine(sportHero(w)) == sportHero(w).line)
    }

    @Test func theNewFaceSaysAtlas() {
        #expect(PSportText.atlas("Boop átrendezte a napodat.") == "Atlas átrendezte a napodat.")
        #expect(PSportText.atlas("Holnap röpi.") == "Holnap röpi.")
    }

    @Test func objectsFollowTheKind() {
        #expect(PSportText.object(.volleyball).name == "pc-obj-ropi")
        #expect(PSportText.object(.running).name == "pc-obj-futas")
        #expect(PSportText.object(.swim).name == "pc-obj-sport")
    }
}
