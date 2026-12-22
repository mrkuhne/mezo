import Foundation
import Testing
@testable import BoopCore

struct HabitDraftTests {
    static var morning: SzChainView { HabitChains.build(catalog: szCatalog(), day: nil, streaks: [])[0] }

    @Test func xpMapsEffortToFiveFifteen() {
        var d = HabitDraft(chainKey: "reggeli")
        d.effort = [0, 0, 0, 0]; #expect(d.xp == 5)
        d.effort = [2, 2, 2, 2]; #expect(d.xp == 15)
        d.effort = [1, 1, 1, 1]; #expect(d.xp == 10)
        d.effort = [2, 0, 1, 1]; #expect(d.xp == 10)
    }

    @Test func createRequestAnchorsToHabit() {
        var d = HabitDraft(chainKey: "reggeli")
        d.anchor = .habit("reggeli"); d.act = "Iszom egy pohár vizet"; d.celebration = "„Igen!”"
        let r = d.createRequest(chain: Self.morning)
        #expect(r.anchorHabitKey == "reggeli" && r.anchorCopy == nil)
        #expect(r.framework == "FOGG" && r.mode == "MANUAL" && r.metric == nil)
        #expect(r.position == 4 && r.chainKey == "reggeli" && r.title == "Iszom egy pohár vizet")
        #expect(r.celebration == "„Igen!”" && (5...15).contains(r.xp))
        #expect(SzDraftTick.lifeSkills.contains(r.skillKey))
    }

    @Test func createRequestFreeTextAnchor() {
        var d = HabitDraft(chainKey: "reggeli")
        d.anchor = .moment("Miután kávét főztem"); d.act = "5 perc nyújtás"; d.tick = .derived("weight_logged_today")
        let r = d.createRequest(chain: Self.morning)
        #expect(r.anchorHabitKey == nil && r.anchorCopy == "Miután kávét főztem")
        #expect(r.mode == "DERIVED" && r.metric == "weight_logged_today")
    }

    /// A built-in habit has no framework on the server, and it refuses a celebration without one.
    @Test func aCelebrationOnAnEditGoesOutWithItsFramework() {
        var d = HabitDraft(chainKey: "reggeli"); d.editingDefId = "d1"; d.act = "Napfény"; d.anchor = .own("ébredés után")
        #expect(d.patch().framework == nil)                       // a plain rename changes nothing else
        d.celebration = "Ökölrázás"
        #expect(d.patch().framework == "FOGG")
        // the wizard's own guess for the anchor is not sent alone: the server would refuse the whole edit
        d.celebration = ""; d.anchor = .habit("reggeli")
        #expect(d.patch().framework == nil && d.patch().anchorHabitKey == nil)
    }

    @Test func parkNeededAtFive() {
        let defs = (0..<5).map { szDef("h\($0)", chain: "reggeli", pos: $0) }
        let full = HabitChains.build(catalog: SzCatalog(chains: [SzChainDef(id: "c", chainKey: "reggeli", title: "R",
                                                                            daypart: "MORNING", position: 0, defs: defs)]),
                                     day: nil, streaks: [])[0]
        let d = HabitDraft(chainKey: "reggeli")
        #expect(d.needsPark(chain: full))
        #expect(!d.needsPark(chain: Self.morning))
        var editing = d; editing.editingDefId = "id-h0"
        #expect(!editing.needsPark(chain: full))  // editing never adds a habit
    }

    @Test func draftRoundTripsOnDisk() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("szokas-draft-\(UUID().uuidString)")
        let store = HabitDraftStore(directory: dir)
        var d = HabitDraft(chainKey: "esti"); d.step = 3; d.anchor = .own("fogmosás után"); d.effort = [1, 2, 0, 1]
        store.save(d)
        #expect(store.load() == d)
        store.clear()
        #expect(store.load() == nil)
    }

    /// There is one half-done habit on the phone, and it is always a new one: editing another habit never touches it.
    @Test func anEditNeverTouchesTheHalfDoneNewHabit() {
        let store = HabitDraftStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("szokas-edit-\(UUID().uuidString)"))
        var new = HabitDraft(chainKey: "reggeli"); new.step = 3; new.act = "iszom"
        store.save(new)
        var edit = HabitDraft(chainKey: "esti"); edit.editingDefId = "d1"; edit.act = "olvasok"
        store.save(edit)
        #expect(store.load() == new)
    }
}
