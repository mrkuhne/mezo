import Foundation

/// One weekly gym time of `GET/PUT /api/train/gym-schedule` (`dayOfWeek` 0 = Monday … 6 = Sunday, `time` „HH:mm").
public struct WireGymSlot: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var dayOfWeek: Int
    public var time: String
    public init(id: String, dayOfWeek: Int, time: String) { self.id = id; self.dayOfWeek = dayOfWeek; self.time = time }
}

public struct WireGymSlotInput: Encodable, Equatable, Sendable {
    public var dayOfWeek: Int
    public var time: String
    public init(dayOfWeek: Int, time: String) { self.dayOfWeek = dayOfWeek; self.time = time }
}

/// A saved own workout of `/api/train/custom-workouts` (S4 „Egyedi edzés").
public struct WireCustomWorkout: Decodable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var exercises: [WireExercise]
    public init(id: String, name: String, exercises: [WireExercise]) { self.id = id; self.name = name; self.exercises = exercises }
    enum CodingKeys: String, CodingKey { case id, name, exercises }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        exercises = (try? c.decodeIfPresent([WireExercise].self, forKey: .exercises)) ?? []
    }
}

public struct WireCustomWorkoutUpsert: Encodable, Equatable, Sendable {
    public var name: String
    public var exercises: [WireExerciseInput]
    public init(name: String, exercises: [WireExerciseInput]) { self.name = name; self.exercises = exercises }
}

public extension WireExerciseInput {
    /// A plain working-sets row for an own workout: 3 × 8–12, two reps in reserve, no warm-ups (the player adds none).
    static func own(name: String, muscle: String, type: String?, catalogId: String?) -> WireExerciseInput {
        WireExerciseInput(name: name, muscle: muscle, warmupSets: 0, workingSets: 3, repMin: 8, repMax: 12, targetRIR: 2,
                          anchorWeightKg: nil, type: type ?? "COMPOUND", warning: nil, catalogId: catalogId,
                          countsTowardVolume: true, trainingStyle: nil, restSec: nil, overrides: nil, technique: nil,
                          techniqueSource: nil, challenge: nil)
    }
}

public extension WireExercise {
    /// Back to an input row, keeping its numbers (editing an own workout).
    var asInput: WireExerciseInput {
        WireExerciseInput(name: name, muscle: muscle, warmupSets: warmupSets ?? 0, workingSets: workingSets,
                          repMin: repMin ?? 8, repMax: repMax ?? 12, targetRIR: targetRIR ?? 2,
                          anchorWeightKg: anchorWeightKg, type: type ?? "COMPOUND", warning: warning, catalogId: catalogId,
                          countsTowardVolume: countsTowardVolume ?? true, trainingStyle: trainingStyle, restSec: restSec,
                          overrides: overrides, technique: technique, techniqueSource: techniqueSource,
                          challenge: challenge)
    }
}

/// One muscle's fatigue right now of `GET /api/train/sport/recovery` (0…1; the two parts add up to it).
public struct WireMuscleRecovery: Decodable, Equatable, Sendable {
    public var muscle: String
    public var fatigue: Double
    public var gymPart: Double
    public var sportPart: Double
    public init(muscle: String, fatigue: Double, gymPart: Double, sportPart: Double) {
        self.muscle = muscle; self.fatigue = fatigue; self.gymPart = gymPart; self.sportPart = sportPart
    }
    enum CodingKeys: String, CodingKey { case muscle, fatigue, gymPart, sportPart }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        muscle = try c.decode(String.self, forKey: .muscle)
        fatigue = (try? c.decodeIfPresent(Double.self, forKey: .fatigue)) ?? 0
        gymPart = (try? c.decodeIfPresent(Double.self, forKey: .gymPart)) ?? 0
        sportPart = (try? c.decodeIfPresent(Double.self, forKey: .sportPart)) ?? 0
    }
}

public struct WireSportRecovery: Decodable, Equatable, Sendable {
    public var muscles: [WireMuscleRecovery]
    public init(muscles: [WireMuscleRecovery]) { self.muscles = muscles }
    enum CodingKeys: String, CodingKey { case muscles }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        muscles = (try? c.decodeIfPresent([WireMuscleRecovery].self, forKey: .muscles)) ?? []
    }
}

/// The Heti terv page's gym times and the Egyedi edzés page's own workouts (`mezo-r36n9.288.6`), on the same lenient
/// client as the block builder. Paths and operation ids are the contract's (`api/feature/train/train.yml`).
public extension PlanClient {
    /// The Edzés tab's „Izmok terhelése": fatigue per muscle right now (step 4).
    func sportRecovery() async throws(PlanFetchError) -> WireSportRecovery {
        try await raw.get("/api/train/sport/recovery", operationID: "getSportRecovery")
    }

    func gymSchedule() async throws(PlanFetchError) -> [WireGymSlot] {
        try await raw.get("/api/train/gym-schedule", operationID: "getGymSchedule")
    }

    /// Full replace of the weekly gym times.
    func putGymSchedule(_ slots: [WireGymSlotInput]) async throws(PlanFetchError) -> [WireGymSlot] {
        try await raw.send(.put, "/api/train/gym-schedule", operationID: "putGymSchedule", body: slots)
    }

    func customWorkouts() async throws(PlanFetchError) -> [WireCustomWorkout] {
        try await raw.get("/api/train/custom-workouts", operationID: "listCustomWorkouts")
    }

    func createCustomWorkout(_ body: WireCustomWorkoutUpsert) async throws(PlanFetchError) -> WireCustomWorkout {
        try await raw.send(.post, "/api/train/custom-workouts", operationID: "createCustomWorkout", body: body)
    }

    func updateCustomWorkout(id: String, _ body: WireCustomWorkoutUpsert) async throws(PlanFetchError) -> WireCustomWorkout {
        try await raw.send(.put, "/api/train/custom-workouts/\(id)", operationID: "updateCustomWorkout", body: body)
    }

    func deleteCustomWorkout(id: String) async throws(PlanFetchError) {
        let answer = try await raw.sendStatus(.delete, "/api/train/custom-workouts/\(id)",
                                              operationID: "deleteCustomWorkout", body: nil)
        guard (200..<300).contains(answer.status) else {
            throw answer.status == 401 ? .unauthorized : .server
        }
    }
}
