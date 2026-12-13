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
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AtlasDay.self) private var atlasDay: AtlasDay?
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
        TestPage(state: state, onCalendar: { calendarOpen = true },
                 dateLine: AtlasWeek.dateLine(testNoon(selected) ?? Date()), isToday: pastDay == nil, onToday: { pick(nil) },
                 week: TestWeek.days(today: today, selected: selected, weighIns: weighIns),
                 onPickDay: { pick(testNoon($0)) },
                 onWeek: { pick(testNoon(NaploWeek.shift(selected, weeks: $0, today: today))) },
                 onSleep: onSleep, onSleepLog: { openPick(.quick(.sleep)) },
                 onWeight: onWeight, onWeightLog: { openPick(.quick(.weight)) }, onConnect: { connecting = true },
                 testadatok: testadatok, showNudge: showNudge,
                 onTestadatok: onTestadatok, onWizard: { wizard = true },
                 onNudgeStart: { answerNudge(); wizard = true }, onNudgeLater: answerNudge,
                 refresh: { await reload() })
            .onChange(of: atlasDay?.picked, initial: true) { _, day in adopt(day) }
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
                VKCalendarSheet(selected: pastDay.flatMap(testNoon) ?? Date(), hue: .regeneracio, latest: Date()) { picked in
                    calendarOpen = false
                    pick(picked)
                }
                .vkSheetStyle()
            }
            #if DEBUG
            // Simulator review: `-testDay yyyy-MM-dd` opens a past day, `-testCalendar YES` the calendar.
            .task {
                let d = UserDefaults.standard
                if let day = d.string(forKey: "testDay") { pick(testNoon(day)) }
                if d.bool(forKey: "testCalendar") { calendarOpen = true }
            }
            #endif
    }

    private var today: String { vitals?.today.isEmpty == false ? vitals!.today : testDay(Date()) }

    /// The days with a weigh-in — the strip's mark on the Test tab (`.349`).
    private var weighIns: Set<String> { Set((suly?.snapshot?.logs ?? []).map { String($0.date.prefix(10)) }) }

    /// Pull to refresh: the same reads the tab makes when it appears.
    private func reload() async {
        await vitals?.load()
        await testadatok?.load()
        await suly?.load(force: true)
    }

    /// Another main page picked a day: follow it when the Test tab can show it (today or any earlier day).
    private func adopt(_ ymd: String?) {
        guard ymd != pastDay else { return }
        if let ymd, ymd > testDay(Date()) { return }
        pick(ymd.flatMap(testNoon))
    }

    /// A picked day: today (or later) goes back to the live page; a past day is judged from what is already read.
    private func pick(_ date: Date?) {
        let day = date.map { testDay($0) }
        let next = (day == nil || day! >= testDay(Date())) ? nil : day
        guard next != pastDay else { return }
        pastDay = next
        pastBrief = nil
        if atlasDay?.picked != next { atlasDay?.picked = next }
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

/// **Test** — the body tab on the Rosé page scaffold (`mezo-r36n9.429`): the Egészségfigyelő verdict as the hero,
/// then Alvás as one wide pane, Súly and Testadatok as two tiles, and every other body value as a pearl row that
/// opens its trend chart in place.
struct TestPage: View {
    let state: TestState
    var onCalendar: () -> Void = {}
    /// The shown day in the shared header's wording („Ma · december 13., szombat"), and its Mon–Sun week (`.349`).
    var dateLine: String = ""
    var isToday: Bool = true
    var onToday: () -> Void = {}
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
    var refresh: (@MainActor () async -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openAccount) private var openAccount

    var body: some View {
        ScrollViewReader { proxy in
            RZPage(tone: .test, header: headerSpec, week: weekStrip, refresh: refresh) {
                hero.id("summary")
                if showNudge {
                    TDNudgeCard(onStart: onNudgeStart, onLater: onNudgeLater)
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
                TestSceneCarousel(state: state, testadatok: testadatok, onSleep: onSleep, onSleepLog: onSleepLog,
                                  onWeight: onWeight, onWeightLog: onWeightLog, onTestadatok: onTestadatok,
                                  onWizard: onWizard)
                ForEach(state.groups) { g in TestGroupCarousel(group: g).id(g.id) }
            }
            #if DEBUG
            // Simulator review: `-testScroll sleep|summary|comp|heart|other`.
            .task {
                guard let to = UserDefaults.standard.string(forKey: "testScroll") else { return }
                try? await Task.sleep(for: .milliseconds(900))
                proxy.scrollTo(to, anchor: .top)
            }
            #endif
        }
    }

    private var headerSpec: RZHeaderSpec {
        RZHeaderSpec(title: "Test", dateLine: dateLine, isToday: isToday, onCalendar: onCalendar, onToday: onToday, onAccount: openAccount)
    }

    /// Napló's week model drawn on the shared strip: a weigh-in is a dot, a future day cannot be opened.
    private var weekStrip: RZWeekStrip? {
        guard !week.isEmpty else { return nil }
        let days = week.map { d in
            RZWeekDay(id: d.id, letter: String(d.letter.prefix(2)), number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                      isDisabled: d.isFuture, mark: d.hasEntry ? .dot : .none,
                      accessibility: d.accessibility(yes: "Volt mérlegelés.", no: "Nem volt mérlegelés."))
        }
        return RZWeekStrip(days: days, accent: RZTone.test.accent, onPick: onPickDay, onShift: onWeek)
    }

    /// The Egészségfigyelő verdict (the page's question): a gauge medallion beside the words; the hero pane is
    /// tinted quietly with the state (calm / something off / no data).
    private var hero: some View {
        let h = state.hero
        let tint: Color? = switch h.tone {
        case .regeneracio: RZ.good.opacity(0.07)
        case .terheles: RZ.watch.opacity(0.09)
        default: nil
        }
        return VStack(alignment: .leading, spacing: 16) {
            // at the accessibility sizes the medallion goes above the words instead of squeezing them
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                                                      : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
            layout {
                if let d = h.dial {
                    RZGaugeMedal(value: Double(d.normal) / Double(max(d.checked, 1)), text: "\(d.normal)/\(d.checked)", unit: "normál",
                                 hue: VK.regen, hue2: VK.regen2, size: typeSize.isAccessibilitySize ? 120 : 112)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Egészségfigyelő").rzLabel(RZTone.test.accent)
                    if h.loading {
                        VKSkeleton(h.sentence) {
                            VStack(alignment: .leading, spacing: 10) { VKBone(210, height: 18); VKBone(height: 12); VKBone(160, height: 12) }
                                .vkShimmer()
                        }
                    } else {
                        Text(h.headline).font(RZType.hero).foregroundStyle(RZ.ink)
                            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        Text(h.sentence).font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Egészségfigyelő. " + h.headline + ". " + h.sentence
                                + (h.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? "")
                                + (h.off.isEmpty ? "" : " Eltér: " + h.off.joined(separator: ", ") + "."))
            if !h.off.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { tags(h.off) }
                    VStack(alignment: .leading, spacing: 8) { tags(h.off) }
                }
                .accessibilityHidden(true)
            }
            if h.connect {
                RZPillButton("Kapcsold össze", symbol: "link", style: .primary, fill: false, action: onConnect)
                    .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
            }
        }
        .rzHeroPane(tint: tint)
    }

    @ViewBuilder private func tags(_ names: [String]) -> some View {
        ForEach(names, id: \.self) { RZTag($0, color: RZ.watch) }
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
                Image(systemName: icon).font(.footnote.weight(.bold)).accessibilityHidden(true)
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
                               with: .color(RZ.ink3), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1.5, 3]))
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
                    ctx.fill(path, with: .color(inBand ? RZ.ink3.opacity(0.45) : light.opacity(0.75)))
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
