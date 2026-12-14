import SwiftUI
import BoopCore
import BoopDesign

// **Ma, the lower cards in the gauge line** — Heti tanulás, A heted, Rutin (card and scene), Szokások, Szakértők.
// Every one is a glass tile drawn like the three scores at the top: a thin half-circle arc with a knob, a big thin
// number, at most one short label. The words a gauge or a colour already says live in the accessibility labels.

// MARK: - The shared gauge

/// One half-circle gauge with its number sitting in the bowl (the `ParaMaScores` dial, reusable).
private struct ParaGauge: View {
    let value: Double
    let top: Double
    var band: ClosedRange<Double>? = nil
    var hue: Color = .white
    var center: String? = nil
    var empty = false
    var height: CGFloat = 60
    var maxWidth: CGFloat = 112

    var body: some View {
        ParaLoadGauge(value: value, top: top, band: band, hue: hue, empty: empty)
            .frame(height: height).frame(maxWidth: maxWidth)
            .overlay(alignment: .bottom) {
                if let center {
                    Text(center).font(.prNumberSmall).monospacedDigit().foregroundStyle(empty ? PR.ink3 : PR.ink)
                        .lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText()).offset(y: 6)
                }
            }
            .accessibilityHidden(true)
    }
}

/// A gauge with a short label under it, as a column.
private struct ParaGaugeColumn: View {
    let gauge: ParaGauge
    var label: String? = nil
    var body: some View {
        VStack(spacing: 4) {
            gauge
            if let label {
                Text(label).font(.prLabel).foregroundStyle(PR.ink2).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

private func paraKg(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }

// MARK: - Heti tanulás

/// The weekly lesson: the days that counted as a gauge, the kcal step as the big number, the new base under it.
/// „Rendben” (hide) is the round ✕; the corner arrow opens the lesson.
struct ParaTanulasTile: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stack = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .center, spacing: 0))
        PRTile(.glass, openLabel: "Heti tanulás megnyitása", onOpen: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                Text(tdWeekRange(card.weekStart)).font(.prCaption).foregroundStyle(PR.ink3).padding(.trailing, 46)
                stack {
                    ParaGaugeColumn(gauge: ParaGauge(value: Double(card.usableDays), top: 7,
                                                     band: Double(min(card.minUsableDays, 7))...7, hue: PR.regeneracio,
                                                     center: "\(card.usableDays)"),
                                    label: "jó nap")
                    if !typeSize.isAccessibilitySize { Rectangle().fill(PR.faint).frame(width: 1).padding(.vertical, 14) }
                    VStack(spacing: 2) {
                        PRValue(tdSigned(card.stepKcal), unit: "kcal")
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.right").font(.system(size: 11, weight: .medium))
                            Text(tdKcal(card.appliedBaseKcal)).monospacedDigit()
                        }
                        .font(.prLabel).foregroundStyle(PR.ink3)
                    }
                    .frame(maxWidth: .infinity)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Heti tanulás, \(tdWeekRange(card.weekStart)). \(tdCardHeadline(card)). \(card.usableDays) jó nap a hétből, "
                                    + "\(tdSigned(card.stepKcal)) kcal, az új alap \(tdKcal(card.appliedBaseKcal)) kcal, az előző \(tdKcal(card.appliedBaseKcal - card.stepKcal)) kcal volt.")
                if let line = tdSuspiciousLine(card) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "questionmark.circle").font(.system(size: 14, weight: .regular)).foregroundStyle(PR.warn)
                            .accessibilityHidden(true)
                        Text(line).font(.prLabel).foregroundStyle(PR.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack {
                    Spacer(minLength: 0)
                    PRRoundButton("xmark", label: "Rendben, elrejtem a kártyát", action: onDismiss)
                }
            }
        }
    }
}

// MARK: - A heted

