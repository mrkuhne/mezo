import SwiftUI
import BoopCore
import BoopDesign

/// **„A heted" in Porcelán** (row 5, `mezo-r36n9.421.23`): the same week as `AHetedPage` — numbers, the month, the
/// story, the lessons, the two decks, kept and watched patterns, the Heti tanulás step — with the floating dock and the
/// reward page; earlier weeks page read-only. Same store, same answers, same close; only the face is new.
struct PAHetedPage: View {
    let store: AHetedStore
    let onClose: () -> Void
    let onHeti: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase

    @State private var shown: String?
    @State private var patternPos: String?
    #if DEBUG
    @State private var previewOpened = false
    #endif
    @State private var factPos: String?
    @State private var storyOpen = false
    @State private var monthOpen = false
    @State private var evidence: AHetedAsk?
    @State private var refining: AHetedAsk?
    // SPIKE (mezo-r36n9.635.1): the trial sheet from a card, and what runs
    @State private var trialAsk: AHetedAsk?
    @State private var trialAdvance: (() -> Void)?
    private var spike: HangjaSpikeState { .shared }
    @State private var reward: AHetedRewardSummary?
    @State private var tick = 0
    @State private var jump: String?
    @State private var hetiCard: TDWeeklyCard?
    @State private var hetiDays: [TDIntakeDay] = []

    private var hue: PCHue { PAHeted.hue }
    private var monday: String { shown ?? store.reviewed }
    private var isReviewed: Bool { monday == store.reviewed }
    private var week: AHetedWeek? { store.weeks[monday] }
    private var hasHeti: Bool { ahHasHeti(store, testadatok) || hetiCard != nil }
    /// The week's learning card: live while it is there, the copy kept here once it was dismissed.
    private var shownCard: TDWeeklyCard? { ahHetiCard(store, testadatok) ?? hetiCard }
    private var showsDock: Bool { isReviewed && !store.isDone && reward == nil && week?.hasContent == true }

