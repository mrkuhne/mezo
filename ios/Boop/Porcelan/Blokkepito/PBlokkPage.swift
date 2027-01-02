import SwiftUI
import BoopCore
import BoopDesign

// The block builder in Porcelán (rebuild row 21, mezo-r36n9.421.63): Izmok · Napok · Mezociklus over the same
// `BlockBuilderModel`. `BlockBuilderPage.body` shows this one, so every caller lands here: the Edzés room, the
// mezociklus pages, the Rutin wizard's steps 9–11 and the Egyedi edzés editor.

struct PBlokkPage: View {
    let model: BlockBuilderModel
    let wizard: BlockBuilderPage.WizardChrome?
    let custom: BlockBuilderPage.CustomChrome?
    let onClose: () -> Void
    @State private var mode: BlockBuilderPage.Mode
    @State private var day = 0
    @State private var ui = DayEditUI()
    @State private var muscle: PBlokkMuscle?
    @State private var picking: TechniquePick?
    @State private var confirmLeave = false
    @State private var confirmDiscard = false
    @State private var discarding = false
    @State private var confirmDelete = false
    @State private var deleting = false
    #if DEBUG
    @State private var previewApplied = false
    #endif
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: BlockBuilderModel, mode: BlockBuilderPage.Mode, wizard: BlockBuilderPage.WizardChrome?,
         custom: BlockBuilderPage.CustomChrome?, onClose: @escaping () -> Void) {
        self.model = model; self.wizard = wizard; self.custom = custom; self.onClose = onClose
        _mode = State(initialValue: mode)
    }

    var body: some View {
        Group {
            switch model.phase {
            case .loading:
                PBlokkState(title: custom == nil ? "Betöltöm a mezociklust" : "Betöltöm az edzést",
                            text: custom == nil ? "Egy pillanat, lekérem a terved és az értékelését." : "Egy pillanat, lekérem a gyakorlatait.",
                            loading: true, onClose: onClose)
            case .noBlock:
                PBlokkState(title: "Nincs futó mezociklusod",
                            text: "Az építő a futó mezociklusodat állítja. Amint elindul egy, itt tudod igazítani.",
                            scene: "tervez", action: nil, onClose: onClose)
            case .failed(let e):
                PBlokkState(title: "Most nem tudom betölteni", text: planErrorText(e), scene: "szunet",
                            action: ("Újra", { Task { await model.load() } }), onClose: onClose)
            case .ready:
                ready
            }
        }
        .environment(\.pcSkin, .edzes)
        .vkScheme()
        // Its own save button is down there: the shell's floating bar steps aside.
        .pcOwnFoot()
    }

    // MARK: the page

    @ViewBuilder private var ready: some View {
        Group {
            if let wizard { PBlokkWizardStep(model: model, wizard: wizard) { content } foot: { wizardFoot(wizard) } } else { page }
        }
        .modifier(PBlokkSheets(model: model, ui: ui, muscle: $muscle, picking: $picking))
        .pcHaptic(.success, trigger: model.saveState == .saved) { _, now in now }
        .confirmationDialog("Eldobod az új mezociklust?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            PCSystemButton("Eldobom", role: .destructive) {
                discarding = true
                Task { await model.discard(); discarding = false }
            }
            PCSystemButton("Mégsem", role: .cancel) {}
        } message: { Text("A terv törlődik.") }
        .confirmationDialog("Törlöd az edzést?", isPresented: $confirmDelete, titleVisibility: .visible) {
            PCSystemButton("Törlöm", role: .destructive) {
                deleting = true
                Task {
                    if await model.deleteCustom() { custom?.onDeleted() }
                    deleting = false
                }
            }
            PCSystemButton("Mégsem", role: .cancel) {}
        } message: { Text("A súlyaid és a rekordjaid megmaradnak, csak ez az összeállítás tűnik el.") }
        .confirmationDialog("Elveted a változtatásokat?", isPresented: $confirmLeave, titleVisibility: .visible) {
            PCSystemButton("Elvetem", role: .destructive) { if let custom { custom.back() } else { onClose() } }
            PCSystemButton("Maradok", role: .cancel) {}
        } message: { Text("Amit itt állítottál, még nincs elmentve.") }
        .alert("Függő heti javaslat", isPresented: Bindable(ui).confirm) {
            PCSystemButton("Előbb átnézem", role: .cancel) {}
            PCSystemButton("Mentem") { save() }
        } message: {
            Text("A heti javaslatban ennél a napnál függő döntés van; a módosított gyakorlatoknál a régi szám marad. Mentsem így?")
        }
        #if DEBUG
        .task(id: model.evaluation != nil) { applyPreview() }
        #endif
    }

    private var page: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if custom != nil { customHead } else {
                        head
                        PBlokkTabs(mode: $mode.animation(reduceMotion ? nil : .smooth(duration: 0.25)))
                        if mode == .izmok, let week = model.shownWeek {
                            PBlokkWeekSwitch(current: model.currentLetter, week: Binding(get: { week }, set: { model.shownWeek = $0 }))
                        }
                    }
                    content
                }
                .padding(.horizontal, PC.margin).padding(.top, 8).padding(.bottom, 24)
                .id("top")
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .scrollDisabled(ui.dragging != nil)
            .onChange(of: mode) { proxy.scrollTo("top", anchor: .top) }
            // Back to one week: he stays on the same weekday.
            .onChange(of: model.draft?.alternates) { _, on in
                if on == false, let n = model.draft?.days.count, n > 0, day >= n { day %= n }
            }
        }
        .background { PCGround().ignoresSafeArea() }
        .safeAreaInset(edge: .bottom, spacing: 0) { foot }
        // an editor: rows he drags and numbers he sets, so its cards keep the margin, like the workout player (`PCWide`)
        .pcNarrow()
    }

    @ViewBuilder private var content: some View {
        if model.evaluation == nil { evaluationMissing } else {
            Group {
                switch mode {
                case .izmok:
                    VStack(alignment: .leading, spacing: 18) {
                        // the wizard has no tab bar over its step, so the switch stands on top of the step itself
                        if wizard != nil, let week = model.shownWeek {
                            PBlokkWeekSwitch(current: model.currentLetter, week: Binding(get: { week }, set: { model.shownWeek = $0 }))
                        }
                        PBlokkIzmok(model: model, ui: ui, budget: budget, figure: wizard == nil) { muscle = PBlokkMuscle(id: $0) }
                    }
                case .napok: PBlokkNapok(model: model, ui: ui, day: $day, single: custom != nil, figure: wizard == nil) { picking = $0 }
                case .blokk: PBlokkMezo(model: model, fixedWeeks: wizard?.weeks, weeksAfterOff: wizard?.weeksAfterOff, onWeeks: wizard?.setWeeks)
                }
            }
            // Edits made while a save is on its way would be overwritten by the re-read after it.
            .disabled(model.saveState == .saving)
        }
    }

    @ViewBuilder private var evaluationMissing: some View {
        if let e = model.evaluationError {
            PAloldalRetry(text: planErrorText(e)) { Task { await model.evaluateNow() } }
        } else {
            VStack(spacing: PC.gap) {
                PCBone(height: 170, radius: PC.tileRadius)
                HStack(spacing: PC.gap) { PCBone(height: 120, radius: PC.tileRadius); PCBone(height: 120, radius: PC.tileRadius) }
                HStack(spacing: PC.gap) { PCBone(height: 120, radius: PC.tileRadius); PCBone(height: 120, radius: PC.tileRadius) }
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("Kiszámolom a terved értékelését")
        }
    }

    /// The heti keret: only with a session-minutes target and the server's capacity.
    private var budget: PlanBudget? {
        guard custom == nil, let draft = model.draft else { return nil }
        return PlanBudget(model.evaluation?.budget, evaluation: model.evaluation, tier: { draft.tier($0) },
                          minutes: model.minutesTarget, days: model.shownDays.filter { !draft.days[$0].exercises.isEmpty }.count,
                          emphasized: draft.tiers.values.filter { $0 == .emphasize }.count,
                          path: model.shownPath, letter: model.shownWeek, turn: model.shownWeek.map { draft.turn(of: $0) } ?? .first)
    }

    // MARK: heads

    private var head: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                PCRoundButton("xmark", label: "Bezárás") { if model.hasChanges { confirmLeave = true } else { onClose() } }
                Spacer(minLength: 0)
                // On Izmok the lead card says this; the other two parts keep it in sight while he changes the sets.
                if mode != .izmok, model.evaluation != nil {
                    // The week on screen first; when that one is fine, the other week still speaks.
                    let out = model.outside.count, elsewhere = out == 0 ? model.otherWeekOutside : 0
                    PCStatusPill(model.evaluationStale ? "frissül…" : out > 0 ? "\(out) izom kilóg"
                                    : elsewhere > 0 ? "\(model.shownWeek?.other.title ?? ""): \(elsewhere) izom kilóg" : "minden a sávban",
                                 hue: out + elsewhere == 0 ? .recovery : .load)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                if model.isTemplate { Text("Sablon").font(PCFont.label).foregroundStyle(PBlokk.hue.text) }
                Text(model.draft?.title ?? "").font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            }
        }
    }

    /// The Egyedi edzés head: back, the menu with „Edzés törlése" (a saved one), the name he types, one line.
    private var customHead: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                PCRoundButton("chevron.left", label: "Vissza") { if model.hasChanges { confirmLeave = true } else { custom?.back() } }
                Spacer()
                if model.source != .custom(id: nil) {
                    Menu {
                        PCSystemButton("Edzés törlése", systemImage: "trash", role: .destructive) { confirmDelete = true }
                    } label: { PBlokkDots() }
                    .pcOpenTap()
                    .disabled(deleting)
                    .accessibilityLabel("További lehetőségek")
                }
            }
            HStack(spacing: 10) {
                TextField("Az edzés neve", text: Bindable(model).customName, axis: .vertical)
                    .font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink).tint(PC.action)
                    .lineLimit(1...3).submitLabel(.done)
                    .accessibilityLabel("Az edzés neve")
                Image(systemName: "pencil").font(.headline).foregroundStyle(PC.ink3).accessibilityHidden(true)
            }
            .padding(.horizontal, 16).frame(minHeight: 58)
            .background { PCPressed(radius: PC.wellRadius) }
            Text("A mezociklusodtól független. A súlyokat és a rekordokat ugyanúgy megjegyzem.")
                .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: feet

    private var saving: Bool { model.saveState == .saving }
    private var footEmpty: Bool {
        custom == nil && model.saveState == .idle && !model.hasChanges && !(mode == .napok && ui.canUndo(model.draft))
            && !(model.justCreated && !model.isTemplate)
    }

    private var foot: some View {
        VStack(spacing: 10) {
            saveProblem
            undo
            if custom != nil {
                saveButton("Mentés", disabled: !model.canSaveCustom) { save { custom?.onSaved() } }
                if model.discardError != nil { PBlokkWarning("Most nem sikerült törölni. Próbáld újra egy kicsit később.") }
            } else {
                if model.hasChanges || saving {
                    saveButton(model.isTemplate ? "Sablon mentése" : "Mentés", disabled: false) {
                        if model.needsReviewConfirm { ui.confirm = true } else { save() }
                    }
                } else if model.saveState == .saved {
                    Label("Elmentve", systemImage: "checkmark").font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(PC.better).frame(minHeight: 44).transition(.opacity)
                }
                // A block the new-block flow created a moment ago: he may still throw it away.
                if model.justCreated, !model.isTemplate { discard }
            }
        }
        .frame(maxWidth: .infinity)
        // At rest there is nothing to press: the page then runs to the bottom edge.
        .padding(.horizontal, PC.margin).padding(.top, footEmpty ? 0 : 14).padding(.bottom, footEmpty ? 0 : 8)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .background { if !footEmpty { PBlokkFootFade() } }
        .animation(reduceMotion ? nil : .snappy, value: model.hasChanges)
    }

    private func wizardFoot(_ w: BlockBuilderPage.WizardChrome) -> some View {
        VStack(spacing: 10) {
            saveProblem
            undo
            PCStepFoot("Tovább") { if model.hasChanges { save() }; w.next() }
        }
    }

    private func saveButton(_ title: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        PCPrimaryButton(saving ? "Mentem…" : title, action: action)
            .disabled(saving || disabled).opacity(saving || disabled ? 0.5 : 1)
            .accessibilityLabel(saving ? "Mentés folyamatban" : title)
    }

    @ViewBuilder private var saveProblem: some View {
        if case .failed(let saved, let error) = model.saveState {
            PCTile(padding: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(saved.isEmpty ? "Nem sikerült menteni" : "Csak egy része mentődött el").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    if !saved.isEmpty { Text("Elmentve: \(saved.joined(separator: ", ")).").font(PCFont.footnote).foregroundStyle(PC.ink2) }
                    Text(custom == nil ? builderErrorText(error) : "A változtatásaid itt maradtak, próbáld újra.")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2)
                    Button("Rendben") { model.resetSaveState() }.buttonStyle(PCPlain())
                        .font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText).frame(minHeight: 44)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// The last deleted exercise can come back from wherever he scrolled to: the line stands over the save button.
    @ViewBuilder private var undo: some View {
        if mode == .napok {
            PBlokkUndo(model: model, ui: ui) { i in
                // In an A–B block the row is back on every day of its workout: he stays where he is.
                if model.shownWeek == nil { day = i }
            }
        }
    }

    private var discard: some View {
        VStack(spacing: 2) {
            Button { confirmDiscard = true } label: {
                Text(discarding ? "Eldobom…" : "Mégsem, eldobom").font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(PC.worseText).padding(.horizontal, 22).frame(minHeight: 48)
                    .background { PCRaised(radius: 24, floating: true) }.contentShape(Capsule())
            }
            .buttonStyle(PCPress())
            .disabled(discarding)
            if let e = model.discardError { PBlokkWarning(builderErrorText(e)) }
        }
    }

    private func save(then done: (() -> Void)? = nil) {
        Task {
            await model.save()
            if model.saveState == .saved { ui.deleted = nil; done?() }
        }
    }

    // MARK: review states

    #if DEBUG
    /// The block builder's preview flags (boop-ios.md) open the states here.
    private func applyPreview() {
        guard !previewApplied, model.evaluation != nil, let draft = model.draft else { return }
        previewApplied = true
        let d = UserDefaults.standard
        if d.bool(forKey: "previewBlokkValtott"), !draft.alternates, !model.started { model.draft?.turnOnWeeks(); wizard?.setWeeks(model.draft?.weeks ?? 7) }
        if let n = d.string(forKey: "previewBlokkHossz").flatMap(Int.init), model.draft?.weekRange(started: model.draft?.startedWeek ?? 0).contains(n) == true {
            _ = model.draft?.setWeeks(n, lightWeek: n, started: model.draft?.startedWeek ?? 0); wizard?.setWeeks(n)
        }
        if let w = d.string(forKey: "previewBlokkHet").flatMap(BlockWeek.init(rawValue:)), model.shownWeek != nil { model.shownWeek = w }
        if let m = d.string(forKey: "previewBlokkWhy") { muscle = PBlokkMuscle(id: m) }
        if let v = d.string(forKey: "previewBlokkPicker") { picking = TechniquePick(day: 0, exercise: Int(v) ?? 1) }
        guard let state = d.string(forKey: "previewBlokkEdit") else {
            if d.object(forKey: "previewBlokkDay") != nil { day = max(0, min(draft.days.count - 1, d.integer(forKey: "previewBlokkDay"))) }
            return
        }
        let fallback = switch state {
        case "empty": draft.days.firstIndex { $0.exercises.isEmpty } ?? 0
        case "locked": draft.days.firstIndex { $0.weekday.hasPrefix("Pén") } ?? 0
        default: 0
        }
        let at = d.object(forKey: "previewBlokkDay") != nil ? max(0, min(draft.days.count - 1, d.integer(forKey: "previewBlokkDay"))) : fallback
        day = at
        let rows = draft.days[safe: at]?.exercises ?? []
        switch state {
        case "undo": if let row = model.draft?.remove(day: at, at: 2) { ui.deleted = (row, at, 2) }
        case "locked": model.lockedDay = .init(dayId: draft.days[safe: at]?.id, weekday: nil)
        case "confirm": if rows.count > 1 { model.draft?.move(day: at, from: [0], to: 2) }
        default: break
        }
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            switch state {
            case "settings", "reps", "reserve": if let id = rows.first?.id { ui.sheet = .settings(id) }
            case "add": ui.sheet = .add(at, muscles: ["back-mid", "chest-upper"])
            case "addEmpty": ui.sheet = .add(at)
            case "swap": if let id = rows.first?.id { ui.sheet = .swap(id) }
            case "confirm": ui.confirm = true
            default: break
            }
        }
    }
    #endif
}