/// The Monday scene: the steps done as a gauge, what the week was called, what waits, the streak. The corner arrow
/// is „Kezdjük / Folytatom”.
struct ParaHetedTile: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let week = store.current ?? AHetedWeek(monday: store.reviewed)
        let hasHeti = ahHasHeti(store, testadatok)
        let steps = store.steps(hasHeti: hasHeti), done = store.done(hasHeti: hasHeti)
        let title = week.memoir?.title ?? "Átnézzük a hetedet"
        let waiting = week.asks.isEmpty ? "Elolvasod két perc alatt" : "\(week.asks.count) gyors kérdés vár"
        let stack = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        PRTile(.glass, openLabel: done > 0 ? "A heted folytatása" : "A heted kezdése", onOpen: onOpen) {
            stack {
                ParaGaugeColumn(gauge: ParaGauge(value: Double(done), top: Double(max(steps, 1)), hue: PR.alvas,
                                                 center: steps > 0 ? "\(done)/\(steps)" : "–", empty: steps == 0))
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 120)
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.range).font(.prCaption).foregroundStyle(PR.ink3)
                    Text(title).font(.prHeadline).foregroundStyle(PR.ink).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    if !week.asks.isEmpty {
                        Text(ahWaitingLine(week)).font(.prCaption).foregroundStyle(PR.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                    if store.streak > 0 {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 11, weight: .medium))
                            Text("\(store.streak). hét sorban")
                        }
                        .font(.prCaption).foregroundStyle(PR.ink2)
                    }
                }
                .padding(.trailing, typeSize.isAccessibilitySize ? 0 : 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("A heted, \(store.range). \(title). \(steps > 0 ? "\(done) lépés kész a \(steps)-ből. " : "")\(waiting)."
                                + (store.streak > 0 ? " \(store.streak). hete sorban." : ""))
        }
        .task { if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }
    }
}

// MARK: - Rutin (the Ma card: where the Rutin stands, or the way to start it)

