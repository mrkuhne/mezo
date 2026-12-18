import SwiftUI
import BoopCore
import BoopDesign

/// „A heted” (mezo-r36n9.320): the reviewed week — numbers, the month, the story, lessons, the two decks, kept
/// patterns, the Heti tanulás step — with the floating dock and the reward screen. Earlier weeks page read-only.
struct AHetedPage: View {
    let store: AHetedStore
    let onClose: () -> Void
    let onHeti: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var shown: String?
    @State private var patternPos: String?
    @State private var factPos: String?
    @State private var storyOpen = false
    @State private var monthOpen = false
    @State private var evidence: AHetedAsk?
    @Environment(\.pcFigureSex) private var figureSex
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var refining: AHetedAsk?
    @State private var reward: AHetedRewardSummary?
    @State private var tick = 0
    @State private var jump: String?
    @State private var hetiCard: TDWeeklyCard?
    @State private var hetiDays: [TDIntakeDay] = []

    private var monday: String { shown ?? store.reviewed }
    private var isReviewed: Bool { monday == store.reviewed }
    private var week: AHetedWeek? { store.weeks[monday] }
    private var hasHeti: Bool { ahHasHeti(store, testadatok) || hetiCard != nil }
    /// The week's learning card: live while it is there, the copy kept here once it was dismissed.
    private var shownCard: TDWeeklyCard? { ahHetiCard(store, testadatok) ?? hetiCard }

