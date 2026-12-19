import SwiftUI
import BoopCore
import BoopDesign

/// The Test tab (spec §5.7, `mezo-r36n9.288.7`): reads Health (VitalsStore), the Súly snapshot and the brief, and
/// hands the page one built state. Reads when the tab appears and when the app comes back, never at launch.
struct TestTab: View {
    let onSleep: () -> Void
    let onWeight: () -> Void
    /// Opens the Testadatok és célok page (a shell layer, `mezo-r36n9.288.29`).
    var onTestadatok: () -> Void = {}

    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(\.openPick) private var openPick
    /// Porcelán: the one day the whole app looks at (nil = today).
    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(\.scenePhase) private var scenePhase
    @State private var connecting = false
    /// A past day picked from the calendar (`.288.15`), and its brief once it is here; nil = today.
    @State private var pastDay: String?
    @State private var pastBrief: Brief?
    @State private var calendarOpen = false
    /// The guided setup from the card or the nudge (a page-level cover).
    @State private var wizard = false
    @Environment(RutinHub.self) private var rutin: RutinHub?
    /// The once-only nudge was answered on this phone for this account.
    @State private var nudgeDone = true

    #if DEBUG
    @MainActor private static var testOpened = false
    #endif

    private var showNudge: Bool {
        guard let t = testadatok else { return false }
        return TDNudge.shouldShow(profile: t.profile, hasGoal: t.hasGoal, seasonKnown: t.seasonKnown, loaded: !t.loading && t.profile != nil,
                                  offline: t.offline, done: nudgeDone)
    }

    private func answerNudge() {
        if let id = link?.userId { UserDefaults.standard.set(true, forKey: TDNudge.key(id)) }
        withAnimation(.smooth) { nudgeDone = true }
    }

    var body: some View {
        let selected = pastDay ?? today
        face(selected)
            .task(id: chrome?.day) { followChrome() }
            .task(id: vitals != nil) { await vitals?.load() }
            .task(id: testadatok != nil) {
                if let id = link?.userId { nudgeDone = UserDefaults.standard.bool(forKey: TDNudge.key(id)) }
                #if DEBUG
                if UserDefaults.standard.string(forKey: "previewTestadatok") == "nudge" { nudgeDone = false }
                #endif
                await testadatok?.load()
            }
            .fullScreenCover(isPresented: $wizard) {
                if RutinFeature.enabled, let rutin {
                    RutinWizardCover(launch: rutin.startLaunch(), hub: rutin) { Task { await testadatok?.load() } }
                } else if let testadatok {
                    TDWizard(store: testadatok, suly: suly, first: 1, onClose: { wizard = false })
                }
            }
            .task(id: suly != nil) { await suly?.load() }
            .onChange(of: ritmus?.weightTick) { Task { await suly?.load(force: true) } }
            .onChange(of: scenePhase) { _, p in if p == .active { Task { await vitals?.load() } } }
            .connectCover(link, isPresented: $connecting)
            .sheet(isPresented: $calendarOpen) {
                if PorcelanLook.on {
                    // the strip's weigh-in dots moved here with the day picking
                    PCCalendarSheet(selected: pastDay.flatMap(testNoon) ?? Date(), hue: .lavender, marks: weighIns, latest: Date()) { picked in
                        calendarOpen = false
                        pick(picked)
                    }
                    .pcSheetStyle()
                } else {
                    VKCalendarSheet(selected: pastDay.flatMap(testNoon) ?? Date(), hue: .regeneracio, latest: Date()) { picked in
                        calendarOpen = false
                        pick(picked)
                    }
                    .vkSheetStyle()
                }
            }
            #if DEBUG
            // Simulator review: `-testDay yyyy-MM-dd` opens a past day, `-testCalendar YES` the calendar.
            .task {
                let d = UserDefaults.standard
                if let day = d.string(forKey: "testDay") { pick(testNoon(day)) }
                if d.bool(forKey: "testCalendar") { calendarOpen = true }
                // `-testOpen sleep|weight|testadatok|sleepLog|weightLog|connect|wizard`: the page's own doors, the same
                // closures its cards and buttons call (the review scripts cannot tap the simulator).
                // once per launch: the task runs again whenever the page reappears after a pop or a cover
                if let door = d.string(forKey: "testOpen"), !Self.testOpened {
                    Self.testOpened = true
                    try? await Task.sleep(for: .seconds(1.5))
                    guard !Task.isCancelled else { return }
                    switch door {
                    case "sleep": onSleep()
                    case "weight": onWeight()
                    case "testadatok": onTestadatok()
                    case "sleepLog": openPick(.quick(.sleep))
                    case "weightLog": openPick(.quick(.weight))
                    case "connect": connecting = true
                    case "wizard": wizard = true
                    default: break
                    }
                }
            }
            #endif
    }