struct ParaRutinCard: View {
    let state: RutinCardState
    var overview: EvadOverview?
    let tap: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // the copy per state is the legacy card's, so the two faces never say different things
        let legacy = RutinMaCard(state: state, overview: overview, tap: tap)
        let center: String? = {
            switch state {
            case .active(let w, _): "\(w)"
            case .halfDone(let s): "\(s)"
            case .ended: "✓"
            default: nil
            }
        }()
        let caption: String = {
            switch state {
            case .active(_, let n): "hét / \(n)"
            case .halfDone: "lépés / \(RutinStep.count)"
            case .planned(let start): "indul: \(RutinHub.day(start))"
            case .ended: "véget ért"
            case .none: "Rutin"
            }
        }()
        let stack = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        PRTile(.glass, openLabel: state == .none || state == .ended ? "Rutin felépítése" : "Rutin megnyitása", onOpen: tap) {
            stack {
                ParaGaugeColumn(gauge: ParaGauge(value: legacy.target, top: 1, hue: PR.regeneracio, center: center, empty: legacy.target == 0),
                                label: caption)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 120)
                VStack(alignment: .leading, spacing: 4) {
                    Text(legacy.title).font(.prHeadline).foregroundStyle(PR.ink).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    if case .halfDone = state {} else if !legacy.line.isEmpty {
                        Text(legacy.line).font(.prCaption).foregroundStyle(PR.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.trailing, typeSize.isAccessibilitySize ? 0 : 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([legacy.eyebrow, legacy.title, legacy.line].filter { !$0.isEmpty }.joined(separator: ". "))
        }
    }
}

// MARK: - Rutin (the running one: weeks, weight, the three pillars)

struct ParaRutinTile: View {
    let overview: EvadOverview
    let tap: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let h = overview.head, p = overview.pillars, wt = overview.weight
        let pts = (wt.series + wt.projection).map(\.kg)
        let progress: Double? = {
            guard let start = wt.series.first?.kg, let now = wt.trendKg, let target = wt.targetKg, abs(start - target) > 0.05 else { return nil }
            return min(max((start - now) / (start - target), 0), 1)
        }()
        let sleep = p.sleep.needMin.map { "\($0 / 60):" + String(format: "%02d", $0 % 60) } ?? "–"
        let kcal = p.food.trainDayKcal.map { maThousands($0) } ?? "–"
        let stack = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        let figures = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        PRTile(.glass, openLabel: "Rutin megnyitása", onOpen: tap) {
            VStack(alignment: .leading, spacing: 14) {
                Text(h.title).font(.prHeadline).foregroundStyle(PR.ink).lineLimit(2).padding(.trailing, 46)
                    .accessibilityAddTraits(.isHeader)
                stack {
                    ParaGaugeColumn(gauge: ParaGauge(value: Double(h.week), top: Double(max(h.weeks, 1)), hue: PR.regeneracio, center: "\(h.week)"),
                                    label: "hét / \(h.weeks)")
                        .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 120)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(h.week). hét a \(h.weeks)-ből")
                    VStack(alignment: .leading, spacing: 6) {
                        PRValue(wt.trendKg.map(paraKg) ?? "–", unit: "kg")
                        if let progress { PRTrack(value: progress, hue: PR.regeneracio) }
                        if let t = wt.targetKg { Text("cél \(paraKg(t)) kg").font(.prCaption).foregroundStyle(PR.ink3) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Testsúly: " + (wt.trendKg.map { "\(paraKg($0)) kg" } ?? "még nincs adat")
                                        + (wt.targetKg.map { ", cél \(paraKg($0)) kg" } ?? "")
                                        + (progress.map { ", az út \(Int(($0 * 100).rounded())) százaléka megvan" } ?? ""))
                }
                if pts.count > 1 {
                    PRMistChart(values: pts.map { Optional($0) }, hue: PR.regeneracio, baseline: wt.targetKg)
                        .frame(height: 56)
                        .accessibilityHidden(true)
                }
                PRDivider()
                figures {
                    figure(kcal, "kcal edzésnapon", label: "\(kcal) kalória edzésnapon")
                    figure(sleep, p.sleep.bedtime.map { "alvás · \($0)" } ?? "alvás",
                           label: p.sleep.needMin.map { "Alvás: \($0 / 60) óra \($0 % 60) perc" + (p.sleep.bedtime.map { ", lefekvés \($0)" } ?? "") } ?? "Alvás: nincs adat")
                    figure("\(p.block.gymDays.count)×", "edzés a héten", label: "\(p.block.gymDays.count) edzés a héten")
                }
            }
        }
    }

    private func figure(_ value: String, _ caption: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.prNumberSmall).monospacedDigit().foregroundStyle(PR.ink).lineLimit(1).minimumScaleFactor(0.6)
            Text(caption).font(.prCaption).foregroundStyle(PR.ink3).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore).accessibilityLabel(label)
    }
}

// MARK: - Szokások

/// Ma's habits: each chain a gauge (habits done of all) with its streak under it, the next habit as one row with its
/// one round button. The corner arrow opens the room; with no chain yet the tile is the way into the wizard.
struct ParaSzokasokCard: View {
    let store: HabitStore
    let onOpenRoom: () -> Void
    let onOpenWizard: () -> Void
    let onOpenLog: (SzLogTarget) -> Void
    var now: () -> Date = { Date() }

