import SwiftUI
import BoopCore
import BoopDesign

// The block builder (mezo-r36n9.83) — the approved spike's full screen with its own three-way bar, Izmok · Napok ·
// Blokk, on his real running block. Every number comes from the server's evaluator (`BlockBuilderModel`); the draft
// only holds his edits. One primary button: „Igazítsd a sávba" while a muscle is outside its band, else „Mentés".
// The Napok tab is the day editor (mezo-r36n9.116): reorder, add, swap, delete with undo, per-row settings.

struct BlockBuilderPage: View {
    enum Mode: String, CaseIterable { case izmok = "Izmok", napok = "Napok", blokk = "Mezociklus" }

    @State var model: BlockBuilderModel
    let onClose: () -> Void
    @State private var mode: Mode
    @State private var muscle: String?
    @State private var day = 0
    @State private var confirmLeave = false
    /// The technique picker, presented at page level (boop-ios.md §9).
    @State private var picking: TechniquePick?
    /// The day editor's menu, sheets, undo line and drag.
    @State private var edit = DayEditUI()
    /// Today's open workout's day, from the caller: that day's card is read-only.
    let lockedDay: BlockBuilderModel.LockedDay?
    /// „Új blokk" on the no-block state (mezo-r36n9.113): the caller presents the new-block flow.
    let onNewBlock: (() -> Void)?
    /// The muscle whose „miért?" sheet is up, presented at page level (boop-ios.md §9).
    @State private var whyMuscle: String?
    @State private var confirmDiscard = false
    @State private var discarding = false
    #if DEBUG
    @State private var previewApplied = false
    @State private var previewHianyApplied = false
    #endif
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Rutin wizard (mezo-r36n9.317): one tab shown as a step of the Rutin wizard — its own head and button, no tabs.
    struct WizardChrome { let step: Int, eyebrow: String, title: String, sub: String, weeks: Int; let back: () -> Void, next: () -> Void }
    var wizard: WizardChrome?
    /// The Egyedi edzés editor (mezo-r36n9.352): the model's one custom day, the head and summary on the hero panel, no
    /// tabs, no day pager, „Mentés" at the bottom. `onSaved` / `onDeleted` let the list re-read and say so.
    struct CustomChrome { let back: () -> Void; let onSaved: () -> Void; let onDeleted: () -> Void }
    var custom: CustomChrome?
    @State private var confirmDelete = false
    @State private var deleting = false

    init(model: BlockBuilderModel, initialMode: Mode = .izmok, lockedDay: BlockBuilderModel.LockedDay? = nil,
         wizard: WizardChrome? = nil, custom: CustomChrome? = nil,
         onNewBlock: (() -> Void)? = nil, onClose: @escaping () -> Void) {
        self.wizard = wizard
        self.custom = custom
        _model = State(initialValue: model)
        _mode = State(initialValue: initialMode)
        self.lockedDay = lockedDay
        self.onNewBlock = onNewBlock
        self.onClose = onClose
        #if DEBUG
        // Simulator review: `-previewBlokkPicker YES` opens the picker on the first day's second exercise.
        // A number picks the exercise (`-previewBlokkPicker 0`).
        if let v = UserDefaults.standard.string(forKey: "previewBlokkPicker") {
            _picking = State(initialValue: TechniquePick(day: 0, exercise: Int(v) ?? 1))
        }
        // `-previewBlokkWhy back` opens the „miért?" sheet of that muscle.
        if let m = UserDefaults.standard.string(forKey: "previewBlokkWhy") { _whyMuscle = State(initialValue: m) }
        #endif
    }

    var body: some View {
        Group {
            switch model.phase {
            case .loading:
                PlanStateView(title: custom == nil ? "Betöltöm a mezociklust" : "Betöltöm az edzést",
                              text: custom == nil ? "Egy pillanat, lekérem a terved és az értékelését." : "Egy pillanat, lekérem a gyakorlatait.",
                              loading: true, onClose: onClose)
            case .noBlock:
                if let onNewBlock {
                    PlanStateView(title: "Nincs futó mezociklusod",
                                  text: "Indíts egy újat: megmondod, hány hétre és mennyi időd van egy edzésre, én pedig hozok két-három lehetőséget, mindegyiknél azzal, hogy miért.",
                                  mark: .calendar, action: ("Új mezociklus", onNewBlock), onClose: onClose)
                } else {
                    PlanStateView(title: "Nincs futó mezociklusod", text: "Az építő a futó mezociklusodat állítja. Amint elindul egy, itt tudod igazítani.",
                                  mark: .calendar, onClose: onClose)
                }
            case .failed(let e):
                PlanStateView(title: "Most nem tudom betölteni", text: planErrorText(e), mark: .shield,
                              action: ("Újra", { Task { await model.load() } }), onClose: onClose)
            case .ready:
                ready
            }
        }
        .task { if model.phase == .loading, model.draft == nil { await model.load() } }
        .onChange(of: lockedDay, initial: true) { model.lockedDay = lockedDay }
        .vkScheme()
    }

    private var ready: some View {
        ZStack {
            VK.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                if let wizard {
                    VStack(spacing: 0) {
                        HStack {
                            VKCloseButton(symbol: "chevron.left", label: "Vissza", action: wizard.back)
                            Spacer()
                            Text("Rutin · \(wizard.step) / 20").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
                            Spacer()
                            Color.clear.frame(width: 44, height: 44)
                        }
                        .padding(.horizontal, 16).padding(.top, 8)
                        RTProgress(step: wizard.step).padding(.horizontal, 24).padding(.top, 10)
                        VStack(spacing: 6) {
                            Text(wizard.eyebrow).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                            Text(wizard.title).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                            Text(wizard.sub).font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                        }
                        .padding(.horizontal, 24).padding(.top, 18).padding(.bottom, 22)
                    }
                    .frame(maxWidth: .infinity)
                    .background { RTLivingHero(tone: .terheles) }
                    .padding(.bottom, 12)
                } else if custom != nil {
                    EmptyView()
                } else {
                    head
                    tabs
                }
                if let data = budgetData, custom == nil, wizard == nil || mode != .blokk { PlanBudgetCard(data: data, compact: true, card: false).padding(.horizontal, 20).padding(.bottom, 8) }
                if model.evaluation == nil {
                    if custom != nil {
                        // The Egyedi edzés head lives in the day card: while the evaluation loads or failed, a way out.
                        HStack {
                            VKCloseButton(symbol: "chevron.left", label: "Vissza") {
                                if model.hasChanges { confirmLeave = true } else { custom?.back() }
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 20).padding(.top, 6)
                    }
                    evaluationMissing
                } else {
                    Group {
                        switch mode {
                        case .izmok: BuilderMusclesView(model: model, ui: edit, selected: $muscle) { whyMuscle = $0 }
                        case .napok: BuilderDaysView(model: model, ui: edit, day: $day, pager: custom == nil,
                                                     hero: custom == nil ? nil : AnyView(customHead)) { picking = $0 }
                        case .blokk: BuilderBlockView(model: model, lockedWeeks: wizard?.weeks) { whyMuscle = $0 }
                        }
                    }
                    // Edits made while a save is on its way would be overwritten by the re-read after it.
                    .disabled(model.saveState == .saving)
                }
            }
            .sheet(item: $edit.sheet) { sheet in
                Group {
                    switch sheet {
                    case .settings(let id): ExerciseSettingsSheet(model: model, rowId: id)
                    case .reps(let id): DayEditValueSheet(model: model, rowId: id, field: .reps)
                    case .reserve(let id): DayEditValueSheet(model: model, rowId: id, field: .reserve)
                    case .add(let d, let muscles):
                        DayEditAddSheet(model: model, day: d, muscles: muscles) { picks in
                            withAnimation(reduceMotion ? nil : .snappy) {
                                for (item, rx) in picks {
                                    if let c = item.asCatalog { model.draft?.add(day: d, catalog: c, prescription: rx) }
                                }
                            }
                            edit.structuralEdit(day: d)
                        }
                    case .swap(let id):
                        DayEditSwapSheet(model: model, rowId: id) { item, rx in
                            guard let c = item.asCatalog, let at = model.draft?.locate(id) else { return }
                            withAnimation(reduceMotion ? nil : .snappy) { model.draft?.replace(day: at.day, at: at.index, with: c, prescription: rx) }
                            edit.structuralEdit(day: at.day)
                        }
                    }
                }
                // The fixed height, and .large too, so large Dynamic Type never clips the small editors.
                .presentationDetents(sheet.compactHeight.map { [.height($0), .large] } ?? [.large])
                .presentationBackground(VK.ground)
                .presentationCornerRadius(sheet.compactHeight == nil ? nil : 30)
                .presentationDragIndicator(sheet.compactHeight == nil ? .automatic : .visible)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let wizard {
                VKButton("Tovább") { if model.hasChanges { save() }; wizard.next() }
                    .padding(.horizontal, 16).padding(.top, 30).padding(.bottom, 8)
                    .background { LinearGradient(colors: [VK.ground.opacity(0), VK.ground, VK.ground], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
            } else if custom != nil { customBar } else { bar }
        }
        .overlay(alignment: .top) { saveBanner }
        .sensoryFeedback(.selection, trigger: mode)
        .sensoryFeedback(.success, trigger: model.saveState == .saved)
        .sheet(item: $picking) { pick in
            if let ex = model.draft?.days[safe: pick.day]?.exercises[safe: pick.exercise] {
                TechniquePicker(exercise: ex,
                                choose: { model.draft?.setTechnique(day: pick.day, exercise: pick.exercise, $0) },
                                challenge: { model.draft?.setChallenge(day: pick.day, exercise: pick.exercise, $0) },
                                recommendation: model.recommendation(day: pick.day, exercise: pick.exercise),
                                aiNote: model.aiNote(ex),
                                onClose: { picking = nil })
            }
        }
        .sheet(item: Binding(get: { whyMuscle.flatMap { m in model.muscle(m).map { WhyPick(muscle: $0) } } },
                             set: { whyMuscle = $0?.muscle.muscle })) { pick in
            MuscleWhySheet(muscle: pick.muscle, tier: model.draft?.tier(pick.muscle.muscle) ?? .grow,
                           dayName: { model.draft?.days[safe: $0]?.name },
                           weekday: { model.draft?.days[safe: $0]?.weekdayIndex })
                .presentationDetents([.large])
                .presentationBackground(VK.ground)
                .presentationCornerRadius(34)
                .presentationDragIndicator(.visible)
        }
        .confirmationDialog("Eldobod az új mezociklust?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Eldobom", role: .destructive) {
                discarding = true
                Task { await model.discard(); discarding = false }
            }
            Button("Mégsem", role: .cancel) {}
        } message: {
            Text("A terv törlődik.")
        }
        .confirmationDialog("Törlöd az edzést?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Törlöm", role: .destructive) {
                deleting = true
                Task {
                    if await model.deleteCustom() { custom?.onDeleted() }
                    deleting = false
                }
            }
            Button("Mégsem", role: .cancel) {}
        } message: {
            Text("A súlyaid és a rekordjaid megmaradnak, csak ez az összeállítás tűnik el.")
        }
        .confirmationDialog("Elveted a változtatásokat?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Elvetem", role: .destructive) { if let custom { custom.back() } else { onClose() } }
            Button("Maradok", role: .cancel) {}
        } message: {
            Text("Amit itt állítottál, még nincs elmentve.")
        }
        .alert("Függő heti javaslat", isPresented: $edit.confirm) {
            Button("Előbb átnézem", role: .cancel) {}
            Button("Mentem") { save() }
        } message: {
            Text("A heti javaslatban ennél a napnál függő döntés van; a módosított gyakorlatoknál a régi szám marad. Mentsem így?")
        }
        #if DEBUG
        .task(id: model.evaluation != nil) { applyPreviewEdit() }
        .task(id: model.coverageFresh) { applyPreviewHiany() }
        #endif
    }