    /// The page's face: Porcelán's, or the shipping one (`-porcelan NO`).
    @ViewBuilder private func face(_ selected: String) -> some View {
        if PorcelanLook.on {
            PTestPage(state: state, isToday: pastDay == nil,
                      day: pastDay.flatMap(testNoon),
                      onCalendar: { calendarOpen = true },
                      onToday: { pick(nil) },
                      onSleep: onSleep, onSleepLog: { openPick(.quick(.sleep)) },
                      onWeight: onWeight, onWeightLog: { openPick(.quick(.weight)) }, onConnect: { connecting = true },
                      testadatok: testadatok, showNudge: showNudge,
                      onTestadatok: onTestadatok, onWizard: { wizard = true },
                      onNudgeStart: { answerNudge(); wizard = true }, onNudgeLater: answerNudge)
        } else {
            TestPage(state: state, onCalendar: { calendarOpen = true },
                     dateLine: EdzesFulBuild.dateLine(selected), week: TestWeek.days(today: today, selected: selected, weighIns: weighIns),
                     onPickDay: { pick(testNoon($0)) },
                     onWeek: { pick(testNoon(NaploWeek.shift(selected, weeks: $0, today: today))) },
                     onSleep: onSleep, onSleepLog: { openPick(.quick(.sleep)) },
                     onWeight: onWeight, onWeightLog: { openPick(.quick(.weight)) }, onConnect: { connecting = true },
                     testadatok: testadatok, showNudge: showNudge,
                     onTestadatok: onTestadatok, onWizard: { wizard = true },
                     onNudgeStart: { answerNudge(); wizard = true }, onNudgeLater: answerNudge)
        }
    }

    /// The shared day moved (another page, or this one): follow it.
    private func followChrome() {
        guard PorcelanLook.on, let chrome else { return }
        apply(chrome.day)
    }

    private var today: String { vitals?.today.isEmpty == false ? vitals!.today : testDay(Date()) }

    /// The days with a weigh-in — the strip's mark on the Test tab (`.349`).
    private var weighIns: Set<String> { Set((suly?.snapshot?.logs ?? []).map { String($0.date.prefix(10)) }) }

    /// A picked day: today (or later) goes back to the live page; a past day is judged from what is already read.
    private func pick(_ date: Date?) {
        if PorcelanLook.on { chrome?.pick(date) }
        apply(date)
    }

    private func apply(_ date: Date?) {
        let day = date.map { testDay($0) }
        let next = (day == nil || day! >= testDay(Date())) ? nil : day
        guard next != pastDay else { return }
        pastDay = next
        pastBrief = nil
        guard let next, let morning else { return }
        Task {
            let b = try? await morning.brief(for: next)
            if pastDay == next { pastBrief = b }
        }
    }

    private var state: TestState {
        #if DEBUG
        if let mode = UserDefaults.standard.string(forKey: "previewTest") { return .preview(mode) }
        #endif
        let day = pastDay ?? today
        let brief = pastDay == nil ? morning?.brief : pastBrief
        let inputs = bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: brief, today: day, past: pastDay != nil)
        let load = testLoad(vitals)
        return testState(inputs, load: load, brief: brief, today: day,
                         sulyProblem: suly?.problem != nil, sulyAge: pastDay == nil ? suly?.ageText : nil)
    }
}