    @State private var finishing = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let chains = store.chains.filter(\.isActive)
        VStack(spacing: PR.gap) {
            if let pending = store.lancaidPending, !store.lancaidRunning { unfinished(pending) }
            if chains.allSatisfy({ $0.habits.isEmpty }) { empty } else { filled(chains) }
        }
    }

    private func hue(_ h: SzHue) -> Color { h == .evening ? PR.alvas : PR.terheles }

    /// The Rutin's chains could not all be created: how many are missing and one round retry.
    private func unfinished(_ plan: LancaidPlan) -> some View {
        let text = store.lancaidRemaining > 0 ? "\(store.lancaidRemaining) szokás még nem került be" : "Minden szokás bent van"
        return PRTile(.thin, padding: 14) {
            HStack(spacing: 12) {
                Text(text).font(.prLabel).foregroundStyle(PR.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                PRRoundButton(finishing ? "ellipsis" : "arrow.clockwise", label: "Befejezem a láncaimat") {
                    finishing = true
                    Task { _ = await store.applyLancaid(plan); finishing = false }
                }
                .disabled(finishing)
            }
            .accessibilityElement(children: .contain)
        }
    }

    private var empty: some View {
        PRTile(.glass, openLabel: "Szokásláncok felépítése", onOpen: onOpenWizard) {
            HStack(spacing: 14) {
                ParaGauge(value: 0, top: 3, hue: PR.terheles, center: "+", empty: true).frame(width: 96)
                Text("Építsd fel a reggeli láncod").font(.prHeadline).foregroundStyle(PR.ink)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, 40)
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Szokások. Építsd fel a reggeli láncod: három pici lépés, egymásra fűzve, kb. három perc.")
        }
    }

    private func filled(_ chains: [SzChainView]) -> some View {
        let lead = HabitChains.active(chains, now: now(), eveningFrom: store.eveningLead)
        let columns = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return PRTile(.glass, openLabel: "Szokások szobája", onOpen: onOpenRoom) {
            VStack(alignment: .leading, spacing: 12) {
                if store.phase == .offline {
                    HStack(spacing: 6) {
                        Image(systemName: "wifi.slash").font(.system(size: 12, weight: .medium))
                        Text("nincs net")
                    }
                    .font(.prCaption).foregroundStyle(PR.ink3).padding(.trailing, 46)
                }
                columns {
                    ForEach(Array(chains.prefix(2).enumerated()), id: \.element.key) { i, c in
                        if i > 0, !typeSize.isAccessibilitySize { Rectangle().fill(PR.faint).frame(width: 1).padding(.vertical, 14) }
                        chain(c)
                    }
                }
                if let lead {
                    PRDivider()
                    if let n = HabitChains.next(in: lead, after: store.lastTicked) { nextRow(n, hue: lead.hue) }
                    else if lead.isComplete { perfect(lead) }
                    else { waiting(lead) }
                }
                if let line = store.errorLine { Text(line).font(.prCaption).foregroundStyle(PR.ink3) }
            }
        }
        .sensoryFeedback(.success, trigger: lead?.isComplete == true)
    }

    private func chain(_ c: SzChainView) -> some View {
        let days = c.streak?.streakDays ?? 0
        let restart = days == 0 && (c.streak?.bestStreakDays ?? 0) > 0
        return VStack(spacing: 4) {
            ParaGaugeColumn(gauge: ParaGauge(value: Double(c.done), top: Double(max(c.total, 1)), hue: hue(c.hue), center: "\(c.done)/\(c.total)"),
                            label: c.title)
            HStack(spacing: 8) {
                Text(restart ? "Kezdjük újra" : "\(days) nap").font(.prCaption).foregroundStyle(PR.ink3)
                weekDots(c)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.title), \(c.done) szokás kész a \(c.total)-ból, "
                            + (days == 0 ? "még nincs sorozat" : "\(days) napos sorozat")
                            + (c.streak?.forgivenThisWeek == true ? ", egy kihagyást ezen a héten elengedtünk" : ""))
    }

    private func weekDots(_ c: SzChainView) -> some View {
        let w = c.streak?.week.map(\.state) ?? []
        let week = w.count == 7 ? w : Array(repeating: SzWeekState.ahead, count: 7)
        return HStack(spacing: 3) {
            ForEach(Array(week.enumerated()), id: \.offset) { _, s in
                switch s {
                case .done: Circle().fill(hue(c.hue)).frame(width: 6, height: 6)
                case .forgiven: Circle().strokeBorder(hue(c.hue), lineWidth: 1.2).frame(width: 6, height: 6)
                case .missed: Circle().fill(PR.worse.opacity(0.7)).frame(width: 6, height: 6)
                case .skipped, .ahead: Circle().fill(Color.white.opacity(0.22)).frame(width: 6, height: 6)
                }
            }
        }
    }

    private func nextRow(_ n: SzHabitView, hue h: SzHue) -> some View {
        let target = n.derived ? SzLogTarget.of(metric: n.metric) : nil
        let sub = (n.anchorCopy?.isEmpty == false ? n.anchorCopy : nil) ?? n.sourceLine
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(n.title).font(.prBody).foregroundStyle(PR.ink).fixedSize(horizontal: false, vertical: true)
                if let sub { Text(sub).font(.prCaption).foregroundStyle(PR.ink3).fixedSize(horizontal: false, vertical: true) }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 4)
            if !n.derived {
                PRRoundButton("checkmark", label: "\(n.title), \(n.accessibilityState), koppints a pipáláshoz") { Task { await store.tick(n.key) } }
            } else if let target {
                PRRoundButton("plus", label: "\(n.title), \(n.accessibilityState), koppints a rögzítéshez") { onOpenLog(target) }
            }
        }
    }

    private func perfect(_ c: SzChainView) -> some View {
        let cheer = c.habits.compactMap(\.celebration).first { !$0.isEmpty } ?? "„Igen!”"
        return HStack(spacing: 10) {
            Image(systemName: "checkmark.circle").font(.system(size: 22, weight: .light)).foregroundStyle(hue(c.hue)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(c.hue.perfect).font(.prBody).foregroundStyle(PR.ink)
                Text(cheer).font(.prCaption).foregroundStyle(PR.ink3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.hue.perfect). Ünneplésül: \(cheer)")
    }

    /// Only habits that decide themselves later are left (the evening): nothing to tap now.
    private func waiting(_ c: SzChainView) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "clock").font(.system(size: 18, weight: .light)).foregroundStyle(PR.ink2).accessibilityHidden(true)
            Text("Minden megvan, amit most tehetsz").font(.prLabel).foregroundStyle(PR.ink2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Minden megvan, amit most tehetsz. A többi este dől el, vagy holnap reggel az alvásodból.")
    }
}

