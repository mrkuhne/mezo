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

    @Test func theWeekAndThePersonalScaleMap() throws {
        let block = #""terheles":{"score":73,"targetMin":45,"targetMax":75,"state":"in","personal":true,"week":{"percent":112,"state":"usual"}},"#
        let t = try #require(try Brief(json: Data(briefJSON(conflict: block).utf8)).terheles)
        #expect(t.personal == true)
        #expect(t.week == .init(percent: 112, state: .usual))
    }

    @Test func anOlderServerHasNoWeek() throws {
        let block = #""terheles":{"score":34,"targetMin":20,"targetMax":40,"state":"in"},"#
        let t = try #require(try Brief(json: Data(briefJSON(conflict: block).utf8)).terheles)
        #expect(t.personal == nil)
        #expect(t.week == nil)
    }
}