    var body: some View {
        ZStack {
            ScrollViewReader { proxy in
                PCPage(tab: PAHeted.tab) {
                    header
                } content: {
                    lead.id("top")
                    sections
                }
                .onChange(of: jump) { _, j in
                    guard let j else { return }
                    withAnimation(reduceMotion ? nil : PCMotion.navigate) { proxy.scrollTo(j, anchor: .center) }
                    jump = nil
                }
                #if DEBUG
                .task {
                    if let to = UserDefaults.standard.string(forKey: "hetedScroll") {
                        try? await Task.sleep(for: .milliseconds(900)); proxy.scrollTo(to, anchor: .top)
                        // the deck moves only after the page did: both at once left the page on top
                        if let c = UserDefaults.standard.string(forKey: "hetedCard") {
                            try? await Task.sleep(for: .milliseconds(900)); factPos = c
                        }
                    }
                }
                #endif
            }
            if showsDock {
                PAHetedDock(done: store.done(hasHeti: hasHeti), total: store.steps(hasHeti: hasHeti),
                            locked: hasHeti && !store.hetiReviewed, onLocked: { jump = "heti" }) {
                    Task {
                        await store.flush()   // answers still in their hold go out first, so the reward counts what landed
                        let summary = store.closeWeek()
                        await testadatok?.dismissCard()
                        withAnimation(reduceMotion ? PCMotion.fade : PCMotion.settle) { reward = summary }
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
                .zIndex(1)
            }
            if let reward {
                PAHetedRewardPage(summary: reward, hasHeti: hasHeti, streak: store.streak, onClose: onClose)
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .environment(\.pcSkin, PAHeted.tab.skin)
        .pcHaptic(.success, trigger: tick)
        // „Mire alapozom": the pattern's own page; an answer there lands on the card, steps the deck and comes back
        .navigationDestination(item: $evidence) { p in
            PAHetedObservationPage(ask: p, store: store, isReviewed: isReviewed,
                                   onAnswer: { v in
                                       answer(p, v)
                                       // the page is still going back: the answered card is seen first, then the deck steps
                                       next(after: p, in: week?.patterns ?? [], pos: $patternPos, wait: 1400)
                                       evidence = nil
                                   },
                                   onUndo: { withAnimation(reduceMotion ? nil : PCMotion.component) { store.undo(p.id) } })
                .vkPage()
        }
        .sheet(item: $trialAsk) { a in
            PAHetedTrialSheet(ask: a, step: HangjaSpike.step(a.id),
                              onStart: { w in spike.trials[a.id] = w; trialAsk = nil; answer(a, .watch); trialAdvance?() },
                              onClose: { trialAsk = nil })
                .pcSheetStyle()
        }
        .sheet(item: $refining) { a in
            PAHetedRefineSheet(ask: a, onSave: { text in answer(a, .refined(text)) }, onClose: { refining = nil })
                .pcSheetStyle()
        }
        // the bar is hidden on a pushed page; it comes back open, whatever the page under it was scrolled to
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
        .task(id: monday) {
            await store.load(monday: monday)
            if isReviewed { await loadHeti() }
        }
        .task(id: testadatok?.card?.weekStart) { if isReviewed { await loadHeti() } }
        .onChange(of: scenePhase) { _, p in
            if p == .active { Task { await store.load(monday: monday, force: true) } }
        }
        #if DEBUG
        .task {
            if UserDefaults.standard.string(forKey: "previewAHeted") == "reward" { reward = store.reward }
            if !previewOpened, let id = UserDefaults.standard.string(forKey: "pAHetedSheet") {
                previewOpened = true   // once: this runs again when the pushed page goes back
                try? await Task.sleep(for: .milliseconds(900))
                let a = ((store.current?.asks ?? []) + (store.current?.patternPool ?? [])).first { $0.id == id }
                if id.hasPrefix("p") { evidence = a } else { refining = a }
            }
        }
        #endif
    }

    private func loadHeti() async {
        if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() }
        if let c = ahHetiCard(store, testadatok) { hetiCard = c }
        if let td = testadatok, hasHeti { hetiDays = await td.days(weekStart: store.reviewed) }
    }

    // MARK: header — back, and the week as the page's one control

    /// The next older week with a story, or nil.
    private var older: String? { store.archive.filter { $0 < monday }.max() }
    /// The next newer week up to the reviewed one, or nil.
    private var newer: String? {
        guard !isReviewed else { return nil }
        return store.archive.filter { $0 > monday && $0 <= store.reviewed }.min() ?? store.reviewed
    }

    private var header: some View {
        HStack(spacing: 6) {
            PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: onClose)
            Spacer(minLength: 8)
            pager("chevron.left", "Előző hét", target: older)
            Text(store.range(monday)).font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit()
                .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
                .accessibilityLabel("A heted, \(store.range(monday))").accessibilityAddTraits(.isHeader)
            pager("chevron.right", "Következő hét", target: newer)
        }
        .frame(height: 48)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)   // a fixed 48 pt bar, like the dock: past this it pushed the page off the screen
    }

    private func pager(_ symbol: String, _ label: String, target: String?) -> some View {
        PCRoundButton(symbol, label: label, size: 36) { shown = target == store.reviewed ? nil : target }
            .disabled(target == nil).opacity(target == nil ? 0.35 : 1)
    }

    // MARK: lead — the one coloured card, the one scene

    private var lead: some View {
        let title = week?.memoir?.title ?? "Átnézzük a hetedet"
        return PCSceneCard(hue: hue, scene: "naptar", object: "pc-obj-naplo", fallback: "book.closed.fill", height: 196) {
            VStack(alignment: .leading, spacing: 10) {
                if !isReviewed { PCStatusPill("Korábbi hét", hue: hue) }
                Text(title).font(PCFont.display(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if isReviewed, let week {
                    if store.isDone {
                        HStack(spacing: 6) {
                            PCSymbol("checkmark.seal.fill").foregroundStyle(PC.better)
                            Text("Lezártad a hetet")
                        }
                        .font(PCFont.tile).foregroundStyle(PC.ink)
                    } else if !week.asks.isEmpty {
                        Text("\(week.asks.count) gyors kérdés · \(ahWaitingLine(week).components(separatedBy: " · ").last ?? "")")
                            .font(PCFont.bodyStrong).foregroundStyle(hue.text)
                            .accessibilityLabel("\(week.asks.count) gyors kérdés vár, \(ahWaitingLine(week).components(separatedBy: " · ").last ?? ""). Minden válaszoddal pontosabb leszek.")
                    }
                    if store.streak > 0 { PAHetedStreak(weeks: store.streak) }
                }
            }
        }
    }

    // MARK: sections

    @ViewBuilder private var sections: some View {
        if let week, week.hasContent || !week.numbers.isEmpty {
            if !week.numbers.isEmpty { numbers(week.numbers).id("numbers") }
            if let m = week.month { month(m).id("month") }
            if let memoir = week.memoir { story(memoir).id("story") }
            if week.hasLessons, let r = week.review { lessons(r).id("lessons") }
            if isReviewed && (!week.patterns.isEmpty || !week.candidates.isEmpty) && store.offline {
                HStack(spacing: 8) {
                    PCSymbol("wifi.slash").font(.footnote.weight(.semibold))
                    Text("Döntéshez net kell")
                }
                .font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink2)
                .accessibilityElement(children: .combine)
            }
            if isReviewed && !week.patterns.isEmpty { patterns(week.patterns).id("patterns") }
            if isReviewed && !week.candidates.isEmpty { facts(week.candidates).id("facts") }
            if !week.kept.isEmpty { kept(week.kept).id("kept") }
            if !week.watched.isEmpty { watched(week.watched).id("watched") }
            if isReviewed && hasHeti { hetiTanulas.id("heti") }
            if isReviewed && !week.asks.isEmpty {
                Text("Amire most nem válaszoltál, jövő héten visszajön.").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    .multilineTextAlignment(.center).frame(maxWidth: .infinity)
            }
        } else if store.loading {
            PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 14) {
                    PCBone(width: 230, height: 22); PCBone(width: 170, height: 22); PCBone(width: 200); PCBone(width: 250, height: 12)
                }
                .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Töltöm a hetedet")
        } else {
            VStack(spacing: 8) {
                Text(store.offline ? "Most nem érem el a hetedet" : "Erről a hétről még nincs mit átnézni")
                    .font(PCFont.tile).foregroundStyle(PC.ink)
                Text(store.offline ? "Ha újra lesz net, betöltöm." : "Vasárnap este megírom a hét történetét, hétfőn reggel jönnek a kérdések.")
                    .font(PCFont.body).foregroundStyle(PC.ink2)
            }
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity).padding(.vertical, 24)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: numbers — read, so pressed in

    private func numbers(_ items: [AHetedNumber]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard("Számokban", icon: "chart.bar.fill", hue: .sky, pressed: true) {
                LazyVGrid(columns: typeSize.isAccessibilitySize ? [GridItem(.flexible(), spacing: 0, alignment: .topLeading)]
                            : [GridItem(.adaptive(minimum: 140), spacing: 0, alignment: .topLeading)],
                          alignment: .leading, spacing: 0) {
                    ForEach(items) { n in
                        VStack(alignment: .leading, spacing: 6) {
                            PCSymbol(n.pcSymbol).font(.title2)
                            Text(n.value).font(PCFont.number(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Text(n.label).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(n.label): \(n.value)")
                    }
                }
                .padding(.horizontal, 4)
            }
        }
    }

    // MARK: Atlas's prose — the story and the month in his own surface

    private func story(_ m: AHetedMemoir) -> some View {
        prose(title: "A hét története", paras: m.paragraphs, open: $storyOpen)
    }

    private func month(_ text: String) -> some View {
        prose(title: "A hónapod", paras: AHetedMemoirSplit.paragraphs(text), open: $monthOpen)
    }

    private func prose(title: String, paras: [String], open: Binding<Bool>) -> some View {
        let more = paras.count > 1
        let shown = open.wrappedValue ? paras : Array(paras.prefix(1))
        return PCAtlasNote(title: title, text: shown.joined(separator: "\n\n"),
                           door: more ? (open.wrappedValue ? "Kevesebb" : "Tovább olvasom") : nil,
                           doorSymbol: more ? (open.wrappedValue ? "chevron.up" : "chevron.down") : nil,
                           onOpen: more ? { withAnimation(reduceMotion ? nil : PCMotion.component) { open.wrappedValue.toggle() } } : nil)
            .accessibilityHint(more ? (open.wrappedValue ? "Összecsukja" : "Kinyitja a teljes szöveget") : "")
    }

    // MARK: lessons — read-only rows in one well

    private func lessons(_ r: AHetedReview) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard("Tanulságok", icon: "book.pages.fill", hue: .sky, pressed: true) {
                VStack(spacing: 0) {
                    if let w = r.wentWell { lesson("star.fill", "Ami jól ment", w) }
                    if r.wentWell != nil && r.watchOut != nil { PCRule(inset: 56) }
                    if let w = r.watchOut { lesson("target", "Erre figyelj", w) }
                }
            }
        }
    }

    private func lesson(_ symbol: String, _ head: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            PCLeadIcon(fallback: symbol, hue: .sky).frame(width: 28, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                Text(head).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }

    // MARK: the two decks

    private func patterns(_ list: [AHetedAsk]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            deckHead("Igaz ez rád?", list)
            PAHetedDeck(items: list, current: $patternPos) { p in
                itemCard(p, choices: [("Igaz", .yes), ("Figyeljük", .watch), ("Nem rólam szól", .no)]) {
                    next(after: p, in: list, pos: $patternPos)
                }
            }
            if store.morePatternsWaiting > 0 && !store.offline { morePatternsButton(list) }
        }
    }

    private func facts(_ list: [AHetedAsk]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            deckHead("Jól tudom?", list)
            PAHetedDeck(items: list, current: $factPos) { f in
                // a card that may replace a fact has a third answer, next to „Igen” (mezo-r36n9.485.25)
                itemCard(f, choices: [("Igen", .yes)] + (f.canKeepBoth == true ? [("Mindkettő igaz", .both)] : [])
                         + [("Nem", .no), ("Pontosítom", .refined(""))]) {
                    next(after: f, in: list, pos: $factPos)
                }
            }
        }
    }

    private func deckHead(_ title: String, _ list: [AHetedAsk]) -> some View {
        let answered = list.filter { store.verdicts[$0.id] != nil }.count
        return HStack(alignment: .firstTextBaseline) {
            PCGroupHead(title)
            Text("\(answered) / \(list.count)").font(PCFont.number(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink2)
                .accessibilityLabel("\(list.count) kérdésből \(answered) megválaszolva")
        }
    }

    /// „Mutass még hármat" (mezo-r36n9.401): the deck stays three by default; the rest waits, never dropped.
    private func morePatternsButton(_ list: [AHetedAsk]) -> some View {
        let waiting = store.morePatternsWaiting
        return Button {
            let firstNew = list.count
            withAnimation(reduceMotion ? nil : PCMotion.component) { store.morePatterns() }
            if let w = store.current, w.patterns.indices.contains(firstNew) { patternPos = w.patterns[firstNew].id }
        } label: {
            PCTile(padding: 0) {
                PCShelfRow(symbol: "plus", hue: PAHeted.hue, title: "Még \(waiting) minta vár",
                           line: waiting > 3 ? "Mutass még hármat" : "Mutasd őket", opens: true)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Még \(waiting) minta vár")
        .accessibilityHint(waiting > 3 ? "Még három mintát hoz a paklira" : "A maradék mintákat hozza a paklira")
        .accessibilityAddTraits(.isButton)
    }

    private func next(after item: AHetedAsk, in list: [AHetedAsk], pos: Binding<String?>, wait: Int = 650) {
        guard let i = list.firstIndex(where: { $0.id == item.id }) else { return }
        let rest = list[(i + 1)...].first { store.verdicts[$0.id] == nil } ?? list.first { store.verdicts[$0.id] == nil && $0.id != item.id }
        guard let n = rest else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(wait))
            guard store.verdicts[item.id] != nil else { return }   // taken back meanwhile: his card stays in front
            withAnimation(reduceMotion ? nil : PCMotion.navigate) { pos.wrappedValue = n.id }
        }
    }

    private func itemCard(_ it: AHetedAsk, choices: [(String, AHetedVerdict)], advance: @escaping () -> Void) -> some View {
        let v = store.verdicts[it.id]
        return PCTile {
            VStack(alignment: .leading, spacing: 12) {
                // where a fact came from is his to know; a pattern's category and re-test count said nothing to him
                HStack(alignment: .top, spacing: 12) {
                    PCGlyphSeat(it.pcSymbol, hue: it.pcHue, size: 44)
                    if !it.isPattern {
                        PAHetedText(it.eyebrow).font(PCFont.label).foregroundStyle(it.pcHue.text).textCase(.uppercase).tracking(0.6)
                            .padding(.top, 4).fixedSize(horizontal: false, vertical: true)
                    } else if v == nil || v == .watch {
                        // SPIKE (mezo-r36n9.635.1): a pattern is a possible connection until he confirms it
                        PAHetedText("Lehetséges összefüggés").font(PCFont.label).foregroundStyle(it.pcHue.text).textCase(.uppercase).tracking(0.6)
                            .padding(.top, 4).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                }
                PAHetedText(it.title).font(PCFont.display(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let d = it.detail, !d.isEmpty {
                    PAHetedText(d).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
                }
                if let old = it.mergeSources, !old.isEmpty { PAHetedMergeSources(texts: old) }
                if it.isPattern {
                    Button { evidence = it } label: {
                        HStack(spacing: 4) {
                            Text("Mire alapozom")
                            Image(systemName: "chevron.right").font(.caption.weight(.bold)).accessibilityHidden(true)
                        }
                        .font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText)
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(PCPress())
                }
                Spacer(minLength: 0)
                if let v {
                    PAHetedStamp(verdict: v, kind: it.kind, merge: it.isMerge, canUndo: store.pending.contains(it.id),
                                 watchText: spike.trials[it.id].map { HangjaSpike.stamp(it.id, weeks: $0) }) {
                        spike.trials[it.id] = nil
                        withAnimation(reduceMotion ? nil : PCMotion.component) { store.undo(it.id) }
                    }
                    .transition(.opacity)
                } else {
                    Group {
                        if choices.count > 3 {   // four answers: two rows of two, so the card stays as tall as its neighbours
                            VStack(spacing: 8) {
                                PAHetedChoices { ForEach(choices.prefix(2), id: \.0) { c in choiceButton(it, c, advance) } }
                                PAHetedChoices { ForEach(choices.dropFirst(2), id: \.0) { c in choiceButton(it, c, advance) } }
                            }
                        } else {
                            PAHetedChoices { ForEach(choices, id: \.0) { c in choiceButton(it, c, advance) } }
                        }
                    }
                    .disabled(store.offline || store.isDone)
                    .opacity(store.offline ? 0.5 : 1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    /// The choices are raised pills; „Igaz" / „Igen" is filled. They are the card's own answers, not the page's action.
    private func choiceButton(_ it: AHetedAsk, _ c: (String, AHetedVerdict), _ advance: @escaping () -> Void) -> some View {
        PAHetedChoicePill(title: c.0, primary: c.1 == .yes) {
            if case .refined = c.1 { refining = it; return }
            if it.isPattern, c.1 == .watch { trialAdvance = advance; trialAsk = it; return }
            answer(it, c.1); advance()
        }
    }

    private func answer(_ it: AHetedAsk, _ v: AHetedVerdict) {
        withAnimation(reduceMotion ? nil : PCMotion.component) { store.answer(it, v) }
        tick += 1
    }

    // MARK: kept and watched — read-only shelves

    private func kept(_ list: [AHetedPattern]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard("Ezekre építek", icon: "star.fill", hue: .recovery, status: "\(list.count) megtartott minta", pressed: true) {
                VStack(spacing: 0) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, k in
                        if i > 0 { PCRule(inset: 52) }
                        patternRow(k.title, mark: "checkmark", color: PC.better, value: nil)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(k.title). Igaz.")
                    }
                }
            }
        }
    }

    /// „Figyelem" (mezo-r36n9.401): what he said „Figyeljük" to — Atlas keeps testing it every night and takes it as
    /// true on its own once it holds often enough; it is not asked again.
    /// The patterns with a running trial, each once (the deck and the pool can hold the same one).
    private var runningTrials: [AHetedAsk] {
        var seen = Set<String>()
        return ((week?.patterns ?? []) + (store.current?.patternPool ?? []))
            .filter { spike.trials[$0.id] != nil && seen.insert($0.id).inserted }
    }

    private func watched(_ list: [AHetedPattern]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard("Ezeket tesztelem tovább", icon: "scope", hue: .load, status: "\(list.count + runningTrials.count) figyelt minta", pressed: true) {
                VStack(spacing: 0) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, k in
                        if i > 0 { PCRule(inset: 52) }
                        patternRow(k.title, mark: "eye", color: PC.load, value: k.hits > 0 ? "\(k.hits)×" : nil)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(k.title). \(k.hits > 0 ? "Eddig \(k.hits) alkalommal igazolódott." : "Még teszteli.")")
                    }
                    // SPIKE: a running trial stands here with its end day, and opens its page
                    ForEach(runningTrials) { a in
                        PCRule(inset: 52)
                        Button { evidence = a } label: {
                            patternRow(a.title, mark: "eye", color: PC.load, value: "\(HangjaSpike.endDay(weeks: spike.trials[a.id] ?? 2, short: true))-ig")
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PCPress())
                        .accessibilityLabel("\(a.title). \(HangjaSpike.stamp(a.id, weeks: spike.trials[a.id] ?? 2)).")
                        .accessibilityHint("Megnyitja, mire alapozom")
                    }
                }
            }
        }
    }

    private func patternRow(_ title: String, mark: String, color: Color, value: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            PCSymbol(mark).font(.subheadline.weight(.bold)).foregroundStyle(color).frame(width: 22)
            Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let value { Text(value).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink2) }
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
    }

    // MARK: Heti tanulás (required before closing) — a raised tile: it opens the week's learning

    private var hetiTanulas: some View {
        let reviewed = store.hetiReviewed
        let marks = aHetedDayMarks(monday: store.reviewed, days: hetiDays)
        let toMark = hetiDays.isEmpty ? 0 : marks.filter { $0 == nil }.count
        let action = reviewed ? "Újra megnyitom" : (toMark > 0 ? "\(toMark) napot még jelölj meg" : "Átnézem")
        return Button {
            store.markHetiReviewed()
            tick += 1
            onHeti()
        } label: {
            PCTile {
                VStack(alignment: .leading, spacing: 14) {
                    let pill = PCStatusPill(reviewed ? "Átnézted" : (typeSize.isAccessibilitySize ? "Nézd át" : "A zárás előtt nézd át"), hue: reviewed ? .recovery : .load)
                    if typeSize.isAccessibilitySize {
                        Text("Heti tanulás").font(PCFont.group).foregroundStyle(PC.ink)
                        pill
                    } else {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Heti tanulás").font(PCFont.group).foregroundStyle(PC.ink)
                            Spacer(minLength: 8)
                            pill
                        }
                    }
                    if let card = shownCard {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(tdSigned(card.stepKcal)).font(PCFont.number(44, .semibold, relativeTo: .largeTitle)).monospacedDigit()
                                .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                            Text("kcal a napi alapodhoz").font(PCFont.body).foregroundStyle(PC.ink2)
                        }
                        if card.stepKcal != 0 {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(tdKcal(card.appliedBaseKcal - card.stepKcal)).strikethrough().foregroundStyle(PC.ink3)
                                Text("\(tdKcal(card.appliedBaseKcal)) kcal").foregroundStyle(PC.ink)
                            }
                            .font(PCFont.number(17, .semibold, relativeTo: .headline))
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("A napi alapod \(tdKcal(card.appliedBaseKcal - card.stepKcal)) helyett \(tdKcal(card.appliedBaseKcal)) kalória")
                        }
                    }
                    Text("A teljesnek jelölt napok evéséből és a súlytrendedből számolom, mennyit égetsz valójában. Minél pontosabbak a jelöléseid, annál jobb a becslés.")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
                    if !hetiDays.isEmpty { dayMarks(marks) }
                    HStack(spacing: 10) {
                        Text(action).font(PCFont.tile).foregroundStyle(PC.actionText).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        PCSymbol("arrow.right").font(.subheadline.weight(.bold)).foregroundStyle(PC.onAction)
                            .frame(width: 40, height: 40).background(Circle().fill(PC.action))
                            .accessibilityHidden(true)
                    }
                }
                .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(PCPress())
        // One short label instead of every line merged: status, the change, what is left, then the action.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(["Heti tanulás", reviewed ? "átnézted" : "a zárás előtt nézd át",
                             shownCard.map { "\(tdSigned($0.stepKcal)) kalória a napi alapodhoz" }, action]
            .compactMap { $0 }.joined(separator: ". "))
        .accessibilityHint("Megnyitja a heti tanulást. A teljesnek jelölt napok evéséből és a súlytrendedből számolom, mennyit égetsz valójában.")
        .accessibilityAddTraits(.isButton)
    }

