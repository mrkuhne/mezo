import Testing
import BoopDesign
@testable import Boop

/// The barless home's destinations (`mezo-r36n9.196`, decision #134): an old stored place lands in the right room, and
/// the router hands a destination over exactly once.
struct BoopDestinationTests {
    @Test func restoredOldPlacesMapToRooms() {
        #expect(homeDestination(restored: "ma") == .home)
        #expect(homeDestination(restored: "naplo") == .nap(.napok))
        #expect(homeDestination(restored: "boop") == .chat)
        #expect(homeDestination(restored: "terv") == .room(RoomEntry(.evad)))
        for old in ["Nap", "Edzés", "Fuel", "", "x"] { #expect(homeDestination(restored: old) == .home) }
    }

    @MainActor @Test func routerHandsTheDestinationOnce() {
        let r = RitmusRouter()
        r.go(.chat)
        #expect(r.takeDestination() == .chat)
        #expect(r.takeDestination() == nil)
    }

    // MARK: - Back to the running workout (mezo-r36n9.233)

    @MainActor @Test func askingForTheWorkoutOpensTheEdzesRoomAndIsTakenOnce() {
        let r = RitmusRouter()
        r.openWorkout()
        #expect(r.takeDestination() == .room(RoomEntry(.mozgas)))
        #expect(r.takeWorkout())
        #expect(!r.takeWorkout())
    }

    /// The room already on screen must not be closed and opened again under the player.
    @MainActor @Test func askingWithTheRoomUpLeavesTheRouteAlone() {
        let r = RitmusRouter()
        r.workoutRoomAppeared()
        r.openWorkout()
        #expect(r.destination == nil)
        #expect(r.takeWorkout())
        r.workoutRoomDisappeared()
        r.openWorkout()
        #expect(r.destination == .room(RoomEntry(.mozgas)))
    }

    /// Both the rest notification and the Lock Screen card carry the route.
    @MainActor @Test func theWorkoutRouteReachesTheRouter() {
        let r = RitmusRouter()
        #expect(r.openWorkout(route: RestEndSignal.route))
        #expect(r.takeWorkout())
        #expect(!r.openWorkout(route: "boop://este"))
        #expect(!r.takeWorkout())
    }

    @Test func homeAsksForNoRoute() {
        #expect(KezdolapRoute(.home) == nil)
        #expect(KezdolapRoute(.chat) == .chat)
        #expect(KezdolapRoute(.nap(.napok)) == .nap(.napok))
        #expect(KezdolapRoute(.room(RoomEntry(.evad))) == .room(RoomEntry(.evad)))
    }
}
