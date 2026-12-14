import SwiftUI
import BoopCore
import BoopDesign

/// **Test** in the Menta look — „Mit mondanak a testem adatai és a hosszú trendek?" Everything the old `TestTab` shows
/// stays: the same pure builders (`bodyInputs` → `testState`) over the same stores, the same quick logs, the same
/// Rutin / wizard split. Glance: the body figure, the body's verdict, the one log that is due. Explore: Alvás · Súly ·
/// Testadatok (each opens its page), the Egészségfigyelő, and the three trend groups. The weight entry is the page's
/// own Menta sheet.
struct MentaTestPage: View {
    let onSleep: () -> Void
    let onWeight: () -> Void
    var onTestadatok: () -> Void = {}

    @Environment(MentaDay.self) private var day
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(\.openPick) private var openPick
    @Environment(\.scenePhase) private var scenePhase

    @State private var pastDay: String?
    @State private var pastBrief: Brief?
    @State private var connecting = false
    @State private var wizard = false
    @State private var weightSheet = false
    @State private var nudgeDone = true

    var body: some View {
        let s = state
        MTPage(tab: .test, marks: marks) {
            hero(s).mtMargin().mtAppear(0)
            if showNudge {
                MentaTestNudge(onStart: { answerNudge(); wizard = true }, onLater: answerNudge)
                    .mtMargin().transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
            tiles(s).mtMargin().mtAppear(1)
            folds(s).mtMargin().mtAppear(2)
            monitor(s).mtMargin().mtAppear(3)
            ForEach(Array(s.groups.enumerated()), id: \.element.id) { i, g in group(g).mtAppear(4 + i) }
        }
        .task(id: vitals != nil) { await vitals?.load() }
        .task(id: testadatok != nil) {
            if let id = link?.userId { nudgeDone = UserDefaults.standard.bool(forKey: TDNudge.key(id)) }
            #if DEBUG
            if UserDefaults.standard.string(forKey: "previewTestadatok") == "nudge" { nudgeDone = false }
            #endif
            await testadatok?.load()
        }
        .task(id: suly != nil) { await suly?.load() }
        .onChange(of: ritmus?.weightTick) { Task { await suly?.load(force: true) } }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await vitals?.load() } } }
        .onChange(of: day.pickedKey, initial: true) { _, key in pick(key) }
        .fullScreenCover(isPresented: $wizard) {
            if RutinFeature.enabled, let rutin {
                RutinWizardCover(launch: rutin.startLaunch(), hub: rutin) { Task { await testadatok?.load() } }
            } else if let testadatok {
                TDWizard(store: testadatok, suly: suly, first: 1, onClose: { wizard = false })
            }
        }
        .connectCover(link, isPresented: $connecting)
        .sheet(isPresented: $weightSheet) {
            MentaWeightSheet(last: s.weight.latestKg, lastWhen: s.weight.latestWhen) { weightSheet = false }
        }
        #if DEBUG
        // Simulator review: `-testDay yyyy-MM-dd` opens a past day, `-mtWeight YES` the weight entry,
        // `-previewTest default|off|empty|nohealth`, `-previewVitals none|calibrating|off`.
        .task {
            let d = UserDefaults.standard
            if let key = d.string(forKey: "testDay") { day.pick(key: key) }
            if d.bool(forKey: "mtWeight") { try? await Task.sleep(for: .milliseconds(900)); weightSheet = true }
        }
        #endif
    }

    // MARK: the glance

    @ViewBuilder private func hero(_ s: TestState) -> some View {
        if s.hero.loading {
            MTSkeletonSlab(lines: 2, tall: true)
        } else {
            MTHero(lead: day.isToday ? "A tested ma:" : "A tested aznap:", title: s.hero.headline, text: s.hero.dial == nil ? s.hero.sentence : nil,
                   object: MTArt.figure(sex: testadatok?.profile?.sex), objectSize: 170) {
                VStack(alignment: .leading, spacing: MT.s3) {
                    let unsaid = s.hero.off.filter { !s.hero.headline.localizedCaseInsensitiveContains($0) }
                    if !unsaid.isEmpty { MentaTestChips(items: unsaid) }
                    pill(s)
                }
            }
        }
    }

    /// The one primary action: connect Health when it is missing, else the log that is due today, else Testadatok.
    @ViewBuilder private func pill(_ s: TestState) -> some View {
        if s.hero.connect {
            MTPill(title: "Kapcsold össze") { connecting = true }
                .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
        } else if day.isToday, weighInDue {
            MTPill(title: "Súly rögzítése", symbol: "plus") { weightSheet = true }
        } else if day.isToday, sleepDue(s) {
            MTPill(title: "Alvás rögzítése", symbol: "plus") { openPick(.quick(.sleep)) }
        } else {
            MTPill(title: "Testadatok", action: onTestadatok)
        }
    }

    private var weighInDue: Bool {
        guard let logs = suly?.snapshot?.logs else { return false }
        return !logs.contains { String($0.date.prefix(10)) == today }
    }

    private func sleepDue(_ s: TestState) -> Bool {
        s.sleep.lastNight == nil && vitals?.loaded == true && !s.hero.loading
    }

    // MARK: explore

    private func tiles(_ s: TestState) -> some View {
        let sleep = mentaTestClock(s.sleep.lastNight)
        let body = bodyScene
        return MTTileRow {
            MTMetricTile(label: "Alvás", value: sleep?.value, unit: sleep?.unit, object: "pillow", ink: .sky,
                         action: onSleep) {
                sleepGauge(s)
            }
            .vkZoomSource(ShellPage.room(RoomEntry(.alvas)))
            .accessibilityLabel("Alvás" + (s.sleep.lastNight.map { ", \($0)" } ?? ", nincs éjszaka"))
            .accessibilityHint("Megnyitja az Alvás oldalt")

            MTMetricTile(label: "Súly", value: s.weight.kg, unit: "kg", object: "scale", ink: .leaf, action: onWeight) {
                if let p = s.weight.pace {
                    MTChip(text: Self.paceNumber(p) + "/hét", ink: paceInk(s),
                           symbol: s.weight.paceUp == nil ? nil : (s.weight.paceUp == true ? "arrow.up.right" : "arrow.down.right"))
                        .accessibilityLabel("Trend: " + p)
                }
            }
            .vkZoomSource(ShellPage.room(RoomEntry(.suly)))
            .accessibilityLabel("Súly" + (s.weight.kg.map { ", \($0) kilogramm" } ?? ", nincs adat"))
            .accessibilityHint("Megnyitja a Súly oldalt")

            MTMetricTile(label: "Testadatok", value: body.hasData && body.scene.base != "–" ? body.scene.base : nil,
                         unit: "kcal", object: "clipboard", ink: .peach, action: onTestadatok) {
                if body.hasData {
                    if body.missing > 0 {
                        MTChip(text: "\(body.missing)", ink: .sun, symbol: "exclamationmark").accessibilityLabel("\(body.missing) adat hiányzik")
                    } else {
                        MTStateMark(state: .done, label: "Kész")
                    }
                }
            }
            .vkZoomSource(ShellPage.testadatok(.page))
            .accessibilityLabel("Testadatok és célok" + (body.hasData ? ", napi alap \(body.scene.base) kalória" : ""))
            .accessibilityHint("Megnyitja a testadatokat és a célokat")
        }
    }

    /// „−0,3 kg / hét" → „0,3": the arrow says the direction, the sign is not repeated.
    private static func paceNumber(_ pace: String) -> String {
        var t = pace.replacingOccurrences(of: " kg / hét", with: "")
        if let f = t.first, "−-+".contains(f) { t.removeFirst() }
        return t
    }

    /// Last night against your own usual length: the colour says short / usual / long.
    @ViewBuilder private func sleepGauge(_ s: TestState) -> some View {
        if let last = s.sleep.nights.last ?? nil {
            let lo = min(s.sleep.nights.compactMap { $0 }.min() ?? last, s.sleep.band?.lowerBound ?? last)
            let hi = max(s.sleep.nights.compactMap { $0 }.max() ?? last, s.sleep.band?.upperBound ?? last)
            MTGauge(value: last, scale: max(0, lo - 30)...(hi + 30), band: s.sleep.band,
                    a11y: s.sleep.status?.text ?? "Tegnap éjjel: \(mentaTestMinutes(last))")
        } else if let t = MentaTestStatus.short(s.sleep.status) {
            MTChip(text: t, ink: MentaTestStatus.ink(s.sleep.status))
        }
    }

    private func paceInk(_ s: TestState) -> MTInk {
        if s.weight.paceColor == VK.better { return .leaf }
        if s.weight.paceColor == VK.worse { return .berry }
        return .neutral
    }

    private func folds(_ s: TestState) -> some View {
        VStack(spacing: MT.s3) {
            MTFold(title: "Alvás", line: s.sleep.lastNight == nil ? "Nincs éjszaka" : nil) { sleepDetail(s) }
            MTFold(title: "Súly", line: s.weight.goal ?? s.weight.latestWhen) { weightDetail(s) }
            MTFold(title: "Testadatok és célok", line: bodyScene.scene.footnote) { bodyDetail }
        }
    }

    private func sleepDetail(_ s: TestState) -> some View {
        VStack(alignment: .leading, spacing: MT.s4) {
            HStack(spacing: MT.s2) {
                if let st = s.sleep.status { MTChip(text: st.text, ink: MentaTestStatus.ink(st)) }
                if let score = s.sleep.score { MTChip(text: "\(score) pont", ink: .sky) }
                if let t = s.sleep.times { MTChip(text: t, ink: .neutral, symbol: "moon.zzz") }
            }
            if s.sleep.nights.contains(where: { $0 != nil }) {
                let top = max(s.sleep.nights.compactMap { $0 }.max() ?? 0, s.sleep.band?.upperBound ?? 0, 480)
                MTColumns(columns: s.sleep.nights.enumerated().map { i, m in
                    .init(id: "n\(i)", label: i == s.sleep.nights.count - 1 ? "●" : "", fraction: m.map { $0 / top },
                          on: i == s.sleep.nights.count - 1, ink: .sky,
                          spoken: m.map { "\(s.sleep.nights.count - i - 1) éjszakával ezelőtt: \(mentaTestMinutes($0))" }
                                  ?? "\(s.sleep.nights.count - i - 1) éjszakával ezelőtt: nincs adat")
                }, height: 72)
                if let band = s.sleep.band {
                    Text("Szokásos hossz: \(mentaTestMinutes(band.lowerBound)) – \(mentaTestMinutes(band.upperBound)) · az elmúlt 14 éjszaka")
                        .font(MT.caption).foregroundStyle(MT.ink3).fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: MT.s2) {
                MTIconPill(symbol: "plus", label: "Alvás rögzítése", kind: .soft) { openPick(.quick(.sleep)) }
                MTIconPill(symbol: "chevron.right", label: "Alvás részletei", kind: .quiet, action: onSleep)
            }
        }
    }

    private func weightDetail(_ s: TestState) -> some View {
        let w = s.weight
        return VStack(alignment: .leading, spacing: MT.s4) {
            MTPriceTag(value: w.kg, unit: "kg",
                       delta: w.pace.map { MTDelta(text: $0, way: w.paceUp == nil ? .flat : (w.paceUp == true ? .up : .down), ink: paceInk(s)) },
                       small: true)
            if let kg = w.latestKg, let when = w.latestWhen {
                Text("\(when): \(kg) kg" + (w.latestDelta.map { " · \($0)" } ?? ""))
                    .font(MT.body).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if let toGoal = w.toGoal {
                HStack(spacing: MT.s2) {
                    Image(systemName: "flag.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(MT.leafText)
                        .accessibilityHidden(true)
                    Text(toGoal).font(MT.bodyStrong).foregroundStyle(MT.ink)
                }
            }
            if w.series.count > 1 { MTSpark(values: w.series.map { Optional($0) }, ink: .leaf, height: 60) }
            if let note = w.note { MTProblem(kind: .offline, text: note) }
            HStack(spacing: MT.s2) {
                MTIconPill(symbol: "plus", label: "Súly mérése", kind: .soft) { weightSheet = true }
                MTIconPill(symbol: "chevron.right", label: "Súly részletei", kind: .quiet, action: onWeight)
            }
        }
    }

    private var bodyDetail: some View {
        let b = bodyScene
        let series = (testadatok?.history?.weeks ?? []).map { Optional(Double($0.appliedBaseKcal)) }
        return VStack(alignment: .leading, spacing: MT.s4) {
            if b.hasData {
                MTPriceTag(value: b.scene.base == "–" ? nil : b.scene.base, unit: "kcal", small: true)
                if let goal = b.goal { MTChip(text: goal.pill, ink: .peach, symbol: goal.trajectory.symbol) }
                if let line = b.scene.sourceLine { Text(line).font(MT.body).foregroundStyle(MT.ink2) }
                if series.count > 1 { MTSpark(values: series, ink: .peach, height: 56) }
            } else if testadatok?.loading ?? false {
                MTBone(height: 34, radius: 10)
            } else {
                Text("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                    .font(MT.body).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true)
            }
            MTPill(title: b.scene.primaryLabel, kind: .soft, symbol: "arrow.right", wide: false,
                   action: b.scene.wizard ? { wizard = true } : onTestadatok)
                .accessibilityHint(b.scene.wizard ? "Elindítja a vezetett beállítást" : "Megnyitja a testadatokat és a célokat")
        }
    }

    /// The Egészségfigyelő: how many of the watched values sit in your own usual band.
    @ViewBuilder private func monitor(_ s: TestState) -> some View {
        if let dial = s.hero.dial {
            HStack(spacing: MT.s4) {
                MTRing(progress: dial.checked == 0 ? nil : Double(dial.normal) / Double(dial.checked),
                       ink: s.hero.off.isEmpty ? .leaf : .sun, width: 10) {
                    Text("\(dial.normal)/\(dial.checked)").font(MT.num).foregroundStyle(MT.ink).monospacedDigit()
                }
                .frame(width: 88, height: 88)
                VStack(alignment: .leading, spacing: 4) {
                    Text("EGÉSZSÉGFIGYELŐ").font(MT.over).tracking(1.6).foregroundStyle(MT.ink3)
                    Text(s.hero.off.isEmpty ? "Minden a szokásos sávodban" : "\(dial.normal) a szokásos sávodban")
                        .font(MT.sub).foregroundStyle(MT.ink).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(MT.s5).frame(maxWidth: .infinity, alignment: .leading).mtMilk()
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Egészségfigyelő: \(dial.normal) a \(dial.checked) mért értékből a saját szokásos sávodban")
        } else if s.hero.connect {
            MTProblem(kind: .notice, text: "Nem látom az Egészség adataidat.", actionTitle: "Kapcsold össze") { connecting = true }
        }
    }

    @ViewBuilder private func group(_ g: TestState.Group) -> some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            MTSectionHead(title: g.title).mtMargin()
            if g.metrics.contains(where: { $0.measured }) {
                MTRail { ForEach(g.metrics) { MentaTestTrendCard(metric: $0) } }
            } else {
                MTEmpty(object: "thermometer", title: g.title, text: g.empty).mtMargin()
            }
        }
    }

    // MARK: data — the old tab's pipeline, unchanged

    private var today: String { vitals?.today.isEmpty == false ? vitals!.today : testDay(Date()) }

    private var state: TestState {
        #if DEBUG
        if let mode = UserDefaults.standard.string(forKey: "previewTest") { return .preview(mode) }
        #endif
        let shown = pastDay ?? today
        let brief = pastDay == nil ? morning?.brief : pastBrief
        let inputs = bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: brief, today: shown, past: pastDay != nil)
        return testState(inputs, load: testLoad(vitals), brief: brief, today: shown,
                         sulyProblem: suly?.problem != nil, sulyAge: pastDay == nil ? suly?.ageText : nil)
    }

    private var bodyScene: (scene: TestBodyScene, hasData: Bool, missing: Int, goal: TDGoalSummary?) {
        let store = testadatok
        let goal = TDGoalSummary(season: store?.season)
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let scene = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                                  learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                                  needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        return (scene, store?.profile != nil || store?.energy != nil, missing.count, goal)
    }

    /// The strip's and the calendar's marks: the days with a weigh-in.
    private var marks: [String: MTInk] {
        var out: [String: MTInk] = [:]
        for log in suly?.snapshot?.logs ?? [] { out[String(log.date.prefix(10))] = .leaf }
        return out
    }

    private var showNudge: Bool {
        guard let t = testadatok else { return false }
        return TDNudge.shouldShow(profile: t.profile, hasGoal: t.hasGoal, seasonKnown: t.seasonKnown,
                                  loaded: !t.loading && t.profile != nil, offline: t.offline, done: nudgeDone)
    }

    private func answerNudge() {
        if let id = link?.userId { UserDefaults.standard.set(true, forKey: TDNudge.key(id)) }
        withAnimation(MTMotion.component) { nudgeDone = true }
    }

    /// The shared day moved: today goes back to the live page; a past day is judged from what is already read, and
    /// its brief (sleep times, score) is fetched.
    private func pick(_ key: String?) {
        let next = (key == nil || key! >= testDay(Date())) ? nil : key
        guard next != pastDay else { return }
        pastDay = next
        pastBrief = nil
        guard let next, let morning else { return }
        Task {
            let b = try? await morning.brief(for: next)
            if pastDay == next { pastBrief = b }
        }
    }
}
