import Testing
@testable import BoopCore

@Suite struct TrainSceneTests {
    private func day(_ xs: [(String, Int)], _ name: String? = nil) -> String {
        TrainScene.workout(xs.map { .init(muscle: $0.0, sets: $0.1) }, name: name)
    }

    @Test func theMuscleWithTheMostSetsPicksThePicture() {
        #expect(day([("side-delt", 4), ("front-delt", 4), ("chest", 3)]) == "vall")
        #expect(day([("lats", 4), ("upper-back", 4), ("biceps", 3)]) == "hat")
        #expect(day([("chest-upper", 4), ("chest", 3), ("triceps", 3)]) == "mell")
        #expect(day([("quads", 4), ("hamstrings", 4), ("glutes", 3)]) == "lab")
        #expect(day([("glutes", 6), ("quads", 3)]) == "far")
        #expect(day([("biceps", 4), ("triceps", 4)]) == "kar")
        #expect(day([("abs", 4), ("obliques", 3)]) == "torzs")
    }

    @Test func aMixedDayGoesByItsNameAndThenToAPlainLift() {
        let full = [("chest", 3), ("lats", 3), ("quads", 3), ("biceps", 2), ("side-delt", 2)]
        #expect(day(full) == "suly")
        #expect(day(full, "Full Body A") == "suly")
        #expect(day(full, "Pull B") == "hat")
    }

    @Test func aTieIsSettledByTheNameAndIsAlwaysTheSame() {
        #expect(day([("chest", 4), ("lats", 4)], "Back day") == "hat")
        #expect(day([("chest", 4), ("lats", 4)]) == day([("lats", 4), ("chest", 4)]))
    }

    @Test func withoutExercisesTheNameSpeaks() {
        for (name, scene) in [("Push", "mell"), ("Pull", "hat"), ("Legs", "lab"), ("Lower", "lab"), ("Upper", "vall"), ("Plyo", "ugras"),
                              ("Láb · far", "lab"), ("Focus A · Back", "hat"), ("Hát + kar", "hat"), ("Shoulder Push", "vall"), ("Valami más", "suly")] {
            #expect(day([], name) == scene, "\(name)")
        }
        #expect(TrainScene.workout([], name: nil) == "suly")
    }

    @Test func aJumpDayStaysAJumpDay() { #expect(day([("quads", 8)], "Plyo") == "ugras") }

    @Test func everySportHasAPictureAndYogaGoesByItsLabel() {
        let drawn = SportKind.allCases.filter { $0 != .skiing }
        #expect(Set(drawn.map { TrainScene.sport($0) }).count == drawn.count)
        #expect(TrainScene.sport(.skiing) == TrainScene.anySport)   // skiing has no picture of its own yet
        #expect(TrainScene.sport(.other, label: "Jóga") == "joga")
        #expect(TrainScene.sport(.other, label: "Esti yoga") == "joga")
        #expect(TrainScene.sport(SportKind(wire: "padel"), label: "Padel") == "sport")
    }
}
