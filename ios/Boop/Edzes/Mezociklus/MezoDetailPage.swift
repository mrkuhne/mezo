import SwiftUI
import BoopCore
import BoopDesign

/// One mezociklus, looked at before anything happens (spec 2026-12-08 §7.3; the approved spike `SDetailPage`): a
/// template, a planned run or a closed run. Hero with the weeks, two fact cards, the closed run's report, the week's
/// days and what the muscles get. The bottom bar decides: Sablon Indítás / Szerkesztés / „…" Törlés; Tervezett
/// Indítás ma / Szerkesztés / Törlés; Lezárt Újrafuttatás / Zárójelentés / „…" Szerkesztés (its template) · Törlés.
struct MezoDetailPage: View {
    let card: MezoCard
    let model: MezociklusokModel
    let plan: PlanClient
    let hue: Hue
    let onBack: () -> Void
    let onStarted: (String) -> Void
    /// It is gone: the caller closes the page and says this line.
    var onDeleted: (String) -> Void = { _ in }
    @State var confirmStart = false
    @State var showReport = false
    @State private var editor: MezoEditorCover?
    @State var openingEditor = false
    @State var menu = false
    /// The week of an A–B block on screen; nil = the one he is in, else A.
    @State var pickedWeek: BlockWeek? = UserDefaults.standard.string(forKey: "previewBlokkHet").flatMap(BlockWeek.init(rawValue:))
    @Environment(\.dynamicTypeSize) var typeSize
    @State var deleting: MezoDeleteRequest?

    var closed: Bool { card.kind == .closed }
    var report: WireReport? { card.blockId.flatMap { model.reports[$0] } }

    @ViewBuilder private var face: some View {
        porcelainFace
    }

    var body: some View {
        face
        .vkScheme()
        .sheet(isPresented: $menu) { porcelainMenu }
        .confirmationDialog(closed ? "Újrafuttatod: \(card.title)?" : "Elindítod: \(card.title)?",
                            isPresented: $confirmStart, titleVisibility: .visible) {
            PCSystemButton(startTitle) { start() }
            PCSystemButton("Mégsem", role: .cancel) {}
        } message: {
            Text(startMessage)
        }
        .mezoDeleteConfirm($deleting, model: model) { ok, text in
            if ok { onDeleted(text) }
        }
        // by item, not `isPresented:` (an endless layout loop on a busy phone, mezo-r36n9.421.60)
        .navigationDestination(item: Binding(get: { showReport ? card.blockId.map(MezoReportRoute.init) : nil }, set: { showReport = $0 != nil })) { r in
            MezoReportPage(blockId: r.id, plan: plan, hue: hue) { showReport = false }.vkPage()
        }
        .navigationDestination(item: $editor) { cover in
            BlockBuilderPage(model: cover.model) { editor = nil; Task { await model.load() } }
                .pcOwnFoot()
                .vkPage()
        }
    }

// MARK: bottom bar

    /// yyyy-MM-dd when two alternating weeks wait for a Monday (mezo-r36n9.593).
    var startMonday: String? { if case .monday(let day) = model.starts(card) { day } else { nil } }

    /// A planned block of two alternating weeks has its Monday: until then there is nothing to tap.
    var waitsForMonday: String? { card.kind == .planned ? startMonday.map { "\(mezoFromText($0)) fut, a váltott hetek hétfőn kezdődnek." } : nil }

    var primaryTitle: String { card.kind == .closed ? "Újrafuttatás" : startTitle }

    private var startTitle: String {
        if startMonday != nil { return "Indítás hétfőtől" }
        return card.kind == .planned ? "Indítás ma" : "Indítás"
    }

    private var startMessage: String {
        guard let monday = startMonday else {
            guard let running = model.groups.running else { return "Ma indul, az 1. héttől." }
            return "A most \(running.kind == .paused ? "szünetelő" : "futó") „\(running.title)” lezárul, és megmarad a lezártak között."
        }
        let day = "\(mezoFromText(monday)) fut, a váltott hetek hétfőn kezdődnek."
        guard let running = model.groups.running else { return day }
        return running.kind == .paused ? day + " A szünetelő „\(running.title)” mellett nem indul el magától, akkor te indítod el."
            : day + " A most futó „\(running.title)” addig tart."
    }

    var deleteSub: String {
        switch card.kind {
        case .template: "A belőle futott mezociklusok megmaradnak"
        case .planned: "Még nem indult el, semmi nem vész el"
        default: "A naplózott edzéseid és rekordjaid megmaradnak"
        }
    }

    private func start() {
        Task {
            let started: WireBlock? = switch card.kind {
            case .template: await model.start(template: card)
            case .planned: await model.activate(planned: card)
            case .closed: await model.rerun(closed: card)
            case .running, .paused: nil
            }
            guard let started else { return }
            onStarted(started.status == "planned" ? "\(started.title) · \(mezoFromText(started.startDate ?? "")) fut" : "Elindult: \(started.title) · 1. hét")
        }
    }

    func openEditor() {
        openingEditor = true
        Task {
            if let m = await mezoEditor(for: card, plan: plan) { editor = MezoEditorCover(model: m) }
            openingEditor = false
        }
    }
}

/// The builder cover's item: the model rides on it (a model kept in separate state can be read as nil by a cover
/// built in the same update).
struct MezoEditorCover: Identifiable, Hashable {
    let id = UUID()
    let model: BlockBuilderModel
    static func == (a: MezoEditorCover, b: MezoEditorCover) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

private extension String {
}
