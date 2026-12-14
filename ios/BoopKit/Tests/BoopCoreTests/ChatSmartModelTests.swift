import Foundation
import Testing
@testable import BoopCore

/// mezo-r36n9.458 (D7): the server says whether the smart model made an answer; the chat shows a tiny mark.
struct ChatSmartModelTests {
    private func decode(_ json: String) throws -> ChatMessage {
        ChatMapping.message(try JSONDecoder().decode(ChatWireMessage.self, from: Data(json.utf8)))
    }

    @Test func testSmartModel_readsTheServerFlag() throws {
        let m = try decode(#"{"id":"a1","role":"assistant","content":"Mély válasz","smartModel":true}"#)
        #expect(m.smartModel == true)
    }

    @Test func testSmartModel_missingKeyIsNotSmart() throws {
        let m = try decode(#"{"id":"a2","role":"assistant","content":"Gyors válasz"}"#)
        #expect(m.smartModel == false)
    }

    @Test func testSmartModel_olderSavedConversationStillLoads() throws {
        let saved = #"{"id":"a3","mine":false,"text":"régi","sources":[],"memories":[],"facts":[],"followUps":[],"degraded":false,"state":"shown"}"#
        let m = try JSONDecoder().decode(ChatMessage.self, from: Data(saved.utf8))
        #expect(m.smartModel == false)
    }
}
