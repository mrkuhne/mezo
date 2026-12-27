import SwiftUI
import BoopCore
import BoopDesign

/// Mezociklusaim — the home of the mezociklus life cycle (mezo-r36n9.288.28, spec 2026-12-08 §7.1; the approved spike
/// `MezoEletutSpike`). One hero for the current run (fut / szünetel / csak tervezett / nincs), two small cards, the
/// Teendők tiles and a quiet Törlés. The „…" opens the library sheet. Every card opens the detail page; nothing starts
/// from a card. The sheets and covers it raises are its own, so the home works the same over the tab and in the preview.
struct MezoHomePage: View {
    let model: MezociklusokModel
    let plan: PlanClient
    let hue: Hue
    /// Boop javasol (the existing new-mezociklus flow) and the year plan live on the room; the home closes itself first.
    var canCreate = true
    let onBack: () -> Void
    /// A mezociklus started: the whole stack closes back to the tab with this line.
    let onStarted: (String) -> Void
    /// Something changed on the server (pause, resume, delete, edit …): the room re-reads.
    let onChanged: () -> Void
    @Environment(RutinHub.self) var rutin: RutinHub?
    @State var rutinLaunch: RutinLaunch?
    let onNewBlock: () -> Void
    let onYear: () -> Void

    private let vh = VKHue.terheles

    @State var pickedWeek: Int?
    @State var stat: MezoStat?
    @State var library = false
    @State var picker: MezoPickSheet.Kind?
    @State var open: MezoCard?
    @State private var editor: MezoEditorCover?
    @State var openingEditor = false
    @State var sheet: MezoSheet?
    @State private var reportId: String?
    @State var saveRunning: MezoCard?
    @State private var confirm: Confirm?
    @State var deleting: MezoDeleteRequest?
    @State private var toast: String?
    @State private var toastAction: String?
    @State private var undo: (() -> Void)?
    /// The new look's home shows the week's proposal and opens its review.
    @State var weekReview: WeekReviewModel?
    @State var reviewRoute: PMcReviewRoute?
    @State var reviewPlace: PMcReviewPlace = .waiting
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    struct Confirm: Identifiable {
        let id = UUID()
        let title: String
        let message: String
        let button: String
        let run: () -> Void
    }

    var today: Date { Date() }
    var state: MezoHomeState { mezoHomeState(model.groups, today: today) }
    var locked: Bool { model.busy || model.offline }

    var current: MezoCard? {
        switch state {
        case .running(let c), .paused(let c, _), .plannedOnly(let c): c
        case .empty: nil
        }
    }

    // MARK: body

    @ViewBuilder private var face: some View {
        porcelainFace
    }

    var body: some View {
        face
        .vkScheme()
        .vkToast($toast, action: toastAction) { undo?() }
        .task { await model.load() }
        .fullScreenCover(item: $rutinLaunch) { l in if let rutin { RutinWizardCover(launch: l, hub: rutin) { Task { await model.load() } } } }
        .sheet(item: $stat) { k in
            if let c = current {
                MezoStatSheet(kind: k, card: c, today: today, waiting: model.groups.upcoming.first)
                    .edzesSheetStyle()
            }
        }
        .sheet(isPresented: $library) {
            MezoLibrarySheet(groups: model.groups, reports: model.reports, hue: hue, canCreate: canCreate,
                             onSuggest: { library = false; after { onNewBlock() } },
                             onOpen: { m in library = false; after { open = m } },
                             onYear: { library = false; after { onYear() } })
                .edzesSheetStyle([.large])
        }
        .sheet(item: $picker) { kind in
            MezoPickSheet(kind: kind, groups: model.groups, reports: model.reports, hue: hue) { m in
                picker = nil; after { open = m }
            }
            .edzesSheetStyle([.large])
        }
        .sheet(item: $sheet) { s in
            Group {
                switch s {
                case .restart(let card):
                    MezoRestartSheet(card: card, model: model, hue: hue,
                                     onDone: { sheet = nil; show("Újraindítva · 1. hét"); onChanged() },
                                     onCancel: { sheet = nil })
                case .close(let card):
                    MezoCloseSheet(card: card, model: model, hue: hue,
                                   onClosed: { closed in
                                       sheet = nil
                                       onChanged()
                                       // The sheet must be gone before a cover can come up over the page.
                                       after { reportId = closed.id }
                                   },
                                   onCancel: { sheet = nil })
                }
            }
            .vkSheetStyle([.large])
        }
        .confirmationDialog(confirm?.title ?? "", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }),
                            titleVisibility: .visible, presenting: confirm) { c in
            Button(c.button) { c.run() }
            Button("Mégsem", role: .cancel) {}
        } message: { c in Text(c.message) }
        .confirmationDialog("Felülírod a sablont?", isPresented: Binding(
            get: { saveRunning != nil }, set: { if !$0 { saveRunning = nil } }), titleVisibility: .visible,
                            presenting: saveRunning) { card in
            Button("Mentés a sablonba") {
                Task {
                    if await model.saveToTemplate(running: card) { show("A sablon frissült"); onChanged() }
                    else { show(model.lastError ?? MezociklusokModel.message(.server)) }
                }
            }
            Button("Mégsem", role: .cancel) {}
        } message: { card in
            Text("A „\(card.title)” sablon a mostani állapottal íródik felül. A későbbi indítások már így jönnek.")
        }
        .mezoDeleteConfirm($deleting, model: model) { ok, text in
            show(text)
            if ok { onChanged() }
        }
        .navigationDestination(item: $open) { card in
            MezoDetailPage(card: card, model: model, plan: plan, hue: hue,
                           onBack: { open = nil },
                           onStarted: { message in open = nil; onStarted(message) },
                           onDeleted: { text in open = nil; show(text); onChanged() })
                .vkPage()
        }
        .navigationDestination(item: $editor) { cover in
            BlockBuilderPage(model: cover.model) { editor = nil; Task { await model.load(); onChanged() } }
                .pcOwnFoot()
                .vkPage()
        }
        .navigationDestination(item: Binding(get: { reportId.map(MezoReportRoute.init) }, set: { reportId = $0?.id })) { r in
            MezoReportPage(blockId: r.id, plan: plan, hue: hue) { reportId = nil }
                .vkPage()
        }
    }

    // MARK: hero

    func currentWeek(_ c: MezoCard) -> Int {
        switch c.kind {
        case .running: c.currentWeek
        case .paused: c.pausedWeek ?? c.currentWeek
        default: 0
        }
    }

