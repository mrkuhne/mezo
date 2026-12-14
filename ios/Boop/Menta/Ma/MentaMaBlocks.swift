import SwiftUI
import BoopCore
import BoopDesign

// The Ma blocks in the Menta look. Each reads the same store and calls the same actions as its `MaPage`
// counterpart (audit 01 §2); only the composition is new.

// MARK: - „A heted” (Monday scene)

struct MentaMaHeted: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    var body: some View {
        let week = store.current ?? AHetedWeek(monday: store.reviewed)
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        Button(action: onOpen) {
            MTObjectSlab(object: "book", objectSize: 112, lift: 30) {
                VStack(alignment: .leading, spacing: MT.s4) {
                    HStack(spacing: MT.s2) {
                        MTChip(text: "A heted", ink: .plum)
                        MTChip(text: store.range, ink: .neutral)
                    }
                    Text(week.memoir?.title ?? "Átnézzük a hetedet").font(MT.head).foregroundStyle(MT.ink)
                        .fixedSize(horizontal: false, vertical: true).padding(.trailing, 70)
                    HStack(spacing: MT.s4) {
                        if steps > 0 {
                            MTRing(progress: Double(done) / Double(steps), ink: .plum, width: 7) {
                                Text("\(done)/\(steps)").font(MT.display(15, .semibold, relativeTo: .footnote))
                                    .foregroundStyle(MT.ink).monospacedDigit()
                            }
                            .frame(width: 60, height: 60)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(week.asks.isEmpty ? "Elolvasod két perc alatt" : "\(week.asks.count) gyors kérdés vár")
                                .font(MT.bodyStrong).foregroundStyle(MT.ink)
                            if !week.asks.isEmpty {
                                Text(ahWaitingLine(week)).font(MT.caption).foregroundStyle(MT.ink2)
                            }
                            if store.streak > 0 { MTChip(text: "\(store.streak)", ink: .sun, symbol: "flame", a11y: "\(store.streak). hét sorban") }
                        }
                    }
                    HStack { Spacer(); MTIconPill(symbol: "arrow.right", label: done > 0 ? "Folytatom" : "Kezdjük") { onOpen() } }
                        .allowsHitTesting(false)
                }
            }
            .contentShape(.rect)
        }
        .mtPressable()
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a heted")
        .task { if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }
    }
}

// MARK: - Heti tanulás (Monday card)

