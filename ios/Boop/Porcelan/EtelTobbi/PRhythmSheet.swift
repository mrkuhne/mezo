import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — „Koffein-stop" / „Napi ritmus" (Átépítés 16, `mezo-r36n9.421.62`), the Porcelán face of
// `RhythmSheet`. With the Rutin on it is only the time of the last caffeine (the meals are the Rutin's); off, the
// number of meals is set here too. The same `RhythmModel`: the same read, the same payload.

struct PRhythmSheet: View {
    let food: FoodClient?
    let onSaved: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var model: RhythmModel?
    @State private var message: String?

    var body: some View {
        PCSheetPage(RutinFeature.enabled ? "Koffein-stop" : "Napi ritmus", scene: RutinFeature.enabled ? "kave" : "eletmod",
                    onClose: { dismiss() }) {
            if let m = model { content(m) } else { PFoodSettingsProblem(text: "A napirendedet most nem érem el.", detail: .unauthorized) }
        } foot: {
            if let m = model, m.loaded {
                PCSheetFoot("Mentem", busy: m.saving, disabled: !m.dirty, problem: message) { save(m) }
            }
        }
        .task {
            guard model == nil, let food else { return }
            let m = RhythmModel(food: food)
            model = m
            await m.load()
        }
    }

    private func save(_ m: RhythmModel) {
        guard m.dirty, !m.saving else { return }
        message = nil
        Task {
            let text = await m.save()
            if m.dirty { message = text } else { onSaved(text); dismiss() }
        }
    }

    @ViewBuilder private func content(_ m: RhythmModel) -> some View {
        if !m.loaded {
            if m.problem != nil, !m.loading {
                PFoodSettingsProblem(text: "A napirendedet most nem látom, ezért nem is írom át.", detail: m.problem) { Task { await m.load() } }
            } else {
                PFoodSettingsLoading(label: "A napirended betöltése folyamatban")
            }
        } else {
            if !RutinFeature.enabled {
                PCStepper(label: rhythmSummary(m.meals), value: "\(m.meals)",
                          onDown: { m.meals = max(3, m.meals - 1) }, onUp: { m.meals = min(6, m.meals + 1) })
                PCSheetNote("Ennyi ablakra osztom a napot. A ritmus vezet, nem korlátoz: bármelyik ablak utólag is logolható.")
                PCGroupHead("Koffein-stop")     // with the Rutin on this is the sheet's title
            }
            PCWell(padding: 10) {
                DatePicker("Utolsó koffein", selection: Binding(get: { date(m.cutoff) }, set: { m.cutoff = cutoffText(minutes: minutes($0)) }),
                           displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel).labelsHidden().environment(\.locale, Locale(identifier: "hu_HU"))
                    .frame(maxWidth: .infinity)
            }
            PCSheetNote("Ezután már nem javaslok koffeint, és a napi terv meg a koffein-szokás is ezt az időt nézi.")
        }
    }

    private func date(_ text: String) -> Date {
        let mins = cutoffMinutes(text) ?? 14 * 60
        return Calendar.current.date(bySettingHour: mins / 60, minute: mins % 60, second: 0, of: Date()) ?? Date()
    }

    private func minutes(_ date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}