/// The muscle whose sheet is up.
struct PBlokkMuscle: Identifiable, Equatable { let id: String }

/// Three drawn dots on a raised round seat: the menu of a page.
struct PBlokkDots: View {
    var raised = true
    var body: some View {
        HStack(spacing: 3.5) { ForEach(0..<3, id: \.self) { _ in Circle().fill(PC.ink2).frame(width: 4.5, height: 4.5) } }
            .frame(width: 44, height: 44)
            .background { if raised { PCRaised(radius: 22) } }
            .contentShape(Circle())
    }
}

/// The page fades out behind the foot: no band, no edge.
struct PBlokkFootFade: View {
    var body: some View { PCFootFloor() }
}

/// The builder inside the Rutin wizard: the wizard's own step frame and head, the builder's part under it.
struct PBlokkWizardStep<Content: View, Foot: View>: View {
    let model: BlockBuilderModel
    let wizard: BlockBuilderPage.WizardChrome
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    @Environment(RTWizardFlow.self) private var flow: RTWizardFlow?

    var body: some View {
        let step = flow?.page
        PCStepPage(nil, mark: step.flatMap { PRVLines.mark($0, lancaidOn: flow?.lancaidOn() ?? true) }, onBack: wizard.back) {
            if let step { PRVHead(step: step, title: wizard.title, why: wizard.sub) } else {
                Text(wizard.title).font(PCFont.display(31, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            }
            content
        } foot: { foot }
    }
}

/// The builder's sheets: the edit sheets of a day's row, and a muscle with everything about it.
struct PBlokkSheets: ViewModifier {
    let model: BlockBuilderModel
    @Bindable var ui: DayEditUI
    @Binding var muscle: PBlokkMuscle?
    @Binding var picking: TechniquePick?

    func body(content: Content) -> some View {
        content
            .modifier(PBlokkEditSheets(model: model, ui: ui, sheet: $ui.sheet, picking: $picking))
            .sheet(item: $muscle) { m in
                PBlokkMuscleSheet(model: model, ui: ui, muscle: m.id) { muscle = nil }.edzesSheetStyle([.large])
            }
    }
}

/// One exercise's settings, add, swap and the technique. The muscle's sheet opens them over itself with its own `sheet`.
struct PBlokkEditSheets: ViewModifier {
    let model: BlockBuilderModel
    let ui: DayEditUI
    @Binding var sheet: DayEditSheet?
    @Binding var picking: TechniquePick?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .sheet(item: $sheet) { sheet in
                Group {
                    switch sheet {
                    case .settings(let id), .reps(let id), .reserve(let id): PBlokkExerciseSheet(model: model, rowId: id)
                    case .add(let d, let muscles): PBlokkAddSheet(model: model, ui: ui, day: d, muscles: muscles)
                    case .swap(let id):
                        DayEditSwapSheet(model: model, rowId: id) { item, rx in
                            guard let c = item.asCatalog, let at = model.draft?.locate(id) else { return }
                            withAnimation(reduceMotion ? nil : .snappy) { model.draft?.replace(day: at.day, at: at.index, with: c, prescription: rx) }
                            ui.structuralEdit(day: at.day)
                        }
                    }
                }
                .edzesSheetStyle([.large])
            }
            .sheet(item: $picking) { pick in
                if let ex = model.draft?.days[safe: pick.day]?.exercises[safe: pick.exercise] {
                    PBlokkTechniqueSheet(exercise: ex,
                                         choose: { model.draft?.setTechnique(day: pick.day, exercise: pick.exercise, $0) },
                                         challenge: { model.draft?.setChallenge(day: pick.day, exercise: pick.exercise, $0) },
                                         recommendation: model.recommendation(day: pick.day, exercise: pick.exercise),
                                         aiNote: model.aiNote(ex), onClose: { picking = nil })
                        .edzesSheetStyle([.large])
                }
            }
    }
}

/// The exercise finder adding to a day, from the day's „Gyakorlat hozzáadása" or a missing movement's „Mást választok".
struct PBlokkAddSheet: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    let day: Int
    let muscles: Set<String>
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        DayEditAddSheet(model: model, day: day, muscles: muscles) { picks in
            withAnimation(reduceMotion ? nil : .snappy) {
                for (item, rx) in picks { if let c = item.asCatalog { model.draft?.add(day: day, catalog: c, prescription: rx) } }
            }
            ui.structuralEdit(day: day)
        }
    }
}