struct MentaMaTanulas: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        MTObjectSlab(object: "scale", objectSize: 104, lift: 26) {
            VStack(alignment: .leading, spacing: MT.s4) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: MT.s3) {
                        HStack(spacing: MT.s2) {
                            MTChip(text: "Heti tanulás", ink: .sky)
                            MTChip(text: tdWeekRange(card.weekStart), ink: .neutral)
                        }
                        // the new base, the old one struck through, the step as an arrow: the headline sentence
                        // („Az alapod 30 kcal-lal csökkent”) said the same, so it lives in VoiceOver only
                        MTPriceTag(value: "\(tdKcal(card.appliedBaseKcal))", unit: "kcal",
                                   was: "\(tdKcal(card.appliedBaseKcal - card.stepKcal))",
                                   delta: card.stepKcal == 0 ? nil
                                       : MTDelta(text: tdSigned(card.stepKcal), way: card.stepKcal < 0 ? .down : .up, ink: .sky))
                            .accessibilityValue(tdCardHeadline(card))
                        weekDots
                        if let line = tdSuspiciousLine(card) {
                            HStack(alignment: .top, spacing: MT.s3) {
                                MTObject(name: "clipboard", size: 30, grounded: false)
                                Text(line).font(MT.caption).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(MT.s3).frame(maxWidth: .infinity, alignment: .leading)
                            .mtTint(.sun, radius: 16)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja a heti tanulást")
                HStack(spacing: MT.s3) { Spacer(minLength: 0); buttons }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        MTIconPill(symbol: "checkmark", label: "Rendben", kind: .quiet, action: onDismiss)
            .accessibilityHint("Elrejti a kártyát")
        MTIconPill(symbol: "arrow.right", label: "Megnézem", kind: .soft, action: onOpen)
    }

    private var weekDots: some View {
        HStack(spacing: MT.s2) {
            ForEach(Array(["H", "K", "Sze", "Cs", "P", "Szo", "V"].enumerated()), id: \.offset) { i, d in
                VStack(spacing: 4) {
                    Circle().fill(i < card.usableDays ? MT.leaf : MT.track).frame(width: 12, height: 12)
                    Text(d).font(MT.text(10, .bold, relativeTo: .caption2)).foregroundStyle(MT.ink3)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(card.usableDays) jó nap a hétből")
    }
}

// MARK: - „A mai napod”: food, movement, health as a rail

struct MentaMaDayRail: View {
    let brief: Brief
    let today: Bool
    let kajaPoints: Int?
    let vitals: VitalsStore?
    let onFood: () -> Void
    let onSport: () -> Void
    let onHealth: () -> Void

    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(MorningStore.self) private var morning: MorningStore?

    var body: some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            MTSectionHead(title: "A mai napod").mtMargin()
            MTRail {
                foodCard
                sportCard
                if brief.day.steps != nil { stepsCard }
                if today { healthCard }
            }
        }
        // the scale's values count too: read the Súly snapshot once, after the page has settled (never at launch)
        .task(id: suly != nil && today) {
            guard today else { return }
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await suly?.load()
        }
    }

    private var foodCard: some View {
        let d = brief.day
        let protein = d.proteinTarget > 0 ? "fehérje \(d.proteinG)/\(d.proteinTarget) g" : "fehérje \(d.proteinG) g"
        return MTProductCard(object: "bowl", title: "Étel", line: protein,
                             value: maThousands(d.kcalSoFar), unit: d.kcalTarget > 0 ? "/ \(maThousands(d.kcalTarget)) kcal" : "kcal",
                             chip: kajaPoints.map { MTChip(text: "\($0) pont", ink: .leaf) }, width: 172, action: onFood)
            .vkZoomSource(ShellPage.room(RoomEntry(.fuel)), radius: MT.rCard)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Étel: \(d.kcalSoFar) kilokalória\(d.kcalTarget > 0 ? " a \(d.kcalTarget)-ből" : ""), \(protein)\(kajaPoints.map { ", \($0) pont" } ?? "")")
            .accessibilityHint("Megnyitja az Étel oldalt")
            .accessibilityAddTraits(.isButton)
    }

    private struct Item { let title: String; let detail: String; let time: String?; let done: Bool; let gym: Bool }

    private var item: Item? {
        let d = brief.day
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            let detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: " · ")
            return Item(title: s.title, detail: detail, time: s.time ?? s.plannedTime, done: s.done, gym: true)
        }
        if let sp = d.sport.first {
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            return Item(title: SportKind(wire: sp.sport).name, detail: minutes.map { "\($0) perc" } ?? "", time: sp.time,
                        done: sp.done, gym: false)
        }
        return nil
    }

    private var sportCard: some View {
        let it = item
        let chip: MTChip? = if let it, it.done { MTChip(text: "Kész", ink: .leaf, symbol: "checkmark") }
            else if let t = it?.time { MTChip(text: t, ink: .peach) } else { nil }
        let spoken = it.map { "\($0.title)\($0.time.map { ", \($0)" } ?? "")\($0.detail.isEmpty ? "" : ", \($0.detail)")\($0.done ? ", kész" : "")" }
            ?? "ma pihenőnap"
        return MTProductCard(object: it?.gym == true ? "dumbbell" : (it == nil ? "mat" : "sneakers"),
                             title: it?.title ?? "Ma pihenőnap", line: it?.detail.isEmpty == false ? it?.detail : "Edzés",
                             chip: chip, width: 172, action: onSport)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Edzés: \(spoken)")
            .accessibilityHint("Megnyitja az Edzés oldalt")
            .accessibilityAddTraits(.isButton)
    }

    private var stepsCard: some View {
        let d = brief.day
        let steps = d.steps ?? 0
        return MTProductCard(object: "sneakers", title: "Lépések", line: "cél \(maThousands(d.stepsGoal))",
                             value: maThousands(steps), unit: "lépés", width: 150, action: onSport)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(steps) lépés a \(d.stepsGoal)-ből")
            .accessibilityHint("Megnyitja az Edzés oldalt")
            .accessibilityAddTraits(.isButton)
    }

    private var healthCard: some View {
        let today = vitals?.today.isEmpty == false ? vitals!.today : testDay(Date())
        let summary = maHealthSummary(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: morning?.brief, today: today),
                                      load: testLoad(vitals))
        let headline = summary.map { bodySummaryText($0).headline } ?? gapHeadline
        let sub = summary.map(maHealthSub) ?? gapSub
        return MTProductCard(object: "heart", title: headline, line: sub,
                             value: summary.map { "\($0.normal)/\($0.checked)" }, unit: summary == nil ? nil : "normál",
                             width: 190, action: onHealth)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Egészségfigyelő: \(headline). \(sub)")
            .accessibilityHint("Megnyitja a Test oldalt")
            .accessibilityAddTraits(.isButton)
    }

    private enum Gap { case loading, unavailable, noMeasurement, learning(have: Int) }

    private var gap: Gap {
        guard let vitals, vitals.loaded else { return .loading }
        if vitals.unavailable { return .unavailable }
        let watched = VitalKind.watched.compactMap { vitals.readings[$0] }
        if watched.contains(where: { $0.normal != nil }) { return .noMeasurement }
        if let have = watched.compactMap(\.calibrating?.have).max() { return .learning(have: have) }
        return .unavailable
    }

    private var gapHeadline: String {
        switch gap {
        case .loading: "Betöltöm…"
        case .unavailable: "Nem látom az Egészség adataidat"
        case .noMeasurement: "Az éjszakáról még nincs mérés"
        case .learning: "Még tanulom a szokásodat"
        }
    }

    private var gapSub: String {
        switch gap {
        case .loading: "Az Egészség adataidat olvasom."
        case .unavailable: "Ha az óra és az Egészség app adatot ad, itt látod."
        case .noMeasurement: "Ha az óra szinkronizált, itt látod, a szokásos tartományban vagy-e."
        case .learning(let have): "\(have)/\(vitalsDaysNeeded) nap — egy hét után látom, mi a szokásos."
        }
    }
}