/// **Test** — the body tab (spec §5.7, §11, `mezo-r36n9.288.7`): the Egészségfigyelő summary in the lit top panel,
/// then Alvás and Súly first (owner), then every other body value as a trend card against your own usual range.
struct TestPage: View {
    let state: TestState
    var onCalendar: () -> Void = {}
    /// The shown day in the Edzés head's wording („december 10., csütörtök"), and its Mon–Sun week (`.349`).
    var dateLine: String = ""
    var week: [NaploWeekDay] = []
    var onPickDay: (String) -> Void = { _ in }
    var onWeek: (Int) -> Void = { _ in }
    let onSleep: () -> Void
    let onSleepLog: () -> Void
    let onWeight: () -> Void
    let onWeightLog: () -> Void
    let onConnect: () -> Void
    var testadatok: TestadatokStore? = nil
    var showNudge = false
    var onTestadatok: () -> Void = {}
    var onWizard: () -> Void = {}
    var onNudgeStart: () -> Void = {}
    var onNudgeLater: () -> Void = {}
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: VK.gap) {
                hero
                VStack(spacing: VK.gap) {
                    TestSceneCarousel(state: state, testadatok: testadatok, onSleep: onSleep, onSleepLog: onSleepLog,
                                      onWeight: onWeight, onWeightLog: onWeightLog, onTestadatok: onTestadatok,
                                      onWizard: onWizard).id("sleep")
                    summaryCard.id("summary")
                    if showNudge {
                        TDNudgeCard(onStart: onNudgeStart, onLater: onNudgeLater)
                            .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }
                    ForEach(state.groups) { g in TestGroupCarousel(group: g).id(g.id) }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 170)
        }
        .scrollIndicators(.hidden)
        #if DEBUG
        // Simulator review: `-testScroll sleep|comp|heart|other`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "testScroll") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            proxy.scrollTo(to, anchor: .top)
        }
        #endif
        }
        .background(VK.ground.ignoresSafeArea())
    }

    /// The head (owner 2026-12-10, `.349`): only the calendar button, the name with the day, and the week strip —
    /// the same height as Napló's and Edzés's. The Egészségfigyelő summary sits under the Alvás scenes.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center, spacing: 12) {
                VKCalendarButton(action: onCalendar)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Test").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(dateLine).font(.subheadline).foregroundStyle(VK.ink2)
                }
                Spacer(minLength: 0)
                CsengoBell()
            }
            .padding(.top, 6)
            if !week.isEmpty {
                NaploWeekStrip(days: week, onPick: onPickDay, onWeek: onWeek, hue: .regeneracio,
                               markWords: ("Volt mérlegelés.", "Nem volt mérlegelés."))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
        .background { VKHeroPanel(tone: state.hero.tone) }
    }

    /// The Egészségfigyelő summary as its own card under the Alvás scenes (owner 2026-12-10, `.349`).
    private var summaryCard: some View {
        let h = state.hero
        return VKGlassCard(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                // at the accessibility sizes the dial goes under the words instead of squeezing them
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                                                          : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
                layout {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("EGÉSZSÉGFIGYELŐ").font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(VKHue.regeneracio.light)
                        if h.loading {
                            VKSkeleton(h.sentence) {
                                VStack(alignment: .leading, spacing: 10) { VKBone(210, height: 18); VKBone(height: 12); VKBone(160, height: 12) }
                                    .vkShimmer()
                            }
                        } else {
                            Text(h.headline).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(h.sentence).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                    if let d = h.dial {
                        VKDialRing(value: Double(d.normal), max: Double(max(d.checked, 1)), word: "normál", hue: .regeneracio,
                                   size: 96, endLabels: false, valueText: "\(d.normal)/\(d.checked)",
                                   accessibilityName: "Egészségfigyelő")
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Egészségfigyelő. " + h.headline + ". " + h.sentence
                                    + (h.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? ""))
                if !h.off.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { chips(h.off) }
                        VStack(alignment: .leading, spacing: 8) { chips(h.off) }
                    }
                    .accessibilityHidden(true)
                }
                if h.connect {
                    Button(action: onConnect) {
                        Text("Kapcsold össze").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ground)
                            .padding(.horizontal, 18).frame(minHeight: 44)
                            .background(Capsule().fill(VK.ink))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
                }
            }
        }
    }

    @ViewBuilder private func chips(_ names: [String]) -> some View {
        ForEach(names, id: \.self) { name in
            HStack(spacing: 5) {
                Circle().fill(VK.worse).frame(width: 7, height: 7)
                Text(name).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Capsule().fill(VK.worse.opacity(0.18)))
        }
    }
}


