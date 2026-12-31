import Testing
import BoopCore
@testable import Boop

/// The quiet lines on what a card is for (`PAbout`): the owner's rules, held for every line.
@Suite struct PAboutTests {
    private static let sentences: [String] = [
        PAbout.scores(isToday: true), PAbout.scores(isToday: false), PAbout.habitsEmpty, PAbout.week(asks: true), PAbout.week(asks: false),
        PAbout.weeklyLearning, PAbout.experts, PAbout.rutin, PAbout.rutinHalfDone, PAbout.rutinEnded,
        PAbout.foodReadings, PAbout.foodSearch, PAbout.foodGoals, PAbout.foodFactors,
        PAbout.checkIns, PAbout.dayAverages, PAbout.weekDoor, PAbout.collected,
        PAbout.weekLoad, PAbout.muscles,
        PAbout.health, PAbout.sleep(band: true), PAbout.sleep(band: false), PAbout.weight, PAbout.bodyData,
    ] + ["comp", "heart", "other"].compactMap(PAbout.metrics)
    /// Beside a small picture: a few words, no full stop.
    private static let phrases = [PAbout.recipes, PAbout.pantry, PAbout.weekMenu, PAbout.shoppingList, PAbout.customWorkout, PAbout.customSport]

    @Test(arguments: sentences + phrases) func speaksAsAtlasWithoutArrowsOrSlogans(_ line: String) {
        for word in ["Boop", "Mezo", "→", "↔", "!"] { #expect(!line.contains(word)) }
    }

    @Test(arguments: sentences) func isAWholeSentence(_ line: String) {
        #expect(line.hasSuffix("."))
        #expect(line.count <= 175)
    }

    @Test(arguments: phrases) func staysShortBesideAPicture(_ line: String) {
        #expect(!line.hasSuffix("."))
        #expect(line.count <= 48)
    }

    @Test func answersOnlyWhereSomethingIsAsked() {
        #expect(PAbout.week(asks: true).hasPrefix(PAbout.week(asks: false)))
        #expect(!PAbout.sleep(band: false).contains("sáv"))
        #expect(PAbout.metrics("unknown") == nil)
    }

    // MARK: a line stands only where it is true

    @Test func sleepSpeaksOnlyOfALastNightThatIsThere() {
        #expect(PAbout.sleepCard(isToday: true, hasLastNight: true, hasBars: true, band: true) == PAbout.sleep(band: true))
        #expect(PAbout.sleepCard(isToday: false, hasLastNight: true, hasBars: true, band: true) == nil)
        #expect(PAbout.sleepCard(isToday: true, hasLastNight: false, hasBars: true, band: true) == nil)
        #expect(PAbout.sleepCard(isToday: true, hasLastNight: true, hasBars: false, band: false) == nil)
    }

    @Test func musclesSpeakOfRestOnlyFromTheRecoveryAnswer() {
        #expect(PAbout.musclesCard(fromRecovery: true, hasRows: true) == PAbout.muscles)
        #expect(PAbout.musclesCard(fromRecovery: false, hasRows: true) == nil)
        #expect(PAbout.musclesCard(fromRecovery: true, hasRows: false) == nil)
    }

    @Test func theScoreLinesNeedAScore() {
        #expect(PAbout.withScore(PAbout.foodFactors, locked: false, score: 74) == PAbout.foodFactors)
        #expect(PAbout.withScore(PAbout.foodFactors, locked: true, score: 74) == nil)
        #expect(PAbout.withScore(PAbout.foodFactors, locked: false, score: nil) == nil)
    }

    @Test func theAveragesLineNeedsAnArrow() {
        #expect(PAbout.averages(hasTrend: true) == PAbout.dayAverages)
        #expect(PAbout.averages(hasTrend: false) == nil)
    }

    /// A renamed group would silently lose its line.
    @MainActor @Test func everyMetricGroupOfTheTestTabHasItsLine() {
        let groups = testState(TestTabTests.inputs(), load: .ready, brief: nil, today: "2026-12-07", sulyProblem: false, sulyAge: nil).groups
        #expect(!groups.isEmpty)
        for group in groups { #expect(PAbout.metrics(group.id) != nil, "\(group.id)") }
    }
}