// MARK: actions

    /// Pause is instant; the toast offers the undo (a resume on the same day changes no date).
    func pause(_ c: MezoCard) {
        Task {
            guard await model.pause(running: c) != nil else { show(model.lastError ?? MezociklusokModel.message(.server)); return }
            onChanged()
            show("Szünetel. Folytatáskor ott folytatod, ahol abbahagytad.", action: "Visszavonás") {
                Task {
                    guard let p = model.groups.running, p.kind == .paused else { return }
                    if await model.resume(paused: p) != nil { show("Folytatódik a \(p.pausedWeek ?? p.currentWeek). héten"); onChanged() }
                    else { show(model.lastError ?? MezociklusokModel.message(.server)) }
                }
            }
        }
    }

    func askResume(_ c: MezoCard) {
        let week = c.pausedWeek ?? c.currentWeek
        var message = "A hetek a mai naptól folytatódnak, a \(week). héttől."
        if let end = MezociklusokModel.resumeEnd(paused: c, today: today) {
            message = "A vége így \(mezoShortDate(end))."
            if let next = model.groups.upcoming.first,
               let moved = MezociklusokModel.resumedPlannedStart(newEnd: end, planned: next) {
                message += " A tervezett „\(next.title)” \(mezoShortDate(moved).dropLast())-\(mezoSuffix(moved)) csúszik."
            }
        }
        confirm = Confirm(title: "Folytatod ott, ahol abbahagytad — a \(week). héten?", message: message, button: "Folytatás") {
            Task {
                if await model.resume(paused: c) != nil { show("Folytatódik a \(week). héten"); onChanged() }
                else { show(model.lastError ?? MezociklusokModel.message(.server)) }
            }
        }
    }

    /// Indítás ma of the planned run; the running or paused one closes first, so he is told.
    func askStart(_ c: MezoCard) {
        let message: String
        if let r = model.groups.running {
            message = "A most \(r.kind == .paused ? "szünetelő" : "futó") „\(r.title)” lezárul, és megmarad a lezártak között."
        } else {
            message = "Ma az 1. héttel kezdődik."
        }
        confirm = Confirm(title: "Elindítod: \(c.title)?", message: message, button: "Indítás ma") {
            Task {
                if let b = await model.activate(planned: c) { onStarted("Elindult: \(b.title) · 1. hét") }
                else { show(model.lastError ?? MezociklusokModel.message(.server)) }
            }
        }
    }

    func openEditor(_ c: MezoCard) {
        openingEditor = true
        Task {
            if let m = await mezoEditor(for: c, plan: plan) { editor = MezoEditorCover(model: m) }
            openingEditor = false
        }
    }

    private func show(_ text: String, action: String? = nil, undo: (() -> Void)? = nil) {
        toastAction = action
        self.undo = undo
        toast = text
    }

    /// A cover cannot rise over a sheet that is still going down.
    private func after(_ f: @escaping () -> Void) {
        Task { try? await Task.sleep(for: .milliseconds(450)); f() }
    }
}

/// „jan. 26." + „-ra" / „-re": the suffix follows how the day is said (a rövid forma csak a naptári nap).
private func mezoSuffix(_ iso: String) -> String {
    let d = Int(iso.suffix(2)) ?? 1
    // 1 → re/ra: „1-re", 2 → „2-re", 3 → „3-ra", 4 → „4-re", 5 → „5-re", 6 → „6-ra", 7 → „7-re", 8 → „8-ra", 9 → „9-re",
    // 10 → „10-re", 20 → „20-ra", 30 → „30-ra".
    let back: Bool = {
        let last = d % 10
        if last == 0 { return d != 10 }
        return [3, 6, 8].contains(last)
    }()
    return back ? "ra" : "re"
}

struct MezoReportRoute: Identifiable, Hashable {
    let id: String
}

extension MezoPickSheet.Kind: Identifiable {
    var id: String { self == .templates ? "templates" : "closed" }
}
