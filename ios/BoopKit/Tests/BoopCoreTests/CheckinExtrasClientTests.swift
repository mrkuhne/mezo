import Foundation
import Testing
@testable import BoopCore

struct CheckinExtrasClientTests {
    private func client(_ stub: StubTransport) -> CheckinExtrasClient {
        CheckinExtrasClient(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }

    @Test func readinessDecodesOffer() async throws {
        let stub = StubTransport()
        stub.on("getTodayReadiness", .json(200, #"{"suggest":true,"state":"OFFER","reasons":[{"item":"rested","value":3}],"care":[]}"#))
        let r = try await client(stub).readiness()
        #expect(r == ReadinessLite(suggest: true, state: "OFFER", reasons: [.init(item: "rested", value: 3)]))
        #expect(stub.sent.first?.path == "/api/train/readiness/today")
    }

    @Test func patternsDecodeWithAndWithoutTestPlan() async throws {
        let stub = StubTransport()
        stub.on("listPatterns", .json(200, #"""
        [{"id":"p1","title":"Hat-e az alvás az energiádra?","status":"monitoring","evidenceHits":3,"evidenceMisses":1,
          "testPlan":{"seriesA":"sleep-duration-h","seriesB":"checkin-energy","minN":8,"lagDays":0}},
         {"id":"p2","title":"Jobb-e a hangulatod?","status":"proposed","evidenceHits":0,"evidenceMisses":0}]
        """#))
        let ps = try await client(stub).patterns()
        #expect(ps.count == 2 && ps[0].testPlan?.minN == 8 && ps[1].testPlan == nil)
    }

    @Test func unknownFieldsIgnored() async throws {
        let stub = StubTransport()
        stub.on("getTodayReadiness", .json(200, #"{"suggest":false,"state":"SOMETHING_NEW","reasons":[],"extra":{"x":1}}"#))
        #expect(try await client(stub).readiness().state == "SOMETHING_NEW")
    }

    @Test func serverErrorThrowsTyped() async {
        let stub = StubTransport()
        stub.on("listPatterns", .status(500))
        await #expect(throws: PlanFetchError.server) { try await client(stub).patterns() }
    }
}