// MARK: - Szokások

struct MentaMaHabits: View {
    let store: HabitStore
    let onOpenRoom: () -> Void
    let onOpenWizard: () -> Void
    let onOpenLog: (SzLogTarget) -> Void
    @State private var finishing = false

    var body: some View {
        let chains = store.chains.filter(\.isActive)
        VStack(spacing: MT.s3) {
            if let pending = store.lancaidPending, !store.lancaidRunning { unfinished(pending) }
            if chains.allSatisfy({ $0.habits.isEmpty }) { empty } else { filled(chains) }
        }
    }

    private func unfinished(_ plan: LancaidPlan) -> some View {
        HStack(spacing: MT.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Fejezd be a láncaid").font(MT.bodyStrong).foregroundStyle(MT.ink)
                Text(store.lancaidRemaining > 0 ? "A Rutinodból \(store.lancaidRemaining) szokás még nem került be."
                                                : "Minden szokás bent van, egy koppintás, és kész.")
                    .font(MT.caption).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: MT.s2)
            MTPill(title: "Befejezem", kind: .soft, symbol: nil, wide: false, busy: finishing) {
                finishing = true
                Task { _ = await store.applyLancaid(plan); finishing = false }
            }
            .disabled(finishing)
        }
        .padding(MT.s4).mtTint(.sun, radius: 24)
    }

    private func filled(_ chains: [SzChainView]) -> some View {
        let lead = HabitChains.active(chains, now: Date(), eveningFrom: store.eveningLead)
        return VStack(alignment: .leading, spacing: MT.s4) {
            Button(action: onOpenRoom) {
                VStack(alignment: .leading, spacing: MT.s3) {
                    HStack(spacing: MT.s2) {
                        Text("Szokások").font(MT.head).foregroundStyle(MT.ink)
                        if store.phase == .offline { MTChip(text: "nincs net", ink: .neutral) }
                        Spacer(minLength: 0)
                        MTChevron()
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: MT.s4) { ForEach(chains.prefix(2)) { half($0) } }
                        VStack(alignment: .leading, spacing: MT.s3) { ForEach(chains.prefix(2)) { half($0) } }
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Megnyitja a Szokások oldalt")

            if let lead {
                if let n = HabitChains.next(in: lead, after: store.lastTicked) {
                    nextRow(n)
                } else if lead.isComplete {
                    perfect(lead)
                } else {
                    note("Minden megvan, amit most tehetsz", "A többi este dől el, vagy holnap reggel az alvásodból.")
                }
            }
            if let line = store.errorLine { Text(line).font(MT.caption).foregroundStyle(MT.ink2) }
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
        .sensoryFeedback(.success, trigger: lead?.isComplete == true)
    }

    private func half(_ c: SzChainView) -> some View {
        HStack(spacing: MT.s3) {
            MTRing(progress: c.total > 0 ? Double(c.done) / Double(c.total) : nil, ink: c.hue == .evening ? .plum : .sun, width: 6) {
                Text("\(c.done)/\(c.total)").font(MT.display(13, .semibold, relativeTo: .caption)).foregroundStyle(MT.ink)
                    .monospacedDigit()
            }
            .frame(width: 50, height: 50)
            VStack(alignment: .leading, spacing: 2) {
                Text(c.title).font(MT.bodyStrong).foregroundStyle(MT.ink).lineLimit(2).minimumScaleFactor(0.8)
                Text(streakLine(c.streak)).font(MT.caption).foregroundStyle(MT.ink3)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func streakLine(_ s: SzStreak?) -> String {
        guard let s, s.streakDays > 0 else { return "Ma kezdődik a sorozat" }
        return "\(s.streakDays) nap sorban" + (s.forgivenThisWeek ? " · egy kihagyás elengedve" : "")
    }

    private func nextRow(_ n: SzHabitView) -> some View {
        let target = n.derived ? SzLogTarget.of(metric: n.metric) : nil
        return HStack(spacing: MT.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Most jön").font(MT.over).tracking(1.2).foregroundStyle(MT.leafText)
                Text(n.title).font(MT.sub).foregroundStyle(MT.ink).fixedSize(horizontal: false, vertical: true)
                if let a = n.anchorCopy, !a.isEmpty { Text(a).font(MT.caption).foregroundStyle(MT.ink2) }
                else if let s = n.sourceLine { Text(s).font(MT.caption).foregroundStyle(MT.ink2) }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: MT.s2)
            if !n.derived {
                MTCoin(symbol: "plus", done: false, size: 44, label: "\(n.title), \(n.accessibilityState), koppints a pipáláshoz") {
                    Task { await store.tick(n.key) }
                }
            } else if let target {
                MTIconPill(symbol: "plus", label: "Rögzítem") { onOpenLog(target) }
                    .accessibilityLabel("\(n.title), \(n.accessibilityState), koppints a rögzítéshez")
            }
        }
        .padding(MT.s4)
        .background(MT.milkStrong, in: .rect(cornerRadius: 20, style: .continuous))
    }

    private func perfect(_ c: SzChainView) -> some View {
        let cheer = c.habits.compactMap(\.celebration).first { !$0.isEmpty } ?? "„Igen!”"
        return HStack(spacing: MT.s3) {
            MTCoin(symbol: "checkmark", done: true, size: 40, label: c.hue.perfect) {}
                .allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 2) {
                Text(c.hue.perfect).font(MT.sub).foregroundStyle(MT.ink)
                Text("Ünneplésül: \(cheer)").font(MT.caption).foregroundStyle(MT.ink2)
            }
            Spacer(minLength: 0)
        }
        .padding(MT.s4).mtTint(.leaf, radius: 20)
        .accessibilityElement(children: .combine)
    }

    private func note(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(MT.bodyStrong).foregroundStyle(MT.ink)
            Text(text).font(MT.caption).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(MT.s4).frame(maxWidth: .infinity, alignment: .leading)
        .background(MT.milkStrong, in: .rect(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var empty: some View {
        Button(action: onOpenWizard) {
            HStack(spacing: MT.s3) {
                MTObject(name: "coffee", size: 56, grounded: false)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Szokások").font(MT.over).tracking(1.2).foregroundStyle(MT.leafText)
                    Text("Építsd fel a reggeli láncod").font(MT.sub).foregroundStyle(MT.ink)
                    Text("3 pici lépés, egymásra fűzve. Kb. 3 perc.").font(MT.caption).foregroundStyle(MT.ink2)
                }
                Spacer(minLength: 0)
                MTChevron()
            }
            .padding(MT.s4).frame(maxWidth: .infinity, alignment: .leading)
            .mtMilk()
            .contentShape(.rect)
        }
        .mtPressable()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Rutin

struct MentaMaRutin: View {
    let state: RutinCardState
    let overview: EvadOverview?
    let tap: () -> Void

    var body: some View {
        // the card's copy is the existing card's own (one source of the words)
        let copy = RutinMaCard(state: state, overview: overview, tap: {})
        Button(action: tap) {
            VStack(alignment: .leading, spacing: MT.s4) {
                HStack(spacing: MT.s4) {
                    MTRing(progress: copy.target, ink: .leaf, width: 7) { ringCenter }
                        .frame(width: 58, height: 58)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(copy.eyebrow).font(MT.over).tracking(1.2).foregroundStyle(MT.leafText)
                        Text(copy.title).font(MT.sub).foregroundStyle(MT.ink).multilineTextAlignment(.leading)
                        if !copy.line.isEmpty {
                            Text(copy.line).font(MT.caption).foregroundStyle(MT.ink2).multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                    MTChevron()
                }
                if case .active = state, let overview { active(overview) }
            }
            .padding(MT.s5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .mtMilk()
            .contentShape(.rect)
        }
        .mtPressable()
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a Rutint")
    }

    @ViewBuilder private var ringCenter: some View {
        switch state {
        case .active(let w, _): Text("\(w)").font(MT.num).foregroundStyle(MT.ink)
        case .halfDone(let s): Text("\(s)").font(MT.num).foregroundStyle(MT.ink)
        case .ended: Image(systemName: "checkmark").font(.system(size: 16, weight: .bold)).foregroundStyle(MT.leafText)
        default: MTAtlasMark(size: 22)
        }
    }

    /// The running Rutin: the weeks' road, the weight trend with its projection, and the three numbers it set.
    @ViewBuilder private func active(_ o: EvadOverview) -> some View {
        let h = o.head, p = o.pillars, wt = o.weight
        HStack(spacing: 3) {
            ForEach(1...max(h.weeks, 1), id: \.self) { i in
                Capsule().fill(i <= h.week ? MT.leaf : MT.track).frame(height: i == h.week ? 8 : 5)
            }
        }
        .accessibilityLabel("\(h.week). hét a \(h.weeks)-ből")
        if wt.series.count + wt.projection.count > 1 {
            VStack(alignment: .leading, spacing: MT.s2) {
                MTPriceTag(value: wt.trendKg.map(kg), unit: "kg", small: true)
                    .overlay(alignment: .trailing) {
                        if let t = wt.targetKg { MTChip(text: "cél \(kg(t)) kg", ink: .leaf) }
                    }
                MaWeightSpark(series: wt.series.map(\.kg), projection: wt.projection.map(\.kg), target: wt.targetKg)
                    .frame(height: 56)
            }
        }
        HStack(alignment: .top, spacing: MT.s3) {
            figure(p.food.trainDayKcal.map { maThousands($0) } ?? "–", "kcal edzésnapon")
            figure(p.sleep.needMin.map { "\($0 / 60) ó \($0 % 60) p" } ?? "–", p.sleep.bedtime.map { "alvás · \($0)" } ?? "alvás")
            figure("\(p.block.gymDays.count)×", "edzés a héten")
        }
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(MT.num).foregroundStyle(MT.ink).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(MT.caption).foregroundStyle(MT.ink3).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(MT.s3)
        .background(MT.milkStrong, in: .rect(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func kg(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }
}

// MARK: - Szakértők

struct MentaMaExperts: View {
    let store: SzakertokStore
    let onOpenPage: () -> Void
    let onOpenToday: () -> Void
    var onCheckin: (() -> Void)?

    var body: some View {
        if let today = store.today {
            card(today.cards)
        } else if let line = store.errorLine {
            Text(line).font(MT.caption).foregroundStyle(MT.ink2)
        }
    }

    private func card(_ cards: [SzCardData]) -> some View {
        let d = SzMaDigest(cards)
        let e = (d.lead ?? d.experiment)?.expert ?? .boop
        return VStack(alignment: .leading, spacing: MT.s4) {
            Button(action: onOpenPage) {
                HStack(spacing: MT.s2) {
                    Text("Szakértők").font(MT.head).foregroundStyle(MT.ink)
                    if e != .boop { MTChip(text: e.name, ink: .plum) }
                    Spacer(minLength: 0)
                    MTChevron()
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Szakértők" + (e == .boop ? "" : ", \(e.name)"))
            .accessibilityHint("Megnyitja a szakértők oldalát")
            if let lead = d.lead {
                let t = SzakertokMaCard.copy(lead, allAnswered: d.allAnswered)
                Button(action: onOpenToday) {
                    VStack(alignment: .leading, spacing: MT.s1) {
                        Text(t.label).font(MT.label).foregroundStyle(MT.ink2)
                        Text(t.text).font(MT.display(22, .medium, relativeTo: .title3)).foregroundStyle(MT.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja a szakértők mai kártyáit")
            }
            graphic(d, expert: e)
            if let lead = d.lead { actions(lead) }
            if d.more > 0 {
                Button(action: onOpenToday) {
                    HStack(spacing: 6) {
                        Text("+\(d.more) további ma").font(MT.label).foregroundStyle(MT.leafText)
                        Image(systemName: "arrow.right").font(.system(size: 11, weight: .bold)).foregroundStyle(MT.leafText)
                    }
                    .frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Megnyitja a szakértők mai kártyáit")
            }
            if let line = store.errorLine { Text(line).font(MT.caption).foregroundStyle(MT.ink2) }
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
    }

    @ViewBuilder private func graphic(_ d: SzMaDigest, expert: SzExpertKey) -> some View {
        if let c = d.experiment, let days = c.days, let n = c.dayIndex {
            VStack(alignment: .leading, spacing: MT.s2) {
                SzDayDots(days: days, expert: c.expert, size: 12)
                Text("\(c.title ?? "Kísérlet") · \(n). nap a \(szBol(c.totalDays ?? days.count))")
                    .font(MT.caption).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true)
            }
        } else if let r = d.record {
            HStack(spacing: MT.s3) {
                SzHitDots(recent: r, expert: expert, size: 12)
                Text("Jóslatok: \(szRecordLine(r)) bejött").font(MT.caption).foregroundStyle(MT.ink2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Jóslatok: \(szRecordLabel(r))")
        }
    }

    @ViewBuilder private func actions(_ c: SzCardData) -> some View {
        switch c.kind {
        case .tick where !c.answered:
            HStack(spacing: MT.s3) {
                MTIconPill(symbol: "checkmark", label: "Igen") { tick(true) }
                MTIconPill(symbol: "xmark", label: "Nem", kind: .quiet) { tick(false) }
                Spacer(minLength: 0)
            }
        case .tick: MTPill(title: "Rögzítem a mérést", kind: .soft, action: onOpenToday)
        case .experimentResult where !c.answered: MTPill(title: "Döntök", kind: .soft, action: onOpenToday)
        case .confirm where !c.answered: MTPill(title: "Válaszolok", kind: .soft, action: onOpenToday)
        case .experimentOffer where !c.answered: MTPill(title: "Megnézem a próbát", kind: .soft, action: onOpenToday)
        case .waiting where !c.ready:
            if let onCheckin { MTPill(title: "Reggeli kérdés kitöltése", kind: .soft, action: onCheckin) }
        default: EmptyView()
        }
    }

    private func tick(_ did: Bool) { Task { await store.tick(did: did) } }
}

// MARK: - Idővonal

struct MentaMaTimeline: View {
    let entries: [TimelineEntry]
    let brief: Brief

    var body: some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            MTSectionHead(title: "Idővonal")
            VStack(spacing: 0) {
                if entries.isEmpty {
                    Text("Ma még nem történt semmi.").font(MT.body).foregroundStyle(MT.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, MT.s3)
                }
                ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                    if i > 0 { MTRule().padding(.leading, 56) }
                    row(e)
                }
            }
            .padding(.horizontal, MT.s4).padding(.vertical, MT.s2)
            .mtMilk()
        }
        .mtMargin()
    }

    private func row(_ e: TimelineEntry) -> some View {
        HStack(spacing: MT.s3) {
            MTObject(name: object(e.kind), size: 40, grounded: false)
                .opacity(e.planned ? 0.55 : 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.title).font(MT.bodyStrong).foregroundStyle(e.planned ? MT.ink2 : MT.ink)
                if !e.detail.isEmpty {
                    Text(e.detail).font(MT.caption).foregroundStyle(MT.ink3).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: MT.s2)
            VStack(alignment: .trailing, spacing: 4) {
                Text(e.time).font(MT.display(14, .semibold, relativeTo: .footnote)).foregroundStyle(MT.ink2).monospacedDigit()
                if e.kind == .sleep, let s = brief.metric(.alvas).score { MTChip(text: "\(s)", ink: .sky) }
                if e.planned { MTStateMark(state: .waiting, label: "tervben", size: 24) }
            }
        }
        .padding(.vertical, MT.s3)
        .accessibilityElement(children: .combine)
    }

    private func object(_ k: TimelineEntry.Kind) -> String {
        switch k {
        case .sleep: "pillow"
        case .checkin: "clipboard"
        case .meal: "bowl"
        case .workout: "dumbbell"
        case .sport: "sneakers"
        case .bedtime: "candle"
        }
    }
}
