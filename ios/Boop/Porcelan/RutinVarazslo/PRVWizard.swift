import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 28 · Rutin varázsló (`mezo-r36n9.421.44`)
//
// The wizard that builds or changes a Rutin, in Atlas · Porcelán: full-screen step pages on the shared ground, one
// question a page (`PCStepPage`), the six chapters as a drawn bar, round back on the left, round „Bezárom" on the
// right, the one action at the bottom. The moves are `RTWizardFlow`'s, the numbers `RTModel`'s, the approve the same
// one server call: only the drawing is new. Steps deliberately carry no character; the informative pages between
// chapters, the loader and the finale do.

/// Whether the switch may open the new wizard. It stays false until every page exists in the new look (row 28b
/// brings the food and sleep chapters): a wizard half old and half new never reaches him. DEBUG `-prvReady YES`
/// opens it for review.
enum PRVReady {
    static var on: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "prvReady")
        #else
        false
        #endif
    }
}

struct PRVWizard: View {
    @State private var flow: RTWizardFlow
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    var videos: TechniqueVideoModel?
    /// He leaves half-way: the draft is already saved, the caller only dismisses.
    var close: () -> Void
    /// The Rutin is approved and the finale has played.
    var done: () -> Void
    @State private var memo = PRVMemo()
    @State private var leaving = false
    @State private var forward = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: RTModel, plan: PlanClient, videos: TechniqueVideoModel? = nil, startAt: Int? = nil,
         close: @escaping () -> Void = {}, done: @escaping () -> Void = {}) {
        _flow = State(initialValue: RTWizardFlow(model: model, plan: plan, startAt: startAt))
        self.videos = videos; self.close = close; self.done = done
    }

    var body: some View {
        ZStack {
            PCGround(lean: .pale).ignoresSafeArea()
            page
                .id(flow.index)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: flow.index)
        .onChange(of: flow.index, initial: true) { old, new in flow.indexChanged(from: old, to: new) }
        .task { await flow.model.load() }
        .environment(\.pcStepClose, PCStepClose {
            // nothing is filled on the first page: it closes at once, as today
            if flow.page == .intro { close() } else { leaving = true }
        })
        .confirmationDialog("Félbehagyod?", isPresented: $leaving, titleVisibility: .visible) {
            Button("Félbehagyom") { close() }
            Button("Folytatom", role: .cancel) {}
        } message: { Text("Ott folytatod, ahol abbahagytad.") }
        .sensoryFeedback(.error, trigger: flow.problem) { _, now in now != nil }
        .environment(flow.model)
        .environment(flow)
        .environment(memo)
        .environment(\.prvMove, PRVMove(next: { forward = true; flow.next(szokasok: szokasok) },
                                         back: { forward = false; flow.back() },
                                         go: { step in forward = false; flow.go(step) }))
        .vkScheme()
    }

    @ViewBuilder private var page: some View {
        switch flow.page {
        case .intro: PRVIntro()
        case .rolad: PRVRolad()
        case .ismerlek: PRVIsmerlek()
        case .cel: PRVCel()
        case .eletmod: PRVEletmod()
        case .edzes: PRVEdzes()
        case .sport: PRVSport()
        case .het: PRVHet()
        case .hangsuly: PRVHangsuly()
        case .program: PRVProgram()
        case .mezo: builderStep(.blokk, "Milyen legyen az edzés?", "Edzésmód és technikák. A hossza a Rutinodé, az izmok és a program a következő lépés.")
        case .napok: builderStep(.napok, "A napjaid", "Gyakorlatok, sorozatok, ismétlések — bármit átírhatsz.")
        case .izmok: builderStep(.izmok, "Az izmaid", "Így oszlik el a heti munka a választott hangsúlyok szerint.")
        case .jovahagy: PRVJovahagy()
        case .epitem: PRVBuilding()
        case .kesz: PRVKesz(done: done)
        case .arany: PRVArany()
        case .hatas: PRVHatas()
        case .etelKoz: PRVEtelKoz()
        case .etkezes: PRVEtkezes()
        case .celok: PRVCelok()
        case .kiegeszitok: PRVKiegeszitok()
        case .receptek: PRVReceptek()
        case .kamra: PRVKamra()
        case .menu: PRVMenu()
        case .alvasKoz: PRVAlvasKoz()
        case .alvas: PRVAlvas()
        case .lancaid: PRVLancaid()
        }
    }

    /// Steps 9–11 are the block builder's own page (row 21, Blokképítő): it opens as it is until that row rebuilds it.
    private func builderStep(_ mode: BlockBuilderPage.Mode, _ title: String, _ sub: String) -> some View {
        let move = PRVMove(next: { forward = true; flow.next(szokasok: szokasok) }, back: { forward = false; flow.back() }, go: { _ in })
        return BlockBuilderPage(model: flow.builder, initialMode: mode,
                                wizard: .init(step: flow.page.step ?? 0, eyebrow: "Mezociklus", title: title, sub: sub,
                                              weeks: Int(flow.model.weeks), back: move.back, next: move.next),
                                onClose: move.back)
            .environment(videos)
            .task(id: flow.builder.phase == .ready) {
                flow.builder.minutesTarget = [45, 60, 75, 90][flow.model.minutes]
                let w = Int(flow.model.weeks)
                if let d = flow.builder.draft, d.weeks != w { flow.builder.draft?.setWeeks(w, lightWeek: w, started: 0) }
            }
    }
}

