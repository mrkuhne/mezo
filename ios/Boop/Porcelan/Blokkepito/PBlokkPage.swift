import SwiftUI
import BoopCore
import BoopDesign

// The block builder in Porcelán (rebuild row 21, mezo-r36n9.421.63): Izmok · Napok · Mezociklus over the same
// `BlockBuilderModel` as the old face. `BlockBuilderPage.body` picks this one when the switch is on, so every caller
// lands here: the Edzés room, the mezociklus pages, the Rutin wizard's steps 9–11 and the Egyedi edzés editor.

struct PBlokkPage: View {
    let model: BlockBuilderModel
    let wizard: BlockBuilderPage.WizardChrome?
    let custom: BlockBuilderPage.CustomChrome?
    let onNewBlock: (() -> Void)?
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
         custom: BlockBuilderPage.CustomChrome?, onNewBlock: (() -> Void)?, onClose: @escaping () -> Void) {
        self.model = model; self.wizard = wizard; self.custom = custom; self.onNewBlock = onNewBlock; self.onClose = onClose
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
                            text: onNewBlock == nil ? "Az építő a futó mezociklusodat állítja. Amint elindul egy, itt tudod igazítani."
                                : "Megmondod, hány hétre és mennyi időd van egy edzésre, én pedig hozok két-három lehetőséget, mindegyiknél azzal, hogy miért.",
                            scene: "tervez", action: onNewBlock.map { ("Új mezociklus", $0) }, onClose: onClose)
            case .failed(let e):
                PBlokkState(title: "Most nem tudom betölteni", text: planErrorText(e), scene: "szunet",
                            action: ("Újra", { Task { await model.load() } }), onClose: onClose)
            case .ready:
                ready
            }
        }
        .environment(\.pcSkin, .edzes)
        .vkScheme()
    }

    // MARK: the page

    @ViewBuilder private var ready: some View {
        Group {
            if let wizard { PBlokkWizardStep(model: model, wizard: wizard) { content } foot: { wizardFoot(wizard) } } else { page }
        }
        .modifier(PBlokkSheets(model: model, ui: ui, muscle: $muscle, picking: $picking))
        .sensoryFeedback(.success, trigger: model.saveState == .saved)
        .confirmationDialog("Eldobod az új mezociklust?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Eldobom", role: .destructive) {
                discarding = true
                Task { await model.discard(); discarding = false }
            }
            Button("Mégsem", role: .cancel) {}
        } message: { Text("A terv törlődik.") }
        .confirmationDialog("Törlöd az edzést?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Törlöm", role: .destructive) {
                deleting = true
                Task {
                    if await model.deleteCustom() { custom?.onDeleted() }
                    deleting = false
                }
            }
            Button("Mégsem", role: .cancel) {}
        } message: { Text("A súlyaid és a rekordjaid megmaradnak, csak ez az összeállítás tűnik el.") }
        .confirmationDialog("Elveted a változtatásokat?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Elvetem", role: .destructive) { if let custom { custom.back() } else { onClose() } }
            Button("Maradok", role: .cancel) {}
        } message: { Text("Amit itt állítottál, még nincs elmentve.") }
        .alert("Függő heti javaslat", isPresented: Bindable(ui).confirm) {
            Button("Előbb átnézem", role: .cancel) {}
            Button("Mentem") { save() }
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
        }
        .background { PCGround().ignoresSafeArea() }
        .safeAreaInset(edge: .bottom, spacing: 0) { foot }
    }

    @ViewBuilder private var content: some View {
        if model.evaluation == nil { evaluationMissing } else {
            Group {
                switch mode {
                case .izmok: PBlokkIzmok(model: model, ui: ui, budget: budget, figure: wizard == nil) { muscle = PBlokkMuscle(id: $0) }
                case .napok: PBlokkNapok(model: model, ui: ui, day: $day, single: custom != nil, figure: wizard == nil) { picking = $0 }
                case .blokk: PBlokkMezo(model: model, fixedWeeks: wizard?.weeks)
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
                          minutes: model.minutesTarget, days: draft.days.filter { !$0.exercises.isEmpty }.count,
                          emphasized: draft.tiers.values.filter { $0 == .emphasize }.count)
    }

    // MARK: heads

    private var head: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                PCRoundButton("xmark", label: "Bezárás") { if model.hasChanges { confirmLeave = true } else { onClose() } }
                Spacer(minLength: 0)
                // On Izmok the lead card says this; the other two parts keep it in sight while he changes the sets.
                if mode != .izmok, model.evaluation != nil {
                    let out = model.outside.count
                    PCStatusPill(model.evaluationStale ? "frissül…" : (out == 0 ? "minden a sávban" : "\(out) izom kilóg"),
                                 hue: out == 0 ? .recovery : .load)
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
                        Button("Edzés törlése", systemImage: "trash", role: .destructive) { confirmDelete = true }
                    } label: { PBlokkDots() }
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
        custom == nil && model.saveState == .idle && !model.hasChanges && !(mode == .napok && ui.deleted != nil)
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
                    Button("Rendben") { model.resetSaveState() }
                        .font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText).frame(minHeight: 44)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// The last deleted exercise can come back from wherever he scrolled to: the line stands over the save button.
    @ViewBuilder private var undo: some View {
        if mode == .napok, let d = ui.deleted {
            HStack(spacing: 10) {
                Text("\(d.row.name) törölve").font(PCFont.body).foregroundStyle(PC.ink2).lineLimit(2)
                Spacer(minLength: 6)
                Button {
                    withAnimation(reduceMotion ? nil : .snappy) {
                        model.draft?.insert(day: d.day, d.row, at: d.index)
                        day = d.day
                        ui.deleted = nil
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.backward").font(.footnote.weight(.bold))
                        Text("Visszavonom").font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .foregroundStyle(PC.actionText).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
            }
            .padding(.leading, 18).padding(.trailing, 16).padding(.vertical, 4)
            .background { PCRaised(radius: 26, floating: true) }
            .transition(.opacity)
        }
    }

    private var discard: some View {
        VStack(spacing: 2) {
            Button { confirmDiscard = true } label: {
                Text(discarding ? "Eldobom…" : "Mégsem, eldobom").font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(PC.worseText).frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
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
    /// The old face's preview flags (boop-ios.md) open the same states here.
    private func applyPreview() {
        guard !previewApplied, model.evaluation != nil, let draft = model.draft else { return }
        previewApplied = true
        let d = UserDefaults.standard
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
    @Environment(\.pcSkin) private var skin
    var body: some View {
        LinearGradient(stops: [.init(color: skin.ground.opacity(0), location: 0), .init(color: skin.ground.opacity(0.92), location: 0.3),
                               .init(color: skin.ground.opacity(0.96), location: 1)], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea(edges: .bottom)
    }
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

/// The builder's sheets: one exercise's settings, add, swap, the technique, and a muscle with everything about it.
struct PBlokkSheets: ViewModifier {
    let model: BlockBuilderModel
    @Bindable var ui: DayEditUI
    @Binding var muscle: PBlokkMuscle?
    @Binding var picking: TechniquePick?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .sheet(item: $ui.sheet) { sheet in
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
            .sheet(item: $muscle) { m in
                PBlokkMuscleSheet(model: model, ui: ui, muscle: m.id) { muscle = nil }.edzesSheetStyle([.large])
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