    private func dayMarks(_ marks: [Int?]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    let m = marks[i]
                    VStack(spacing: 5) {
                        PCSymbol(m == 1 ? "checkmark" : (m == 0 ? "minus" : "questionmark"))
                            .font(.caption.weight(.heavy)).foregroundStyle(m == nil ? PC.ink2 : PC.onAction)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background {
                                if m == nil {
                                    PCPressed(radius: 10)
                                } else {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(m == 1 ? PC.better : PC.load)
                                }
                            }
                        Text(PAHetedMarks.short[i]).font(.caption2.weight(.semibold)).foregroundStyle(PC.ink3)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(PAHetedMarks.long[i]): \(PAHetedMarks.word(m))")
                }
            }
            // seven in a row cannot grow without end: they pushed the whole page wider than the smallest phone
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { legends }
                VStack(alignment: .leading, spacing: 4) { legends }
            }
            .font(.caption).foregroundStyle(PC.ink2)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var legends: some View {
        legend(PC.better, "teljes"); legend(PC.load, "hiányos"); legend(PC.well, "még nincs jelölve")
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 10, height: 10); Text(t) }
    }
}

// MARK: - The floating dock

/// Pinned at the bottom of the page the whole way down: the dial that fills one step per answer, the steps left, and
/// „Kész a hetem" — the page's one filled action once everything is answered; locked to „Heti tanulás" until that is
/// reviewed (a tap scrolls to it).
struct PAHetedDock: View {
    let done: Int
    let total: Int
    var locked = false
    var onLocked: () -> Void = {}
    let onDone: () -> Void
    private var all: Bool { done >= total }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { progress; Spacer(minLength: 6); button.fixedSize().layoutPriority(1) }
            VStack(alignment: .leading, spacing: 10) { HStack(spacing: 12) { progress }; button }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 10).padding(.trailing, 10).padding(.vertical, 10)
        .background { PCRaised(radius: PC.tileRadius, floating: true) }
        .padding(.horizontal, PC.margin - 8).padding(.bottom, 8)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(total) lépésből \(done) kész")
    }

    @ViewBuilder private var progress: some View {
        PCDial(value: Double(done), max: Double(max(total, 1)), hue: PAHeted.hue, size: 52, valueText: "\(done)/\(total)",
               parts: total, accessibilityName: "A heted")
            .accessibilityHidden(true)
        Text(all ? "Minden kész" : "Még \(total - done) lépés").font(PCFont.tile).foregroundStyle(PC.ink)
            .contentTransition(.numericText(value: Double(done)))
            .lineLimit(2).minimumScaleFactor(0.8)
    }

    @ViewBuilder private var button: some View {
        if locked {
            PCSecondaryButton("Heti tanulás", symbol: "lock.fill", action: onLocked)
                .accessibilityHint("A hét zárása előtt nézd át a heti tanulást. Odagörget.")
        } else if all {
            PCPrimaryButton("Kész a hetem", symbol: "checkmark", compact: true, action: onDone)
                .accessibilityHint("Lezárja a hetet.")
        } else {
            PCSecondaryButton("Kész", symbol: "checkmark", action: onDone)
                .accessibilityHint("Lezárja a hetet. Amire nem válaszoltál, jövő héten visszajön.")
        }
    }
}