/// The wizard's moves as the pages see them (the host knows which way the page slides).
struct PRVMove {
    var next: () -> Void = {}
    var back: () -> Void = {}
    var go: (RutinStep) -> Void = { _ in }
}

extension EnvironmentValues {
    @Entry var prvMove = PRVMove()
}

// MARK: - The step page of the wizard

/// One step: the chapter bar, the coloured overline (the chapter's clay mark and name), the question big, at most one
/// line of why, the controls, and the foot (`PRVFoot`). No character on a step.
struct PRVStep<Content: View, Foot: View>: View {
    let step: RutinStep
    let title: String
    var why: String?
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    @Environment(RTWizardFlow.self) private var flow
    @Environment(\.prvMove) private var move

    var body: some View {
        PCStepPage(nil, mark: PRVLines.mark(step, lancaidOn: flow.lancaidOn()), onBack: flow.index > 0 ? move.back : nil) {
            PRVHead(step: step, title: title, why: why)
            content
        } foot: {
            foot
        }
    }
}

extension PRVStep where Foot == PRVFoot {
    /// The usual foot: „Tovább", held back while the step is blocked.
    init(step: RutinStep, title: String, why: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(step: step, title: title, why: why, content: content) { PRVFoot(step: step) }
    }
}

struct PRVHead: View {
    let step: RutinStep
    let title: String
    var why: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let c = PRVChapter.of(step) {
                HStack(spacing: 8) {
                    PCGlyphSeat(c.symbol, hue: c.hue, size: 28)
                    Text(c.name).font(PCFont.label).foregroundStyle(c.hue.text).textCase(.uppercase)
                }
                .accessibilityElement(children: .combine)
            }
            Text(title).font(PCFont.display(31, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            if let why {
                Text(why).font(.system(.callout)).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The foot of a step: the server's state when the numbers are only estimates (with „Újra"), then the one action with
/// the step's problem: the approve's failure, or why he cannot go on yet.
struct PRVFoot: View {
    let step: RutinStep
    var title = "Tovább"
    var busy = false
    /// Why this step cannot go on yet, when the step itself knows it (no programme picked); the model's own reason wins.
    var hold: String?
    /// A second, quiet choice under the action („Most kihagyom").
    var quiet: String?
    var onQuiet: (() -> Void)?
    @Environment(RTModel.self) private var d
    @Environment(RTWizardFlow.self) private var flow
    @Environment(\.prvMove) private var move

    var body: some View {
        let problem = [.jovahagy, .program, .hangsuly].contains(step) ? flow.problem : nil
        let blocked = d.blocked(on: step) ?? hold
        VStack(spacing: 8) {
            if problem == nil, blocked == nil, let status = d.netStatus {
                HStack(spacing: 8) {
                    Text(status).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if d.net == .failed || d.net == .offline {
                        Button("Újra") { Task { await d.refresh() } }
                            .font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText)
                            .frame(minHeight: 44)
                    }
                }
            }
            PCStepFoot(title, busy: busy, disabled: blocked != nil, problem: problem ?? blocked, quiet: quiet, onQuiet: onQuiet, action: move.next)
        }
    }
}