    var body: some View {
        ZStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 30) {
                        hero.id("top")
                        VStack(spacing: 30) { sections }
                            .padding(.horizontal, 16)
                    }
                    .padding(.bottom, showsDock ? 130 : 40)
                    .containerRelativeFrame(.horizontal)   // one wide row at the largest text must not push the whole page sideways
                }
                .scrollIndicators(.hidden)
                .onChange(of: jump) { _, j in
                    guard let j else { return }
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.6)) { proxy.scrollTo(j, anchor: .center) }
                    jump = nil
                }
                #if DEBUG
                .task {
                    if let to = UserDefaults.standard.string(forKey: "hetedScroll") {
                        try? await Task.sleep(for: .milliseconds(900)); proxy.scrollTo(to, anchor: .top)
                    }
                }
                #endif
            }
            .background(VK.ground.ignoresSafeArea())
            .vkPageBar(onBack: onClose)
            if showsDock {
                AHetedDock(done: store.done(hasHeti: hasHeti), total: store.steps(hasHeti: hasHeti),
                           locked: hasHeti && !store.hetiReviewed, onLocked: { jump = "heti" }) {
                    Task {
                        await store.flush()   // answers still in their hold go out first, so the reward counts what landed
                        let summary = store.closeWeek()
                        await testadatok?.dismissCard()
                        withAnimation(reduceMotion ? .easeInOut : .spring(duration: 0.6, bounce: 0.3)) { reward = summary }
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
                .zIndex(1)
            }
            if let reward {
                AHetedRewardScreen(summary: reward, hasHeti: hasHeti, streak: store.streak, onClose: onClose)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 1.05)))
                    .zIndex(2)
            }
        }
        .sensoryFeedback(.success, trigger: tick)
        .sheet(item: $evidence) { p in evidenceSheet(p).vkSheetStyle() }
        .sheet(item: $refining) { a in
            AHetedRefineSheet(ask: a) { text in answer(a, .refined(text)) }.vkSheetStyle([.medium])
        }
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
        }
        #endif
    }

    private var showsDock: Bool { isReviewed && !store.isDone && reward == nil && week?.hasContent == true }

    private func loadHeti() async {
        if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() }
        if let c = ahHetiCard(store, testadatok) { hetiCard = c }
        if let td = testadatok, hasHeti { hetiDays = await td.days(weekStart: store.reviewed) }
    }

    @ViewBuilder private var sections: some View {
        if let week, week.hasContent || !week.numbers.isEmpty {
            if !week.numbers.isEmpty { numbers(week.numbers).id("numbers") }
            if let m = week.month { monthScene(m).id("month") }
            if let memoir = week.memoir { storyScene(memoir).id("story") }
            if week.hasLessons, let r = week.review { lessons(r).id("lessons") }
            if isReviewed && (!week.patterns.isEmpty || !week.candidates.isEmpty) && store.offline {
                Label("Döntéshez net kell", systemImage: "wifi.slash").font(.footnote.weight(.semibold))
                    .foregroundStyle(VK.ink2).frame(maxWidth: .infinity, alignment: .leading)
            }
            if isReviewed && !week.patterns.isEmpty { patterns(week.patterns).id("patterns") }
            if isReviewed && !week.candidates.isEmpty { facts(week.candidates).id("facts") }
            if !week.kept.isEmpty { kept(week.kept).id("kept") }
            if !week.watched.isEmpty { watched(week.watched).id("watched") }
            if isReviewed && hasHeti { hetiTanulas.id("heti") }
            if isReviewed && !week.asks.isEmpty {
                Text("Amire most nem válaszoltál, jövő héten visszajön.").font(.footnote).foregroundStyle(VK.ink3)
                    .frame(maxWidth: .infinity).padding(.top, 10)
            }
        } else if store.loading {
            VKSkeleton("Töltöm a hetedet") {
                VStack(alignment: .leading, spacing: 14) {
                    VKBone(230, height: 26); VKBone(170, height: 26); VKBone(200); VKBone(250, height: 12)
                }
                .frame(maxWidth: .infinity, minHeight: 160, alignment: .topLeading).vkShimmer()
            }
        } else {
            VStack(spacing: 10) {
                ahIcon("kaja-ikon-journal", 64)
                Text(store.offline ? "Most nem érem el a hetedet" : "Erről a hétről még nincs mit átnézni")
                    .font(.headline).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                Text(store.offline ? "Ha újra lesz net, betöltöm." : "Vasárnap este megírom a hét történetét, hétfőn reggel jönnek a kérdések.")
                    .font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 40)
        }
    }

    // MARK: hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            VKPageHead("A heted", line: isReviewed ? nil : "Korábbi hét").padding(.horizontal, -4)
            HStack(spacing: 12) {
                pager("chevron.left", "Előző hét", target: older)
                Text(store.range(monday)).font(.headline).foregroundStyle(VK.ink).monospacedDigit()
                pager("chevron.right", "Következő hét", target: newer)
                Spacer(minLength: 0)
            }
            if let story = week?.memoir?.title {
                Text(story).font(.title.weight(.bold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, PorcelanLook.on ? 128 : 96)
            }
            if isReviewed, let week {
                VStack(alignment: .leading, spacing: 8) {
                    if store.isDone {
                        Label("Lezártad a hetet", systemImage: "checkmark.seal.fill").font(.headline).foregroundStyle(VK.ink)
                    } else if !week.asks.isEmpty {
                        Text("\(week.asks.count) gyors kérdés vár · \(ahWaitingLine(week).components(separatedBy: " · ").last ?? "")")
                            .font(.headline).foregroundStyle(VK.ink)
                        Text("Minden válaszoddal pontosabb leszek.").font(.subheadline).foregroundStyle(VK.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if store.streak > 0 { AHetedStreakChip(weeks: store.streak) }
                }
                .padding(.trailing, PCFigure.shows("naptar", sex: figureSex, typeSize: typeSize) ? 128 : 0)
            }
        }
        .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 28)
        .background {
            ZStack(alignment: .topTrailing) {
                VKHeroPanel(tone: .alvas)
                if !PCFigure.shows("naptar", sex: figureSex, typeSize: typeSize) {
                    ahIcon("kaja-ikon-journal", 150).rotationEffect(.degrees(-10)).opacity(0.9)
                        .shadow(color: VK.alvas.opacity(0.6), radius: 30).offset(x: 40, y: 64)
                }
            }
            .overlay(alignment: .bottomTrailing) { PCHeadFigure("naptar", height: 178, maxWidth: 128).padding(.trailing, 14) }
        }
    }

    /// The next older week with a story, or nil.
    private var older: String? { store.archive.filter { $0 < monday }.max() }
    /// The next newer week up to the reviewed one, or nil.
    private var newer: String? {
        guard !isReviewed else { return nil }
        return store.archive.filter { $0 > monday && $0 <= store.reviewed }.min() ?? store.reviewed
    }

    private func pager(_ icon: String, _ label: String, target: String?) -> some View {
        VKRoundButton(icon, label: label) { shown = target == store.reviewed ? nil : target }
        .disabled(target == nil).opacity(target == nil ? 0.3 : 1)
    }

    // MARK: numbers

    private func numbers(_ items: [AHetedNumber]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            AHetedSceneHead(eyebrow: "Számokban", title: "A heted röviden", color: VK.regen2)
            VKSceneCarousel(items: items, widthFraction: 0.5, height: 170) { s in
                VStack(alignment: .leading, spacing: 10) {
                    ahIcon(s.icon, 52)
                    Text(s.value).font(.system(size: 26, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                        .minimumScaleFactor(0.7).lineLimit(1)
                    Text(s.label).font(.subheadline).foregroundStyle(VK.ink2).lineLimit(2)
                    Spacer(minLength: 0)
                }
                .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(LinearGradient(colors: [s.hue.opacity(0.32), VK.ground.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: prose scenes

    private func monthScene(_ text: String) -> some View {
        proseScene(eyebrow: "A hónapod", title: "Egy hónap egy pillantásra", paras: AHetedMemoirSplit.paragraphs(text),
                   icon: "kaja-ikon-trend", hue: VK.alvas, open: $monthOpen)
    }

    private func storyScene(_ m: AHetedMemoir) -> some View {
        proseScene(eyebrow: "A hét története", title: m.title, paras: m.paragraphs,
                   icon: "kaja-ikon-journal", hue: VK.terheles, open: $storyOpen)
    }

    private func proseScene(eyebrow: String, title: String, paras: [String], icon: String, hue: Color, open: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    VKEyebrow(eyebrow, hue)
                    Text(title).font(.title2.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 8)
                ahIcon(icon, 54)
            }
            ForEach(Array((open.wrappedValue ? paras : Array(paras.prefix(1))).enumerated()), id: \.offset) { _, p in
                Text(p).font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            if paras.count > 1 {
                Button { withAnimation(reduceMotion ? nil : .smooth) { open.wrappedValue.toggle() } } label: {
                    HStack(spacing: 6) {
                        Text(open.wrappedValue ? "Kevesebb" : "Tovább olvasom")
                        PCSymbol(open.wrappedValue ? "chevron.up" : "chevron.down").font(.caption.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(VK.fg.opacity(0.08)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 22).padding(.horizontal, 20)
        .background { VKSceneBand(hue, VK.alvas).padding(.horizontal, -16) }
    }

    private struct Lesson: Identifiable { let id: Int; let icon: String; let head: String; let text: String; let hue: Color }

    private func lessons(_ r: AHetedReview) -> some View {
        let items = [r.wentWell.map { Lesson(id: 1, icon: "kaja-ikon-react-good", head: "Ami jól ment", text: $0, hue: VK.better) },
                     r.watchOut.map { Lesson(id: 2, icon: "kaja-ikon-question", head: "Erre figyelj", text: $0, hue: VK.terheles) }]
            .compactMap { $0 }
        return VStack(alignment: .leading, spacing: 14) {
            AHetedSceneHead(eyebrow: "Tanulságok", title: "Mi ment jól, mire figyelj", color: VK.better)
            VKSceneCarousel(items: items, widthFraction: 0.82, height: 170) { s in
                HStack(alignment: .top, spacing: 14) {
                    ahIcon(s.icon, 56)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(s.head).font(.headline).foregroundStyle(VK.ink)
                        Text(s.text).font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(LinearGradient(colors: [s.hue.opacity(0.3), VK.ground.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: decks

    private func patterns(_ list: [AHetedAsk]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            AHetedSceneHead(eyebrow: "Új minták", title: "Igaz ez rád?", color: VK.alvas2,
                            trailing: "\(list.filter { store.verdicts[$0.id] != nil }.count) / \(list.count)")
            AHetedDeck(items: list, current: $patternPos) { p in
                itemCard(p, choices: [("Igaz", .yes), ("Figyeljük", .watch), ("Nem rólam szól", .no)]) {
                    next(after: p, in: list, pos: $patternPos)
                }
            }
            if store.morePatternsWaiting > 0 && !store.offline { morePatternsButton(list) }
        }
    }

    /// „Mutass még hármat” (mezo-r36n9.401): the deck stays three by default; the rest waits, never dropped.
    private func morePatternsButton(_ list: [AHetedAsk]) -> some View {
        let waiting = store.morePatternsWaiting
        return Button {
            let firstNew = list.count
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.45)) { store.morePatterns() }
            if let w = store.current, w.patterns.indices.contains(firstNew) { patternPos = w.patterns[firstNew].id }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "plus.circle").accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Még \(waiting) minta vár").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Text(waiting > 3 ? "Mutass még hármat" : "Mutasd őket").font(.footnote).foregroundStyle(VK.ink2)
                }
                Spacer(minLength: 0)
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass() }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Még \(waiting) minta vár")
        .accessibilityHint(waiting > 3 ? "Még három mintát hoz a paklira" : "A maradék mintákat hozza a paklira")
    }

    private func facts(_ list: [AHetedAsk]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            AHetedSceneHead(eyebrow: "Ezt tanultam rólad", title: "Jól tudom?", color: VK.regen2,
                            trailing: "\(list.filter { store.verdicts[$0.id] != nil }.count) / \(list.count)")
            AHetedDeck(items: list, current: $factPos) { f in
                itemCard(f, choices: [("Igen", .yes), ("Nem", .no), ("Pontosítom", .refined(""))]) {
                    next(after: f, in: list, pos: $factPos)
                }
            }
        }
    }

    private func next(after item: AHetedAsk, in list: [AHetedAsk], pos: Binding<String?>) {
        guard let i = list.firstIndex(of: item) else { return }
        let rest = list[(i + 1)...].first { store.verdicts[$0.id] == nil } ?? list.first { store.verdicts[$0.id] == nil && $0 != item }
        guard let n = rest else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(650))
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.45)) { pos.wrappedValue = n.id }
        }
    }

    private func itemCard(_ it: AHetedAsk, choices: [(String, AHetedVerdict)], advance: @escaping () -> Void) -> some View {
        let v = store.verdicts[it.id]
        let lit: Bool = { if case .refined = v { true } else { v == .yes } }()
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VKEyebrow(it.eyebrow, it.hue)
                Spacer(minLength: 8)
                if it.isPattern && it.hits + it.misses > 0 {
                    AHetedBelief(hits: it.hits, misses: it.misses, hue: it.hue).frame(width: 46, height: 46)
                }
            }
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(it.title).font(.title3.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    if let d = it.detail, !d.isEmpty {
                        Text(d).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                ahIcon(it.icon, 58)
            }
            if it.isPattern {
                Button { evidence = it } label: {
                    HStack(spacing: 6) { Text("Mire alapozom"); Image(systemName: "chevron.right").font(.caption.weight(.bold)) }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            if let v {
                AHetedStamp(verdict: v, kind: it.kind, canUndo: store.pending.contains(it.id)) {
                    withAnimation(.smooth) { store.undo(it.id) }
                }
                .transition(reduceMotion ? .opacity : .scale(scale: 1.6).combined(with: .opacity))
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { ForEach(choices, id: \.0) { c in choiceButton(it, c, advance) } }
                    VStack(spacing: 8) { ForEach(choices, id: \.0) { c in choiceButton(it, c, advance) } }
                }
                .disabled(store.offline || store.isDone)
                .opacity(store.offline ? 0.5 : 1)
            }
        }
        .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [it.hue.opacity(v == nil ? 0.32 : 0.14), VK.ground.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(it.hue.opacity(v == nil ? 0.25 : 0.08)))
        }
        .overlay { if lit { AHetedSparkle(hue: it.hue).allowsHitTesting(false) } }
        .opacity(v == nil ? 1 : 0.92)
    }

    private func choiceButton(_ it: AHetedAsk, _ c: (String, AHetedVerdict), _ advance: @escaping () -> Void) -> some View {
        let primary = c.1 == .yes
        return Button {
            if case .refined = c.1 { refining = it; return }
            answer(it, c.1); advance()
        } label: {
            Text(c.0).font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize()
                .foregroundStyle(primary ? VK.ground : VK.ink)
                .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(primary ? VK.fg : .black.opacity(0.25)))
                .overlay(Capsule().strokeBorder(primary ? .clear : VK.fg.opacity(0.18)))
        }
        .buttonStyle(.plain)
    }

    private func answer(_ it: AHetedAsk, _ v: AHetedVerdict) {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.4)) { store.answer(it, v) }
        tick += 1
    }

    // MARK: kept shelf

    private func kept(_ list: [AHetedPattern]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            AHetedSceneHead(eyebrow: "Megtartott minták", title: "Ezekre építek", color: VK.terheles2, trailing: "\(list.count)")
            VKSceneCarousel(items: list, widthFraction: 0.56, height: 168) { k in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        ahIcon("kaja-ikon-trend", 44)
                        Spacer()
                        TDPill(text: "Igaz", color: VK.better, icon: "checkmark")
                    }
                    Text(k.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .lineLimit(4).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background { VKGlass() }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: watched shelf

    /// „Figyelem” (mezo-r36n9.401): what he said „Figyeljük” to — Boop keeps testing it every night and takes it as
    /// true on its own once it holds often enough; it is not asked again.
    private func watched(_ list: [AHetedPattern]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            AHetedSceneHead(eyebrow: "Figyelem", title: "Ezeket tesztelem tovább", color: VK.alvas2, trailing: "\(list.count)")
            VKSceneCarousel(items: list, widthFraction: 0.56, height: 168) { k in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        ahIcon("kaja-ikon-target", 44)
                        Spacer()
                        TDPill(text: k.hits > 0 ? "\(k.hits)× igaz" : "Figyelem", color: VK.terheles2, icon: "eye")
                    }
                    Text(k.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .lineLimit(4).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background { VKGlass() }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(k.title). \(k.hits > 0 ? "Eddig \(k.hits) alkalommal igazolódott." : "Még teszteli.")")
            }
        }
    }

    // MARK: Heti tanulás (required before closing)

    /// 1 = teljes, 0 = hiányos, nil = még jelölni kell — per day of the reviewed week.
    private var marks: [Int?] {
        (0..<7).map { i in
            guard let date = tdAddDays(store.reviewed, i), let d = hetiDays.first(where: { $0.date == date }) else { return nil }
            if d.mark == "complete" || d.status == "confirmed_complete" || d.status == "usable" { return 1 }
            if d.mark == "incomplete" || d.status == "marked_incomplete" { return 0 }
            return nil
        }
    }

    private var hetiTanulas: some View {
        let reviewed = store.hetiReviewed
        let marks = self.marks
        let toMark = hetiDays.isEmpty ? 0 : marks.filter { $0 == nil }.count
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    VKEyebrow("Heti tanulás", VK.regen2)
                    Text(reviewed ? "Átnézted" : "A zárás előtt nézd át").font(.caption.weight(.bold))
                        .foregroundStyle(reviewed ? VK.ground : VK.ink)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(reviewed ? VK.better : VK.terheles.opacity(0.35)))
                }
                Spacer(minLength: 8)
                ahIcon("kaja-ikon-target", 76).rotationEffect(.degrees(-8))
            }
            if let card = shownCard {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(tdSigned(card.stepKcal)).font(.system(size: 52, weight: .bold, design: .rounded)).monospacedDigit()
                        .foregroundStyle(VK.ink).minimumScaleFactor(0.6).lineLimit(1)
                    Text("kcal a napi alapodhoz").font(.title3.weight(.medium)).foregroundStyle(VK.ink2)
                }
                if card.stepKcal != 0 {
                    HStack(spacing: 10) {
                        Text(tdKcal(card.appliedBaseKcal - card.stepKcal)).strikethrough().foregroundStyle(VK.ink3)
                        Image(systemName: "arrow.right").foregroundStyle(VK.regen2).accessibilityHidden(true)
                        Text("\(tdKcal(card.appliedBaseKcal)) kcal").foregroundStyle(VK.ink)
                    }
                    .font(.headline.monospacedDigit())
                }
            }
            Text("A teljesnek jelölt napok evéséből és a súlytrendedből számolom, mennyit égetsz valójában. Minél pontosabbak a jelöléseid, annál jobb a becslés.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            if !hetiDays.isEmpty {
                HStack(spacing: 6) {
                    ForEach(0..<7, id: \.self) { i in
                        let m = marks[i]
                        VStack(spacing: 5) {
                            PCSymbol(m == 1 ? "checkmark" : (m == 0 ? "minus" : "questionmark"))
                                .font(.caption.weight(.heavy)).foregroundStyle(m == nil ? VK.ink : VK.ground)
                                .frame(maxWidth: .infinity, minHeight: 34)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(m == 1 ? VK.better : (m == 0 ? VK.terheles2 : VK.fg.opacity(0.1))))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(m == nil ? VK.terheles2.opacity(0.7) : .clear, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                            Text(["H", "K", "Sze", "Cs", "P", "Szo", "V"][i]).font(.caption2.weight(.semibold)).foregroundStyle(VK.ink3)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(["Hétfő", "Kedd", "Szerda", "Csütörtök", "Péntek", "Szombat", "Vasárnap"][i]): \(m == 1 ? "teljes" : (m == 0 ? "hiányos" : "még nincs jelölve"))")
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { legends }
                    VStack(alignment: .leading, spacing: 4) { legends }
                }
                .font(.caption).foregroundStyle(VK.ink2)
            }
            Button {
                store.markHetiReviewed()
                tick += 1
                onHeti()
            } label: {
                HStack(spacing: 8) {
                    Text(reviewed ? "Újra megnyitom" : (toMark > 0 ? "\(toMark) napot még jelölj meg" : "Átnézem")).font(.headline)
                    Image(systemName: "arrow.right").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(reviewed ? VK.ink : VK.ground).frame(maxWidth: .infinity, minHeight: 50)
                .background(Capsule().fill(reviewed ? AnyShapeStyle(VK.fg.opacity(0.1)) : AnyShapeStyle(VK.fg)))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Megnyitja a heti tanulást")
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [VK.regen.opacity(0.4), VK.alvas.opacity(0.18), VK.ground.opacity(0.8)], startPoint: .topTrailing, endPoint: .bottomLeading))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(reviewed ? VK.better.opacity(0.6) : VK.terheles2.opacity(0.5), lineWidth: 1.5))
        }
        .overlay { if reviewed { AHetedSparkle(hue: VK.regen2).allowsHitTesting(false) } }
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 10, height: 10); Text(t) }
    }

    // MARK: sheets

    @ViewBuilder private var legends: some View {
        legend(VK.better, "teljes"); legend(VK.terheles2, "hiányos"); legend(VK.fg.opacity(0.25), "még nincs jelölve")
    }

    private func evidenceSheet(_ p: AHetedAsk) -> some View {
        VKSheetFrame(tone: .alvas, eyebrow: "Mire alapozom", title: p.title, scene: "tervez") {
            VStack(alignment: .leading, spacing: VK.gap) {
                VKCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        if p.hits + p.misses > 0 {
                            Text("\(p.hits + p.misses) alkalomból \(p.hits)-szer volt igaz").font(.headline).foregroundStyle(VK.ink)
                            HStack(spacing: 4) {
                                ForEach(0..<min(p.hits + p.misses, 30), id: \.self) { i in
                                    RoundedRectangle(cornerRadius: 4).fill(i < p.hits ? VK.better : VK.track).frame(height: 22)
                                }
                            }
                            .accessibilityHidden(true)
                        }
                        if let d = p.detail { Text(d).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true) }
                        ForEach(p.evidence, id: \.self) { e in
                            Label { Text(e).fixedSize(horizontal: false, vertical: true) } icon: { Circle().fill(VK.better).frame(width: 6, height: 6) }
                                .font(.footnote).foregroundStyle(VK.ink2)
                        }
                        if p.hits + p.misses == 0 && p.evidence.isEmpty {
                            Text("Ezt még kevés alkalom mutatja, ezért kérdezlek: ha figyeljük, a következő hetekben megnézem, igaz-e.")
                                .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Text("Ha rólad szól, jelöld igaznak: beépítem a tanácsaimba. Ha nem, nem hozom elő többet.")
                    .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// „Pontosítom”: his own wording of a fact or a life event.
struct AHetedRefineSheet: View {
    let ask: AHetedAsk
    let onSave: (String) -> Void
    @State private var text = ""
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VKSheetFrame(tone: .alvas, eyebrow: "Pontosítom", title: "Hogyan igaz?", scene: "beszelget") {
            VStack(alignment: .leading, spacing: VK.gap) {
                TextField("Írd le a saját szavaiddal", text: $text, axis: .vertical)
                    .lineLimit(2...5).font(.body).foregroundStyle(VK.ink)
                    .padding(14).background(RoundedRectangle(cornerRadius: 16).fill(VK.fg.opacity(0.08)))
                VKButton("Megjegyzem") {
                    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty else { return }
                    onSave(t); dismiss()
                }
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onAppear { text = ask.title }
    }
}

enum AHetedMemoirSplit {
    static func paragraphs(_ s: String) -> [String] {
        let p = s.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return p.isEmpty ? [s] : p
    }
}
