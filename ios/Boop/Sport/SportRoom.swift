import SwiftUI
import BoopCore
import BoopDesign

/// The Sport room (`mezo-r36n9.203`, spec `2026-11-27-boop-sport-design.md` §5.1): the eleventh area, right after Edzés,
/// on the shared area page in its own coral world — Ma · Hét · Napló · Test in the bar, the head's orb carrying the
/// week's sport done / planned. The gym and the sport are two separate layers of every day. Data: `SportStore` (cache
/// first). Hét (S4, `mezo-r36n9.204`) is `SportHet` with its slot and event sheets; Napló (S5, `mezo-r36n9.205`) is
/// `SportNaplo` with the correction sheet, Test is `SportTest` with the „miért?" pages.
struct SportRoom: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeRoom) private var closeRoom
    @Environment(\.openDestination) private var openDestination
    @Environment(SportStore.self) private var store: SportStore?
    /// S6: a wall card's entry — `sub: "log"` opens the Log sheet (the Watch's workout pre-filled) on arrival.
    @Environment(\.roomEntry) private var roomEntry
    @State private var tookEntry = false
    @SceneStorage("sport.tab") private var selected: String = "Ma"
    @State private var toast: String?
    @State private var sheet: SportRoomSheet?
    @State private var hetSheet: SportHetSheet?
    @State private var naploSheet: SportNaploSheet?
    /// DEBUG `-sportSheet slot|event`: open the first slot / event once the rhythm has loaded.
    @State private var openFirst: String?

    init() {
        #if DEBUG
        // Simulator review: `-sportTab Hét|Napló|Test` opens that tab, `-sportSheet log|skip` that sheet.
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

    private var head: (String, String) {
        switch shown {
        case .empty:
            if selected == "Hét", let o = store?.week { let h = sportWeekHead(o); return (h.headline, h.sentence) }
            return ("Még nincs sportod", "Add meg, mikor sportolsz, és mellé teszem a kondit.")
        case .loading: return ("A sportod", "Töltöm a hetedet…")
        case .error(let p):
            return ("A sportodat most nem érem el", p == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.")
        case .week(let o):
            let h = selected == "Hét" ? sportWeekHead(o) : sportHead(o)
            return (h.headline, h.sentence)
        }
    }

    /// Napló and Test speak about their own data; nil = the week's head.
    private var tabHead: (String, String)? {
        switch selected {
        case "Napló":
            guard let list = store?.journal.sessions else { return nil }
            let h = sportJournalHead(list, today: store?.week?.today ?? sportPhoneToday())
            return (h.headline, h.sentence)
        case "Test":
            guard let body = store?.bodyWeek.body else { return nil }
            let h = sportTestHead(body)
            return (h.headline, h.sentence)
        default: return nil
        }
    }

    var body: some View {
        let h = tabHead ?? head
        let ring = store?.ring
        let recorded = store?.week.map { sportMoment($0) == .recorded } ?? false
        ScrollView {
            VStack(spacing: VK.gap) {
                hero(headline: h.0, sentence: h.1, level: ring?.level, display: ring?.level == nil ? nil : ring?.display)
                VStack(spacing: VK.gap) {
                    VKSegments(["Ma", "Hét", "Napló", "Test"], selected: $selected)
                    if store?.offline == true, store?.week != nil, selected == "Ma" || selected == "Hét" {
                        VStack(alignment: .leading, spacing: 8) {
                            VKOfflineChip("Nincs net — a legutóbb látott hetedet mutatom. A rögzítés így is megy, később elküldöm.")
                            if let age = store?.ageText {
                                Text(vkSentence(age)).font(.footnote).foregroundStyle(VK.ink3).padding(.horizontal, 4)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
            switch selected {
            case "Hét":
                if let o = store?.week, let schedule = store?.schedule {
                    SportHet(week: o, schedule: schedule, open: { hetSheet = $0 }, restore: restoreSlot)
                } else if store?.problem != nil {
                    SportError { Task { await store?.load(force: true) } }
                } else {
                    SportLoading()
                }
            case "Napló":
                if let journal = store?.journal, let list = journal.sessions {
                    SportNaplo(sessions: list, pending: store?.pending ?? [], today: store?.week?.today ?? sportPhoneToday(),
                               offline: journal.offline, ageText: penzAgeText(journal.age),
                               edit: { naploSheet = .edit($0) }, log: { sheet = .log })
                } else if store?.journal.problem != nil {
                    SportError { Task { await store?.journal.load(force: true) } }
                } else {
                    SportLoading()
                }
            case "Test":
                if let b = store?.bodyWeek, !b.isEmpty {
                    SportTest(body: b.body, shoulder: b.shoulder, gaps: b.gaps, week: store?.week, offline: b.offline,
                              why: { naploSheet = .why($0) }, ask: { openDestination(.chat) })
                } else if store?.bodyWeek.problem != nil {
                    SportError { Task { await store?.bodyWeek.load(force: true) } }
                } else {
                    SportLoading()
                }
            default:
                switch shown {
                case .loading: SportLoading()
                case .empty: SportEmpty { selected = "Hét" }
                case .error: SportError { Task { await store?.load(force: true) } }
                case .week(let o):
                    SportMa(week: o, open: { sheet = $0 }, undo: undoSkip, ask: { openDestination(.chat) })
                }
            }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .overlay(alignment: .top) {
            HStack {
                Button(action: back) {
                    Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink)
                        .frame(width: 48, height: 48).glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain).accessibilityLabel("Vissza")
                Spacer()
                // The old area page's room-level „Boop" door — reachable from every tab, Hét included.
                Button { openDestination(.chat) } label: {
                    VKBoopDot(size: 22).frame(width: 48, height: 48).glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain).accessibilityLabel("Boop").accessibilityHint("Kérdezd Boopot a sportodról")
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.horizontal, 16).padding(.top, 4)
        }
        .toolbar(.hidden, for: .navigationBar)
        .background(RoomSwipeBack().frame(width: 0, height: 0).accessibilityHidden(true))
        .preferredColorScheme(.dark)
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
            // `-sportSheet edit|why`: the first session's correction / the first hint's „miért?".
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
        .sheet(item: $hetSheet) { s in
            hetSheetView(s)
                .vkSheetStyle([.large])
        }
        .sheet(item: $naploSheet) { s in
            naploSheetView(s)
                .vkSheetStyle([.large])
        }
        // page-level presentation (boop-ios.md §9)
        .sheet(item: $sheet) { s in
            Group {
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
            .vkSheetStyle([.large])
        }
    }

    private func back() { if let closeRoom { closeRoom() } else { dismiss() } }

    /// The lit head: the title, the week's sport as a ring (done / planned), the headline and Boop's sentence, and the
    /// two actions the old page carried (Sport rögzítése · Heti rend).
    private func hero(headline: String, sentence: String, level: Double?, display: String?) -> some View {
        VStack(spacing: 12) {
            Text("Sport").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                .accessibilityAddTraits(.isHeader).padding(.top, 58)
            ZStack {
                VKRing(spec: VKRingSpec(value: level, hue: EdzesFulHue.sport), size: 150, stroke: 13)
                if let display {
                    Text(display).font(.system(size: 44, weight: .light, design: .rounded)).monospacedDigit().foregroundStyle(VK.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                } else {
                    Image(systemName: "sportscourt.fill").font(.system(size: 40)).foregroundStyle(VK.ink3)
                }
            }
            .frame(height: 170).padding(.top, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(sportRingLabel(store?.week?.weekCount))
            VStack(spacing: 4) {
                Text(headline).font(.title3.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if !sentence.isEmpty {
                    Text(sentence).font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { actions }
                VStack(spacing: 10) { actions }
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20).padding(.bottom, 24)
        .background { VKHeroPanel(tone: .terheles) }
    }

    @ViewBuilder private var actions: some View {
        VKButton("Sport rögzítése") { sheet = .log }
        VKButton("Heti rend", primary: false) { selected = "Hét" }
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

/// Today on the phone (`yyyy-MM-dd`), only for an event sheet opened before the week has loaded.
private func sportTodayYMD() -> String {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
    return f.string(from: BoopClock.now())
}

enum SportRoomSheet: String, Identifiable { case log, skip; var id: String { rawValue } }

/// The Napló correction and the Test „miért?" pages.
enum SportNaploSheet: Identifiable {
    case edit(SportSessionRecord)
    case why(SportWhy)
    var id: String {
        switch self {
        case .edit(let r): "edit-\(r.id)"
        case .why(let w): "why-\(w.title)"
        }
    }
}

// MARK: - States

private struct SportEmpty: View {
    let start: () -> Void
    var body: some View {
        VKCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                VKGlyphDisc(icon: "sportscourt.fill", hue: sportBlue, size: 44)
                Text("Mikor sportolsz?").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                Text("Írd be a heti rendedet — például röpi hétfőn 18:00-kor. Utána mellé teszem a kondit, és röpi után az órád adataiból kitöltöm a naplót.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                VKButton("Heti rend megadása", action: start)
            }
        }
    }
}

struct SportLoading: View {
    var body: some View {
        VStack(spacing: 14) {
            ForEach(0..<3, id: \.self) { i in
                RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous).fill(.white.opacity(0.06))
                    .frame(height: i == 0 ? 220 : 110)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm")
    }
}

struct SportError: View {
    let retry: () -> Void
    var body: some View {
        VKCard(padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Nem érem el a sportodat").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                Text("A szerver most nem válaszolt. A rögzítés így is megy, elteszem és később elküldöm.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                VKButton("Újra", primary: false, action: retry)
            }
        }
    }
}
