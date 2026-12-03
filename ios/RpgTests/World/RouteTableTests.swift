import Foundation
import Testing
@testable import Rpg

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
}
