import Foundation
import HTTPTypes
import Testing
import RpgCore
import RpgDesign
@testable import Rpg

/// The RPG frame (mezo-r36n9.247.2, plan Task 1, Review focus 1–3).
@MainActor
struct FrameRoutingTests {
    /// `.261` / KER-077: the six areas open straight away — no brief, no Health, no network asked for first.
    @Test func theSixAreasOpenWithoutTheMaGate() {
        #expect(RpgRoomPage.page(for: .room(RoomEntry(.mozgas))) == .edzes)
        #expect(RpgRoomPage.page(for: .room(RoomEntry(.fuel))) == .etel)
        #expect(RpgRoomPage.page(for: .room(RoomEntry(.sport))) == .sport)
        #expect(RpgRoomPage.page(for: .room(RoomEntry(.suly))) == .suly)
        #expect(RpgRoomPage.page(for: .room(RoomEntry(.alvas))) == .brief(.alvas))
        #expect(RpgRoomPage.page(for: .room(RoomEntry(.pulzus))) == .brief(.pulzus))
    }

    /// #182: a door outside the six areas says the part is in Boop.
    @Test func outsideDoorsSayInBoop() {
        for hue in [Hue.evad, .forma, .penz, .level] {
            guard case .inBoop = RpgRoomPage.page(for: .room(RoomEntry(hue))) else { Issue.record("\(hue)"); continue }
        }
        guard case .inBoop = RpgRoomPage.page(for: .nap(.ma)) else { Issue.record("nap ma"); return }
        #expect(RpgRoomPage.page(for: .nap(.napok)) == .napok)
        #expect(RpgRoomPage.page(for: .chat) == .chat)
    }

    /// A saved running workout reopens from the rest-over notification or the Lock Screen card: the route asks for the
    /// Edzés room, which the frame opens directly.
    @Test func savedWorkoutReopensWithoutBriefOrNetwork() {
        let router = RitmusRouter()
        #expect(router.openWorkout(route: RestEndSignal.route))
        guard let d = router.takeDestination(), let route = KezdolapRoute(d) else { Issue.record("no destination"); return }
        #expect(RpgRoomPage.page(for: route) == .edzes)
        #expect(router.takeWorkout())
    }
}

struct NetworkGuardTests {
    /// Review focus 3: a test or demo build never reaches a real host.
    @Test func demoAndTestBuildsRefuseRealHosts() async {
        #expect(RpgMode.demo)
        #expect(NetworkGuard.blocked)
        #expect(!NetworkGuard.allows(URL(string: "https://46.225.112.172.sslip.io/api/me")!))
        let transport = makeTransport()
        do {
            _ = try await transport.send(HTTPRequest(method: .get, scheme: "https", authority: "example.com", path: "/api/me"),
                                         body: nil, baseURL: URL(string: "https://example.com")!, operationID: "getMe")
            Issue.record("the request went out")
        } catch let e as URLError {
            #expect(e.code == .notConnectedToInternet)
        } catch {
            Issue.record("unexpected \(error)")
        }
    }
}

/// Review focus 2: the RPG app and its extension have their own identity and keychain group, never Boop's.
struct RpgIdentityTests {
    private static let ios = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func read(_ name: String) throws -> String { try String(contentsOf: Self.ios.appendingPathComponent(name), encoding: .utf8) }

    @Test func usesOwnAccessGroup() throws {
        for f in ["Rpg.entitlements", "RpgWidgets.entitlements"] {
            let s = try read(f)
            #expect(!s.lowercased().contains("boop"), "\(f) names Boop")
            if s.contains("keychain-access-groups") { #expect(s.contains("io.mrkuhne.rpg.shared")) }
        }
        #expect(!(try read("Rpg.entitlements")).contains("background-delivery"))
        #expect(!(try read("Rpg.entitlements")).contains("aps-environment"))
    }

    @Test func bundleIdsAreTheRpgOnes() throws {
        let p = try read("Rpg.xcodeproj/project.pbxproj")
        #expect(!p.contains("io.mrkuhne.boop"))
        for id in ["io.mrkuhne.rpg;", "io.mrkuhne.rpg.widgets;", "io.mrkuhne.rpg.tests;"] { #expect(p.contains("PRODUCT_BUNDLE_IDENTIFIER = \(id)")) }
        #expect(Bundle.main.bundleIdentifier == "io.mrkuhne.rpg")
    }
}
