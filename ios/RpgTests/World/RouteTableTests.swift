import Foundation
import Testing
@testable import Rpg
import RpgCore
import RpgDesign

/// Review focus 5: a route for a page that is not in the RPG app opens the frame or the „Boopban van" line.
@MainActor struct RouteTableTests {
    @Test func testEveryBoopRouteHasATarget() {
        for route in RpgRouteTable.knownRoutes {
            let t = RpgRouteTable.target(for: route)
            switch t {
            case .inBoop(let d):
                guard case .inBoop(let what) = d else { Issue.record("\(route): inBoop without a line"); continue }
                #expect(!what.isEmpty)
                #expect(RpgRoomPage.page(for: KezdolapRoute(d)!) == .inBoop(what))
            case .area(let d):
                #expect(KezdolapRoute(d) != nil, "\(route)")
            case .cover, .workout, .reminders, .home: break
            }
        }
        #expect(RpgRouteTable.target(for: "boop://este") == .inBoop(.inBoop("Az esti zárás")))
        #expect(RpgRouteTable.target(for: RestEndSignal.route) == .workout)
        #expect(RpgRouteTable.target(for: "boop://checkin") == .cover(.checkin))
        #expect(RpgRouteTable.target(for: "boop://ismeretlen") == .home)
    }

    @Test func theWorldsDoorsReachTheSixAreasAndTheChat() {
        for area in RpgWorldDoors.allAreas {
            let d = RpgWorldDoors.destination(for: .area(area))
            guard case .room = d else { Issue.record("\(area) opens no room"); continue }
            #expect(KezdolapRoute(d) != nil)
        }
        #expect(RpgWorldDoors.destination(for: .chat) == .chat)
        #expect(RpgRoomPage.page(for: KezdolapRoute(RpgWorldDoors.destination(for: .inBoop("A Csillagvizsgáló")))!)
                == .inBoop("A Csillagvizsgáló"))
    }

    @Test func theKertsNaploDoorOpensTheCatchUpDays() {
        let d = RpgWorldDoors.destination(for: .naplo)
        #expect(d == .nap(.napok))
        #expect(RpgRoomPage.page(for: KezdolapRoute(d)!) == .napok)
    }

    @Test func everyOutsideAreaSaysItLivesInBoop() {
        let outside: [(Hue, String)] = [(.evad, "Az Évad"), (.forma, "A Forma"), (.penz, "A Pénz"), (.level, "A Levél")]
        for (hue, what) in outside {
            #expect(RpgRoomPage.page(for: KezdolapRoute(.room(RoomEntry(hue)))!) == .inBoop(what))
        }
        #expect(RpgRouteTable.target(for: WeeklyReviewReminder.route) == .inBoop(.inBoop("A heti átnézés")))
    }

    @Test func aDayWithNothingToCatchUpShowsNoCatchUpBlock() {
        #expect(!naploShowsCatchUp(.nothing))
        let yesterday = NaploCatchUps.compute(date: "2026-06-09", today: "2026-06-10", now: Date(), checkIns: [], closed: false,
                                              templateDay: nil, completedInWeek: false, liveWorkoutOpen: false,
                                              calendar: Calendar(identifier: .gregorian))
        #expect(naploShowsCatchUp(yesterday))   // every moment missed: the block shows, without a close row
    }
}