    /// The heti keret line under the head: only with a session-minutes target and the server's capacity.
    private var budgetData: PlanBudget? {
        guard let draft = model.draft else { return nil }
        return PlanBudget(model.evaluation?.budget, evaluation: model.evaluation, tier: { draft.tier($0) },
                          minutes: model.minutesTarget, days: draft.days.filter { !$0.exercises.isEmpty }.count,
                          emphasized: draft.tiers.values.filter { $0 == .emphasize }.count)
    }

    private func save() {
        edit.menuRow = nil
        Task {
            await model.save()
            if model.saveState == .saved { edit.deleted = nil }
        }
    }

    #if DEBUG
    /// Simulator review of the day editor (boop-ios.md, preview flags): `-previewBlokkEdit
    /// default|menu|settings|reps|reserve|add|addOpen|addEmpty|swap|undo|empty|locked|confirm`, `-previewBlokkDay N` for the
    /// day page (`reps` / `reserve`: the first row's small ismétlés / tartalék editor).
    private func applyPreviewEdit() {
        guard !previewApplied, model.evaluation != nil, let draft = model.draft,
              let state = UserDefaults.standard.string(forKey: "previewBlokkEdit") else { return }
        previewApplied = true
        let fallback: Int = switch state {
        case "empty": draft.days.firstIndex { $0.exercises.isEmpty } ?? 0
        case "locked": draft.days.firstIndex { $0.weekday.hasPrefix("Pén") } ?? 0
        default: 0
        }
        let d = UserDefaults.standard.object(forKey: "previewBlokkDay") != nil
            ? max(0, min(draft.days.count - 1, UserDefaults.standard.integer(forKey: "previewBlokkDay"))) : fallback
        day = d
        let rows = draft.days[safe: d]?.exercises ?? []
        switch state {
        case "menu": edit.menuRow = rows[safe: 1]?.id
        case "undo":
            if let row = model.draft?.remove(day: d, at: 2) { edit.deleted = (row, d, 2) }
        case "locked": model.lockedDay = .init(dayId: draft.days[safe: d]?.id, weekday: nil)
        case "confirm": if rows.count > 1 { model.draft?.move(day: d, from: [0], to: 2) }
        default: break
        }
        Task {
            // Sheets and the dialog open after the page is on screen.
            try? await Task.sleep(for: .milliseconds(500))
            switch state {
            case "settings": if let id = rows.first?.id { edit.sheet = .settings(id) }
            case "reps": if let id = rows.first?.id { edit.sheet = .reps(id) }
            case "reserve": if let id = rows.first?.id { edit.sheet = .reserve(id) }
            case "add": edit.sheet = .add(d, muscles: ["back-mid", "chest-upper"])
            case "addEmpty": edit.sheet = .add(d)
            case "swap": if let id = rows.first?.id { edit.sheet = .swap(id) }
            case "confirm": edit.confirm = true
            default: break
            }
        }
    }

    /// Simulator review of the coverage hints (boop-ios.md, preview flags): `-previewBlokkHiany list|why|added|none`
    /// opens the Izmok tab on the first muscle with a hint (`why`: its „miért?" open; `added`: its exercise taken).
    private func applyPreviewHiany() {
        guard !previewHianyApplied, model.coverageFresh,
              let state = UserDefaults.standard.string(forKey: "previewBlokkHiany") else { return }
        previewHianyApplied = true
        // The server's priority order (the hamstrings first), not the cards' body order.
        let first = model.coverage.map(\.group).first { model.coverageFinding($0) != nil } ?? "ham"
        muscle = first
        if state == "added" { model.acceptCoverage(first) }
    }
    #endif

    private var evaluationMissing: some View {
        VStack(spacing: 14) {
            if model.evaluationError == nil {
                VKSkeletonList("Kiszámolom a terved értékelését", heights: [190, 130, 130]).padding(.horizontal, 16).padding(.top, 14)
            } else {
                Spacer()
                Text(planErrorText(model.evaluationError ?? .server)).planFont(15).foregroundStyle(VK.ink2)
                    .multilineTextAlignment(.center).padding(.horizontal, 32)
                Button("Újra") { Task { await model.evaluateNow() } }.planFont(15, .semibold).foregroundStyle(PlanInk.accent)
            }
            Spacer()
        }
    }

