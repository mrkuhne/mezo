import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Edzés store learns a saved technique video (mezo-r36n9.234, spec 2026-11-30 §5.5): today's plan copy and the
/// running workout get it, a closing workout does not, and nothing about the workout itself changes. All invented.
@MainActor
struct EdzesStoreVideoTests {
    let transport = ScriptedTransport()
    let sessionId = "a1a2a3a4-0001-4a2b-9c3d-111122223333"
    let pressId = "a1a2a3a4-0002-4a2b-9c3d-111122223333"
    let catPress = UUID(uuidString: "b1b2b3b4-0001-4a2b-9c3d-111122223333")!
    let catOther = UUID(uuidString: "b1b2b3b4-0009-4a2b-9c3d-111122223333")!
    let link = "https://www.youtube.com/watch?v=AbCdEfGhIj1"

    final class Gate: @unchecked Sendable {
        private let lock = NSLock()
        private var waiting: [CheckedContinuation<Void, Never>] = []
        private var opened = false
        func wait() async {
            await withCheckedContinuation { c in
                let now = lock.withLock { if opened { return true }; waiting.append(c); return false }
                if now { c.resume() }
            }
        }
        func open() { let w = lock.withLock { opened = true; defer { waiting = [] }; return waiting }; w.forEach { $0.resume() } }
    }

