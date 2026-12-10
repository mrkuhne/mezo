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
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(\.openPick) private var openPick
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
        TestPage(state: state, pastDay: pastDay.flatMap(testNoon), onCalendar: { calendarOpen = true },
                 onToday: { pick(nil) }, onSleep: onSleep, onSleepLog: { openPick(.quick(.sleep)) },
                 onWeight: onWeight, onWeightLog: { openPick(.quick(.weight)) }, onConnect: { connecting = true },
                 testadatok: testadatok, showNudge: showNudge,
                 onTestadatok: onTestadatok, onWizard: { wizard = true },
                 onNudgeStart: { answerNudge(); wizard = true }, onNudgeLater: answerNudge)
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
            .onChange(of: scenePhase) { _, p in if p == .active { Task { await vitals?.load() } } }
            .connectCover(link, isPresented: $connecting)
            .sheet(isPresented: $calendarOpen) {
                VKCalendarSheet(selected: pastDay.flatMap(testNoon) ?? Date(), hue: .regeneracio, latest: Date()) { picked in
                    calendarOpen = false
                    pick(picked)
                }
                .presentationDetents([.medium, .large])
                .presentationBackground(VK.ground)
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

    /// A picked day: today (or later) goes back to the live page; a past day is judged from what is already read.
    private func pick(_ date: Date?) {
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
    /// The picked past day (nil = today): the head names it and offers the way back.
    var pastDay: Date? = nil
    var onCalendar: () -> Void = {}
    var onToday: () -> Void = {}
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
                    TestSleepCard(sleep: state.sleep, onOpen: onSleep, onLog: onSleepLog).id("sleep")
                    TestWeightCard(weight: state.weight, onOpen: onWeight, onLog: onWeightLog).id("weight")
                    if showNudge {
                        TDNudgeCard(onStart: onNudgeStart, onLater: onNudgeLater)
                            .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }
                    TestTestadatokCard(store: testadatok, onOpen: onTestadatok, onWizard: onWizard).id("testadatok")
                    ForEach(state.groups) { g in
                        VKSectionTitle(g.title).id(g.id)
                        if g.metrics.contains(where: \.measured) {
                            ForEach(g.metrics) { m in
                                VKTrendCard(icon: m.icon, title: m.title, value: m.value, unit: m.unit,
                                            status: m.status.map { ($0.text, $0.color, $0.icon) }, series: m.series, band: m.band,
                                            hue: m.hue, accessibility: m.accessibility)
                                    .vkTint(m.hue, strength: 0.18)
                            }
                        } else {
                            VKCard {
                                Text(g.empty).font(.subheadline).foregroundStyle(VK.ink2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 170)
        }
        .scrollIndicators(.hidden)
        #if DEBUG
        // Simulator review: `-testScroll sleep|weight|comp|heart|other`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "testScroll") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            proxy.scrollTo(to, anchor: .top)
        }
        #endif
        }
        .background(VK.ground.ignoresSafeArea())
    }

    private var hero: some View {
        let h = state.hero
        return VStack(alignment: .leading, spacing: 16) {
            // the app's calendar button, top-left on every tab (owner 2026-12-07, `.288.15`)
            HStack(alignment: .center, spacing: 12) {
                VKCalendarButton(action: onCalendar)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Test").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                        .accessibilityAddTraits(.isHeader)
                    if let pastDay {
                        Text(maDateLabel(pastDay)).font(.subheadline).foregroundStyle(VK.ink2)
                    }
                }
                Spacer(minLength: 0)
            }
            if pastDay != nil {
                Button("Vissza a mai napra", action: onToday)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .glassEffect(.regular.interactive(), in: .capsule)
            }
            // at the accessibility sizes the dial goes under the words instead of squeezing them
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                                                      : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
            layout {
                VStack(alignment: .leading, spacing: 8) {
                    Text(h.headline).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(h.sentence).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                if let d = h.dial {
                    VKDialRing(value: Double(d.normal), max: Double(max(d.checked, 1)), word: "normál", hue: .regeneracio,
                               size: 108, endLabels: false, valueText: "\(d.normal)/\(d.checked)",
                               accessibilityName: "Egészségfigyelő")
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(h.headline + ". " + h.sentence + (h.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? ""))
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
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 26)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { VKHeroPanel(tone: h.tone) }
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

/// The Alvás lead card: last night, the Alvás score, fourteen nights as bars over your usual length.
struct TestSleepCard: View {
    let sleep: TestState.Sleep
    let onOpen: () -> Void
    let onLog: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var label: String {
        var parts: [String] = ["Alvás: " + (sleep.lastNight ?? "nincs éjszaka")]
        if let s = sleep.status { parts.append(s.text) }
        if let p = sleep.score { parts.append("alváspontszám \(p) százalék") }
        return parts.joined(separator: ", ")
    }

    /// The head's note; dropped at the accessibility sizes, where it would split the title (the label still says it).
    private var trailing: String? {
        guard !typeSize.isAccessibilitySize, let p = sleep.score else { return nil }
        return "\(p) %"
    }

    var body: some View {
        VKTintCard(hue: VK.alvas) {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 14) {
                        VKGlossCardHead(symbol: "moon.fill", art: "ikon-sleep", hue: VK.alvas, title: "Alvás", trailing: trailing)
                        TestFiguresAndChart {
                            VStack(alignment: .leading, spacing: 6) {
                                if let n = sleep.lastNight {
                                    Text(n).font(.system(.largeTitle, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                                        .lineLimit(1).minimumScaleFactor(0.7)
                                } else {
                                    Text("Nincs éjszaka").font(.title2.weight(.semibold)).foregroundStyle(VK.ink3)
                                }
                                if let t = sleep.times { Text(t).font(.footnote).foregroundStyle(VK.ink3) }
                                if let s = sleep.status { VKStatus(s.text, color: s.color, icon: s.icon) }
                            }
                        } chart: {
                            if !sleep.nights.compactMap({ $0 }).isEmpty {
                                TestNightBars(nights: sleep.nights, band: sleep.band, hue: VK.alvas, light: VK.alvas2)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
                .accessibilityHint("Megnyitja az éjszaka részleteit")
                .accessibilityAddTraits(.isButton)
                TestActionRow(primary: "Éjszaka részletei", onPrimary: onOpen, secondary: "Kézi rögzítés", onSecondary: onLog)
            }
        }
    }
}

/// The Súly lead card (owner-approved spike v3, mezo-r36n9.337): the goal on top, the trend and the latest weigh-in
/// side by side, how far the goal still is, the two actions. No chart.
struct TestWeightCard: View {
    let weight: TestState.Weight
    let onOpen: () -> Void
    let onLog: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var label: String {
        var parts: [String] = []
        if let g = weight.goal { parts.append(g) }
        parts.append("trend " + (weight.kg.map { "\($0) kilogramm" } ?? "nincs még"))
        if let p = weight.pace { parts.append(p) }
        if let w = weight.latestWhen, let kg = weight.latestKg { parts.append("\(w) \(kg) kilogramm") }
        if let d = weight.latestDelta { parts.append(d) }
        if let t = weight.toGoal { parts.append(t) }
        if let n = weight.note { parts.append(n) }
        return "Súly. " + parts.joined(separator: ", ")
    }

    var body: some View {
        VKTintCard(hue: VK.terheles2) {
            VStack(alignment: .leading, spacing: 16) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 16) {
                        VKGlossCardHead(symbol: "scalemass.fill", art: "ikon-weight", hue: VK.terheles2, title: "Súly", trailing: nil)
                        if let g = weight.goal {
                            Text(g).font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if weight.kg == nil && weight.latestKg == nil {
                            Text("Nincs mérés").font(.title2.weight(.semibold)).foregroundStyle(VK.ink3)
                        } else {
                            if typeSize.isAccessibilitySize {
                                VStack(spacing: 10) { trendTile; scaleTile }
                            } else {
                                ViewThatFits(in: .horizontal) {
                                    HStack(alignment: .top, spacing: 10) { trendTile; scaleTile }
                                    VStack(spacing: 10) { trendTile; scaleTile }
                                }
                            }
                        }
                        if let t = weight.toGoal {
                            HStack(spacing: 8) {
                                Image(systemName: "flag.checkered").font(.headline).foregroundStyle(VK.terheles2).accessibilityHidden(true)
                                Text(t).font(.headline).foregroundStyle(VK.ink)
                            }
                        }
                        if let n = weight.note { Text(n).font(.footnote).foregroundStyle(VK.ink3) }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
                .accessibilityHint("Megnyitja a Súly részleteit")
                .accessibilityAddTraits(.isButton)
                TestActionRow(primary: "Súly részletei", onPrimary: onOpen, secondary: "Mérés rögzítése", onSecondary: onLog)
            }
        }
    }

    /// The trend: what the plan reads, lit in the card's hue.
    private var trendTile: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Trend").font(.caption.weight(.bold)).textCase(.uppercase).tracking(1).foregroundStyle(VK.terheles2)
            if let kg = weight.kg { VKNumber(kg, unit: "kg", font: .system(.title, design: .rounded).weight(.semibold)) }
            else { Text("még tanul").font(.title3.weight(.semibold)).foregroundStyle(VK.ink3) }
            if let p = weight.pace {
                HStack(spacing: 4) {
                    if let up = weight.paceUp {
                        Image(systemName: up ? "arrow.up.right" : "arrow.down.right").font(.caption.weight(.heavy)).accessibilityHidden(true)
                    }
                    Text(p).font(.footnote.weight(.semibold))
                }
                .foregroundStyle(weight.paceColor)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.terheles2.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(VK.terheles2.opacity(0.35), lineWidth: 1))
    }

    /// The scale: the latest weigh-in, quiet, with how far it sits from the trend.
    private var scaleTile: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(weight.latestWhen ?? "Mérleg").font(.caption.weight(.bold)).textCase(.uppercase).tracking(1).foregroundStyle(VK.ink3)
            if let kg = weight.latestKg { VKNumber(kg, unit: "kg", font: .system(.title, design: .rounded).weight(.semibold)) }
            else { Text("nincs mérés").font(.title3.weight(.semibold)).foregroundStyle(VK.ink3) }
            if let d = weight.latestDelta { Text(d).font(.footnote).foregroundStyle(VK.ink2) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.fg.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(VK.fg.opacity(0.10), lineWidth: 1))
    }
}

/// A lead card's figures with the chart beside them; at large text or narrow widths the chart moves under them.
struct TestFiguresAndChart<Figures: View, Chart: View>: View {
    @ViewBuilder let figures: Figures
    @ViewBuilder let chart: Chart
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: 12) {
                figures.fixedSize()
                Spacer(minLength: 0)
                chart.frame(width: 150, height: 84)
            }
            VStack(alignment: .leading, spacing: 12) {
                figures.fixedSize(horizontal: false, vertical: true)
                chart.frame(maxWidth: .infinity).frame(height: 84)
            }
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
