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
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @State private var rutinLaunch: RutinLaunch?
    let onNewBlock: () -> Void
    let onYear: () -> Void

    private let vh = VKHue.terheles

    @State private var pickedWeek: Int?
    @State private var stat: MezoStat?
    @State private var library = false
    @State private var picker: MezoPickSheet.Kind?
    @State private var open: MezoCard?
    @State private var editor: MezoEditorCover?
    @State private var openingEditor = false
    @State private var sheet: MezoSheet?
    @State private var reportId: String?
    @State private var saveRunning: MezoCard?
    @State private var confirm: Confirm?
    @State private var deleting: MezoDeleteRequest?
    @State private var toast: String?
    @State private var toastAction: String?
    @State private var undo: (() -> Void)?

    struct Confirm: Identifiable {
        let id = UUID()
        let title: String
        let message: String
        let button: String
        let run: () -> Void
    }

    private var today: Date { Date() }
    private var state: MezoHomeState { mezoHomeState(model.groups, today: today) }
    private var locked: Bool { model.busy || model.offline }

    private var current: MezoCard? {
        switch state {
        case .running(let c), .paused(let c, _), .plannedOnly(let c): c
        case .empty: nil
        }
    }

    // MARK: body

    var body: some View {
        ZStack {
            VK.ground.ignoresSafeArea()
            ScrollView {
                VStack(spacing: VK.gap) {
                    hero
                    VStack(alignment: .leading, spacing: VK.gap) {
                        content
                    }
                    .padding(.horizontal, 16).padding(.bottom, 50)
                }
            }
            .scrollIndicators(.hidden)
        }
        .vkScheme()
        .vkToast($toast, action: toastAction) { undo?() }
        .task { await model.load() }
        .fullScreenCover(item: $rutinLaunch) { l in if let rutin { RutinWizardCover(launch: l, hub: rutin) { Task { await model.load() } } } }
        .sheet(item: $stat) { k in
            if let c = current {
                MezoStatSheet(kind: k, card: c, today: today, waiting: model.groups.upcoming.first)
                    .presentationDetents([.medium, .large])
                    .presentationBackground(VK.ground).presentationCornerRadius(34).presentationDragIndicator(.visible)
            }
        }
        .sheet(isPresented: $library) {
            MezoLibrarySheet(groups: model.groups, reports: model.reports, hue: hue, canCreate: canCreate,
                             onSuggest: { library = false; after { onNewBlock() } },
                             onOpen: { m in library = false; after { open = m } },
                             onYear: { library = false; after { onYear() } })
                .presentationDetents([.large])
                .presentationBackground(VK.ground).presentationCornerRadius(34).presentationDragIndicator(.visible)
        }
        .sheet(item: $picker) { kind in
            MezoPickSheet(kind: kind, groups: model.groups, reports: model.reports, hue: hue) { m in
                picker = nil; after { open = m }
            }
            .presentationDetents([.large])
            .presentationBackground(VK.ground).presentationCornerRadius(34).presentationDragIndicator(.visible)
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
            .presentationDetents([.large])
            .presentationBackground(VK.ground).presentationCornerRadius(34).presentationDragIndicator(.visible)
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
                .vkPage()
        }
        .navigationDestination(item: Binding(get: { reportId.map(MezoReportRoute.init) }, set: { reportId = $0?.id })) { r in
            MezoReportPage(blockId: r.id, plan: plan, hue: hue) { reportId = nil }
                .vkPage()
        }
    }

    // MARK: hero

    private var subtitle: String {
        switch state {
        case .running(let c): "\(c.title) · fut"
        case .paused(let c, _): "\(c.title) · szünetel"
        case .plannedOnly(let c): "\(c.title) · tervezett"
        case .empty: "Nincs futó mezociklus"
        }
    }

    private var hero: some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                KVBackButton(onClose: onBack)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Mezociklusaim").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle).font(.subheadline).foregroundStyle(VK.ink2).lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                MezoMoreButton(label: "Könyvtár és új mezociklus") { library = true }
            }
            .padding(.top, 8)

            if let c = current {
                let now = currentWeek(c)
                let picked = min(max(1, pickedWeek ?? max(1, now)), max(1, c.weeks))
                VKWeekStrip(days: weekDays(c, now: now, picked: picked), hue: vh,
                            onPick: { key in withAnimation(.snappy) { pickedWeek = Int(key.dropFirst()) } })
                    .saturation(c.kind == .paused ? 0 : 1)
                weekSummary(c, week: picked, now: now)
                    .id(picked)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .trailing)), removal: .opacity))
            } else {
                emptyIcon
            }

            Text(heroLine).font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                .padding(.horizontal, 24).fixedSize(horizontal: false, vertical: true)

            heroAction
        }
        .padding(.horizontal, 16).padding(.bottom, 26)
        .background { VKHeroPanel(tone: current?.kind == .paused ? .nodata : .terheles) }
    }

    private var emptyIcon: some View {
        edzesIcon("figure.strengthtraining.traditional", hue: vh.strong, size: 54)
            .frame(width: 168, height: 120).padding(.top, 8).accessibilityHidden(true)
    }

    private func currentWeek(_ c: MezoCard) -> Int {
        switch c.kind {
        case .running: c.currentWeek
        case .paused: c.pausedWeek ?? c.currentWeek
        default: 0
        }
    }

    private func isLight(_ c: MezoCard, _ w: Int) -> Bool { c.phases.indices.contains(w - 1) && c.phases[w - 1] == "Pihenőhét" }

    private func weekDays(_ c: MezoCard, now: Int, picked: Int) -> [VKWeekDay] {
        (1...max(1, c.weeks)).map { w in
            let light = isLight(c, w)
            let mark: VKWeekDay.Mark = {
                if c.kind == .planned { return .planned }
                if w < now { return .done }
                if w == now { return c.kind == .running ? .ring(mezoWeekProgress(c, today: today)) : .planned }
                return .planned
            }()
            let status = c.kind == .planned ? "" : (w < now ? ", kész" : (w == now ? (c.kind == .paused ? ", itt állt meg" : ", most") : ""))
            return VKWeekDay(date: "w\(w)", letter: light ? "könnyű" : "hét", number: "\(w)", isToday: w == now,
                             isSelected: w == picked, mark: mark,
                             accessibility: "\(w). hét\(light ? ", könnyítő" : "")\(status)")
        }
    }

    /// The picked week in a few lines: its days as chips, three numbers from the plan, one sentence. Only what the plan
    /// itself carries — what was done in it is in the report once the run is closed.
    private func weekSummary(_ c: MezoCard, week w: Int, now: Int) -> some View {
        let light = isLight(c, w)
        let past = c.kind != .planned && w < now
        let isNow = c.kind != .planned && w == now
        let title: String = isNow ? (c.kind == .paused ? "\(w). hét · itt állt meg" : "\(w). hét · most")
            : past ? "\(w). hét · kész" : (light ? "\(w). hét · könnyítő" : "\(w). hét · tervezett")
        let phase = c.phases.indices.contains(w - 1) ? c.phases[w - 1] : ""
        let exercises = c.days.reduce(0) { $0 + $1.exerciseCount }
        let line: String = {
            if light { return "Kevesebb terhelés, ugyanazok a gyakorlatok — pihenteti az izmokat a következő mezociklus előtt." }
            if past { return "Ez a hét már lezárult." }
            if isNow && c.kind == .paused { return "Folytatáskor ezt a hetet kezded újra, ott, ahol abbahagytad." }
            if isNow { return "Ezen a héten: \(c.days.map { vkSentence($0.name) }.joined(separator: ", "))." }
            return phase.isEmpty ? "Ez a hét még előtted áll." : "\(phase) hét: a terhelés a terv szerint változik."
        }()
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(.headline).foregroundStyle(VK.ink)
                Spacer(minLength: 8)
                Text("\(c.days.count) edzés").font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(past ? VK.better : vh.text)
            }
            if !c.days.isEmpty {
                // Chips wrap on their own line at large text sizes.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { ForEach(Array(c.days.enumerated()), id: \.offset) { dayChip($0.element) } }
                    VStack(alignment: .leading, spacing: 6) { ForEach(Array(c.days.enumerated()), id: \.offset) { dayChip($0.element) } }
                }
            }
            HStack(alignment: .top, spacing: 0) {
                summaryNumber("\(c.days.count)", "edzés a héten")
                summaryNumber("\(exercises)", "gyakorlat")
                summaryNumber(light ? "−30 %" : (phase.isEmpty ? "–" : phase), light ? "terhelés" : "fázis")
            }
            Text(line).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background { VKGlass(radius: VK.cardRadius) }
        .accessibilityElement(children: .combine)
    }

    private func dayChip(_ d: MezoDayPeek) -> some View {
        Text(vkSentence(d.name)).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2).lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 28)
            .background(Capsule().fill(VK.shade(0.08)))
    }

    private func summaryNumber(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(.title3, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroLine: String {
        switch state {
        case .running: return "Koppints egy hétre az összegzéséért."
        case .paused(let c, let days):
            let week = c.pausedWeek ?? c.currentWeek
            if days >= MezoHomeState.longPauseDays {
                return "\(hungarianArticle(c.title)) „\(c.title)” \(days / 7) hete szünetel. Ha készen állsz, ott folytatod, ahol abbahagytad: a \(week). héten."
            }
            return "Szünetel \(mezoPausedAgo(days)) — a \(week). hétnél állt meg. Folytatáskor ott folytatod, ahol abbahagytad."
        case .plannedOnly(let c):
            let n = mezoDaysUntil(c.startDate, today: today)
            return n == 0 ? "Ma indul." : "\(n) nap múlva, \(mezoLongDate(c.startDate)) indul."
        case .empty: return "Válassz alább egy utat. Semmi nem indul el, amíg meg nem nézted."
        }
    }

    @ViewBuilder private var heroAction: some View {
        switch state {
        case .running(let c):
            MezoHeroButton(title: "Szerkesztés", icon: "slider.horizontal.3", busy: openingEditor) { openEditor(c) }
                .disabled(locked || openingEditor)
        case .paused(let c, _):
            MezoHeroButton(title: "Folytatás", icon: "play.fill") { askResume(c) }.disabled(locked)
        case .plannedOnly(let c):
            MezoHeroButton(title: "Megnézem", icon: "eye") { open = c }
        case .empty:
            EmptyView()
        }
    }

    // MARK: content

    @ViewBuilder private var content: some View {
        if let age = model.ageText {
            VKNote(icon: "icloud.slash", title: "Nincs net",
                   line: "Most nem érem el a szervert: ez a \(age) mentett lista. Net nélkül csak nézni tudod.")
        }
        switch model.phase {
        case .loading where model.groups.isEmpty:
            VKBlockState(title: "Mezociklusaim")
        case .failed(let e):
            VKBlockState(title: "Mezociklusaim", failed: MezociklusokModel.message(e), retry: { Task { await model.load() } })
        default:
            if let err = model.lastError {
                Text(err).font(.footnote).foregroundStyle(VK.worse).fixedSize(horizontal: false, vertical: true)
            }
            if let c = current {
                smallCards(c)
                actions(c).padding(.top, 8)
            } else {
                startChoices
            }
        }
    }

    // Two small cards under the hero, no captions.
    @ViewBuilder private func smallCards(_ c: MezoCard) -> some View {
        let now = max(1, currentWeek(c))
        let weeks = max(1, c.weeks)
        switch state {
        case .running:
            HStack(spacing: VK.gap) {
                smallCard(.rekord, icon: "trophy.fill", title: "Rekordok", value: "–", fraction: 0, hint: "Rekordok")
                smallCard(.eddig, icon: "medal.fill", title: "Eddig", value: "\(now). hét",
                          fraction: min(1, (Double(now - 1) + mezoWeekProgress(c, today: today)) / Double(weeks)),
                          hint: "Eddig: a \(now). hét \(mezoOf(weeks))")
            }
        case .paused(_, let days):
            HStack(spacing: VK.gap) {
                smallCard(.szunet, icon: "timer", title: "Szünet", value: mezoPausedAgo(days),
                          fraction: min(1, Double(days) / Double(MezoHomeState.longPauseDays)), hint: "Szünet: \(mezoPausedAgo(days))", mute: true)
                smallCard(.hatra, icon: "calendar", title: "Hátra", value: "\(max(0, weeks - now + 1)) hét",
                          fraction: Double(max(0, weeks - now + 1)) / Double(weeks), hint: "Hátra: \(max(0, weeks - now + 1)) hét", mute: true)
            }
        case .plannedOnly:
            HStack(spacing: VK.gap) {
                smallCard(.indul, icon: "calendar", title: "Indul", value: mezoShortDate(c.startDate),
                          fraction: max(0.1, 1 - Double(mezoDaysUntil(c.startDate, today: today)) / 14), hint: "Indul: \(mezoLongDate(c.startDate))")
                smallCard(.hossz, icon: "chart.bar.fill", title: "Hossz", value: "\(weeks) hét",
                          fraction: min(1, Double(weeks) / 8), hint: "Hossz: \(weeks) hét")
            }
        case .empty:
            EmptyView()
        }
    }

    private func smallCard(_ kind: MezoStat, icon: String, title: String, value: String, fraction: Double, hint: String,
                           mute: Bool = false) -> some View {
        Button { stat = kind } label: {
            VKGlassCard(padding: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    EdzesCardHead(icon: icon, title: title, arrow: true)
                    Text(value).font(.system(.title2, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    VKTickBar(fraction: fraction, hue: mute ? VK.ink3 : vh.strong, count: 22)
                        .frame(height: 14)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hint)
        .accessibilityHint("Részletek")
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Teendők

    /// Where the block's start and end went when the Rutin is on.
    private var rutinNote: some View {
        Text("A blokk a Rutinnal indul és ér véget. Indítani, lezárni vagy újat kezdeni a Ma oldal Rutin-kártyáján tudsz.")
            .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func actions(_ c: MezoCard) -> some View {
        let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        VKSectionTitle("Teendők")
        switch state {
        case .running:
            // With the Rutin on, the block starts and ends with it (spec §7): restart, close and delete live there.
            LazyVGrid(columns: cols, spacing: 12) {
                actionTile("pause.fill", "Szünet", "a heted megáll") { pause(c) }
                if !RutinFeature.enabled {
                    actionTile("arrow.counterclockwise", "Újraindítás", "ma, az 1. héttől") { sheet = .restart(c) }
                }
                actionTile("square.and.arrow.down", "Mentés sablonba", "a mostani állapot") { saveRunning = c }
                if !RutinFeature.enabled {
                    actionTile("flag.checkered", "Lezárás", "zárójelentéssel") { sheet = .close(c) }
                }
            }
            if RutinFeature.enabled { rutinNote } else {
                deleteRow("A terv eltűnik, az edzéseid megmaradnak") { deleting = MezoDeleteRequest(card: c) }
            }
        case .paused:
            LazyVGrid(columns: cols, spacing: 12) {
                actionTile("slider.horizontal.3", "Szerkesztés", "szünet alatt is") { openEditor(c) }
                if !RutinFeature.enabled {
                    actionTile("arrow.counterclockwise", "Újraindítás", "ma, az 1. héttől") { sheet = .restart(c) }
                    actionTile("flag.checkered", "Lezárás", "zárójelentéssel") { sheet = .close(c) }
                }
            }
            if RutinFeature.enabled { rutinNote } else {
                deleteRow("A terv eltűnik, az edzéseid megmaradnak") { deleting = MezoDeleteRequest(card: c) }
            }
        case .plannedOnly:
            LazyVGrid(columns: cols, spacing: 12) {
                if !RutinFeature.enabled {
                    actionTile("play.fill", "Indítás ma", "nem várja a kezdőnapot") { askStart(c) }
                }
                actionTile("slider.horizontal.3", "Szerkesztés", "indulás előtt") { openEditor(c) }
            }
            if RutinFeature.enabled { rutinNote } else {
                deleteRow("A tervezett mezociklus eltűnik") { deleting = MezoDeleteRequest(card: c) }
            }
        case .empty:
            EmptyView()
        }
    }

    private func actionTile(_ icon: String, _ title: String, _ sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                edzesIcon(icon, hue: vh.strong, size: 15).frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(sub).font(.caption).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12).frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background { VKGlass(radius: 20) }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .opacity(locked ? 0.5 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(sub)")
        .accessibilityAddTraits(.isButton)
    }

    private func deleteRow(_ sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "trash").font(.footnote.weight(.semibold)).accessibilityHidden(true)
                Text("Törlés").font(.subheadline.weight(.semibold))
                Text("· \(sub)").font(.caption).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .foregroundStyle(VK.worse).padding(.horizontal, 4).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .opacity(locked ? 0.5 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Törlés. \(sub)")
        .accessibilityAddTraits(.isButton)
    }

    // The empty state's three ways: the recommended one wide, the other two side by side.
    @ViewBuilder private var startChoices: some View {
        if RutinFeature.enabled, let rutin {
            // With the Rutin on, a new block comes with a new Rutin (spec §7).
            VKSectionTitle("Hogyan kezdjük?")
            MezoDoorRow(icon: "sparkles", title: "Építsd fel a Rutinod", line: "Cél, edzésblokk, étel és alvás egyben; a blokk vele indul",
                        recommended: true, tinted: true) { rutinLaunch = rutin.startLaunch() }
        } else {
            classicStartChoices
        }
    }

    @ViewBuilder private var classicStartChoices: some View {
        VKSectionTitle("Hogyan kezdjük?")
        if canCreate {
            MezoDoorRow(icon: "sparkles", title: "Boop javasol", line: "2–3 kész terv a heteidre és az idődre",
                        recommended: true, tinted: true) { onNewBlock() }
        }
        HStack(spacing: VK.gap) {
            choiceTile(icon: "chart.bar.fill", title: "Sablonból", sub: "\(model.groups.templates.count) sablon") { picker = .templates }
            choiceTile(icon: "arrow.triangle.2.circlepath", title: "Korábbiból", sub: "\(model.groups.closed.count) lezárt") { picker = .closed }
        }
        if canCreate {
            MezoDoorRow(icon: "calendar", title: "Éves terv", line: "A mezociklusok sorrendje az évben") { onYear() }
        }
    }

    private func choiceTile(icon: String, title: String, sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                edzesIcon(icon, hue: vh.strong, size: 18).frame(width: 40, height: 40)
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(sub).font(.footnote).foregroundStyle(VK.ink3)
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass(radius: VK.cardRadius) }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(sub)")
        .accessibilityAddTraits(.isButton)
    }

    // MARK: actions

    /// Pause is instant; the toast offers the undo (a resume on the same day changes no date).
    private func pause(_ c: MezoCard) {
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

    private func askResume(_ c: MezoCard) {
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
    private func askStart(_ c: MezoCard) {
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

    private func openEditor(_ c: MezoCard) {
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

private struct MezoReportRoute: Identifiable, Hashable {
    let id: String
}

extension MezoPickSheet.Kind: Identifiable {
    var id: String { self == .templates ? "templates" : "closed" }
}