// MARK: - Szakértők

/// „Szakértők” on Ma: the same navigation as the legacy row (the experts' page, today's cards in a sheet), the card
/// itself drawn in the gauge line.
struct ParaSzakertokRow: View {
    private static let zoom = "szakertok-card"
    let store: SzakertokStore
    @State private var pageOpen = false
    @State private var todayOpen = false
    @Environment(RitmusRouter.self) private var router: RitmusRouter?

    var body: some View {
        Group {
            if let today = store.today {
                ParaSzakertokCard(cards: today.cards, errorLine: store.errorLine,
                                  onOpenPage: { pageOpen = true }, onOpenToday: { todayOpen = true },
                                  onTick: { did in Task { await store.tick(did: did) } },
                                  onCheckin: router.map { r in { r.open(.checkin) } })
                    .vkZoomSource(Self.zoom, radius: PR.radius)
            } else if let line = store.errorLine {
                Text(line).font(.prLabel).foregroundStyle(PR.ink2).padding(.horizontal, 4)
            }
        }
        .navigationDestination(isPresented: $pageOpen) {
            SzakertokPage(store: store, onClose: { pageOpen = false }).vkZoomPage(Self.zoom).vkPage()
        }
        .sheet(isPresented: $todayOpen) {
            SzakertokTodaySheet(store: store, onAll: { todayOpen = false; pageOpen = true },
                                onCheckin: router.map { r in { todayOpen = false; r.open(.checkin) } })
                .vkSheetStyle([.large])
        }
        .task { await store.load() }
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "szakertokPage") { pageOpen = true } }
        .task { if UserDefaults.standard.bool(forKey: "szakertokToday") { todayOpen = true } }
        #endif
    }
}

