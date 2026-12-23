import SwiftUI
import BoopCore
import BoopDesign

// The Edzés tab's live sub-pages (`mezo-r36n9.288.6`): the container that feeds the Egyedi edzés page from the
// custom-workout client. The page itself stays a pure view (`EdzesFulWeekPlan.swift`). The Heti terv page was cut in
// mezo-r36n9.368: the Rutin plans the week (training days included).

private struct EdzesVilagosKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// The Világos shell's Edzés tab: `EdzesRoom` shows its new face (S4) instead of the Napkelte area page.
    var edzesVilagos: Bool {
        get { self[EdzesVilagosKey.self] }
        set { self[EdzesVilagosKey.self] = newValue }
    }
}

/// The pages pushed from the Edzés tab. The movement page's day is state of its own: a day hop changes the page in
/// place instead of pushing another one.
enum EdzesFulLayer: Hashable { case custom, movement }

// MARK: - Egyedi edzés (pure builder)

extension EdzesFulBuild {
    /// The Egyedi edzés card of one own workout.
    static func customWorkout(_ w: WireCustomWorkout) -> EdzesFulCustomWorkout {
        let sets = w.exercises.reduce(0) { $0 + $1.workingSets }
        let detail = w.exercises.isEmpty ? "Még nincs benne gyakorlat"
            : "\(w.exercises.count) gyakorlat · \(sets) sorozat"
        return EdzesFulCustomWorkout(id: w.id, name: w.name.isEmpty ? "Saját edzés" : w.name, detail: detail,
                                     muscles: focus(w.exercises.map(\.muscle)) ?? "")
    }
}

// MARK: - Egyedi edzés (container)

struct EdzesFulCustomLayer: View {
    var onBack: () -> Void
    /// Starts the own workout through the room's existing start path (its id is the template session id).
    var onStart: (String) -> Void

    @Environment(\.planClient) private var plan
    // Not private: the new look's face (`PEgyediPage.swift`, Átépítés 17b) is an extension that reads the same state.
    @State var workouts: [WireCustomWorkout]?
    @State var problem: String?
    @State var editing: Editing?
    @State var toast: String?

    struct Editing: Identifiable { var id: String { workout?.id ?? "new" }; var workout: WireCustomWorkout? }

    var body: some View {
        Group { if PorcelanLook.on { porcelainFace } else { classicFace } }
        .task { await load() }
        .fullScreenCover(item: $editing) { e in
            if let plan {
                BlockBuilderPage(model: BlockBuilderModel(client: plan, source: .custom(id: e.workout?.id)), initialMode: .napok,
                                 custom: .init(back: { editing = nil },
                                               onSaved: { editing = nil; toast = "Elmentve"; Task { await load() } },
                                               onDeleted: { editing = nil; toast = "Törölve"; Task { await load() } }),
                                 onClose: { editing = nil })
            } else {
                Color.clear.onAppear { editing = nil; problem = "A saját edzéseidet most nem érem el." }
            }
        }
        .overlay(alignment: .bottom) { if !PorcelanLook.on { EdzesFulToast(text: $toast) } }
    }

    private var classicFace: some View {
        ZStack(alignment: .bottom) {
            EdzesFulCustomPage(workouts: (workouts ?? []).map(EdzesFulBuild.customWorkout), onBack: onBack,
                               onStart: { onStart($0.id) },
                               onEdit: { w in editing = Editing(workout: workouts?.first { $0.id == w.id }) },
                               onNew: { editing = Editing(workout: nil) })
            if workouts == nil || problem != nil {
                VStack(spacing: 10) {
                    if let problem {
                        Text(problem).font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                        Button("Újra") { Task { await load() } }.buttonStyle(.bordered).tint(VKHue.terheles.strong)
                    } else {
                        VKSkeleton("Töltöm az edzéseidet") {
                            VStack(alignment: .leading, spacing: 12) { VKBone(160); VKBone(height: 12); VKBone(height: 46) }.vkShimmer()
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background { VKGlass() }
                .padding(.horizontal, 16)
                .padding(.bottom, 240)
            }
        }
    }

    func load() async {
        guard let plan else { problem = "A saját edzéseidet most nem érem el."; return }
        do { workouts = try await plan.customWorkouts(); problem = nil }
        catch .offline { problem = workouts == nil ? "Nincs net — a saját edzéseid akkor jönnek, ha újra elérem a szervert." : nil }
        catch { problem = workouts == nil ? "A szerver most nem adta oda a saját edzéseidet." : nil }
    }
}

/// A short confirmation at the bottom of a sub-page that fades by itself.
struct EdzesFulToast: View {
    @Binding var text: String?
    var body: some View {
        if let text {
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                .padding(.horizontal, 18).padding(.vertical, 12)
                .background(Capsule().fill(VK.scrim(0.75)))
                .padding(.bottom, 40)
                .transition(.opacity)
                .task(id: text) {
                    try? await Task.sleep(for: .seconds(2.4))
                    withAnimation { self.text = nil }
                }
                .accessibilityAddTraits(.isStaticText)
        }
    }
}
