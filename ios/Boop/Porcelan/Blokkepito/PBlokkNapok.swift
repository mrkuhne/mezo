import SwiftUI
import BoopCore
import BoopDesign

// Napok (rebuild row 21): the week as seven keys, the picked day in one card, then its exercises as cards he works on
// with one hand: drag, the sets' minus and plus, the reps and reserve, the technique, and the menu.

struct PBlokkNapok: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    @Binding var day: Int
    /// The Egyedi edzés: one day, no week.
    let single: Bool
    var figure = true
    let pick: (TechniquePick) -> Void
    @State private var renaming = false
    @State private var newName = ""
    @State private var renameNote: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var days: [DraftDay] { model.draft?.days ?? [] }
    private var index: Int { min(day, max(0, days.count - 1)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !single {
                PBlokkDayStrip(days: days, minutes: { model.day($0)?.minutesEstimate ?? 0 }, running: model.lockedDayIndex, selected: $day)
            }
            if let d = days[safe: index] {
                if !single { title(d) }
                PBlokkDayCard(model: model, day: d, index: index, single: single, figure: figure)
                PBlokkRows(model: model, ui: ui, index: index, pick: pick)
            }
        }
        .alert("A nap neve", isPresented: $renaming) {
            TextField("például Felső A", text: $newName)
            Button("Mentés") { rename() }
            Button("Mégsem", role: .cancel) { renameNote = nil }
        } message: { Text(renameNote ?? "Így látod a hét sávjában és az edzés indításakor.") }
    }

    @ViewBuilder private func title(_ d: DraftDay) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(d.name).font(PCFont.label).foregroundStyle(PBlokk.hue.text)
            if d.exercises.isEmpty {
                Text("Pihenőnap").font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink).frame(minHeight: 44)
                    .accessibilityAddTraits(.isHeader)
            } else {
                Button { newName = d.title; renameNote = nil; renaming = true } label: {
                    HStack(spacing: 10) {
                        Text(d.title).font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "pencil").font(.subheadline.weight(.semibold)).foregroundStyle(PC.ink3)
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("\(d.title), átnevezés")
            }
        }
    }

    private func rename() {
        guard var d = model.draft else { return }
        if d.renameDay(index, to: newName) { model.draft = d; renameNote = nil } else {
            // Refused: the name asks again, with the reason.
            renameNote = "A nap neve 1 és 40 karakter között legyen."
            Task { try? await Task.sleep(for: .milliseconds(400)); renaming = true }
        }
    }
}

/// The seven days as keys on one tray: the minutes as a bar, today's dot, the picked one raised.
struct PBlokkDayStrip: View {
    let days: [DraftDay]
    let minutes: (Int) -> Int
    let running: Int?
    @Binding var selected: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var today: Int { (Calendar.current.component(.weekday, from: .now) + 5) % 7 }

