import SwiftUI
import BoopCore
import BoopDesign

/// **The Sport page in Porcelán** (row 23, `mezo-r36n9.421.21`): the face of `SportRoom` with the „Új kinézet"
/// switch on. The same store (`SportStore`, its schedule, journal and body week), the same four inner pages
/// (Ma · Hét · Napló · Test), the same sheets, toasts, undo and room entry (`sub: "log"` opens the log on arrival).
/// The door is `NapView`'s room drill, which every Sport entry goes through. It wears the Edzés page's rose.
struct PSportPage: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeRoom) private var closeRoom
    @Environment(\.openDestination) private var openDestination
    @Environment(SportStore.self) private var store: SportStore?
    @Environment(\.roomEntry) private var roomEntry
    @State private var tookEntry = false
    @SceneStorage("sport.tab") private var selected: String = "Ma"
    @State private var toast: String?
    @State private var sheet: SportRoomSheet?
    @State private var hetSheet: SportHetSheet?
    @State private var naploSheet: SportNaploSheet?
    /// DEBUG `-sportSheet slot|event|edit|why`: open the first one once its data has loaded.
    @State private var openFirst: String?

    init() {
        #if DEBUG
        // Simulator review, the same arguments as the old room: `-sportTab Hét|Napló|Test`, `-sportSheet …`.
        let d = UserDefaults.standard
        _selected = SceneStorage(wrappedValue: d.string(forKey: "sportTab") ?? "Ma", "sport.tab")
        _sheet = State(initialValue: d.string(forKey: "sportSheet").flatMap(SportRoomSheet.init(rawValue:)))
        switch d.string(forKey: "sportSheet") {
        case "slotNew": _hetSheet = State(initialValue: .newSlot)
        case "eventNew": _hetSheet = State(initialValue: .newEvent)
        case "slot", "event": _openFirst = State(initialValue: d.string(forKey: "sportSheet"))
        case "edit": _openFirst = State(initialValue: "edit"); _selected = SceneStorage(wrappedValue: "Napló", "sport.tab")
        case "why": _openFirst = State(initialValue: "why"); _selected = SceneStorage(wrappedValue: "Test", "sport.tab")
        default: break
        }
        if ["slot", "slotNew", "event", "eventNew"].contains(d.string(forKey: "sportSheet") ?? "") {
            _selected = SceneStorage(wrappedValue: "Hét", "sport.tab")
        }
        #endif
    }

    private enum Shown { case loading, empty, error(PlanFetchError), week(SportOverview) }

    private var shown: Shown {
        if let o = store?.week { return sportIsEmpty(o) ? .empty : .week(o) }
        if let p = store?.problem { return .error(p) }
        return .loading
    }

    private var today: String { store?.week?.today ?? sportPhoneToday() }

    var body: some View {
        PCPage(tab: .edzes) {
            head
        } content: {
            PSportTabs(selected: $selected)
            if store?.offline == true, store?.week != nil, selected == "Ma" || selected == "Hét" {
                PSportOffline(text: "Nincs net — a legutóbb látott hetedet mutatom. A rögzítés így is megy, később elküldöm.",
                              age: store?.ageText)
            }
            page
        }
        .environment(\.pcSkin, .edzes)
        .toolbar(.hidden, for: .navigationBar)
        .background(RoomSwipeBack().frame(width: 0, height: 0).accessibilityHidden(true))
        .vkToast($toast)
        .task {
            if !tookEntry, let e = roomEntry, e.hue == .sport {
                tookEntry = true
                if let tab = e.tab { selected = tab }
                if e.sub == "log" { sheet = .log }
            }
            await store?.load(force: true)
        }
        .task(id: selected) {
            switch selected {
            case "Hét": await store?.schedule.load()
            case "Napló": await store?.journal.load(force: true)
            case "Test": await store?.bodyWeek.load(force: true)
            default: break
            }
            #if DEBUG
            if openFirst == "edit", let first = store?.journal.sessions?.first { openFirst = nil; naploSheet = .edit(first) }
            if openFirst == "why", let w = store?.week.flatMap({ sportHints($0).compactMap { $0.source.flatMap(sportWhy) }.first }) {
                openFirst = nil; naploSheet = .why(w)
            }
            #endif
        }
        .onChange(of: store?.schedule.slots) { _, slots in
            guard let which = openFirst, let store else { return }
            if which == "slot", let first = slots?.first { openFirst = nil; hetSheet = .slot(first) }
            if which == "event", let first = store.schedule.events?.first { openFirst = nil; hetSheet = .event(first) }
        }
        .sheet(item: $hetSheet) { s in hetSheetView(s).pcSheetStyle([.large]) }
        .sheet(item: $naploSheet) { s in naploSheetView(s).pcSheetStyle([.large]) }
        .sheet(item: $sheet) { s in roomSheetView(s).pcSheetStyle([.large]) }
    }

    // MARK: - Head

    /// Back, the page's name, and Atlas (the old page's Boop dot and its two „Kérdezd meg" rows: one door to the chat).
    private var head: some View {
        HStack(spacing: 10) {
            PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: back)
            Text("Sport").font(PCFont.group).foregroundStyle(PC.ink).lineLimit(1).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            PCRoundButton("square.and.pencil", label: "Sport rögzítése", size: 40, weight: .regular) { sheet = .log }
            Button { openDestination(.chat) } label: {
                PCAtlasMark(size: 30).frame(width: 44, height: 44).contentShape(Circle())
            }
            .buttonStyle(PCPress())
            .accessibilityLabel("Atlas")
            .accessibilityHint("Kérdezd Atlast a sportodról")
        }
        .frame(height: 48)
    }

    private func back() { if let closeRoom { closeRoom() } else { dismiss() } }

    // MARK: - The inner pages

    @ViewBuilder private var page: some View {
        switch selected {
        case "Hét":
            if let o = store?.week, let schedule = store?.schedule {
                PSportHet(week: o, schedule: schedule, open: { hetSheet = $0 }, restore: restoreSlot)
            } else if store?.problem != nil {
                PSportProblem { Task { await store?.load(force: true) } }
            } else {
                PSportLoading()
            }
        case "Napló":
            if let journal = store?.journal, let list = journal.sessions {
                PSportNaplo(sessions: list, pending: store?.pending ?? [], today: today, offline: journal.offline,
                            ageText: penzAgeText(journal.age), edit: { naploSheet = .edit($0) }, log: { sheet = .log })
            } else if store?.journal.problem != nil {
                PSportProblem { Task { await store?.journal.load(force: true) } }
            } else {
                PSportLoading()
            }
        case "Test":
            if let b = store?.bodyWeek, !b.isEmpty {
                PSportTest(body: b.body, shoulder: b.shoulder, gaps: b.gaps, week: store?.week, offline: b.offline,
                           why: { naploSheet = .why($0) })
            } else if store?.bodyWeek.problem != nil {
                PSportProblem { Task { await store?.bodyWeek.load(force: true) } }
            } else {
                PSportLoading()
            }
        default:
            switch shown {
            case .loading: PSportLoading()
            case .empty: empty
            case .error(let p):
                PSportProblem(title: "A sportodat most nem érem el",
                              text: p == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt. A rögzítés így is megy, elteszem és később elküldöm.") {
                    Task { await store?.load(force: true) }
                }
            case .week(let o):
                PSportMa(week: o, scene: PSportText.scene(o, today: EdzesFulBuild.ymd(Date())),
                         open: { sheet = $0 }, undo: undoSkip)
            }
        }
    }

    /// No rhythm and no sport yet: the one getting ready, and the way to the weekly rhythm.
    private var empty: some View {
        let obj = PSportText.object(.other)
        return PCSceneCard(hue: .load, scene: TrainScene.anySport, object: obj.name, fallback: obj.symbol) {
            Text("Még nincs sportod").font(PCFont.display(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        } foot: {
            VStack(alignment: .leading, spacing: 14) {
                Text("Írd be a heti rendedet — például röpi hétfőn 18:00-kor. Utána mellé teszem a kondit, és röpi után az órád adataiból kitöltöm a naplót.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                PCPrimaryButton("Heti rend megadása", symbol: "calendar") { selected = "Hét" }
            }
        }
    }

    // MARK: - Sheets (the old room's, unchanged in what they do)

    @ViewBuilder private func roomSheetView(_ s: SportRoomSheet) -> some View {
        switch s {
        case .log:
            SportLogSheet(tonight: store?.week?.tonight, lastRpe: store?.lastRpe ?? 6) { payload in
                store?.noteLogged(payload)
                sheet = nil
                toast = "Elmentve — \(sportArticle(SportKind(wire: payload.sport).inSentence)) bekerült a napodba"
            }
        case .skip:
            SportSkipSheet(tonight: store?.week?.tonight) { reason in
                guard let store else { throw PlanFetchError.server }
                try await store.skip(reason)
                sheet = nil
                toast = "Kihagyva — Visszavonás a kártyán"
            }
        }
    }

    @ViewBuilder private func hetSheetView(_ s: SportHetSheet) -> some View {
        let schedule = store?.schedule
        switch s {
        case .slot, .newSlot:
            let isNew: Bool = { if case .newSlot = s { return true } else { return false } }()
            let slot: SportSlot = { if case .slot(let x) = s { return x } else { return sportNewSlot() } }()
            SportSlotSheet(slot: slot, isNew: isNew, others: schedule?.slots ?? [], week: store?.week,
                           save: { edited in
                               guard let schedule else { throw PlanFetchError.server }
                               try await schedule.save(edited)
                               hetSheet = nil
                               toast = isNew ? "Felvettem — a heti rendben van" : "Elmentve — mostantól így lesz"
                           },
                           delete: { old in
                               guard let schedule else { throw PlanFetchError.server }
                               try await schedule.delete(old)
                               hetSheet = nil
                               toast = "Törölve — Visszavonás a listában"
                           })
        case .event, .newEvent:
            let existing: SportEvent? = { if case .event(let e) = s { return e } else { return nil } }()
            SportEventSheet(existing: existing, today: store?.week?.today ?? sportTodayYMD(),
                            create: { draft in
                                guard let schedule else { throw PlanFetchError.server }
                                try await schedule.addEvent(draft)
                                hetSheet = nil
                                toast = "Felvettem — bekerült a hetedbe"
                            },
                            delete: { e in
                                guard let schedule else { throw PlanFetchError.server }
                                try await schedule.deleteEvent(e)
                                hetSheet = nil
                                toast = "Törölve — az esemény kikerült"
                            })
        }
    }

    @ViewBuilder private func naploSheetView(_ s: SportNaploSheet) -> some View {
        switch s {
        case .edit(let record):
            SportLogSheet(editing: record,
                          update: { edit in
                              guard let journal = store?.journal else { throw PlanFetchError.server }
                              try await journal.update(record, edit)
                              naploSheet = nil
                              toast = "Javítva — a napló és a heti szám is frissült"
                          },
                          remove: {
                              guard let journal = store?.journal else { throw PlanFetchError.server }
                              try await journal.delete(record)
                              naploSheet = nil
                              toast = "Törölve — kikerült a naplóból"
                          })
        case .why(let w):
            SportWhySheet(why: w)
        }
    }

    private func restoreSlot() {
        Task {
            do throws(PlanFetchError) {
                try await store?.schedule.restore()
                toast = "Visszatettem — a heti rendben van"
            } catch {
                toast = error == .offline ? "Nincs net — a visszavonáshoz kapcsolat kell." : "Most nem sikerült visszatenni."
            }
        }
    }

    private func undoSkip() {
        Task {
            do throws(PlanFetchError) {
                try await store?.undoSkip()
                toast = "Visszavontam — újra a tervben van"
            } catch {
                toast = error == .offline ? "Nincs net — a visszavonáshoz kapcsolat kell." : "Most nem sikerült visszavonni."
            }
        }
    }
}

// MARK: - Ma

/// Sport → Ma: one scene card for tonight's moment (the head's words, the week's dial, the hero's numbers, the
/// moment's actions), Atlas's sentence, the day from 6 to 23, the week's days, and what Atlas watches.
struct PSportMa: View {
    let week: SportOverview
    let scene: String
    let open: (SportRoomSheet) -> Void
    let undo: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let hero = sportHero(week)
        let head = sportHead(week)
        lead(hero, head)
        if !head.sentence.isEmpty {
            PCAtlasNote(text: PSportText.atlas(head.sentence))
        }
        let strip = sportStrip(week)
        if !strip.blocks.isEmpty || !strip.legendOnly.isEmpty { PSportDayLine(strip: strip) }
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Ezen a héten")
            PSportWeekRow(cards: sportWeekCards(week))
        }
        PSportHints(lines: sportHints(week))
    }

    private func lead(_ hero: SportHero, _ head: SportHead) -> some View {
        let kind = week.tonight?.sportKind ?? sportNext(week)?.item.kind ?? .other
        let obj = PSportText.object(kind)
        let figures = PSportText.leadFigures(hero, count: week.weekCount)
        let ring = sportRing(week.weekCount)
        return PCSceneCard(hue: .load, scene: scene, object: obj.name, fallback: obj.symbol) {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(head.headline).font(PCFont.display(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let line = PSportText.leadLine(hero) {
                        Text(line).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(PSportText.leadSpoken(hero, head: head))
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 6)
                if ring.level != nil {
                    PCDial(value: ring.level, max: 1, hue: PSport.sport, size: 68, valueText: ring.display,
                           accessibilityName: "Heti sport")
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(sportRingLabel(week.weekCount))
                }
            }
        } foot: {
            VStack(alignment: .leading, spacing: 12) {
                if !figures.isEmpty { PSportFigures(figures: figures) }
                if !hero.chips.isEmpty {
                    NKFlowRow {
                        ForEach(Array(hero.chips.enumerated()), id: \.offset) { _, c in
                            PCStatusPill(c.text, hue: c.on ? .load : .neutral)
                        }
                    }
                }
                if let note = hero.note {
                    Text(note).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                }
                actions(hero)
            }
        }
    }

    /// The moment's actions: before = skip or log; the watch recorded it = complete it; a skip he made = undo; any
    /// other moment keeps the old page's „Sport rögzítése".
    @ViewBuilder private func actions(_ h: SportHero) -> some View {
        let stack = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                 : AnyLayout(HStackLayout(spacing: 10))
        stack {
            switch h.moment {
            case .before:
                PCSecondaryButton("Ma kihagyom") { open(.skip) }
                Spacer(minLength: 0)
                PCPrimaryButton("Rögzítem most", symbol: "checkmark", compact: true) { open(.log) }
            case .recorded:
                Spacer(minLength: 0)
                PCPrimaryButton("Kiegészítem", symbol: "pencil", compact: true) { open(.log) }
            default:
                if h.moment == .skipped, h.canUndo {
                    PCSecondaryButton("Visszavonás", symbol: "arrow.uturn.backward", action: undo)
                }
                Spacer(minLength: 0)
                PCPrimaryButton("Sport rögzítése", symbol: "plus", compact: true) { open(.log) }
            }
        }
    }
}
