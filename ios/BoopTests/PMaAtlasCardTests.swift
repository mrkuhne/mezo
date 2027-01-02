import Testing
@testable import Boop
@testable import BoopCore

/// Ma's lead offers the reading only when there is more behind it than what it already says (`mezo-r36n9.642`).
struct PMaAtlasCardTests {
    private func message(_ body: [String]) -> DayMessage { DayMessage(date: "2027-01-02", part: .midday, title: "Cím", lead: "Mondat.", body: body) }

    @Test func aMessageWithATextCanBeRead() {
        #expect(maHasMoreToRead(message: message(["Egy bekezdés."]), review: nil, brief: nil))
    }

    @Test func nothingBehindTheCardPromisesNothing() {
        #expect(!maHasMoreToRead(message: nil, review: nil, brief: nil))
        #expect(!maHasMoreToRead(message: message([]), review: nil, brief: nil))
        #expect(!maHasMoreToRead(message: message(["  \n"]), review: nil, brief: nil))
    }
}
