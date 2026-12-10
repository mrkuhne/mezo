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
    @State private var confirmStart = false
    @State private var showReport = false
    @State private var editor: MezoEditorCover?
    @State private var openingEditor = false
    @State private var menu = false
    @State private var deleting: MezoDeleteRequest?
    /// The day cards grow with the text size, so a large Dynamic Type never cuts the day's name.
    @ScaledMetric(relativeTo: .body) private var dayCardHeight: CGFloat = 150
    private let vh = VKHue.terheles

    private var closed: Bool { card.kind == .closed }
    private var report: WireReport? { card.blockId.flatMap { model.reports[$0] } }

    var body: some View {
        ZStack(alignment: .bottom) {
            VK.ground.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: VK.gap) {
                    heroPanel
                    VStack(alignment: .leading, spacing: VK.gap) {
                        facts
                        if closed, card.hasReport, card.blockId != nil { reportTeaser }
                        if !card.days.isEmpty {
                            VKSectionTitle("A hét napjai").padding(.top, 6)
                            // On the ground, not in a card: a carousel is never inside a card (owner, 2026-11-28).
                            VKMezoCarousel(items: card.days.enumerated().map { MezoDayItem(index: $0.offset, day: $0.element) },
                                           height: min(dayCardHeight, 360), widthFraction: 0.46) { item in dayCard(item.day) }
                        }
                        if !card.heat.isEmpty { muscles }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 130)
                }
            }
            .scrollIndicators(.hidden)
            actionBar
        }
        .vkScheme()
        .overlay(alignment: .topLeading) {
            VKCloseButton(symbol: "chevron.left", label: "Vissza", action: onBack).padding(.top, 8).padding(.leading, 12)
        }
        .sheet(isPresented: $menu) { menuSheet }
        .confirmationDialog(closed ? "Újrafuttatod: \(card.title)?" : "Elindítod: \(card.title)?",
                            isPresented: $confirmStart, titleVisibility: .visible) {
            Button(card.kind == .planned ? "Indítás ma" : "Indítás") { start() }
            Button("Mégsem", role: .cancel) {}
        } message: {
            if let running = model.groups.running {
                Text("A most \(running.kind == .paused ? "szünetelő" : "futó") „\(running.title)” lezárul, és megmarad a lezártak között.")
            } else {
                Text("Ma indul, az 1. héttől.")
            }
        }
        .mezoDeleteConfirm($deleting, model: model) { ok, text in
            if ok { onDeleted(text) }
        }
        .navigationDestination(isPresented: $showReport) {
            if let id = card.blockId { MezoReportPage(blockId: id, plan: plan, hue: hue) { showReport = false }.vkPage() }
        }
        .navigationDestination(item: $editor) { cover in
            BlockBuilderPage(model: cover.model) { editor = nil; Task { await model.load() } }
                .vkPage()
        }
    }

    // MARK: hero

    private var eyebrow: String {
        switch card.kind {
        case .running: "Most fut · \(card.currentWeek). hét"
        case .paused: "Szünetel · a \(card.pausedWeek ?? card.currentWeek). hétnél állt meg"
        case .planned: "Tervezett"
        case .closed: "Lezárt"
        case .template: "Sablon"
        }
    }

    private var meta: String {
        let line = mezoLine(card)
        let date: String = switch card.kind {
        case .planned: card.startDate.map { "indul \(mezoShortDate($0))" } ?? ""
        default: card.dateText
        }
        return [line.isEmpty ? nil : line, date.isEmpty ? nil : date].compactMap { $0 }.joined(separator: " · ")
    }

    private var sentence: String {
        let light = card.phases.lastIndex(of: "Pihenőhét").map { "a \($0 + 1). hét könnyítő" } ?? "a végén nincs könnyítő hét"
        switch card.kind {
        case .template: return "Nézd át nyugodtan: semmi nem indul el, amíg nem kéred. Hetente emelkedő terhelés, \(light)."
        case .closed: return "Így ment, és innen újra is futtathatod, ugyanezzel a tervvel."
        case .planned:
            return model.groups.running?.kind == .paused ? "Vár — a szünetelő mezociklus miatt."
                : "Ez a következő. Elindíthatod korábban is. Hetente emelkedő terhelés, \(light)."
        case .running: return "Ez fut most."
        case .paused: return "Szünetel. Ha folytatod, ott indul, ahol abbahagytad."
        }
    }

    private var heroPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(eyebrow.uppercased()).font(.caption.weight(.bold).monospaced()).foregroundStyle(vh.text)
                Text(card.title).font(.title.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if !meta.isEmpty { Text(meta).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true) }
            }
            .padding(.leading, 52)
            if !card.loads.isEmpty {
                MezoWeekBars(loads: card.loads, phases: card.phases, hue: vh).frame(height: 130).padding(.top, 8)
            }
            Text(sentence).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 20).padding(.top, 56).padding(.bottom, 24)
        .background { VKHeroPanel(tone: .terheles) }
    }

    // MARK: facts

    @ViewBuilder private var facts: some View {
        HStack(spacing: VK.gap) {
            if closed {
                let pct = card.adherence.map { Int(($0 * 100).rounded()) }
                fact(icon: "medal.fill", title: "Teljesítve", value: pct.map { "\($0) %" } ?? "–", fraction: card.adherence ?? 0, sub: "edzés elvégezve")
                let top = report?.strength?.compactMap { s in s.deltaKg.map { (s, $0) } }.max { $0.1 < $1.1 }
                fact(icon: "trophy.fill", title: "Erő",
                     value: top.map { "\($0.1 >= 0 ? "+" : "")\(Self.kg($0.1)) kg" } ?? "–", fraction: top.map { min(1, max(0, $0.1 / 10)) } ?? 0,
                     sub: top?.0.exerciseName ?? "a zárójelentésben")
            } else {
                let per = card.days.isEmpty ? 0 : Double(card.days.reduce(0) { $0 + $1.exerciseCount }) / Double(card.days.count)
                fact(icon: "calendar", title: "Hetente", value: "\(card.days.count) nap", fraction: Double(card.days.count) / 7, sub: "edzés egy héten")
                fact(icon: "timer", title: "Egy edzés", value: per > 0 ? "\(Int(per.rounded())) gyakorlat" : "–", fraction: min(1, per / 10), sub: "átlagosan")
            }
        }
    }

    private static func kg(_ v: Double) -> String {
        v.rounded() == v ? String(Int(v)) : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }

    private func fact(icon: String, title: String, value: String, fraction: Double, sub: String) -> some View {
        VKGlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                EdzesCardHead(icon: icon, title: title, arrow: false)
                Text(value).font(.system(.title2, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                VKTickBar(fraction: fraction, hue: vh.strong, count: 22).frame(height: 14)
                Text(sub).font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var reportTeaser: some View {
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
        guard let r = report else { return "Nézd meg, hogy ment" }
        let medals = r.records?.medalCount ?? 0
        let done = r.adherence.flatMap { a in a.completedSessions.flatMap { c in a.plannedSessions.map { "\(c) edzés \(mezoOf($0))" } } }
        return [done, medals > 0 ? "\(medals) új rekord" : nil].compactMap { $0 }.joined(separator: " · ")
            .nonEmpty ?? "Nézd meg, hogy ment"
    }

    private func dayCard(_ d: MezoDayPeek) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(vkSentence(d.name)).font(.footnote.weight(.semibold)).foregroundStyle(vh.text)
            Text(d.focus.isEmpty ? "Edzésnap" : d.focus).font(.headline).foregroundStyle(VK.ink).lineLimit(3)
            Spacer(minLength: 0)
            Text("\(d.exerciseCount) gyakorlat").font(.footnote).monospacedDigit().foregroundStyle(VK.ink3)
        }
        .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { VKGlass() }
        .accessibilityElement(children: .combine)
    }

    private var muscles: some View {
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

    // MARK: bottom bar

    private var primaryTitle: String {
        switch card.kind {
        case .closed: "Újrafuttatás"
        case .planned: "Indítás ma"
        default: "Indítás"
        }
    }

    /// The decision lives at the bottom, after he has seen it. Offline it says why it does nothing.
    private var actionBar: some View {
        VStack(spacing: 8) {
            if let error = model.lastError {
                Text(error).font(.footnote).foregroundStyle(VK.worse).frame(maxWidth: .infinity, alignment: .leading)
            } else if model.offline {
                Text("Net kell hozzá — most csak nézni tudod.").font(.footnote).foregroundStyle(VK.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 10) {
                if card.kind != .running && card.kind != .paused {
                    MezoButton(title: primaryTitle, busy: model.busy) { confirmStart = true }
                        .disabled(model.busy || model.offline)
                }
                if closed {
                    MezoButton(title: "Zárójelentés", style: .secondary) { showReport = true }
                        .disabled(!card.hasReport)
                } else {
                    MezoButton(title: "Szerkesztés", style: .secondary, busy: openingEditor) { openEditor() }
                        .disabled(model.busy || model.offline || openingEditor)
                }
                MezoMoreButton(label: "További lépések", size: 54) { menu = true }
            }
        }
        .padding(.horizontal, 16).padding(.top, 24).padding(.bottom, 8)
        .background(LinearGradient(colors: [VK.ground.opacity(0), VK.ground.opacity(0.95), VK.ground], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea(edges: .bottom))
    }

    private var deleteSub: String {
        switch card.kind {
        case .template: "A belőle futott mezociklusok megmaradnak"
        case .planned: "Még nem indult el, semmi nem vész el"
        default: "A naplózott edzéseid és rekordjaid megmaradnak"
        }
    }

    private var menuSheet: some View {
        VStack(alignment: .leading, spacing: 10) {
            if closed {
                menuRow("slider.horizontal.3", "Szerkesztés", "A sablonját szerkeszted, ez a futam nem változik") {
                    menu = false
                    Task { try? await Task.sleep(for: .milliseconds(450)); openEditor() }
                }
            }
            menuRow("trash", "Törlés", deleteSub, destructive: true) {
                menu = false
                Task { try? await Task.sleep(for: .milliseconds(450)); deleting = MezoDeleteRequest(card: card) }
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .presentationDetents([.height(closed ? 230 : 160), .medium])
        .presentationBackground(VK.ground).presentationDragIndicator(.visible)
        .vkScheme()
    }

    private func menuRow(_ icon: String, _ title: String, _ sub: String, destructive: Bool = false,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                edzesIcon(icon, hue: destructive ? VK.worse : vh.strong, size: 15).frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(destructive ? VK.worse : VK.ink)
                    Text(sub).font(.caption).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10).background { VKGlass(radius: 16) }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.busy || model.offline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). \(sub)")
        .accessibilityAddTraits(.isButton)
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
struct MezoEditorCover: Identifiable, Hashable {
    let id = UUID()
    let model: BlockBuilderModel
    static func == (a: MezoEditorCover, b: MezoEditorCover) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

private struct MezoDayItem: Identifiable {
    let index: Int
    let day: MezoDayPeek
    var id: Int { index }
}

private extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}
