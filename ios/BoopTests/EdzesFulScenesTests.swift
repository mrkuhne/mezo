import Testing
@testable import Boop

/// When today's workout becomes the full-width poster (mezo-r36n9.342).
struct EdzesFulScenesTests {
    private func today(_ kind: EdzesFulToday.Kind, _ primary: EdzesFulToday.Primary) -> EdzesFulToday {
        EdzesFulToday(kind: kind, label: "Mai edzés", title: "Vállak és hát", line: nil, primary: primary, progress: nil,
                      canPickOtherDay: false, canTakeToday: false)
    }

    @Test func posterForWorkoutDay() {
        #expect(today(.workout, .start).showsPoster)
        #expect(today(.workout, .resume).showsPoster)
        #expect(today(.potlas, .start).showsPoster)
        #expect(today(.workout, .result).showsPoster)
    }

    @Test func posterOnRestDay() {
        #expect(today(.rest, .none).showsPoster)
    }

    @Test func noPosterOnEmptyDay() {
        #expect(!today(.none, .none).showsPoster)
        #expect(!today(.done, .result).showsPoster)
        #expect(!today(.loading, .none).showsPoster)
        #expect(!today(.unreachable, .none).showsPoster)
    }

    @Test func noPosterWithoutPrimaryAction() {
        #expect(!today(.workout, .none).showsPoster)
    }
}