    private var head: some View {
        HStack(alignment: .center, spacing: 12) {
            PlanCloseButton { if model.hasChanges { confirmLeave = true } else { onClose() } }
            VStack(alignment: .leading, spacing: 2) {
                Text(scope).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                // Wraps between words (spec 2026-11-27 §6.1: never a cut-off or mid-word block title).
                Text(model.draft?.title ?? "").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                    .lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 8)
            let out = model.outside.count
            HStack(spacing: 6) {
                Circle().fill(out == 0 ? PlanInk.good : PlanInk.warn).frame(width: 7, height: 7)
                Text(model.evaluationStale ? "frissül…" : (out == 0 ? "minden a sávban" : "\(out) izom kilóg"))
                    .font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 11).padding(.vertical, 7)
            .background(Capsule().fill(VK.scrim(0.28)))
            .opacity(model.evaluation == nil ? 0 : 1)
        }
        .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 18)
        .background { VKHeroPanel(tone: .terheles) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// The Egyedi edzés head — back, the ⋯ with „Edzés törlése" (a saved one), the eyebrow, the name he types, one line.
    private var customHead: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VKCloseButton(symbol: "chevron.left", label: "Vissza") {
                    if model.hasChanges { confirmLeave = true } else { custom?.back() }
                }
                Spacer()
                if model.source != .custom(id: nil) {
                    Menu {
                        Button("Edzés törlése", systemImage: "trash", role: .destructive) { confirmDelete = true }
                    } label: {
                        HStack(spacing: 3) {
                            ForEach(0..<3, id: \.self) { _ in Circle().fill(VK.ink).frame(width: 4, height: 4) }
                        }
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .disabled(deleting)
                    .accessibilityLabel("További lehetőségek")
                }
            }
            Text("Egyedi edzés").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
            HStack(spacing: 8) {
                TextField("Az edzés neve", text: Binding(get: { model.customName }, set: { model.customName = $0 }))
                    .font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                    .submitLabel(.done)
                    .accessibilityLabel("Az edzés neve")
                Image(systemName: "pencil").font(.headline).foregroundStyle(VK.ink3).accessibilityHidden(true)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            Text("A mezociklustól függetlenül, bármikor. A súlyokat és a rekordokat ugyanúgy megjegyzem.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// „Mentés" of the Egyedi edzés: a name, an exercise and a change; the progress while it saves, the failure under it.
    private var customBar: some View {
        VStack(spacing: 6) {
            if model.saveState == .saving {
                ProgressView().tint(VK.ground).frame(maxWidth: .infinity, minHeight: 54).background(Capsule().fill(VK.fg))
                    .accessibilityLabel("Mentés folyamatban")
            } else {
                VKButton("Mentés") {
                    edit.menuRow = nil
                    Task {
                        await model.save()
                        if model.saveState == .saved { edit.deleted = nil; custom?.onSaved() }
                    }
                }
                .disabled(!model.canSaveCustom)
            }
            if model.discardError != nil {
                Text("Most nem sikerült törölni. Próbáld újra egy kicsit később.")
                    .font(.footnote).foregroundStyle(VK.worse).multilineTextAlignment(.center)
            }
            if case .failed = model.saveState {
                Text("Most nem sikerült elmenteni. A változtatásaid itt maradtak, próbáld újra.")
                    .font(.footnote).foregroundStyle(VK.worse).multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 4)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background(LinearGradient(colors: [VK.ground.opacity(0), VK.ground.opacity(0.95)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    /// Izmok · Napok · Mezociklus, under the head.
    private var tabs: some View {
        VKSegments(Mode.allCases.map(\.rawValue), selected: Binding(
            get: { mode.rawValue }, set: { mode = Mode(rawValue: $0) ?? mode }))
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 8)
    }

    /// The one line that says what he is looking at.
    private var scope: String {
        // A template is edited apart from any run (mezo-r36n9.177): the head says so whatever the tab.
        if model.isTemplate { return "Sablon szerkesztése" }
        return switch mode {
        case .izmok: "Egy hét · izmonként"
        case .napok: "Egy hét · naponként"
        case .blokk: "A teljes blokk · \(model.draft?.weeks ?? 0) hét"
        }
    }

    private enum Primary { case align, save, saving, done }

    /// Save wins whenever there is something to save — he must never have to accept set changes to keep a style or
    /// a switch he chose. With nothing to save, the button offers to bring the outside muscles into their bands.
    private var primary: Primary {
        if model.saveState == .saving { return .saving }
        if model.hasChanges { return .save }
        if model.outside.contains(where: { !model.applicableEdits($0.muscle).isEmpty }) { return .align }
        return .done
    }

    private var bar: some View {
        let p = primary
        return VStack(spacing: 6) {
            Group {
                if p == .saving {
                    ProgressView().tint(VK.ground)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Capsule().fill(VK.fg))
                } else {
                    VKButton(label(p), primary: p != .align) {
                        switch p {
                        case .align: withAnimation(reduceMotion ? nil : .snappy) { model.applyAllProposals() }
                        case .save: if model.needsReviewConfirm { edit.confirm = true } else { save() }
                        case .saving, .done: break
                        }
                    }
                    .disabled(p == .done || (p == .align && !model.canApplyProposals))
                }
            }
            .accessibilityLabel(p == .saving ? "Mentés folyamatban" : label(p))
            // A block the new-block flow created a moment ago: he may still throw it away.
            if model.justCreated, !model.isTemplate { discardLine }
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 4)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background(LinearGradient(colors: [VK.ground.opacity(0), VK.ground.opacity(0.95)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    /// „Mégsem, eldobom" under the primary button while the block is brand new.
    private var discardLine: some View {
        VStack(spacing: 2) {
            Button { confirmDiscard = true } label: {
                Group {
                    if discarding { ProgressView().tint(VK.fg) } else {
                        Text("Mégsem, eldobom").font(.subheadline.weight(.semibold)).foregroundStyle(VK.worse)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(discarding)
            if let e = model.discardError {
                Text(builderErrorText(e)).font(.caption).foregroundStyle(PlanInk.warn).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func label(_ p: Primary) -> String {
        switch p {
        case .align: "Igazítsd a sávba"
        case .save: model.isTemplate ? "Sablon mentése" : "Mentés"
        case .saving: ""
        case .done: model.saveState == .saved ? "Elmentve" : "Nincs mit menteni"
        }
    }

    private func shortLabel(_ p: Primary) -> String {
        switch p {
        case .done where model.saveState != .saved: "Nincs változás"
        default: label(p)
        }
    }

    @ViewBuilder private var saveBanner: some View {
        if case .failed(let saved, let error) = model.saveState {
            VStack(alignment: .leading, spacing: 6) {
                Text(saved.isEmpty ? "Nem sikerült menteni" : "Csak egy része mentődött el").planFont(15, .semibold).foregroundStyle(VK.ink)
                if !saved.isEmpty {
                    Text("Elmentve: \(saved.joined(separator: ", ")).").planFont(13).foregroundStyle(VK.ink2)
                }
                Text(builderErrorText(error)).planFont(13).foregroundStyle(VK.ink2)
                Button("Rendben") { model.resetSaveState() }.planFont(14, .semibold).foregroundStyle(PlanInk.accent)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(VK.ground.opacity(0.96)))
            .background { VKGlass(radius: 20) }
            .padding(.horizontal, 16).padding(.top, 60)
            .transition(.opacity)
        }
    }
}

/// What a failed save says: the weeks and name refusals in the mezociklus screens' own words (an overlap with the next
/// planned run, a started week cut), everything else as the builder always said it.
func builderErrorText(_ error: PlanFetchError) -> String {
    switch error {
    case .conflict("TRAIN_MESO_WEEKS_OVERLAP"), .rejected("TRAIN_MESO_WEEKS_INVALID"), .rejected("TRAIN_DAY_NAME_INVALID"),
         .conflict("TRAIN_MESO_NOT_ACTIVE"):
        MezociklusokModel.message(error)
    default: planErrorText(error)
    }
}

/// The muscle whose „miért?" sheet is up.
private struct WhyPick: Identifiable {
    let muscle: WireMuscleEvaluation
    var id: String { muscle.muscle }
}

// MARK: - Izmok: the body, and one muscle a card

private struct BuilderMusclesView: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    @Binding var selected: String?
    let openWhy: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let muscles = model.bandedMuscles
        let current = selected ?? model.outside.first?.muscle ?? muscles.first?.muscle ?? ""
        let hinted = muscles.map(\.muscle).filter { model.coverageFinding($0) != nil }
        // The glance keeps its room while the last answer still has findings (a hint just taken, a fresh answer on its
        // way): the body does not jump 176 → 200 → 176 between two answers.
        let glance = !hinted.isEmpty || !model.coverage.isEmpty
        VStack(spacing: 0) {
            // The coverage glance keeps its room while the last answer still has findings (see above).
            if glance { glanceLine(hinted, current).animation(reduceMotion ? nil : .smooth(duration: 0.3), value: hinted.count) }

            dots(muscles, current)

            ScrollView(.horizontal) {
                LazyHStack(spacing: 14) {
                    ForEach(muscles, id: \.muscle) { m in
                        BuilderMuscleCard(model: model, ui: ui, muscle: m.muscle, current: m.muscle == current, openWhy: openWhy)
                            .containerRelativeFrame(.horizontal)
                            .scrollTransition(.interactive, axis: .horizontal) { view, phase in
                                view.scaleEffect(phase.isIdentity ? 1 : 0.92).opacity(phase.isIdentity ? 1 : 0.55)
                            }
                            .id(m.muscle)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 26, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $selected)
            .scrollIndicators(.hidden)
            .sensoryFeedback(.selection, trigger: selected)
        }
        .onAppear { if selected == nil { selected = current } }
    }

    /// The coverage glance (mezo-r36n9.114): one quiet line under the body while a hint is open; a tap steps to the
    /// next card with one. Never in the head's pill (that one is the band) and never on the main button.
    /// With no hint on screen (only reserved room) the line is invisible and not reachable.
    @ViewBuilder private func glanceLine(_ hinted: [String], _ current: String) -> some View {
        if hinted.isEmpty {
            Text("0 hiányzó kiegészítő mozgás").planFont(12, .medium).frame(minHeight: 44)
                .hidden().accessibilityHidden(true)
        } else {
            Button {
                let next = hinted.first { $0 != current && (hinted.firstIndex(of: $0) ?? 0) > (hinted.firstIndex(of: current) ?? -1) }
                    ?? hinted.first { $0 != current } ?? hinted[0]
                if reduceMotion { selected = next } else { withAnimation(.smooth) { selected = next } }
            } label: {
                HStack(spacing: 7) {
                    Circle().strokeBorder(VK.fg.opacity(0.55), lineWidth: 1.3).frame(width: 8, height: 8)
                    Text("\(hinted.count) hiányzó kiegészítő mozgás")
                        .planFont(12, .medium).foregroundStyle(VK.ink2)
                        .contentTransition(.numericText())
                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(VK.ink3)
                }
                .padding(.horizontal, 12).frame(minHeight: 44)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint("A következő izomra lép, ahol hiányzik egy kiegészítő mozgás")
        }
    }

    /// The muscles as a strip: which one is on the card, which ones are outside their band, and — a hollow ring —
    /// which ones carry a coverage hint.
    private func dots(_ muscles: [WireMuscleEvaluation], _ current: String) -> some View {
        HStack(spacing: 6) {
            ForEach(muscles, id: \.muscle) { m in
                let out = m.fit != "inside"
                let hint = model.coverageFinding(m.muscle) != nil
                Button { withAnimation(.smooth) { selected = m.muscle } } label: {
                    Group {
                        if m.muscle != current && hint {
                            Circle().strokeBorder(out ? PlanInk.warn.opacity(0.9) : VK.fg.opacity(0.7), lineWidth: 1.4).frame(width: 9, height: 9)
                        } else {
                            Capsule()
                                .fill(m.muscle == current ? VK.fg : (out ? PlanInk.warn.opacity(0.85) : VK.fg.opacity(0.22)))
                                .frame(width: m.muscle == current ? 26 : 9, height: 9)
                        }
                    }
                    .frame(minWidth: 14, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(SubMuscles.groupName(m.muscle) + (hint ? ", hiányzik egy kiegészítő mozgás" : ""))
            }
        }
        .padding(.vertical, 2)
        .animation(.snappy, value: current)
    }
}

private struct BuilderMuscleCard: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    let muscle: String
    /// The card on screen (the simulator review scrolls only that one to its hint).
    var current = false
    let openWhy: (String) -> Void
    @State private var why = false
    /// Why the raise he just tried does not fit now (mezo-r36n9.113).
    @State private var blocked: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let m = model.muscle(muscle), let draft = model.draft {
            let tier = draft.tier(muscle)
            let inside = m.fit == "inside"
            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 12) {
                    // The group on the whole body, a short strip of it (the kit's mark, shifted and clipped here).
                    MuscleBodyCrop(muscle: muscle)
                    HStack(alignment: .firstTextBaseline) {
                        Text(SubMuscles.groupName(muscle)).planFont(26, design: .serif).foregroundStyle(VK.ink)
                        Spacer()
                        Text(verdict(m)).planFont(13, .medium).foregroundStyle(inside ? PlanInk.good : PlanInk.warn)
                    }
                    PlanTierSwitch(tier: tier, disabled: { RaiseCheck.rank($0.rawValue) > RaiseCheck.rank(tier.rawValue) && model.canRaise(muscle) != .ok }) {
                        let result = model.setTier(muscle, $0)
                        blocked = planRaiseText(result, emphasizeMax: model.evaluation?.budget?.emphasizeMax ?? 2)
                    }
                    if let blocked {
                        HStack(alignment: .top, spacing: 8) {
                            PlanMark(.shield, color: PlanInk.warn, size: 14).padding(.top, 2)
                            Text(blocked).planFont(13).foregroundStyle(PlanInk.warn).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .transition(.opacity)
                    }

                    PlanArcGauge(value: m.weeklySets, band: m.band, inside: inside)
                        .frame(height: 96).padding(.top, 22).padding(.horizontal, 30)
                        .overlay(alignment: .bottom) {
                            VStack(spacing: 0) {
                                Text("\(m.weeklySets)").font(.system(size: 36, weight: .medium, design: .rounded)).foregroundStyle(VK.ink)
                                    .contentTransition(.numericText())
                                Text("sorozat hetente").font(.caption2).foregroundStyle(VK.ink2)
                            }
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .accessibilityHidden(true)
                        }
                    weekRow(m)
                    bandPills(m, tier: tier)

                    // The proposal addresses exercises by index: hidden until the evaluation matches the line-up again.
                    if !inside, model.indicesFresh {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .top, spacing: 10) {
                                PlanMark(why ? .target : .spark, color: PlanInk.warn, size: 18).padding(.top, 1)
                                Text(why ? proposalRule : (model.proposalOnlyOnLockedDay(muscle) ? lockedProposalText : proposalText(m, draft)))
                                    .planFont(13).foregroundStyle(VK.ink2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            HStack(spacing: 16) {
                                if !model.applicableEdits(muscle).isEmpty {
                                    Button { withAnimation(.snappy) { model.applyProposal(muscle) } } label: {
                                        Text("Elfogadom").planFont(14, .semibold).foregroundStyle(VK.ground)
                                            .padding(.horizontal, 18).frame(minHeight: 44).background(Capsule().fill(VK.fg))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(!model.canApplyProposals)
                                    .opacity(model.canApplyProposals ? 1 : 0.5)
                                }
                                Button { withAnimation(.snappy) { why.toggle() } } label: {
                                    Text(why ? "a javaslat" : "miért?").planFont(14, .medium).foregroundStyle(PlanInk.accent)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(PlanInk.warn.opacity(0.1)))
                    }
                    coverage(draft)
                    bandReason(m, tier: tier, inside: inside)
                }
                .padding(20)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            #if DEBUG
            .task(id: current && model.coverageFinding(muscle) != nil) {
                // `-previewBlokkHiany why`: the card on screen scrolls to its hint.
                guard current, model.coverageFinding(muscle) != nil,
                      UserDefaults.standard.string(forKey: "previewBlokkHiany") == "why" else { return }
                try? await Task.sleep(for: .milliseconds(450))
                proxy.scrollTo("coverage", anchor: UnitPoint(x: 0.5, y: 0.08))
            }
            #endif
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .background { VKGlass(radius: 30) }
            .padding(.vertical, 8)
            .sensoryFeedback(.impact(weight: .light), trigger: m.weeklySets)
            .sensoryFeedback(.selection, trigger: tier)
        }
    }

    /// The coverage hint (mezo-r36n9.114) — or, once taken, the one quiet line that can undo it.
    @ViewBuilder private func coverage(_ draft: BlockDraft) -> some View {
        if let finding = model.coverageFinding(muscle) {
            CoverageHintBox(finding: finding, dayName: finding.proposal.flatMap { model.draftDay(weekday: $0.dayIndex) }
                                .flatMap { draft.days[safe: $0]?.name },
                            whyInitially: previewWhy,
                            add: {
                                guard let day = finding.proposal.flatMap({ model.draftDay(weekday: $0.dayIndex) }) else { return }
                                withAnimation(reduceMotion ? nil : .snappy) { _ = model.acceptCoverage(muscle) }
                                ui.structuralEdit(day: day)
                            },
                            other: {
                                guard let day = model.coverageOtherDay(muscle) else { return }
                                ui.menuRow = nil
                                ui.sheet = .add(day, muscles: Set(finding.muscles))
                            })
                .id("coverage")
                .transition(.opacity)
        } else if let day = model.coverageAddedDay(muscle), let name = draft.days[safe: day]?.name {
            HStack(spacing: 8) {
                PlanMark(.check, color: PlanInk.good, size: 14)
                Text("Hozzáadva \(coverageAllative(name))").planFont(13).foregroundStyle(VK.ink2)
                Text("·").planFont(13).foregroundStyle(VK.ink3)
                Button {
                    withAnimation(reduceMotion ? nil : .snappy) { model.undoCoverage(muscle) }
                    ui.structuralEdit(day: day)
                } label: {
                    Text("visszavonom").planFont(13, .medium).foregroundStyle(PlanInk.accent).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4).frame(minHeight: 44)
            .id("coverage")
            .transition(.opacity)
        }
    }

    private var previewWhy: Bool {
        #if DEBUG
        current && UserDefaults.standard.string(forKey: "previewBlokkHiany") == "why"
        #else
        false
        #endif
    }

    private func verdict(_ m: WireMuscleEvaluation) -> String {
        switch m.fit {
        case "below": "\(abs(m.diff)) hiányzik"
        case "above": "\(abs(m.diff)) túl sok"
        default: "a sávban"
        }
    }

    /// The week as seven days; the days that train the group are lit with their sets.
    private func weekRow(_ m: WireMuscleEvaluation) -> some View {
        let days = model.draft?.days ?? []
        var byWeekday: [Int: Int] = [:]
        for s in m.spread where s.sets > 0 && days.indices.contains(s.dayIndex) {
            if let w = days[s.dayIndex].weekdayIndex { byWeekday[w, default: 0] += s.sets }
        }
        return MuscleWeekRow(sets: byWeekday)
    }

    /// „Sáv 2–5" in the tier's colour, and the sport note when the sport pulled the band down.
    private func bandPills(_ m: WireMuscleEvaluation, tier: MuscleTier) -> some View {
        NKFlowRow(spacing: 6, rowSpacing: 6) {
            PlanPill("Sáv \(m.band.low)–\(m.band.high)", color: planTierColor(tier == .maintain ? .grow : tier), mark: .target)
            if m.band.sportAdjusted { PlanPill("a sport miatt lejjebb", color: PlanInk.warn, mark: .spark) }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// Why this muscle has this band — always on the card, in his numbers; a tap opens the „miért?" sheet.
    private func bandReason(_ m: WireMuscleEvaluation, tier: MuscleTier, inside: Bool) -> some View {
        Button { openWhy(m.muscle) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Miért ez a sáv").planFont(12, .semibold).foregroundStyle(PlanInk.accent)
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(VK.ink3)
                }
                Text(reasonText(m, tier: tier, inside: inside))
                    .planFont(13).foregroundStyle(VK.ink2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass(radius: 18) }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megmutatja, miért ennyi")
    }

    private func reasonText(_ m: WireMuscleEvaluation, tier: MuscleTier, inside: Bool) -> String {
        let low = m.band.low, high = m.band.high
        let base: String
        switch tier {
        case .maintain:
            base = "Tartás szinten vagy: heti \(low)–\(high) sorozat megtartja, amit eddig felépítettél, ha a súly marad. Ennél több most nem kell, kevesebbnél már veszíthetsz belőle."
        case .grow:
            base = "Építés szinten vagy: heti \(low) sorozattól nő az izom, \(high) fölött már inkább csak fáraszt."
        case .emphasize:
            base = "Hangsúly szinten vagy: heti \(low)–\(high) sorozat — innen építjük a legtöbbet, a teteje az, amit egy héten még jól visel."
        }
        let sport = m.band.sportAdjusted ? " A sport is terheli, ezért a sáv lejjebb van." : ""
        let ok = inside ? " Most rendben van; a Napok nézetben állíthatod a sorozatokat, a mérő azonnal követi." : ""
        return base + sport + ok
    }

    /// The rule behind the proposal („miért?" in the proposal box).
    private var proposalRule: String {
        "A javaslat a legkevesebb sorozatú gyakorlatot tölti fel először, és sosem tesz egy gyakorlatra ötnél, egy edzésen egy izomra nyolcnál több sorozatot."
    }

    /// Every edit of the proposal falls on the day of today's open workout (ruling R11).
    private var lockedProposalText: String {
        "Ma ennél többet nem igazíthatok: a javaslat a most futó edzésed napját érintené. Utána újra megnézem."
    }

    private func proposalText(_ m: WireMuscleEvaluation, _ draft: BlockDraft) -> String {
        let parts = model.applicableEdits(m.muscle).compactMap { e -> String? in
            guard draft.days.indices.contains(e.dayIndex), draft.days[e.dayIndex].exercises.indices.contains(e.exerciseIndex) else { return nil }
            let ex = draft.days[e.dayIndex].exercises[e.exerciseIndex]
            return "\(e.delta > 0 ? "+" : "−")\(abs(e.delta)) \(ex.name) (\(draft.days[e.dayIndex].name.lowercased()))"
        }
        guard !parts.isEmpty else { return "Ehhez új gyakorlat kell: a meglévők már tele vannak." }
        return "Javaslat: " + parts.joined(separator: " · ")
    }

}

// MARK: - The coverage hint (mezo-r36n9.114)

/// „Hétfőhöz", „Keddhez", „Csütörtökhöz" — the day the added row went to, lower-cased, in the allative.
func coverageAllative(_ dayName: String) -> String {
    switch dayName.prefix(3).lowercased() {
    case "hét": "hétfőhöz"
    case "ked": "keddhez"
    case "sze": "szerdához"
    case "csü": "csütörtökhöz"
    case "pén": "péntekhez"
    case "szo": "szombathoz"
    case "vas": "vasárnaphoz"
    default: dayName.lowercased() + "-hoz"
    }
}

/// „hétfőre", „keddre", „csütörtökre" — the day a proposal would go on, for VoiceOver.
func coverageSublative(_ dayName: String) -> String {
    switch dayName.prefix(3).lowercased() {
    case "hét": "hétfőre"
    case "ked": "keddre"
    case "sze": "szerdára"
    case "csü": "csütörtökre"
    case "pén": "péntekre"
    case "szo": "szombatra"
    case "vas": "vasárnapra"
    default: dayName.lowercased()
    }
}

/// The coverage hint on a muscle card: quieter than the band proposal (a hairline, no yellow), the server's verdict,
/// „miért?" with its why, the one proposed exercise as the add sheet's card with its day and prescription, and
/// Hozzáadom · Mást választok. Without a proposal it says nothing fits in his gym and offers only Mást választok.
private struct CoverageHintBox: View {
    let finding: WireCoverageFinding
    /// The proposal's day as he says it („Csütörtök"); nil without a proposal.
    let dayName: String?
    let add: () -> Void
    let other: () -> Void
    @State private var why: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(finding: WireCoverageFinding, dayName: String?, whyInitially: Bool, add: @escaping () -> Void,
         other: @escaping () -> Void) {
        self.finding = finding; self.dayName = dayName; self.add = add; self.other = other
        _why = State(initialValue: whyInitially)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Text("Kiegészítő mozgás").planFont(12, .semibold).foregroundStyle(VK.ink2)
                Spacer(minLength: 8)
                if !finding.whyText.isEmpty { whyToggle }
            }
            verdict.planFont(14).fixedSize(horizontal: false, vertical: true)
            if why {
                Text(finding.whyText).planFont(13).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) { Capsule().fill(VK.fg.opacity(0.18)).frame(width: 2) }
                    .transition(.opacity)
            }
            if let p = finding.proposal, let dayName {
                let rx = p.prescription ?? .fallback
                ExercisePickCard(name: p.exercise.name, image: BoopConfig.mediaURL(p.exercise.imageStartUrl),
                                 role: exerciseRoleLine(muscle: p.exercise.muscle ?? "", type: ExerciseType(wire: p.exercise.type)),
                                 reason: p.reasonText, last: nil, first: false, hue: planHue,
                                 footnote: "\(dayName.lowercased()) · \(rx.workingSets) × \(rx.repMin == rx.repMax ? "\(rx.repMin)" : "\(rx.repMin)–\(rx.repMax)")")
            } else {
                Text("Ehhez most nem találtam olyan gyakorlatot, ami a termedben megvan. A teljes listából választhatsz.")
                    .planFont(13).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 18) {
                if finding.proposal != nil, dayName != nil {
                    // A quiet capsule: the card's one white primary is the proposal's „Elfogadom".
                    Button(action: add) {
                        Text("Hozzáadom").planFont(14, .semibold).foregroundStyle(VK.ink)
                            .padding(.horizontal, 18).frame(minHeight: 44)
                            .background(Capsule().fill(VK.fg.opacity(0.08)).overlay(Capsule().stroke(VK.fg.opacity(0.16))))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Hozzáadom: \(finding.proposal?.exercise.name ?? ""), \(coverageSublative(dayName ?? ""))")
                }
                Button(action: other) {
                    Text("Mást választok").planFont(14, .medium).foregroundStyle(VK.ink2)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Mást választok: \(SubMuscles.groupName(finding.group).lowercased())")
            }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass(radius: 18) }
    }

    /// „Hiányzik a lábhajlítás — a combhajlítót most csak …": the head white, the rest quieter.
    private var verdict: Text {
        let text = finding.verdictText
        guard let dash = text.range(of: " — ") else { return Text(text).foregroundStyle(VK.ink) }
        return Text(text[..<dash.lowerBound] + " — ").foregroundStyle(VK.ink)
            + Text(text[dash.upperBound...]).foregroundStyle(VK.ink2)
    }

    private var whyToggle: some View {
        Button { if reduceMotion { why.toggle() } else { withAnimation(.snappy) { why.toggle() } } } label: {
            HStack(spacing: 5) {
                Text("miért?").planFont(13, .medium).foregroundStyle(PlanInk.accent)
                Image(systemName: why ? "chevron.up" : "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(PlanInk.accent)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(why ? "Miért — elrejtés" : "Miért")
    }
}

// MARK: - Napok: the day pager, then one day

private struct BuilderDaysView: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    @Binding var day: Int
    var pager = true
    var hero: AnyView? = nil
    let pick: (TechniquePick) -> Void
    /// The screen's width, measured outside the day (a wide row must not stretch the page).
    @State private var pageWidth: CGFloat = 0

    /// 0 = Monday, from the device's calendar: the pager marks today.
    private var todayIndex: Int { (Calendar.current.component(.weekday, from: .now) + 5) % 7 }

    var body: some View {
        let days = model.draft?.days ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                // Edge to edge: the day in the middle, its neighbours faint on both sides.
                if pager { DayPager(days: days,
                         minutes: { i in days[safe: i].map { $0.exercises.isEmpty ? 0 : (model.day(i)?.minutesEstimate ?? 0) } ?? 0 },
                         runningIndex: model.lockedDayIndex, todayIndex: todayIndex, selected: $day,
                         rename: { i, name in
                             guard var d = model.draft, d.renameDay(i, to: name) else { return false }
                             model.draft = d
                             return true
                         }) }
                BuilderDayCard(model: model, ui: ui, index: min(day, max(0, days.count - 1)), pageWidth: pageWidth, hero: hero, pick: pick)
            }
            .padding(.bottom, 24)
        }
        .scrollClipDisabled(hero != nil)
        .scrollIndicators(.hidden)
        .scrollDisabled(ui.dragging != nil)
        // A tap beside the card, too, closes an open ⋯ menu.
        .background { if ui.menuRow != nil { Color.clear.contentShape(Rectangle()).onTapGesture { ui.menuRow = nil } } }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
        .onChange(of: day) { ui.menuRow = nil }
    }
}

/// One day of the block as an editor (mezo-r36n9.116, spec §6.1; rows mezo-r36n9.138; restyled mezo-r36n9.288.28): the
/// summary (perc · gyakorlat · technika · sorozat, where the sets go), then one card a row — ≡ handle, name, gear, ⋯
/// menu, three cells (the sorozat stepper, ismétlés and tartalék always visible) and the technique pill; the add row;
/// the empty day; today's running day with its order, sets and technique still editable.
private struct BuilderDayCard: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    let index: Int
    let pageWidth: CGFloat
    var hero: AnyView? = nil
    let pick: (TechniquePick) -> Void
    @State private var heights: [String: CGFloat] = [:]
    @State private var dragBase: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The page's side margin and the row card's inner padding.
    private static let margin: CGFloat = 16, inset: CGFloat = 14
    /// The smaller iPhones (375 pt): the cells' numerals and words a size smaller, the gaps tighter.
    private var narrow: Bool { pageWidth > 0 && pageWidth - 2 * (Self.margin + Self.inset) - 28 < 300 }

    var body: some View {
        if let draft = model.draft, draft.days.indices.contains(index) {
            let day = draft.days[index]
            let evaluation = model.day(index)
            let locked = model.lockedDayIndex == index
            VStack(alignment: .leading, spacing: VK.gap) {
                if let hero {
                    // The Egyedi edzés hero (mezo-r36n9.352) — head and the day's summary on the page's hero panel, no card.
                    VStack(alignment: .leading, spacing: 22) {
                        hero
                        summaryBody(draft, day, evaluation, locked: locked, inHero: true)
                    }
                    .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 26)
                    .background { VKHeroPanel(tone: .terheles) }
                    .padding(.horizontal, -Self.margin)
                    .padding(.bottom, 8)
                    .modifier(DayEditMenuBackdrop(ui: ui))
                } else {
                summary(draft, day, evaluation, locked: locked)
                    .modifier(DayEditMenuBackdrop(ui: ui))
                }
                if !day.exercises.isEmpty {
                    Text("Gyakorlatok · \(day.exercises.count)").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        .padding(.top, 4).accessibilityAddTraits(.isHeader)
                }
                rows(draft, day, evaluation, locked: locked)
            }
            .padding(.horizontal, Self.margin)
        }
    }

    // MARK: summary

    private func summary(_ draft: BlockDraft, _ day: DraftDay, _ evaluation: WireDayEvaluation?, locked: Bool) -> some View {
        summaryBody(draft, day, evaluation, locked: locked, inHero: false)
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass(radius: VK.cardRadius) }
    }

    private func summaryBody(_ draft: BlockDraft, _ day: DraftDay, _ evaluation: WireDayEvaluation?, locked: Bool, inHero: Bool) -> some View {
        let sets = EditorRules.daySets(day)
        let warnings = EditorRules.warnings(day).count
        return VStack(alignment: .leading, spacing: 14) {
            if day.exercises.isEmpty {
                Text(inHero ? "Adj hozzá gyakorlatokat — a sorozatot, az ismétlést és a technikát gyakorlatonként állítod."
                            : "Pihenőnap — ha gyakorlatot teszel rá, edzésnap lesz.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            } else {
                // Always the four facts, with the drawn icons; the sorozat turns amber above 22 a day.
                HStack(spacing: 0) {
                    fact("timer", "kb. \(evaluation?.minutesEstimate ?? 0)", "perc")
                    fact("dumbbell.fill", "\(day.exercises.count)", "gyakorlat")
                    fact("bolt.fill", "\(model.draft?.techniqueCount(index) ?? 0)", "technika")
                    fact("chart.bar.fill", "\(sets)", "sorozat", warn: EditorRules.dayTooHeavy(day))
                }
                if (evaluation?.sportSameDay == true && !inHero) || warnings > 0 {
                    HStack(spacing: 6) {
                        if evaluation?.sportSameDay == true, !inHero { PlanPill("aznap sport is", mark: .spark) }
                        if warnings > 0 {
                            Text("\(warnings) túl sok beállítás").font(.caption.weight(.semibold)).foregroundStyle(PlanInk.warn)
                                .padding(.horizontal, 9).frame(minHeight: 24).background(Capsule().fill(PlanInk.fill.opacity(0.18)))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                Rectangle().fill(VK.hairline).frame(height: 0.5)
                muscleSplit(day)
            }
            if locked { lockLine }
            if !draft.techniquesEnabled, day.exercises.contains(where: { $0.stable && $0.judged }) {
                Text("A technikák ki vannak kapcsolva ebben a mezociklusban. A Mezociklus fülön bekapcsolhatod.")
                    .font(.caption).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func fact(_ symbol: String, _ value: String, _ label: String, warn: Bool = false) -> some View {
        VStack(spacing: 6) {
            edzesIcon(symbol, hue: VK.terheles, size: 15).frame(width: 34, height: 34)
            Text(value).font(.headline.monospacedDigit()).foregroundStyle(warn ? PlanInk.warn : VK.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption2).foregroundStyle(VK.ink3)
        }
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(label)\(warn ? ", túl sok" : "")")
    }

    /// Where the day's sets go, per muscle; a muscle past the session cap turns amber with the reason.
    private func muscleSplit(_ day: DraftDay) -> some View {
        var counts: [String: Int] = [:]
        for e in day.exercises where e.counts { counts[e.muscle, default: 0] += e.sets }
        let split = counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
        let cap = EditorRules.maxSetsPerMuscleSession
        return VStack(spacing: 8) {
            ForEach(split, id: \.key) { part in
                let over = part.value > cap
                HStack(spacing: 10) {
                    Text(SubMuscles.groupName(part.key)).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
                        .lineLimit(1).minimumScaleFactor(0.8).frame(width: 96, alignment: .leading)
                    GeometryReader { g in
                        Capsule().fill(VK.track).overlay(alignment: .leading) {
                            Capsule().fill(over ? PlanInk.warn : PlanInk.accent)
                                .frame(width: g.size.width * CGFloat(min(part.value, 10)) / 10)
                        }
                    }
                    .frame(height: 6)
                    Text("\(part.value)").font(.footnote.monospacedDigit().weight(.semibold))
                        .foregroundStyle(over ? PlanInk.warn : VK.ink2).frame(width: 22, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(SubMuscles.groupName(part.key)): \(part.value) sorozat\(over ? ", túl sok egy edzésre" : "")")
                if over {
                    Text("Egy edzésen izmonként \(cap) sorozat fölött a többlet már nem hasznos; tedd át egy másik napra.")
                        .font(.caption2).foregroundStyle(PlanInk.warn).frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var lockLine: some View {
        HStack(alignment: .top, spacing: 10) {
            PlanMark(.timer, color: PlanInk.accent, size: 18).padding(.top, 1)
            Text("Ezen a napon most fut az edzésed. A sorrendet, a sorozatokat és a technikát most is átírhatod, a futó edzés követi — gyakorlatot hozzáadni, cserélni vagy törölni utána lehet.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.fg.opacity(0.08)))
    }

    private func rows(_ draft: BlockDraft, _ day: DraftDay, _ evaluation: WireDayEvaluation?, locked: Bool) -> some View {
        let deleted = ui.deleted.flatMap { $0.day == index ? $0 : nil }
        // Cap warnings address the evaluated line-up: hidden until the fresh evaluation after a move lands.
        let capped = model.indicesFresh ? Set((evaluation?.exerciseCapWarnings ?? []).map(\.exerciseIndex)) : []
        let warned = Dictionary(grouping: EditorRules.warnings(day).compactMap { w in w.exerciseId.map { ($0, w) } }, by: \.0)
        return VStack(spacing: 10) {
            ForEach(Array(day.exercises.enumerated()), id: \.element.id) { e, exercise in
                VStack(spacing: 6) {
                    if let deleted, deleted.index == e { undoLine(deleted.row.name) }
                    row(draft, exercise, e, capped: capped.contains(e), warnings: (warned[exercise.id] ?? []).map(\.1), locked: locked)
                }
                .modifier(DayEditMenuBackdrop(ui: ui, active: ui.menuRow != exercise.id))
                .zIndex(ui.dragging == exercise.id || ui.menuRow == exercise.id ? 2 : 0)
            }
            if let deleted, deleted.index >= day.exercises.count { undoLine(deleted.row.name) }
            if !locked { addRow.modifier(DayEditMenuBackdrop(ui: ui)) }
        }
    }

    // MARK: one row — ≡ icon name gear ⋯ · sorozat · ismétlés · tartalék · the technique pill

    @ViewBuilder private func row(_ draft: BlockDraft, _ exercise: DraftExercise, _ e: Int, capped: Bool,
                                  warnings: [DayWarning], locked: Bool) -> some View {
        let lifted = ui.dragging == exercise.id
        let menuOpen = ui.menuRow == exercise.id
        let warned = capped || !warnings.isEmpty
        // A running day (`locked`) keeps its rows editable — order, sets, reps, reserve, technique all save in
        // place and reach the running workout (owner, 2026-11-23); only add, swap and delete wait, because those
        // would change the rows the logged sets point at.
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                handle(exercise)
                edzesIcon("dumbbell.fill", hue: VK.terheles, size: 12).frame(width: 28, height: 28).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(exercise.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                    if exercise.counts, exercise.type != "plyo" {
                        Text(SubMuscles.name(exercise.muscleKey)).font(.caption).foregroundStyle(VK.ink3).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { ui.menuRow = nil; ui.sheet = .settings(exercise.id) }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Beállítások")
                .accessibilityAction { ui.menuRow = nil; ui.sheet = .settings(exercise.id) }
                gear(exercise)
                dots(exercise)
            }
            cells(draft, exercise, e, capped: capped, warnings: warnings, locked: locked)
            ForEach(Array(warnings.enumerated()), id: \.offset) { _, w in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(PlanInk.warn)
                    Text(w.text).font(.caption).foregroundStyle(PlanInk.warn).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
            pills(draft, exercise, e, locked: locked)
        }
        .padding(Self.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass(radius: 20) }
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(PlanInk.warn.opacity(warned ? 0.55 : 0), lineWidth: 1.2))
        .shadow(color: lifted ? VK.shade(0.5) : .clear, radius: 18, y: 10)
        .scaleEffect(lifted && !reduceMotion ? 1.03 : 1)
        .offset(y: lifted ? ui.dragOffset : 0)
        .zIndex(lifted || menuOpen ? 2 : 0)
        .transaction { if lifted { $0.animation = nil } }
        .onGeometryChange(for: CGFloat.self) { $0.size.height + 10 } action: { heights[exercise.id] = $0 }
        .overlay(alignment: .topTrailing) {
            if menuOpen { menu(exercise, locked: locked).offset(y: 52).transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .topTrailing))) }
        }
    }

    /// The gear next to ⋯: the exercise's settings (sorozat and tartalék wheels, the rep ranges).
    private func gear(_ exercise: DraftExercise) -> some View {
        Button { ui.menuRow = nil; ui.sheet = .settings(exercise.id) } label: {
            Image(systemName: "gearshape.fill").font(.subheadline).foregroundStyle(VK.ink2)
                .frame(width: 34, height: 34).background(Circle().fill(VK.fg.opacity(0.06)))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Beállítások: \(exercise.name)")
    }

    /// Three equal cells: the sorozat cell is itself the stepper; ismétlés and tartalék always show their values and open
    /// the settings. A hue dot in the corner marks a value he set himself; a warned value and 0 tartalék are amber.
    private func cells(_ draft: BlockDraft, _ exercise: DraftExercise, _ e: Int, capped: Bool, warnings: [DayWarning],
                       locked: Bool) -> some View {
        let recommended = RepRange.recommended(style: exercise.ownStyle ?? draft.style, main: exercise.type == "compound")
        let atRecommended = exercise.repMin == recommended.min && exercise.repMax == recommended.max
        let open = { ui.menuRow = nil; ui.sheet = .settings(exercise.id) }
        return HStack(spacing: narrow ? 6 : 8) {
            BuilderSetCell(value: exercise.sets, name: exercise.name, own: exercise.overrides.contains("workingSets"),
                           warn: capped || warnings.contains { $0.kind == .sets }, narrow: narrow, locked: false,
                           down: { ui.menuRow = nil; model.draft?.step(day: index, exercise: e, by: -1) },
                           up: { ui.menuRow = nil; model.draft?.step(day: index, exercise: e, by: 1) })
            BuilderValueCell(value: "\(exercise.repMin)–\(exercise.repMax)", word: atRecommended ? "ismétlés · ajánlott" : "ismétlés",
                             own: exercise.overrides.contains("repRange"), warn: warnings.contains { $0.kind == .reps },
                             narrow: narrow, edit: open)
            BuilderValueCell(value: dayEditReserve(exercise.targetRIR), word: "tartalék",
                             own: exercise.overrides.contains("targetRir"), warn: exercise.targetRIR == 0, narrow: narrow,
                             edit: open)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The jump's quiet note and the one technique/challenge chip; wraps on the small iPhones.
    @ViewBuilder private func pills(_ draft: BlockDraft, _ exercise: DraftExercise, _ e: Int, locked: Bool) -> some View {
        let jump = !(exercise.counts && exercise.type != "plyo")
        let technique = exercise.judged && draft.techniquesEnabled
        if jump || technique {
            NKFlowRow(spacing: 6, rowSpacing: 6) {
                if jump {
                    Text("ugrás · nem számít a sorozatokba").font(.caption).foregroundStyle(VK.ink2)
                        .lineLimit(1).fixedSize()
                        .padding(.vertical, 4)
                }
                if technique {
                    // One pill, whatever is chosen: the row keeps its height when he picks (owner, 2026-11-19).
                    BuilderTechniqueChip(exercise: exercise) { ui.menuRow = nil; pick(TechniquePick(day: index, exercise: e)) }
                }
            }
        }
    }

    // MARK: ≡ handle — three drawn bars, no symbol

    private func handle(_ exercise: DraftExercise) -> some View {
        VStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { _ in Capsule().fill(VK.fg.opacity(0.45)).frame(width: 16, height: 2) }
        }
        .frame(width: 20, height: 44)
        .contentShape(Rectangle())
        .highPriorityGesture(drag(exercise))
        .accessibilityLabel("Áthelyezés")
        .accessibilityHint("Húzd fel vagy le a sorrendhez")
        .accessibilityActions {
            Button("Feljebb") { moveBy(exercise, -1) }
            Button("Lejjebb") { moveBy(exercise, 1) }
        }
    }

    /// One place up or down (VoiceOver), with `onMove` meaning.
    private func moveBy(_ exercise: DraftExercise, _ delta: Int) {
        guard let rows = model.draft?.days[safe: index]?.exercises, let i = rows.firstIndex(where: { $0.id == exercise.id }) else { return }
        if delta < 0, i > 0 { model.draft?.move(day: index, from: [i], to: i - 1); ui.structuralEdit(day: index) }
        if delta > 0, i + 1 < rows.count { model.draft?.move(day: index, from: [i], to: i + 2); ui.structuralEdit(day: index) }
    }

    private func drag(_ exercise: DraftExercise) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { g in
                if ui.dragging != exercise.id { ui.dragging = exercise.id; dragBase = 0; ui.menuRow = nil }
                var offset = g.translation.height - dragBase
                guard let rows = model.draft?.days[safe: index]?.exercises,
                      let i = rows.firstIndex(where: { $0.id == exercise.id }) else { return }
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

    // MARK: ⋯ menu — three drawn dots, no symbol

    private func dots(_ exercise: DraftExercise) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { ui.menuRow = ui.menuRow == exercise.id ? nil : exercise.id }
        } label: {
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { _ in Circle().fill(VK.fg.opacity(0.75)).frame(width: 4, height: 4) }
            }
            .frame(width: 30, height: 44)
            .background { if ui.menuRow == exercise.id { Circle().fill(VK.fg.opacity(0.14)).frame(width: 32, height: 32) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("További lehetőségek")
    }

    private func menu(_ exercise: DraftExercise, locked: Bool = false) -> some View {
        VStack(spacing: 0) {
            // Swap and delete wait while the day's workout runs (the server refuses them); settings do not.
            if !locked {
                menuItem("Csere") { ui.menuRow = nil; ui.sheet = .swap(exercise.id) }
                Rectangle().fill(VK.fg.opacity(0.08)).frame(height: 0.5)
            }
            menuItem("Beállítások") { ui.menuRow = nil; ui.sheet = .settings(exercise.id) }
            if !locked {
                Rectangle().fill(VK.fg.opacity(0.08)).frame(height: 0.5)
                menuItem("Törlés", color: VK.worse) {
                    withAnimation(reduceMotion ? nil : .snappy) { delete(exercise) }
                }
            }
        }
        .frame(width: 200)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.ground)
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.fg.opacity(0.08))))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(VK.fg.opacity(0.14), lineWidth: 0.5))
        .shadow(color: VK.shade(0.45), radius: 20, y: 10)
    }

    private func delete(_ exercise: DraftExercise) {
        ui.menuRow = nil
        guard let at = model.draft?.locate(exercise.id), let row = model.draft?.remove(day: at.day, at: at.index) else { return }
        ui.deleted = (row, at.day, at.index)
    }

    private func menuItem(_ title: String, color: Color = VK.ink, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).planFont(16, .medium).foregroundStyle(color)
                Spacer()
            }
            .padding(.horizontal, 16).frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: undo + add

    private func undoLine(_ name: String) -> some View {
        HStack(spacing: 6) {
            Text("\(name) törölve").planFont(14).foregroundStyle(VK.ink2).lineLimit(1).truncationMode(.middle)
            Text("·").planFont(14).foregroundStyle(VK.ink3)
            Button("visszavonom") {
                withAnimation(reduceMotion ? nil : .snappy) {
                    if let d = ui.deleted { model.draft?.insert(day: d.day, d.row, at: d.index) }
                    ui.deleted = nil
                }
            }
            .buttonStyle(.plain).font(.system(size: 14, weight: .semibold))
            .foregroundStyle(VK.ink).underline()
            Spacer(minLength: 0)
        }
        .frame(minHeight: 48)
        .transition(.opacity)
    }

    private var addRow: some View {
        Button { ui.menuRow = nil; ui.sheet = .add(index) } label: {
            HStack(spacing: 12) {
                Text("+").planFont(19, .medium).foregroundStyle(PlanInk.accent)
                    .frame(width: 34, height: 34)
                    .background(Circle().strokeBorder(PlanInk.accent.opacity(0.6), lineWidth: 1))
                Text("Gyakorlat hozzáadása").planFont(16, .medium).foregroundStyle(VK.ink2)
                Spacer()
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The technique of one exercise as a pill he taps to change — or the reason there is none to pick.
private struct BuilderTechniqueChip: View {
    let exercise: DraftExercise
    /// Opens the picker.
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 5) {
                PlanMark(exercise.techniqueLockLabel == nil
                    ? (exercise.challenge ? .flag : Self.mark(exercise.technique)) : .shield,
                    color: color, size: 13)
                Text(exercise.techniqueLockLabel ?? label).planFont(12, .medium).foregroundStyle(color)
                    .lineLimit(1).minimumScaleFactor(0.8)
                if exercise.pickedByBoop {
                    Text("Boop").planFont(9, .semibold, design: .monospaced)
                        .foregroundStyle(VK.onHue)
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Capsule().fill(PlanInk.accent))
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(VK.fg.opacity(0.09)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(exercise.techniqueLockLabel ?? label)\(exercise.pickedByBoop ? ", Boop javaslata" : ""). Koppints a részletekhez.")
    }

    private var label: String {
        switch (exercise.technique, exercise.challenge) {
        case (.none, false): return "+ technika vagy kihívás"
        case (.none, true): return "Kihívás a végén"
        case (let t, false): return t.name
        case (let t, true): return "\(t.name) + kihívás"
        }
    }

    private var color: Color {
        if exercise.technique != .none { return PlanInk.accent }
        if exercise.techniqueLockLabel != nil { return VK.fg.opacity(0.4) }
        return exercise.challenge ? PlanInk.warn : VK.fg.opacity(0.55)
    }

    static func mark(_ technique: SetTechnique) -> PlanMark.Kind {
        switch technique {
        case .none: .keep
        case .restDrop: .timer
        case .drop: .drop
        case .myo, .restPause: .myo
        case .partials: .partials
        case .topPause: .timer
        }
    }
}

/// The cells' shared face: a soft glass tile, the hue dot in the corner for a value he set himself.
private struct BuilderCellFace: ViewModifier {
    var own = false
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VK.fg.opacity(0.07)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(VK.fg.opacity(0.09), lineWidth: 0.5))
            .overlay(alignment: .topTrailing) {
                if own { Circle().fill(PlanInk.accent).frame(width: 6, height: 6).padding(7).accessibilityHidden(true) }
            }
    }
}

/// The sorozat cell is itself the stepper (1–8): its left half is −, its right half is + (each ≥ 44 pt even at
/// 375 pt), the marks on the edges, the numeral and the word in the middle. Read-only on a locked day.
private struct BuilderSetCell: View {
    let value: Int
    let name: String
    var own = false
    var warn = false
    let narrow: Bool
    let locked: Bool
    let down: () -> Void
    let up: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if !locked {
                HStack(spacing: 0) {
                    half("−", .leading, "Kevesebb sorozat", down)
                    half("+", .trailing, "Több sorozat", up)
                }
            }
            VStack(spacing: 1) {
                Text("\(value)").planFont(narrow ? 20 : 22, .medium).foregroundStyle(warn ? PlanInk.warn : VK.ink)
                    .contentTransition(.numericText())
                Text("sorozat").planFont(narrow ? 10 : 11).foregroundStyle(VK.ink2)
            }
            .allowsHitTesting(false)
        }
        .modifier(BuilderCellFace(own: own))
        .opacity(locked ? 0.7 : 1)
        .sensoryFeedback(.impact(weight: .light), trigger: value)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(name), \(value) sorozat\(own ? ", te állítottad" : "")")
        .modifier(BuilderAdjustable(enabled: !locked, down: down, up: up))
    }

    private func half(_ mark: String, _ edge: Alignment, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button { withAnimation(reduceMotion ? nil : .snappy) { action() } } label: {
            Text(mark).planFont(narrow ? 15 : 17, .medium).foregroundStyle(VK.ink2)
                .frame(width: narrow ? 20 : 24, height: narrow ? 20 : 24)
                .background(Circle().fill(VK.fg.opacity(0.10)))
                .padding(.horizontal, narrow ? 5 : 7)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: edge)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue("\(value)")
    }
}

/// VoiceOver's swipe up / down on the sorozat cell — only where it can be edited.
private struct BuilderAdjustable: ViewModifier {
    let enabled: Bool
    let down: () -> Void
    let up: () -> Void
    func body(content: Content) -> some View {
        if enabled {
            content.accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: up()
                case .decrement: down()
                @unknown default: break
                }
            }
        } else {
            content
        }
    }
}

/// The ismétlés or tartalék cell: big numeral, the word written out under it, a tiny chevron when a tap opens its
/// editor (none on a locked day).
private struct BuilderValueCell: View {
    let value: String
    let word: String
    var own = false
    var warn = false
    let narrow: Bool
    let edit: (() -> Void)?

    var body: some View {
        if let edit {
            Button(action: edit) { face }
                .buttonStyle(.plain)
                .accessibilityHint("Koppints az átállításhoz")
        } else {
            face
        }
    }

    private var face: some View {
        VStack(spacing: 1) {
            Text(value).planFont(narrow ? 20 : 22, .medium).foregroundStyle(warn ? PlanInk.warn : VK.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 3) {
                Text(word).planFont(narrow ? 10 : 11).foregroundStyle(VK.ink2).lineLimit(2).minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
                if edit != nil {
                    Image(systemName: "chevron.down").font(.system(size: narrow ? 7 : 8, weight: .bold))
                        .foregroundStyle(VK.ink3)
                }
            }
        }
        .padding(.horizontal, 6).padding(.vertical, 8)
        .modifier(BuilderCellFace(own: own))
        .opacity(edit == nil ? 0.7 : 1)
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(word)\(own ? ", te állítottad" : "")")
    }
}

// MARK: - Blokk: the whole block

private struct BuilderBlockView: View {
    let model: BlockBuilderModel
    var lockedWeeks: Int?
    let openWhy: (String) -> Void
    /// Leaving „Két sorozat bukásig" keeps every exercise at its two sets — he is asked before.
    @State private var leavingAllout: BlockStyle?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let path = model.evaluation?.path ?? []
        let peak = Double(path.map(\.total).max() ?? 1)
        let draft = model.draft
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Az első hét a te terved. Innen a Hangsúly izmok hetente nőnek a sávjuk tetejéig, a Tartás marad, az utolsó hét könnyített.")
                    .planFont(14).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)

                if let lockedWeeks {
                    HStack(spacing: 12) {
                        Text("\(lockedWeeks)").font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("hét — a Rutinod hossza").font(.headline).foregroundStyle(VK.ink)
                            Text("A mezociklus pontosan addig tart, ameddig a Rutin. A hosszt a Cél lépésnél állítod.").font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                } else {
                    WeeksEditor(model: model)
                }
                styleChoice(draft)
                if lockedWeeks == nil { minutesChoice }
                switches(draft)

                PlanCard("Hétről hétre", trailing: "\(path.count) hét") {
                VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(path, id: \.week) { w in
                        let rest = w.phase == "Deload"
                        VStack(spacing: 6) {
                            Text("\(w.total)").planFont(15, .semibold).foregroundStyle(VK.ink).contentTransition(.numericText())
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(rest ? AnyShapeStyle(VK.fg.opacity(0.06)) : AnyShapeStyle(LinearGradient(colors: [PlanInk.accent, PlanInk.accent.opacity(0.45)], startPoint: .top, endPoint: .bottom)))
                                .overlay { if rest { RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PlanInk.accent.opacity(0.7), style: StrokeStyle(lineWidth: 1.2, dash: [4, 4])) } }
                                .frame(height: max(8, CGFloat(110 * Double(w.total) / peak)))
                            Text("\(w.week). hét").planFont(11, .medium).foregroundStyle(VK.ink2).lineLimit(1).minimumScaleFactor(0.7)
                            Text(phaseName(w.phase)).planFont(9, design: .monospaced).foregroundStyle(VK.ink3).lineLimit(1).minimumScaleFactor(0.7)
                            let on = techniqueWeek(w, draft)
                            PlanMark(on ? .drop : .keep, color: on ? PlanInk.accent : VK.fg.opacity(0.25), size: 14)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(w.week). hét, \(phaseName(w.phase)), \(w.total) sorozat\(techniqueWeek(w, draft) ? ", technikákkal" : "")")
                    }
                }
                .padding(.top, 4)

                NKFlowRow(spacing: 8, rowSpacing: 8) {
                    if draft?.techniquesEnabled == true {
                        PlanPill("minden terhelő héten technika", color: PlanInk.accent, mark: .drop)
                        PlanPill("a könnyített héten nincs", mark: .keep)
                    } else {
                        PlanPill("technikák kikapcsolva", mark: .keep)
                    }
                }
                }
                }

                if lockedWeeks == nil {
                PlanCard("Izmonként") {
                VStack(spacing: 0) {
                    ForEach(Array(model.bandedMuscles.enumerated()), id: \.element.muscle) { i, m in
                        if i > 0 { Rectangle().fill(VK.fg.opacity(0.07)).frame(height: 0.5) }
                        let values = path.map { $0.muscles[m.muscle] ?? 0 }
                        let top = Double(max(1, values.max() ?? 1))
                        Button { openWhy(m.muscle) } label: {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(SubMuscles.groupName(m.muscle)).planFont(15, .medium).foregroundStyle(VK.ink2)
                                PlanTierPill(tier: draft?.tier(m.muscle) ?? .grow)
                            }
                            .frame(width: 104, alignment: .leading)
                            HStack(alignment: .bottom, spacing: 4) {
                                ForEach(Array(values.enumerated()), id: \.offset) { w, v in
                                    let rest = path[w].phase == "Deload"
                                    VStack(spacing: 3) {
                                        Text("\(v)").planFont(11, .medium, design: .monospaced)
                                            .foregroundStyle(w > 0 && !rest && v > values[w - 1] ? PlanInk.accent : VK.fg.opacity(0.6))
                                        RoundedRectangle(cornerRadius: 3).fill(rest ? VK.fg.opacity(0.22) : PlanInk.accent.opacity(0.75))
                                            .frame(height: CGFloat(4 + 26 * Double(v) / top))
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            }
                            .frame(height: 50, alignment: .bottom)
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(VK.ink3)
                        }
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(SubMuscles.groupName(m.muscle)): \(values.map(String.init).joined(separator: ", ")) sorozat hetente")
                        .accessibilityHint("Megmutatja, miért ennyi")
                        .accessibilityAddTraits(.isButton)
                    }
                }
                }
                }
            }
            .padding(.horizontal, 20).padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
    }

    private func styleChoice(_ draft: BlockDraft?) -> some View {
        PlanCard("Edzésmód · az egész blokkra") {
        VStack(alignment: .leading, spacing: 10) {
            // One column at the accessibility sizes: two squeezed tiles broke their names and lines.
            LazyVGrid(columns: dynamicTypeSize.isAccessibilitySize ? [GridItem(.flexible())]
                                                                  : [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                ForEach(BlockStyle.allCases, id: \.self) { item in
                    let on = draft?.style == item
                    Button {
                        if draft?.style == .allout, item != .allout { leavingAllout = item }
                        else { withAnimation(.snappy) { model.draft?.style = item } }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                PlanMark(mark(item), color: on ? VK.ground : PlanInk.accent, size: 20)
                                Spacer()
                                if on { PlanMark(.check, color: VK.ground, size: 16) }
                            }
                            Text(item.name).planFont(15, .semibold).foregroundStyle(on ? VK.ground : VK.ink)
                                .lineLimit(1).minimumScaleFactor(0.75)
                            Text(item.line).planFont(11).foregroundStyle(on ? VK.ground.opacity(0.75) : VK.fg.opacity(0.55))
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
                        // Inside a section card: the faint inner fill, the chosen one in the hue (no glass on glass).
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(VK.fg.opacity(0.06)))
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(on ? AnyShapeStyle(PlanInk.accent) : AnyShapeStyle(.clear)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            Text(draft?.style == nil
                 ? "Most nincs edzésmód: a gyakorlatok a saját beállításukkal mennek. Ha választasz, az egész mezociklusra érvényes lesz."
                 : "Egy gyakorlatnál az eltérő beállítás megmarad.")
                .planFont(11).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
        }
        }
        .sensoryFeedback(.selection, trigger: draft?.style)
        .confirmationDialog("A sorozatok kettőn maradnak", isPresented: Binding(get: { leavingAllout != nil }, set: { if !$0 { leavingAllout = nil } }),
                            titleVisibility: .visible) {
            Button("Váltok") { if let s = leavingAllout { withAnimation(.snappy) { model.draft?.style = s } }; leavingAllout = nil }
            Button("Mégsem", role: .cancel) { leavingAllout = nil }
        } message: {
            Text("A „Két sorozat bukásig” módban minden gyakorlat két sorozatos. Váltás után is kettőn maradnak — a Napok fülön vagy az „Igazítsd a sávba” gombbal emelheted vissza őket.")
        }
    }

    /// How long a session may last (mezo-r36n9.113): the evaluator's capacity, the heti keret line under the head.
    /// Not saved with the block; „Nincs" hides the keret.
    private var minutesChoice: some View {
        PlanCard("Meddig tarthat egy edzés") {
            HStack(spacing: 6) {
                // A target outside the choices (an intake fix's 105) shows as its own, selected pill.
                ForEach(Array(Set(NewBlockModel.minuteChoices + [model.minutesTarget].compactMap { $0 })).sorted(), id: \.self) { m in
                    minutesPill("\(m)", sub: "perc", on: model.minutesTarget == m) { model.minutesTarget = m }
                }
                minutesPill("Nincs", sub: nil, on: model.minutesTarget == nil) { model.minutesTarget = nil }
            }
        }
        .sensoryFeedback(.selection, trigger: model.minutesTarget)
    }

    private func minutesPill(_ text: String, sub: String?, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(text).planFont(16, .medium).foregroundStyle(on ? VK.ground : VK.ink).lineLimit(1).minimumScaleFactor(0.7)
                if let sub { Text(sub).planFont(10, design: .monospaced).foregroundStyle(on ? VK.ground.opacity(0.7) : VK.fg.opacity(0.5)) }
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(on ? VK.fg : VK.fg.opacity(0.09)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// The block's two switches: techniques, and who approves the week.
    private func switches(_ draft: BlockDraft?) -> some View {
        PlanCard("Kapcsolók") {
        VStack(spacing: 0) {
            toggleRow(title: "Technikák", text: "Pihenős drop, drop set, myo set és félismétlés a stabil gyakorlatok utolsó sorozatán.",
                      isOn: Binding(get: { model.draft?.techniquesEnabled ?? false }, set: { model.draft?.techniquesEnabled = $0 }))
            // The weekly review belongs to a running mezociklus; a template does not carry it (mezo-r36n9.177).
            if !model.isTemplate {
                Rectangle().fill(VK.fg.opacity(0.07)).frame(height: 0.5)
                toggleRow(title: "A heti javaslatot én hagyom jóvá",
                          text: "Bekapcsolva hétfőn átnézed, mi változna. Kikapcsolva magától életbe lép.",
                          isOn: Binding(get: { model.draft?.reviewMode == .manual }, set: { model.draft?.reviewMode = $0 ? .manual : .auto }))
            }
        }
        }
    }

    private func toggleRow(title: String, text: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).planFont(15, .medium).foregroundStyle(VK.ink)
                Text(text).planFont(12).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(PlanInk.accent)
        .padding(.vertical, 12)
    }

    private func phaseName(_ phase: String) -> String {
        switch phase {
        case "MEV": "Alap"
        case "MAV": "Építés"
        case "MRV": "Csúcs"
        case "Deload": "Pihenő"
        default: phase
        }
    }

    /// Does this week carry techniques? The planner's own count when it sends one, else the owner's rule: every
    /// loading week while the switch is on, never the deload.
    private func techniqueWeek(_ w: WirePathWeek, _ draft: BlockDraft?) -> Bool {
        if let n = w.techniques { return n > 0 }
        return draft?.techniquesEnabled == true && w.phase != "Deload"
    }

    private func mark(_ style: BlockStyle) -> PlanMark.Kind {
        switch style {
        case .balanced: .target
        case .volume: .reps
        case .heavy: .weight
        case .allout: .flame
        }
    }
}

