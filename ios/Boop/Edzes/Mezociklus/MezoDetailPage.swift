import SwiftUI
import BoopCore
import BoopDesign

/// One mezociklus, looked at before anything happens (mezo-r36n9.177, spike `MezoDetailSpike`): a template, a
/// planned run or a closed run. Only the bottom bar starts it, after a confirmation.
struct MezoDetailPage: View {
    let card: MezoCard
    let model: MezociklusokModel
    let plan: PlanClient
    let hue: Hue
    let onBack: () -> Void
    let onStarted: (String) -> Void
    @State private var confirmStart = false
    @State private var showReport = false
    @State private var editor: MezoEditorCover?
    @State private var openingEditor = false
    /// The day cards grow with the text size, so a large Dynamic Type never cuts the day's name.
    @ScaledMetric(relativeTo: .body) private var dayCardHeight: CGFloat = 150

    var body: some View {
        VKFlowFrame(tone: .terheles, crumb: "Mezociklusaim", eyebrow: eyebrow, title: card.title, sub: sentence, onBack: onBack) {
            hero
            if card.kind == .closed, card.hasReport, let id = card.blockId { reportTeaser(id) }
            if !card.days.isEmpty {
                // On the ground, not in a card: a carousel is never inside a card (owner, 2026-11-28).
                VKSectionTitle("A hét napjai")
                VKMezoCarousel(items: card.days.enumerated().map { MezoDayItem(index: $0.offset, day: $0.element) },
                               height: min(dayCardHeight, 360), widthFraction: 0.46) { item in dayCard(item.day) }
            }
            if !card.heat.isEmpty {
                VKGlassCard {
                    VStack(alignment: .leading, spacing: 14) {
                        VKMezoHead(icon: "figure.arms.open", title: "Mit kapnak az izmok") { EmptyView() }
                        HStack(spacing: 18) {
                            NKBodyMap(mezoHeat(card), hue: hue, views: .both).frame(height: 170).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(mezoTopGroups(card), id: \.name) { g in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(g.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                                        VKMezoBar(level: g.level)
                                    }
                                    .accessibilityElement(children: .ignore)
                                    .accessibilityLabel("\(g.name): \(Int((g.level * 100).rounded())) százalék a legtöbbet dolgozóhoz képest")
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            Color.clear.frame(height: 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
        .confirmationDialog(card.kind == .closed ? "Újrafuttatod: \(card.title)?" : "Elindítod: \(card.title)?",
                            isPresented: $confirmStart, titleVisibility: .visible) {
            Button("Indítás ma") { start() }
            Button("Mégse", role: .cancel) {}
        } message: {
            if let running = model.groups.running {
                Text("A most futó „\(running.title)” lezárul, és zárójelentéssel a lezártak közé kerül.")
            } else {
                Text("Ma indul, az 1. héttől.")
            }
        }
        .fullScreenCover(isPresented: $showReport) {
            if let id = card.blockId { MezoReportPage(blockId: id, plan: plan, hue: hue) { showReport = false } }
        }
        .fullScreenCover(item: $editor) { cover in
            BlockBuilderPage(model: cover.model) { editor = nil; Task { await model.load() } }
        }
    }

    private var eyebrow: String {
        switch card.kind {
        case .running: "Most fut · \(card.currentWeek). hét"
        case .paused: "Szünetel · a \(card.pausedWeek ?? card.currentWeek). hétnél állt meg"
        case .planned: "Következik · \(card.dateText)"
        case .closed: "Lezárt · \(card.dateText)"
        case .template: card.runCount == 0 ? "Sablon · még nem futott" : "Sablon · \(card.runCount)-szor futott"
        }
    }

    private var sentence: String {
        switch card.kind {
        case .template: "Nézd át nyugodtan: semmi nem indul el, amíg nem kéred."
        case .closed: "Így ment, és innen újra is futtathatod, ugyanezzel a tervvel."
        case .planned: "Ez a következő. Elindíthatod korábban is."
        case .running: "Ez fut most."
        case .paused: "Szünetel. Ha folytatod, ott indul, ahol abbahagytad."
        }
    }

    private var timelineCaption: String {
        let rest = card.phases.last == "Pihenőhét" ? " · a végén pihenőhét" : ""
        return mezoLine(card) + rest
    }

    /// Edzés redesign (spec 2026-11-27 §5.4, mezo-r36n9.197.4): the hero is the weeks' arc under a status tag; the
    /// title stays in the page head above it.
    private var hero: some View {
        MezoPageHero(label: "A hetek íve", hue: hue, glyph: "chart-deep",
                     trailing: AnyView(MezoTag(text: statusTag, lit: card.kind == .running || card.kind == .planned, hue: hue))) {
            if !card.loads.isEmpty {
                EdzesWeeksArc(weeks: mezoTimeline(card), hue: hue)
            }
            Text(timelineCaption).font(.footnote).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The status the hero's tag names.
    private var statusTag: String {
        switch card.kind {
        case .running: "fut"
        case .paused: "szünetel"
        case .planned: "következik"
        case .closed: "lezárt"
        case .template: "sablon"
        }
    }

    private func reportTeaser(_ id: String) -> some View {
        Button { showReport = true } label: {
            VKGlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    EdzesCardHead(icon: "medal", title: "Hogy sikerült")
                    HStack(spacing: 16) {
                        MezoRing(value: card.adherence, hue: hue, size: 76)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(teaserLine).font(.headline).foregroundStyle(VK.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("Zárójelentés és Boop értékelése").font(.footnote).foregroundStyle(VK.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: VK.cardRadius))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Zárójelentés: \(teaserLine)")
        .accessibilityAddTraits(.isButton)
    }

    private var teaserLine: String {
        guard let r = card.blockId.flatMap({ model.reports[$0] }) else { return "Nézd meg, hogy ment" }
        let medals = r.records?.medalCount ?? 0
        let done = r.adherence.flatMap { a in a.completedSessions.flatMap { c in a.plannedSessions.map { "\(c) edzés \(mezoOf($0))" } } }
        return [done, medals > 0 ? "\(medals) új rekord" : nil].compactMap { $0 }.joined(separator: " · ")
            .nonEmpty ?? "Nézd meg, hogy ment"
    }

    private func dayCard(_ d: MezoDayPeek) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(vkSentence(d.name)).font(.footnote.weight(.semibold)).foregroundStyle(VK.terheles2)
            Text(d.focus.isEmpty ? "Edzésnap" : d.focus).font(.headline).foregroundStyle(VK.ink).lineLimit(3)
            Spacer(minLength: 0)
            Text("\(d.exerciseCount) gyakorlat").font(.footnote).monospacedDigit().foregroundStyle(VK.ink3)
        }
        .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { VKGlass() }
        .accessibilityElement(children: .combine)
    }

    /// The decision lives at the bottom, after he has seen it. Offline it says why it does nothing.
    private var actionBar: some View {
        VStack(spacing: 8) {
            if let error = model.lastError {
                Text(error).font(.footnote).foregroundStyle(VK.worse).frame(maxWidth: .infinity, alignment: .leading)
            } else if model.offline {
                Text("Net nélkül most csak nézni tudod.").font(.footnote).foregroundStyle(VK.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 10) {
                if card.kind != .running {
                    MezoButton(title: card.kind == .closed ? "Újrafuttatás" : "Indítás", busy: model.busy) { confirmStart = true }
                        .disabled(model.busy || model.offline)
                }
                MezoButton(title: "Szerkesztés", style: .secondary, busy: openingEditor) { openEditor() }
                    .disabled(model.busy || model.offline || openingEditor)
            }
        }
        .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 12)
        .background(LinearGradient(colors: [VK.ground.opacity(0), VK.ground.opacity(0.95), VK.ground], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea(edges: .bottom))
    }

    private func start() {
        Task {
            let started: WireBlock? = switch card.kind {
            case .template: await model.start(template: card)
            case .planned: await model.activate(planned: card)
            case .closed: await model.rerun(closed: card)
            case .running, .paused: nil
            }
            if let started { onStarted("Elindult: \(started.title) · 1. hét") }
        }
    }

    private func openEditor() {
        openingEditor = true
        Task {
            if let m = await mezoEditor(for: card, plan: plan) { editor = MezoEditorCover(model: m) }
            openingEditor = false
        }
    }
}

/// The builder cover's item: the model rides on it (a model kept in separate state can be read as nil by a cover
/// built in the same update).
struct MezoEditorCover: Identifiable {
    let id = UUID()
    let model: BlockBuilderModel
}

private struct MezoDayItem: Identifiable {
    let index: Int
    let day: MezoDayPeek
    var id: Int { index }
}

private extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}
