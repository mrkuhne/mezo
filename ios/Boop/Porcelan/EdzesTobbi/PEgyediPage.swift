import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — „Egyedi edzés", the list of his own workouts (Átépítés 17b, `mezo-r36n9.421.75`):
// `EdzesFulCustomLayer`'s new face. A list he acts on: every workout is one raised card that opens it (the builder,
// row 21, where he reads, renames or deletes it), with the one filled round button that starts it (through the room's
// start path, so the briefing shows it first). Making a new one is the page's pinned action. The container keeps its
// one read, its editor cover and its two toasts; this file only draws.

extension EdzesFulCustomLayer {
    var porcelainFace: some View {
        PEgyediPage(state: PTobbiText.state(workouts: workouts, problem: problem), wire: workouts ?? [], onBack: onBack,
                    onStart: { onStart($0.id) },
                    onOpen: { w in editing = Editing(workout: workouts?.first { $0.id == w.id }) },
                    onNew: { editing = Editing(workout: nil) },
                    onRetry: { Task { await load() } })
            .vkToast($toast)
    }
}

/// The page as a pure view.
struct PEgyediPage: View {
    let state: PEgyediState
    /// The same workouts as the server gave them: the cards count their exercises and sets from these.
    var wire: [WireCustomWorkout] = []
    var onBack: () -> Void = {}
    var onStart: (EdzesFulCustomWorkout) -> Void = { _ in }
    var onOpen: (EdzesFulCustomWorkout) -> Void = { _ in }
    var onNew: () -> Void = {}
    var onRetry: () -> Void = {}

    /// What a custom workout is: said in every state, as the old page's line under the title was.
    static let about = "A blokkon kívül, bármikor. A súlyokat és a rekordokat ugyanúgy megjegyzem."

    var body: some View {
        PMcPage(title: "Egyedi edzés", onBack: onBack) {
            EmptyView()
        } content: {
            switch state {
            case .loading:
                lead(title: "Saját edzéseid", line: Self.about)
                VStack(spacing: PC.gap) {
                    PCBone(height: 96, radius: PC.tileRadius).pcWide()
                    PCBone(height: 96, radius: PC.tileRadius).pcWide()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Töltöm az edzéseidet")
            case .problem(let text):
                lead(title: "Saját edzéseid", line: Self.about)
                PAloldalRetry(text: text, action: onRetry)
            case .loaded(let workouts) where workouts.isEmpty:
                lead(title: "Még nincs saját edzésed",
                     line: "Adj neki nevet, válaszd ki a gyakorlatokat, és már indíthatod is: a blokkon kívül, bármikor. "
                        + "A súlyokat és a rekordokat ugyanúgy megjegyzem.")
            case .loaded(let workouts):
                lead(title: "Saját edzéseid",
                     line: Self.about)
                LazyVStack(spacing: PC.gap) {
                    ForEach(workouts) { w in
                        PEgyediCard(workout: w, facts: wire.first { $0.id == w.id }.map(PTobbiText.workoutFacts) ?? [],
                                    open: { onOpen(w) }, start: { onStart(w) })
                    }
                }
            }
        } foot: {
            PMcFoot {
                PKozbenButton(title: "Új saját edzés", symbol: "plus", action: onNew)
                    .accessibilityHint("Megnyitja az összeállítót")
                    .frameProbe("egyedi.new")
            }
        }
    }

    /// The one rose card: the page's sentence beside the gym scene.
    private func lead(title: String, line: String?) -> some View {
        PCSceneCard(hue: .load, scene: "terem", object: "pc-obj-edzes", fallback: "dumbbell.fill", height: 164) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(PCFont.display(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if let line {
                    Text(line).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

/// One own workout: the card opens it, the filled round button starts it.
struct PEgyediCard: View {
    let workout: EdzesFulCustomWorkout
    let facts: [PTobbiFact]
    let open: () -> Void
    let start: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCTile {
            HStack(alignment: .center, spacing: 12) {
                Button(action: open) {
                    HStack(alignment: .center, spacing: 12) {
                        PCGlyphSeat("dumbbell.fill", hue: .load, size: 44)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(workout.name).font(PCFont.tile).foregroundStyle(PC.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            if facts.isEmpty {
                                Text(workout.detail).font(PCFont.body).foregroundStyle(PC.ink2)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else if typeSize.isAccessibilitySize {
                                VStack(alignment: .leading, spacing: 6) { values }
                            } else {
                                HStack(spacing: 16) { values }
                            }
                            if !workout.muscles.isEmpty {
                                Text(workout.muscles).font(PCFont.body).foregroundStyle(PC.ink2)
                                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel(([workout.name] + (facts.isEmpty ? [workout.detail] : facts.map(\.spoken))
                                     + (workout.muscles.isEmpty ? [] : [workout.muscles])).joined(separator: ", "))
                .accessibilityHint("Megnyitja megnézésre és szerkesztésre")
                PCRoundButton("play.fill", label: "\(workout.name) indítása", filled: true, size: 48, action: start)
            }
        }
        .frameProbe("egyedi.card")
    }

    @ViewBuilder private var values: some View {
        ForEach(facts) { f in
            HStack(spacing: 6) {
                PCSymbol(f.symbol, size: PTobbiText.markSize(f.symbol, 16)).frame(width: 26).accessibilityHidden(true)
                Text(f.text).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).monospacedDigit().foregroundStyle(PC.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
        }
    }
}