    func directory() -> URL {
        let url = URL.temporaryDirectory.appendingPathComponent("edzes-video-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    var todayJSON: String {
        #"""
        {"templateSessionId":"\#(sessionId)","title":"Push","exercises":[{"id":"\#(pressId)","name":"Fekvenyomás",
          "muscle":"chest","warmupSets":0,"workingSets":2,"repMin":6,"repMax":10,"targetRIR":2,"type":"compound",
          "catalogId":"\#(catPress.uuidString.lowercased())",
          "prescribedSets":[{"kind":"working","targetWeightKg":80,"targetReps":8,"targetRIR":2},
                            {"kind":"working","targetWeightKg":80,"targetReps":8,"targetRIR":2}]}],"weekDoneDates":[]}
        """#
    }

    nonisolated static func echo(_ id: UUID, _ url: String?) -> TechniqueVideoItem {
        TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true)
    }

    func store(_ folder: URL, save: TechniqueVideoModel.Save? = { id, url in Self.echo(id, url) }) -> EdzesStore {
        EdzesStore(client: TrainClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport)),
                   cache: nil, folder: folder, saveVideo: save)
    }

    func training(_ folder: URL, save: TechniqueVideoModel.Save? = { id, url in Self.echo(id, url) }) async throws -> EdzesStore {
        transport.on("getTodayWorkout", 200, todayJSON)
        let s = store(folder, save: save)
        await s.load()
        _ = s.startWorkout(date: dayKey(Date()))
        var running = try #require(s.session)
        running.log(kg: 80, reps: 8, rir: 2)
        s.update(running)
        return s
    }

    func dayKey(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .autoupdatingCurrent
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func sessionBytes(_ folder: URL) -> Data? { try? Data(contentsOf: folder.appendingPathComponent("workout.json")) }

    @Test func savedVideoIsInTheSavedWorkout() async throws {
        let folder = directory()
        let s = try await training(folder)
        let before = try #require(s.session)
        #expect(await s.videos.set(link, for: catPress) == .saved)
        #expect(s.session?.exercises[UUID(uuidString: pressId)!]?.videoURL == link)
        var a = try #require(s.session); a.setVideo(nil, catalogId: catPress)
        #expect(a == before, "nothing but the video changed")
        let again = store(folder)                                   // a kill and a relaunch
        #expect(again.session?.exercises[UUID(uuidString: pressId)!]?.videoURL == link)
    }

    @Test func saveUpdatesTodaysPlanCopy() async throws {
        transport.on("getTodayWorkout", 200, todayJSON)
        let s = store(directory())
        await s.load()
        #expect(await s.videos.set(link, for: catPress) == .saved)
        #expect(s.today?.value.exercises.first?.videoURL == link)
        #expect(s.session == nil)
    }

    @Test func lateSaveDoesNotTouchAClosingWorkout() async throws {
        let folder = directory(), gate = Gate()
        let s = try await training(folder, save: { id, url in await gate.wait(); return Self.echo(id, url) })
        let save = Task { await s.videos.set(link, for: catPress) }
        for _ in 0..<2000 where !s.videos.saving.contains(catPress) { await Task.yield() }
        s.beginClosing()                                           // started before, lands after
        let frozen = try #require(s.session)
        let bytes = sessionBytes(folder)
        gate.open()
        #expect(await save.value == .saved)
        #expect(s.session == frozen)
        #expect(sessionBytes(folder) == bytes)
        #expect(s.videos.shown(catalogId: catPress, copy: nil) == .link(link))
    }

    @Test func saveForAnotherExerciseDoesNotTouchThisWorkout() async throws {
        let folder = directory()
        let s = try await training(folder)
        let before = s.session
        let bytes = sessionBytes(folder)
        #expect(await s.videos.set(link, for: catOther) == .saved)
        #expect(s.session == before)
        #expect(sessionBytes(folder) == bytes)
    }

    @Test func oldFinishedWorkoutStillLoads() throws {
        let folder = directory()
        let today = try JSONDecoder().decode(TodayWorkout.self, from: Data(#"{"exercises":[],"weekDoneDates":[]}"#.utf8))
        var plan = today
        plan.exercises = [PlannedExercise(id: UUID(), name: "Fekvenyomás", muscle: "chest", type: .compound,
                                          sets: [PrescribedSet(kind: .working, targetReps: 8)], warmupCount: 0,
                                          workingCount: 1, repMin: 6, repMax: 10, targetRIR: 2, catalogId: catPress)]
        plan.exercises[0].videoURL = link
        let finished = EdzesStore.FinishedWorkout(session: WorkoutSession(plan), finishedAt: Date())
        func strip(_ v: Any) -> Any {
            if let d = v as? [String: Any] { return d.filter { $0.key != "videoURL" }.mapValues(strip) }
            if let a = v as? [Any] { return a.map(strip) }
            return v
        }
        let encoded = try JSONEncoder().encode(finished)
        let old = try JSONSerialization.data(withJSONObject: strip(try JSONSerialization.jsonObject(with: encoded)))
        #expect(!String(decoding: old, as: UTF8.self).contains("videoURL"))
        try old.write(to: folder.appendingPathComponent("workout-finished.json"))
        let s = store(folder)
        #expect(s.finished?.session.exercises.values.first?.name == "Fekvenyomás")
        #expect(s.finished?.session.exercises.values.first?.videoURL == nil)
    }

    @Test func catalogLoadsAfterAFirstFailure() async {
        transport.on("getExerciseCatalog", 500)
        let s = store(directory())
        await s.loadCatalog()
        #expect(s.catalog.isEmpty)
        #expect(s.videos.phase == .failed)
        transport.on("getExerciseCatalog", 200, #"[{"id":"\#(catPress.uuidString.lowercased())","allowedTechniques":[],"slug":"fekvenyomas","name":"Fekvenyomás","muscle":"chest-mid","type":"compound","stim":0.8,"fatigue":0.5,"editable":false,"mediaEditable":true,"authoredByMe":false,"videoUrl":"\#(link)"}]"#)
        await s.loadCatalog()
        #expect(s.catalog.count == 1)
        #expect(s.videos.shown(catalogId: catPress, copy: nil) == .link(link))
        #expect(s.videos.canEdit(catPress))
    }

    @Test func aPlanReadStartedBeforeASaveDoesNotBringTheOldVideoBack() async throws {
        let folder = directory()
        let s = try await training(folder)
        #expect(await s.videos.set(link, for: catPress) == .saved)
        transport.on("getTodayWorkout", 200, todayJSON)                 // the older plan: no video
        await s.load(force: true)
        #expect(s.session?.exercises[UUID(uuidString: pressId)!]?.videoURL == link)
        let again = store(folder)
        #expect(again.session?.exercises[UUID(uuidString: pressId)!]?.videoURL == link)
    }
}
