import Foundation
import Testing
@testable import BoopCore

/// The server's Terhelés block (spec §10, `mezo-r36n9.288.2`) on the app's brief model (`mezo-r36n9.288.3`).
struct BriefTerhelesTests {
    @Test func terhelesMapsAllFields() throws {
        let block = #""terheles":{"score":34,"targetMin":20,"targetMax":40,"state":"in"},"#
        let b = try Brief(json: Data(briefJSON(conflict: block).utf8))
        #expect(b.terheles == Brief.Terheles(score: 34, targetMin: 20, targetMax: 40, state: .in))
    }

    @Test func terhelesAbsentIsNil() throws {
        // an older server sends no block at all
        #expect(try Brief(json: Data(briefJSON().utf8)).terheles == nil)
    }

    @Test func terhelesNullScoreIsNoData() throws {
        let block = #""terheles":{"score":null,"targetMin":null,"targetMax":null,"state":"nodata"},"#
        let b = try Brief(json: Data(briefJSON(conflict: block).utf8))
        #expect(b.terheles?.score == nil)
        #expect(b.terheles?.state == .nodata)
    }
}
