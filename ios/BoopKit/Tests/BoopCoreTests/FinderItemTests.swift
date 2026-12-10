import Foundation
import Testing
@testable import BoopCore

private func cat(_ name: String, _ muscle: String, id: UUID = UUID()) -> CatalogExercise {
    CatalogExercise(id: id, slug: name, name: name, muscle: muscle, type: .compound, stim: 0.5, fatigue: 0.5)
}

private func rec(_ name: String, id: UUID? = nil, sessions: Int = 3, recent: [RecordSet] = []) -> FinderRecord {
    FinderRecord(catalogId: id, name: name, sessionCount: sessions, recent: recent, best: recent.first)
}

/// The shared exercise finder's items and history (mezo-r36n9.372, spec §8.1, §8.4).
struct FinderItemTests {
    @Test func wireItemWithNonUUIDIdIsDropped() throws {
        let json = #"[{"id":"legacy-1","name":"Régi"},{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Új","muscle":"back-mid"}]"#
        let wire = try JSONDecoder().decode([WireCatalogItem].self, from: Data(json.utf8))
        #expect(wire.compactMap(FinderItem.init).map(\.name) == ["Új"])
    }

    @Test func itemGroupComesFromSubMuscles() {
        #expect(FinderItem(cat("A", "back-mid")).group == "back")
        #expect(FinderItem(cat("B", "quad")).group == "legs")
        #expect(FinderItem(cat("C", "traps")).group == "back")
        #expect(FinderItem(cat("D", "core")).group == "core")
    }

    @Test func keyFoldsNameAndMuscleWords() {
        let key = FinderItem(cat("Hátláb Emelés", "back-lower")).key
        #expect(key.contains("hatlab"))
        #expect(key.contains("hat"))
        #expect(key.contains("also"))
    }

    @Test func historyJoinsByIdFirst() {
        let id = UUID()
        let items = [FinderItem(cat("Evezés", "back-mid", id: id))]
        let byId = rec("Valami más", id: id, sessions: 7)
        let byName = rec("Evezés", sessions: 2)
        let h = FinderHistory([byName, byId], items: items)
        #expect(h.of(id)?.sessionCount == 7)
    }

    @Test func nameOnlyRecordAttachesToEveryFoldedNameMatch() {
        let a = FinderItem(cat("Fekvenyomás", "chest-mid"))
        let b = FinderItem(cat("FEKVENYOMAS", "chest-mid"))
        let h = FinderHistory([rec("fekvenyomás", sessions: 4)], items: [a, b])
        #expect(h.of(a.id)?.sessionCount == 4)
        #expect(h.of(b.id)?.sessionCount == 4)
    }

    @Test func recordWithoutMatchIsIgnored() {
        let a = FinderItem(cat("Guggolás", "quad"))
        let h = FinderHistory([rec("Ismeretlen")], items: [a])
        #expect(h.of(a.id) == nil)
    }

    @Test func setTextFormats() {
        #expect(finderSetText(RecordSet(weightKg: 80, reps: 8, date: "2026-12-03")) == "80 kg × 8")
        #expect(finderSetText(RecordSet(weightKg: 62.5, reps: 10, date: "2026-12-03")) == "62,5 kg × 10")
        #expect(finderSetText(RecordSet(weightKg: nil, reps: 9, date: "2026-12-03")) == "testsúly × 9")
    }

    @Test func wireDecodesVideoAndSecondary() throws {
        let json = #"""
        {"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Evezés","muscle":"back-mid","type":"compound",
         "videoUrl":"https://youtu.be/abc","imageStartUrl":"/m/a.jpg","imageEndUrl":"/m/b.jpg",
         "secondaryMuscles":["biceps-long"],"fatigue":0.7,"gear":["barbell"]}
        """#
        let w = try JSONDecoder().decode(WireCatalogItem.self, from: Data(json.utf8))
        let item = try #require(FinderItem(w))
        #expect(item.video == "https://youtu.be/abc")
        #expect(item.imageEnd == "/m/b.jpg")
        #expect(item.secondary == ["biceps-long"])
        #expect(item.fatigue == 0.7)
        #expect(item.type == .compound)
    }

    @Test func enrichedFillsOnlyMissingMedia() throws {
        let id = UUID()
        let json = #"{"id":"\#(id.uuidString)","name":"Evezés","muscle":"back-mid"}"#
        let plan = try #require(FinderItem(try JSONDecoder().decode(WireCatalogItem.self, from: Data(json.utf8))))
        var c = cat("Evezés", "back-mid", id: id)
        c.videoURL = "https://youtu.be/x"; c.secondaryMuscles = ["biceps-long"]
        let out = plan.enriched(with: FinderItem(c))
        #expect(out.video == "https://youtu.be/x")
        #expect(out.secondary == ["biceps-long"])
    }

    @Test func gearWordPrefersTheMainKit() {
        #expect(finderGearWord(["bench", "barbell"]) == "rúd")
        #expect(finderGearWord(["bench"]) == "pad")
        #expect(finderGearWord([]) == "saját testsúly")
        #expect(finderGearWord(nil) == nil)
    }
}