/// Two quiet buttons at the bottom of a lead card.
struct TestActionRow: View {
    let primary: String
    let onPrimary: () -> Void
    let secondary: String
    let onSecondary: () -> Void
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { buttons }
            VStack(spacing: 10) { buttons }
        }
    }
    @ViewBuilder private var buttons: some View {
        pill(primary, icon: "arrow.right", lead: true, action: onPrimary)
        pill(secondary, icon: "plus", lead: false, action: onSecondary)
    }
    /// §12.3: the lead action is the white capsule, the other the quiet one.
    private func pill(_ title: String, icon: String, lead: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                PCSymbol(icon).font(.footnote.weight(.bold)).accessibilityHidden(true)
                Text(title).font(.system(size: 15, weight: .semibold)).lineLimit(2).multilineTextAlignment(.center)
            }
            .foregroundStyle(lead ? VK.ground : VK.ink)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                if lead { Capsule().fill(VK.fg.opacity(0.95)) }
                else { Capsule().fill(VK.fg.opacity(0.08)).overlay(Capsule().strokeBorder(VK.fg.opacity(0.16), lineWidth: 1)) }
            }
        }
        .buttonStyle(.plain)
    }
}

/// Fourteen nights as bars, your usual length as a faint strip; the last night lit in the hue. A missing night
/// is a dotted stub, never a zero bar.
struct TestNightBars: View {
    let nights: [Double?]
    let band: ClosedRange<Double>?
    let hue: Color
    let light: Color

    var body: some View {
        Canvas { ctx, size in
            guard !nights.isEmpty else { return }
            let vs = nights.compactMap { $0 } + (band.map { [$0.lowerBound, $0.upperBound] } ?? [])
            let hi = (vs.max() ?? 480) * 1.12, lo = 0.0
            func y(_ v: Double) -> CGFloat { size.height * CGFloat(1 - (v - lo) / max(hi - lo, 1)) }
            let n = CGFloat(nights.count)
            let slot = size.width / n, w = max(slot * 0.56, 3)
            if let band {
                let top = y(band.upperBound), bottom = y(band.lowerBound)
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: top, width: size.width, height: max(bottom - top, 1)), cornerRadius: 4),
                         with: .color(hue.opacity(0.16)))
            }
            for (i, v) in nights.enumerated() {
                let x = slot * CGFloat(i) + (slot - w) / 2
                let last = i == nights.count - 1
                guard let v else {
                    ctx.stroke(Path { p in p.move(to: CGPoint(x: x + w / 2, y: size.height - 2)); p.addLine(to: CGPoint(x: x + w / 2, y: size.height - 12)) },
                               with: .color(VK.ink3), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1.5, 3]))
                    continue
                }
                let rect = CGRect(x: x, y: y(v), width: w, height: size.height - y(v))
                let path = Path(roundedRect: rect, cornerRadius: w / 2)
                if last {
                    var glow = ctx
                    glow.addFilter(.blur(radius: 6))
                    glow.fill(path, with: .color(hue.opacity(0.8)))
                    ctx.fill(path, with: .linearGradient(Gradient(colors: [light, hue]), startPoint: CGPoint(x: 0, y: rect.minY),
                                                         endPoint: CGPoint(x: 0, y: rect.maxY)))
                } else {
                    let inBand = band?.contains(v) ?? true
                    ctx.fill(path, with: .color(inBand ? VK.curveBase.opacity(0.55) : light.opacity(0.75)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The Test tab's week strip (`.349`): Napló's strip, marked on the days with a weigh-in.
enum TestWeek {
    static func days(today: String, selected: String, weighIns: Set<String>) -> [NaploWeekDay] {
        NaploWeek.days(today: today, selected: selected) { weighIns.contains($0) }
    }
}