    var body: some View {
        let top = CGFloat(max(60, days.indices.map(minutes).max() ?? 60))
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(days.enumerated()), id: \.element.id) { i, d in
                let on = i == selected
                let m = d.exercises.isEmpty ? 0 : minutes(i)
                let warned = !EditorRules.warnings(d).isEmpty
                Button { withAnimation(reduceMotion ? nil : .snappy) { selected = i } } label: {
                    VStack(spacing: 6) {
                        ZStack(alignment: .bottom) {
                            PCPressed(radius: 6)
                            if m > 0 {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(PBlokk.hue.strong.opacity(on ? 1 : 0.5)).frame(height: max(8, 40 * CGFloat(m) / top))
                            }
                        }
                        .frame(width: 18, height: 40)
                        Text(d.weekdayIndex.map { planWeekdayShort[$0] } ?? String(d.name.prefix(3)))
                            .font(.system(.footnote, design: .rounded).weight(.semibold))
                            .foregroundStyle(on ? PBlokk.hue.text : PC.ink2).lineLimit(1).minimumScaleFactor(0.6)
                        Circle().fill(warned ? PC.worse : (d.weekdayIndex == today ? PC.action : .clear)).frame(width: 5, height: 5)
                    }
                    .padding(.top, 10).padding(.bottom, 6)
                    .frame(maxWidth: .infinity)
                    .background { if on { PCRaised(radius: 18) } }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress(tick: false))
                .accessibilityLabel("\(d.name)\(d.weekdayIndex == today ? ", ma" : ""), \(running == i ? "most fut" : (d.exercises.isEmpty ? "pihenőnap" : "\(d.title), kb. \(m) perc"))\(warned ? ", figyelmeztetéssel" : "")")
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(5)
        .background { PCPressed(radius: 23) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/// The day in one card: how long, how much, and where the sets go.
struct PBlokkDayCard: View {
    let model: BlockBuilderModel
    let day: DraftDay
    let index: Int
    let single: Bool
    var figure = true

    var body: some View {
        let locked = model.lockedDayIndex == index
        VStack(alignment: .leading, spacing: PC.gap) {
            if day.exercises.isEmpty {
                PCWell(padding: 18) {
                    Text(single ? "Adj hozzá gyakorlatokat. A sorozatot, az ismétlést és a technikát gyakorlatonként állítod."
                                : "Ha gyakorlatot teszel rá, edzésnap lesz belőle.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else { card }
            if locked {
                PCWell {
                    HStack(alignment: .top, spacing: 12) {
                        PCGlyphSeat("timer", hue: PBlokk.hue, size: 34)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Ezen a napon most fut az edzésed").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            Text("A sorrendet, a sorozatokat és a technikát most is átírhatod, a futó edzés követi. Hozzáadni, cserélni és törölni utána lehet.")
                                .font(PCFont.footnote).foregroundStyle(PC.ink2)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if model.draft?.techniquesEnabled == false, day.exercises.contains(where: { $0.stable && $0.judged }) {
                PCSheetNote("A technikák ki vannak kapcsolva. A Mezociklus résznél bekapcsolhatod.")
            }
        }
    }

    private var card: some View {
        let sets = EditorRules.daySets(day)
        let heavy = EditorRules.dayTooHeavy(day)
        let minutes = model.day(index)?.minutesEstimate ?? 0
        let techniques = model.draft?.techniqueCount(index) ?? 0
        let split = PBlokkText.split(day)
        let cap = EditorRules.maxSetsPerMuscleSession
        let scene = TrainScene.workout(day.exercises.map { .init(muscle: $0.muscle, sets: $0.sets) }, name: day.title)
        return PCSceneCard(hue: PBlokk.hue, scene: scene, object: "pc-obj-kettlebell", fallback: "dumbbell.fill", height: figure ? 138 : 0, share: 0.4, figureShown: figure) {
            VStack(alignment: .leading, spacing: 5) {
                (Text("\(minutes)").font(PCFont.number(40, .semibold, relativeTo: .largeTitle)) + Text(" perc").font(PCFont.body).foregroundStyle(PC.ink2))
                    .foregroundStyle(PC.ink).contentTransition(.numericText())
                Text("\(day.exercises.count) gyakorlat").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text("\(sets) sorozat\(techniques > 0 ? ", \(techniques) technikával" : "")").font(PCFont.body)
                    .foregroundStyle(heavy ? PC.worseText : PC.ink2).fixedSize(horizontal: false, vertical: true)
                if !single, model.day(index)?.sportSameDay == true {
                    Text("Aznap sport is van").font(PCFont.footnote).foregroundStyle(PC.ink2)
                }
            }
            .accessibilityElement(children: .combine)
        } foot: {
            VStack(alignment: .leading, spacing: 10) {
                NKFlowRow(spacing: 16, rowSpacing: 6) {
                    ForEach(split, id: \.muscle) { s in
                        let over = s.sets > cap
                        (Text(SubMuscles.groupName(s.muscle)).font(PCFont.footnote).foregroundStyle(PC.ink2)
                         + Text("  \(s.sets)").font(PCFont.number(16, .semibold, relativeTo: .footnote)).foregroundStyle(over ? PC.worseText : PC.ink))
                            .accessibilityLabel("\(SubMuscles.groupName(s.muscle)): \(s.sets) sorozat\(over ? ", túl sok egy edzésre" : "")")
                    }
                }
                if split.contains(where: { $0.sets > cap }) {
                    PBlokkWarning("Egy edzésen izmonként \(cap) sorozat fölött a többlet már nem hasznos; tedd át egy másik napra.")
                }
                if heavy { PBlokkWarning("\(EditorRules.maxSetsPerDay) sorozat fölött túl sok egy napra.") }
            }
        }
    }
}

/// The day's exercises, the add key under them.
struct PBlokkRows: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    let index: Int
    let pick: (TechniquePick) -> Void
    @State private var heights: [String: CGFloat] = [:]
    @State private var dragBase: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let gap: CGFloat = 12

    var body: some View {
        if let draft = model.draft, let day = draft.days[safe: index] {
            let locked = model.lockedDayIndex == index
            // Cap warnings address the evaluated line-up: hidden until the fresh evaluation after a move lands.
            let capped = model.indicesFresh ? Set((model.day(index)?.exerciseCapWarnings ?? []).map(\.exerciseIndex)) : []
            let warned = Dictionary(grouping: EditorRules.warnings(day).compactMap { w in w.exerciseId.map { ($0, w) } }, by: \.0)
            VStack(spacing: Self.gap) {
                ForEach(Array(day.exercises.enumerated()), id: \.element.id) { e, exercise in
                    let lifted = ui.dragging == exercise.id
                    PBlokkExerciseCard(exercise: exercise, techniques: draft.techniquesEnabled, capped: capped.contains(e),
                                       warnings: (warned[exercise.id] ?? []).map(\.1), locked: locked, lifted: lifted,
                                       step: { model.draft?.step(day: index, exercise: e, by: $0) },
                                       settings: { ui.sheet = .settings(exercise.id) },
                                       swap: { ui.sheet = .swap(exercise.id) },
                                       remove: { remove(exercise) },
                                       technique: { pick(TechniquePick(day: index, exercise: e)) },
                                       move: { moveBy(exercise, $0) }, drag: drag(exercise))
                        .scaleEffect(lifted && !reduceMotion ? 1.02 : 1)
                        .offset(y: lifted ? ui.dragOffset : 0)
                        .zIndex(lifted ? 2 : 0)
                        .transaction { if lifted { $0.animation = nil } }
                        .onGeometryChange(for: CGFloat.self) { $0.size.height + Self.gap } action: { heights[exercise.id] = $0 }
                }
                if !locked { add }
            }
        }
    }

    private var add: some View {
        Button { ui.sheet = .add(index) } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus").font(.headline.weight(.semibold)).foregroundStyle(PC.actionText).frame(width: 44, height: 44)
                    .background { PCRaised(radius: 22) }
                Text("Gyakorlat hozzáadása").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Spacer(minLength: 0)
            }
            .padding(12)
            .background { PCPressed(radius: 34) }
            .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
    }

    private func remove(_ exercise: DraftExercise) {
        withAnimation(reduceMotion ? nil : .snappy) {
            guard let at = model.draft?.locate(exercise.id), let row = model.draft?.remove(day: at.day, at: at.index) else { return }
            ui.deleted = (row, at.day, at.index)
        }
    }

    /// One place up or down (VoiceOver and the menu), with `onMove` meaning.
    private func moveBy(_ exercise: DraftExercise, _ delta: Int) {
        guard let rows = model.draft?.days[safe: index]?.exercises, let i = rows.firstIndex(where: { $0.id == exercise.id }),
              rows.indices.contains(i + delta) else { return }
        withAnimation(reduceMotion ? nil : .snappy) { model.draft?.move(day: index, from: [i], to: delta < 0 ? i - 1 : i + 2) }
        ui.structuralEdit(day: index)
    }

    private func drag(_ exercise: DraftExercise) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { g in
                if ui.dragging != exercise.id { ui.dragging = exercise.id; dragBase = 0 }
                var offset = g.translation.height - dragBase
                guard let rows = model.draft?.days[safe: index]?.exercises, let i = rows.firstIndex(where: { $0.id == exercise.id }) else { return }
                let animation: Animation? = reduceMotion ? nil : .snappy(duration: 0.22)
                if offset > 0, i + 1 < rows.count, let h = heights[rows[i + 1].id], offset > h / 2 {
                    dragBase += h; offset -= h
                    withAnimation(animation) { model.draft?.move(day: index, from: [i], to: i + 2) }
                    ui.structuralEdit(day: index)
                } else if offset < 0, i > 0, let h = heights[rows[i - 1].id], -offset > h / 2 {
                    dragBase -= h; offset += h
                    withAnimation(animation) { model.draft?.move(day: index, from: [i], to: i - 1) }
                    ui.structuralEdit(day: index)
                }
                ui.dragOffset = offset
            }
            .onEnded { _ in
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { ui.dragging = nil; ui.dragOffset = 0 }
                dragBase = 0
            }
    }
}

/// One exercise: its name (tap = settings), the sets with minus and plus, reps and reserve, the technique, the menu.
struct PBlokkExerciseCard<Drag: Gesture>: View {
    let exercise: DraftExercise
    let techniques: Bool
    let capped: Bool
    let warnings: [DayWarning]
    let locked: Bool
    let lifted: Bool
    let step: (Int) -> Void
    let settings: () -> Void
    let swap: () -> Void
    let remove: () -> Void
    let technique: () -> Void
    let move: (Int) -> Void
    let drag: Drag
    @Environment(\.dynamicTypeSize) private var typeSize

    private var jump: Bool { !(exercise.counts && exercise.type != "plyo") }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 4) {
                handle
                Button(action: settings) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(exercise.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(jump ? "Ugrás, nem számít a sorozatokba" : SubMuscles.name(exercise.muscleKey))
                            .font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityHint("Beállítások")
                menu
            }
            let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            row { sets; values }
            ForEach(Array(warnings.enumerated()), id: \.offset) { _, w in PBlokkWarning(w.text) }
            if capped, !warnings.contains(where: { $0.kind == .sets }) {
                PBlokkWarning("Egy gyakorlatra legfeljebb \(EditorRules.maxSetsPerExercise) sorozat hasznos.")
            }
            if exercise.judged, techniques { chip }
        }
        .padding(.leading, 6).padding(.trailing, 14).padding(.vertical, 12)
        .background { PCRaised(radius: 24, floating: lifted) }
    }

    private var handle: some View {
        VStack(spacing: 4) { ForEach(0..<3, id: \.self) { _ in Capsule().fill(PC.ink3).frame(width: 17, height: 2.5) } }
            .frame(width: 40, height: 48)
            .contentShape(Rectangle())
            .highPriorityGesture(drag)
            .accessibilityElement()
            .accessibilityLabel("\(exercise.name) áthelyezése")
            .accessibilityHint("Húzd fel vagy le a sorrendhez")
            .accessibilityActions {
                Button("Feljebb") { move(-1) }
                Button("Lejjebb") { move(1) }
            }
    }

    private var menu: some View {
        Menu {
            // Swap and delete wait while the day's workout runs (the server refuses them); settings do not.
            if !locked { Button("Csere", systemImage: "arrow.triangle.2.circlepath", action: swap) }
            Button("Beállítások", systemImage: "slider.horizontal.3", action: settings)
            if !locked { Button("Törlés", systemImage: "trash", role: .destructive, action: remove) }
        } label: { PBlokkDots(raised: false) }
        .accessibilityLabel("További lehetőségek: \(exercise.name)")
    }

    private var sets: some View {
        let warn = capped || warnings.contains { $0.kind == .sets }
        return HStack(spacing: 0) {
            PCRoundButton("minus", label: "Kevesebb sorozat") { step(-1) }
            VStack(spacing: 0) {
                Text("\(exercise.sets)").font(PCFont.number(22, .semibold, relativeTo: .title3)).foregroundStyle(warn ? PC.worseText : PC.ink)
                    .contentTransition(.numericText())
                word("sorozat", own: exercise.overrides.contains("workingSets"))
            }
            .frame(maxWidth: .infinity)
            PCRoundButton("plus", label: "Több sorozat") { step(1) }
        }
        .padding(4)
        .background { PCPressed(radius: 27) }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.impact(weight: .light), trigger: exercise.sets)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(exercise.name), sorozat\(exercise.overrides.contains("workingSets") ? ", te állítottad" : "")")
        .accessibilityValue("\(exercise.sets)")
        .accessibilityAdjustableAction { d in if d == .increment { step(1) } else if d == .decrement { step(-1) } }
    }

    private var values: some View {
        let r = PBlokkText.reserve(exercise.targetRIR)
        return Button(action: settings) {
            HStack(spacing: 4) {
                value("\(exercise.repMin)–\(exercise.repMax)", "ismétlés", own: exercise.overrides.contains("repRange"),
                      warn: warnings.contains { $0.kind == .reps })
                value(r.value, r.word, own: exercise.overrides.contains("targetRir"), warn: exercise.targetRIR == 0)
            }
            .frame(maxWidth: .infinity, minHeight: 52).contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel("\(exercise.repMin)–\(exercise.repMax) ismétlés, \(exercise.targetRIR == 0 ? "bukásig" : "\(exercise.targetRIR) tartalék")")
        .accessibilityHint("Koppints az átállításhoz")
    }

    private func value(_ v: String, _ w: String, own: Bool, warn: Bool) -> some View {
        VStack(spacing: 0) {
            Text(v).font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(warn ? PC.worseText : PC.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            word(w, own: own)
        }
        .frame(maxWidth: .infinity)
    }

    /// The unit under a number; the dot marks a value he set himself.
    private func word(_ t: String, own: Bool) -> some View {
        HStack(spacing: 4) {
            if own { Circle().fill(PC.action).frame(width: 5, height: 5) }
            Text(t).font(.system(.caption, design: .rounded)).foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    private var chip: some View {
        let set = exercise.technique != .none || exercise.challenge
        let lock = exercise.techniqueLockLabel != nil
        return Button(action: technique) {
            HStack(spacing: 7) {
                PCSymbol(lock ? "lock.fill" : exercise.technique == .none ? (exercise.challenge ? "flag.fill" : "plus") : PBlokkText.symbol(exercise.technique), size: 18)
                Text(PBlokkText.technique(exercise)).font(.system(.footnote, design: .rounded).weight(.semibold)).multilineTextAlignment(.leading)
                if exercise.pickedByBoop { Text("Atlas ajánlja").font(.system(.caption, design: .rounded)).foregroundStyle(PC.actionText) }
                Spacer(minLength: 0)
                if set || lock { Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(PC.ink3) }
            }
            .foregroundStyle(set ? PBlokk.hue.text : PC.ink2)
            .padding(.leading, 12).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityHint("Koppints a részletekhez")
    }
}
