import Foundation
import Testing
@testable import BoopCore

/// A slow server is not „no net" (mezo-r36n9.303): the owner was told „Nincs net" while his net worked.
struct NetworkFailureTests {
    @Test func timedOut_isSlow() {
        #expect(networkFailure(URLError(.timedOut)) == .slow)
    }

    @Test func notConnected_isOffline() {
        #expect(networkFailure(URLError(.notConnectedToInternet)) == .offline)
    }

    @Test func cannotFindHost_isOffline() {
        #expect(networkFailure(URLError(.cannotFindHost)) == .offline)
    }

    @Test func serverAnswer_isNotANetworkFailure() {
        struct Boom: Error {}
        #expect(networkFailure(Boom()) == nil)
    }
}
