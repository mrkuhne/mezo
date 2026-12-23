import Foundation
import Testing
import BoopCore
@testable import Boop

/// „Atlas javasol" → the wizard: the shared hand-over both sheets use (mezo-r36n9.421.25).
struct SzWizardLaunchSuggestionTests {
    private func chain(_ key: String) -> SzChainView {
        let json = #"{"key":"\#(key)","chainId":"c-\#(key)","daypart":"\#(key)","title":"T","hue":"morning","isActive":true,"habits":[],"resting":[]}"#
        return try! JSONDecoder().decode(SzChainView.self, from: Data(json.utf8))
    }
    private func idea(title: String, chainKey: String?, anchor: String?, celebration: String?) -> SzSuggestion {
        var o: [String: Any] = ["title": title]
        if let chainKey { o["chainKey"] = chainKey }
        if let anchor { o["anchorCopy"] = anchor }
        if let celebration { o["celebration"] = celebration }
        let data = try! JSONSerialization.data(withJSONObject: o)
        return try! JSONDecoder().decode(SzSuggestion.self, from: data)
    }

    @Test func fillsTheDraftAtTheActStep() {
        let s = idea(title: "Két korty víz", chainKey: "morning", anchor: "Miután felkeltem", celebration: "Mosoly")
        let d = SzWizardLaunch.suggestion(s, pickedChain: "evening", chains: [chain("morning"), chain("evening")]).draft
        #expect(d.chainKey == "morning")
        #expect(d.step == 2)
        #expect(d.act == "Két korty víz")
        #expect(d.anchor == .own("Miután felkeltem"))
        #expect(d.celebration == "Mosoly")
    }

    @Test func unknownChainFallsBackToThePickedOne() {
        let s = idea(title: "Nyújtás", chainKey: "noon", anchor: nil, celebration: nil)
        let d = SzWizardLaunch.suggestion(s, pickedChain: "evening", chains: [chain("morning"), chain("evening")]).draft
        #expect(d.chainKey == "evening")
        #expect(d.anchor == nil)
        #expect(d.celebration == "")
    }

    @Test func missingChainAndEmptyTextsKeepDefaults() {
        let s = idea(title: "Olvasás", chainKey: nil, anchor: "", celebration: "")
        let d = SzWizardLaunch.suggestion(s, pickedChain: "morning", chains: [chain("morning")]).draft
        #expect(d.chainKey == "morning")
        #expect(d.anchor == nil)
        #expect(d.celebration == "")
    }
}