struct ParaSzakertokCard: View {
    let cards: [SzCardData]
    let errorLine: String?
    let onOpenPage: () -> Void
    let onOpenToday: () -> Void
    let onTick: (Bool) -> Void
    var onCheckin: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let d = SzMaDigest(cards)
        let e = (d.lead ?? d.experiment)?.expert ?? .boop
        let copy = d.lead.map { SzakertokMaCard.copy($0, allAnswered: d.allAnswered) }
        let gauge = progress(d, expert: e)
        let stack = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        PRTile(.glass, openLabel: "Szakértők oldala", onOpen: onOpenPage) {
            VStack(alignment: .leading, spacing: 12) {
                stack {
                    if let gauge {
                        ParaGaugeColumn(gauge: gauge.gauge)
                            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 120)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(gauge.label)
                    }
                    if let copy {
                        Button(action: onOpenToday) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(copy.label).font(.prCaption).foregroundStyle(PR.ink3).multilineTextAlignment(.leading)
                                Text(copy.text).font(.prHeadline).foregroundStyle(PR.ink).multilineTextAlignment(.leading)
                                    .lineLimit(4).fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, minHeight: PR.touch, alignment: .leading)
                            .padding(.trailing, gauge == nil || typeSize.isAccessibilitySize ? 46 : 40)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PRPressStyle(scale: 0.985))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Szakértők, \(e.name). \(copy.label). \(copy.text)")
                        .accessibilityHint("Megnyitja a szakértők mai kártyáit")
                    } else {
                        Text("Hét szakértő figyel rád").font(.prHeadline).foregroundStyle(PR.ink).padding(.trailing, 46)
                    }
                }
                if d.lead != nil || d.more > 0 {
                    HStack(spacing: 10) {
                        if let lead = d.lead { actions(lead) }
                        Spacer(minLength: 0)
                        if d.more > 0 {
                            PRChip("+\(d.more)", action: onOpenToday)
                                .accessibilityLabel("\(d.more) további kártya ma")
                                .accessibilityHint("Megnyitja a szakértők mai kártyáit")
                        }
                    }
                }
                if let errorLine { Text(errorLine).font(.prCaption).foregroundStyle(PR.ink3) }
            }
        }
    }

    /// The running experiment's day, else the prediction record; nothing when neither exists.
    private func progress(_ d: SzMaDigest, expert e: SzExpertKey) -> (gauge: ParaGauge, label: String)? {
        if let c = d.experiment, let days = c.days, let n = c.dayIndex {
            let total = c.totalDays ?? days.count
            return (ParaGauge(value: Double(n), top: Double(max(total, 1)), hue: e.light, center: "\(n)/\(total)"),
                    "\(c.title ?? "Kísérlet"): \(n). nap a \(szBol(total)). \(szDaysLabel(days))")
        }
        if let r = d.record, !r.isEmpty {
            let hits = r.filter { $0 }.count
            return (ParaGauge(value: Double(hits), top: Double(r.count), hue: e.light, center: "\(hits)/\(r.count)"),
                    "Jóslatok: \(szRecordLabel(r))")
        }
        return nil
    }

    @ViewBuilder private func actions(_ c: SzCardData) -> some View {
        switch c.kind {
        case .tick where !c.answered:
            PRRoundButton("checkmark", label: "Igen", action: { onTick(true) })
            PRRoundButton("xmark", label: "Nem", action: { onTick(false) })
        case .tick: PRRoundButton("arrow.right", label: "Rögzítem a mérést", action: onOpenToday)
        case .experimentResult where !c.answered: PRRoundButton("arrow.right", label: "Döntök", action: onOpenToday)
        case .confirm where !c.answered: PRRoundButton("arrow.right", label: "Válaszolok", action: onOpenToday)
        case .experimentOffer where !c.answered: PRRoundButton("arrow.right", label: "Megnézem a próbát", action: onOpenToday)
        case .waiting where !c.ready:
            if let onCheckin { PRRoundButton("arrow.right", label: "Reggeli kérdés kitöltése", action: onCheckin) }
        default: EmptyView()
        }
    }
}
