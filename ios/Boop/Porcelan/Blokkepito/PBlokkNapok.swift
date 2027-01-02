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
    /// The picked day in the week on screen: switching the week keeps the weekday.
    private var index: Int {
        let i = min(day, max(0, days.count - 1))
        guard let week = model.shownWeek, days[safe: i]?.week != week else { return i }
        return model.draft?.twin(of: i) ?? model.shownDays.first ?? i
    }
    @State private var sheet: PBlokkDaySheet?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !single {
                PBlokkDayStrip(days: days, shown: model.shownDays, minutes: { model.day($0)?.minutesEstimate ?? 0 }, running: model.lockedDayIndex,
                               current: model.currentLetter,
                               week: model.shownWeek.map { w in Binding(get: { w }, set: { model.shownWeek = $0 }) },
                               selected: Binding(get: { index }, set: { day = $0 }))
            }
            if let d = days[safe: index] {
                if !single { title(d) }
                if model.shownWeek != nil, d.exercises.isEmpty, d.workoutKey == nil { put } else {
                    PBlokkDayCard(model: model, day: d, index: index, single: single, figure: figure)
                    PBlokkRows(model: model, ui: ui, index: index, pick: pick)
                }
            }
        }
        .alert("A nap neve", isPresented: $renaming) {
            TextField("például Felső A", text: $newName)
            PCSystemButton("Mentés") { rename() }
            PCSystemButton("Mégsem", role: .cancel) { renameNote = nil }
        } message: { Text(renameNote ?? "Így látod a hét sávjában és az edzés indításakor.") }
        .sheet(item: $sheet) { s in
            Group {
                switch s {
                case .put(let i): PBlokkPutSheet(model: model, index: i) { sheet = nil }
                case .linked(let i): PBlokkLinkedSheet(model: model, index: i) { sheet = nil }
                }
            }
            .edzesSheetStyle(s.id.hasPrefix("p") ? [.large] : [.medium, .large])
        }
        #if DEBUG
        .task {
            switch UserDefaults.standard.string(forKey: "previewBlokkLap") {
            case "masik": sheet = .put(index)
            case "napok": sheet = .linked(index)
            default: break
            }
        }
        #endif
    }

    /// A rest day of an A–B block: one way in, an existing workout or a new one.
    private var put: some View {
        Button { sheet = .put(index) } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus").font(.headline.weight(.semibold)).dynamicTypeSize(...DynamicTypeSize.xxxLarge).foregroundStyle(PC.actionText).frame(width: 44, height: 44)
                    .background { PCRaised(radius: 22) }
                Text("Edzés erre a napra").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Spacer(minLength: 0)
            }
            .padding(12).background { PCPressed(radius: 34) }.contentShape(Capsule())
        }
        .buttonStyle(PCPress())
    }

    /// Only in an A–B block: the days this workout stands on, and another workout for this day.
    @ViewBuilder private func keys(_ d: DraftDay) -> some View {
        if model.shownWeek != nil {
            let linked = model.draft?.workout(at: index)?.days.count ?? 0
            NKFlowRow(spacing: 10, rowSpacing: 10) {
                if linked > 1 { PBlokkWordButton("\(linked) napon szerepel") { sheet = .linked(index) } }
                if index != model.lockedDayIndex, d.workoutKey != nil {
                    PBlokkWordButton("Edzés cseréje") { sheet = .put(index) }
                }
            }
            .padding(.top, 8)
        }
    }

    @ViewBuilder private func title(_ d: DraftDay) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(d.name).font(PCFont.label).foregroundStyle(PBlokk.hue.text)
            if d.exercises.isEmpty, d.workoutKey == nil {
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
            keys(d)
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
    /// The day indices on the strip: one week of an A–B block.
    let shown: [Int]
    let minutes: (Int) -> Int
    let running: Int?
    /// The week he is in and the one on the strip; nil in a one-week block.
    var current: BlockWeek?
    var week: Binding<BlockWeek>?
    @Binding var selected: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var today: Int { week != nil && week?.wrappedValue != current ? -1 : (Calendar.current.component(.weekday, from: .now) + 5) % 7 }

    var body: some View {
        VStack(spacing: 6) {
            if let week { PBlokkWeekSwitch(current: current, week: week, bare: true) }
            strip
        }
        .padding(5)
        .background { PCPressed(radius: 23) }
    }

    private var strip: some View {
        let top = CGFloat(max(60, shown.map(minutes).max() ?? 60))
        return HStack(alignment: .bottom, spacing: 3) {
            ForEach(shown.map { (i: $0, d: days[$0]) }, id: \.d.id) { i, d in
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
                .buttonStyle(PCPress())
                .accessibilityLabel("\(d.name)\(d.weekdayIndex == today ? ", ma" : ""), \(running == i ? "most fut" : (d.exercises.isEmpty ? "pihenőnap" : "\(d.title), kb. \(m) perc"))\(warned ? ", figyelmeztetéssel" : "")")
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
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
        let locked = model.isLocked(index)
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
                            Text(model.lockedDayIndex == index ? "Ezen a napon most fut az edzésed" : "Ez az edzés most fut").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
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
            let locked = model.isLocked(index)
            // Cap warnings address the evaluated line-up: hidden until the fresh evaluation after a move lands.
            let capped = model.indicesFresh ? Set((model.day(index)?.exerciseCapWarnings ?? []).map(\.exerciseIndex)) : []
            let warned = Dictionary(grouping: EditorRules.warnings(day).compactMap { w in w.exerciseId.map { ($0, w) } }, by: \.0)
            VStack(spacing: Self.gap) {
                ForEach(Array(day.exercises.enumerated()), id: \.element.id) { e, exercise in
                    let lifted = ui.dragging == exercise.id
                    PBlokkExerciseCard(exercise: exercise, techniques: draft.techniquesEnabled, capped: capped.contains(e),
                                       warnings: (warned[exercise.id] ?? []).map(\.1), locked: locked, lifted: lifted,
                                       settings: { ui.sheet = .settings(exercise.id) },
                                       swap: { ui.sheet = .swap(exercise.id) },
                                       remove: { withAnimation(reduceMotion ? nil : .snappy) { ui.remove(exercise.id, from: model) } },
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
                Image(systemName: "plus").font(.headline.weight(.semibold)).dynamicTypeSize(...DynamicTypeSize.xxxLarge).foregroundStyle(PC.actionText).frame(width: 44, height: 44)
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
                if ui.dragging != exercise.id { PCHaptics.play(.choice); ui.dragging = exercise.id; dragBase = 0 }
                var offset = g.translation.height - dragBase
                guard let rows = model.draft?.days[safe: index]?.exercises, let i = rows.firstIndex(where: { $0.id == exercise.id }) else { return }
                let animation: Animation? = reduceMotion ? nil : .snappy(duration: 0.22)
                if offset > 0, i + 1 < rows.count, let h = heights[rows[i + 1].id], offset > h / 2 {
                    dragBase += h; offset -= h
                    PCHaptics.play(.step)
                    withAnimation(animation) { model.draft?.move(day: index, from: [i], to: i + 2) }
                    ui.structuralEdit(day: index)
                } else if offset < 0, i > 0, let h = heights[rows[i - 1].id], -offset > h / 2 {
                    dragBase -= h; offset += h
                    PCHaptics.play(.step)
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
    /// False on a muscle's sheet: the order belongs to the whole day.
    var reorder = true
    let settings: () -> Void
    let swap: () -> Void
    let remove: () -> Void
    let technique: () -> Void
    let move: (Int) -> Void
    let drag: Drag

    private var jump: Bool { !(exercise.counts && exercise.type != "plyo") }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 4) {
                if reorder { handle }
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
            numbers
            ForEach(Array(warnings.enumerated()), id: \.offset) { _, w in PBlokkWarning(w.text) }
            if capped, !warnings.contains(where: { $0.kind == .sets }) {
                PBlokkWarning("Egy gyakorlatra legfeljebb \(EditorRules.maxSetsPerExercise) sorozat hasznos.")
            }
            if exercise.judged, techniques { chip }
        }
        .padding(.leading, reorder ? 6 : 14).padding(.trailing, 14).padding(.vertical, 12)
        .background { PCRaised(radius: PC.tileRadius, floating: lifted) }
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
                PCSystemButton("Feljebb") { move(-1) }
                PCSystemButton("Lejjebb") { move(1) }
            }
    }

    private var menu: some View {
        Menu {
            // Swap and delete wait while the day's workout runs (the server refuses them); settings do not.
            if !locked { PCSystemButton("Csere", systemImage: "arrow.triangle.2.circlepath", action: swap) }
            PCSystemButton("Beállítások", systemImage: "slider.horizontal.3", action: settings)
            if !locked { PCSystemButton("Törlés", systemImage: "trash", role: .destructive, action: remove) }
        } label: { PBlokkDots(raised: false) }
        .pcOpenTap()
        .accessibilityLabel("További lehetőségek: \(exercise.name)")
    }

    /// Read here, changed in the drawer: a tap anywhere on the card's text opens it.
    private var numbers: some View {
        let over = capped || warnings.contains { $0.kind == .sets }
        return Button(action: settings) {
            PBlokkNumbers(sets: exercise.sets, repMin: exercise.repMin, repMax: exercise.repMax, reserve: exercise.targetRIR,
                          own: exercise.overrides, warn: Set((over ? ["workingSets"] : []) + (warnings.contains { $0.kind == .reps } ? ["repRange"] : [])))
                .padding(.leading, reorder ? 12 : 0)
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel("\(exercise.sets) sorozat, \(exercise.repMin == exercise.repMax ? "\(exercise.repMin)" : "\(exercise.repMin)–\(exercise.repMax)") ismétlés, \(exercise.targetRIR == 0 ? "bukásig" : "\(exercise.targetRIR) tartalék")\(PBlokkText.ownValues(exercise.overrides))")
        .accessibilityHint("Koppints az átállításhoz")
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
