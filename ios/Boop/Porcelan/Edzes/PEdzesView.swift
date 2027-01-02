import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán (experiment mezo-r36n9.438): the Edzés main page. The same model and actions as the shipping
// `EdzesFulView` — `EdzesRoom` still owns every store, cover and sheet; only the face is new.
// Page role: „mit edzek és hogyan haladok" — the warmest page. Hero = today's session on the plinth with the one teal
// action; then the block, the free cards, „A heted" (load dials, sport), the week plan, the muscles.

/// Edzés's data hues: the sport layer is a calm blue (the shipping pair gym orange / sport blue stays).
enum PEdzes {
    static let gym = PCHue.load
    static let sport = PCHue.sky
    static let cardio = PCHue(strong: PC.coral, soft: PC.warmSoft, text: PC.warmDeep, tint: PCHue.load.tint)
}

struct PEdzesView: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    /// The shared week of gym and sport (`mezo-r36n9.640`).
    var het: HetKozos?

    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(\.openAccount) private var openAccount
    @State private var weekListOpen = PEdzesView.reviewWeekOpen
    /// The session tapped in „A heti terv": that day's deck turns to its card.
    @State private var wanted: (day: String, card: String)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Simulator review: `-pcWeekOpen YES` opens „A heti terv".
    private static var reviewWeekOpen: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "pcWeekOpen")
        #else
        false
        #endif
    }

    /// Budapest's today — the same calendar the room's strip and dials use.
    private var todayYmd: String { EdzesFulBuild.ymd(Date()) }
    private var selectedYmd: String { model.week.first(where: \.isSelected)?.date ?? todayYmd }
    private var shownIsToday: Bool { selectedYmd == todayYmd }

    /// From the profile's sex field only (never a name or a photo): "F" → female, "M" → male, else neutral.
    private var sex: String? { testadatok?.profile?.sex }

    var body: some View {
        ScrollViewReader { proxy in page(proxy) }
    }

    private func page(_ proxy: ScrollViewProxy) -> some View {
        PCPage(tab: .edzes, lean: .warm, shelfAfter: 14) {
            PCHeader(isToday: shownIsToday, day: pcDate(selectedYmd), onCalendar: actions.calendar, onSettings: openAccount, onToday: backToToday) {
                // Edzés keeps its own control: „Mi van a termemben" (the gym's equipment sheet)
                PCRoundButton("slider.horizontal.3", label: "Mi van a termemben", size: 40, weight: .regular, action: actions.openSettings)
            }
        } content: {
            deck.pcLandscape(.canyon).id("nap")
            PEdzesBlock(mezo: model.mezo, hasPrimary: model.today.primary != .none, onOpen: actions.openMezo,
                        onBuild: actions.buildOrStart)
            PEdzesFree(actions: actions)
            PEdzesHeted(loads: model.loads, onOpen: het?.openLoad)
            if let het, let days = het.days {
                PHetKartya(days: days, open: $weekListOpen, onPick: { date, item in
                    actions.pickDay(date)
                    // after the day's cards are in: the row cannot turn to a card it does not have yet
                    wanted = nil
                    Task { wanted = item.map { (date, $0.gym ? "training" : $0.id) } }
                    withAnimation(reduceMotion ? nil : PCMotion.component) { proxy.scrollTo("nap", anchor: .top) }   // the day stands up there: a tap must be seen
                }, onPlan: het.openPlan)
            } else {
                PEdzesWeekPlan(days: model.week, open: $weekListOpen, onPick: actions.pickDay, onSport: actions.openSport)
            }
            PEdzesMuscles(muscles: model.muscles, fromRecovery: model.musclesFromRecovery, sex: sex, onOpen: het?.openMuscles)
        }
        .task(id: chrome?.day) { pull() }
        .onChange(of: selectedYmd) { _, new in
            push(new)
            if wanted?.day != new { wanted = nil }
        }
        .task(id: testadatok != nil) { await testadatok?.loadCard() }
    }

    // MARK: - The shared day

    /// Another page (or the „Ma" chip) moved the app's day: the room follows it.
    private func pull() {
        guard let chrome else { return }
        let target = chrome.day.map { EdzesFulBuild.ymd($0) } ?? todayYmd
        if target != selectedYmd { actions.pickDay(target) }
    }

    /// This page picked a day: a past day (or today) becomes the app's day. A future day is Edzés's own — the shared
    /// day is never in the future — so it stays here.
    private func push(_ new: String) {
        guard let chrome, new <= todayYmd else { return }
        let current = chrome.day.map { EdzesFulBuild.ymd($0) } ?? todayYmd
        guard current != new else { return }
        chrome.pick(new == todayYmd ? nil : pcDate(new))
    }

    private func backToToday() {
        actions.pickDay(todayYmd)
        chrome?.pick(nil)
    }

    // MARK: - The day's deck: the training and that day's sport, two equal cards side by side (owner, 2026-12-17)

    private enum DayCard: Identifiable {
        case training, sport(EdzesFulSport.Row), session(HetAlkalom)
        var id: String {
            switch self {
            case .training: "training"
            case .sport(let r): r.id
            case .session(let s): s.id
            }
        }
    }

    /// The shown day's sport only; the week's list lives lower, in „A heted".
    private var daySports: [EdzesFulSport.Row] { model.sport.rows.filter { $0.date == selectedYmd } }

    private var dayCards: [DayCard] {
        if let days = het?.days {
            let sports = days.first { $0.date == selectedYmd }?.items.filter { !$0.gym } ?? []
            let sportOnly = model.today.kind == .sport && !sports.isEmpty
            let training = !sportOnly && (model.mezo != nil || model.today.kind != .none)
            return (training ? [.training] : []) + sports.map(DayCard.session)
        }
        let sports = daySports
        // a day with sport and no training: the sport card is the day
        let sportOnly = model.today.kind == .sport && !sports.isEmpty
        // With no mezociklus and nothing today the build card says it all (shipping rule): no second „nincs edzés".
        let training = !sportOnly && (model.mezo != nil || model.today.kind != .none)
        return (training ? [.training] : []) + sports.map(DayCard.sport)
    }

    private var todayOfWeek: String { het?.days?.first(where: \.isToday)?.date ?? todayYmd }

    @ViewBuilder private var deck: some View {
        let cards = dayCards
        if model.today.kind == .loading {
            PEdzesHeroSkeleton().transition(.opacity)
        } else if cards.count == 1, let only = cards.first {
            dayCard(only)
        } else if !cards.isEmpty {
            PCCarousel(items: cards, pageWidthFraction: 0.86, shown: wanted?.day == selectedYmd ? wanted?.card : nil) { dayCard($0) }
                .id(selectedYmd)   // another day is another row: it starts on its own first card
        }
    }

    @ViewBuilder private func dayCard(_ c: DayCard) -> some View {
        switch c {
        case .training:
            PEdzesDayCard(today: model.today, dayLine: "\(model.dayTitle) · \(model.dateLine)", ageText: model.ageText, actions: actions)
        case .session(let s):
            PHetSportCard(item: s, isFuture: s.date > todayOfWeek, today: model.today.kind == .sport ? model.today : nil, actions: actions,
                          open: { het?.openSession(s) }, log: { het?.log(s) })
        case .sport(let r):
            PEdzesSportCard(row: r, isFuture: (r.date ?? "") > todayOfWeek, today: model.today.kind == .sport ? model.today : nil, actions: actions)
        }
    }
}

/// One size and one colour for every day card: the person doing that day's thing on the right, the name and the round
/// buttons on the left.
private struct PEdzesDayPlate<Extra: View, Acts: View>: View {
    let title: String
    let titleSpoken: String
    let scene: String
    let object: String
    let fallback: String
    /// The whole plate opens a page: without a pane to press, a chevron says so.
    var opens = false
    @ViewBuilder var extra: Extra
    @ViewBuilder var acts: Acts
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.pcOnLandscape) private var bare

    var body: some View {
        PCSceneCard(hue: .load, scene: scene, object: object, fallback: fallback, height: 188, zoom: 1.18) {
            VStack(alignment: .leading, spacing: 10) {
                Text(opens && bare ? "\(title)\u{00A0}\(Text(Image(systemName: "chevron.right")).font(.system(.footnote, design: .rounded).weight(.semibold)))" : "\(title)")
                    .font(PCFont.display(25, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 3).minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(titleSpoken)
                    .accessibilityAddTraits(.isHeader)
                extra
                Spacer(minLength: 8)
                HStack(spacing: 10) { acts }
            }
        }
    }
}

/// The day's training (or rest, a past or future day): its name, its object, start and the other actions as round icons.
/// The start time, length, exercise count and muscles are spoken; the briefing behind the start button shows them.
private struct PEdzesDayCard: View {
    let today: EdzesFulToday
    let dayLine: String
    let ageText: String?
    let actions: EdzesFulActions

    private var tone: PCHue {
        switch today.kind {
        case .rest: .sleep
        case .done, .past: .recovery
        case .sport: PEdzes.sport
        default: PEdzes.gym
        }
    }

    private var object: (scene: String, name: String, symbol: String) {
        #if DEBUG
        // review only: `-pcScene vall` puts any scene on the real training card
        if let s = UserDefaults.standard.string(forKey: "pcScene") { return (s, "pc-obj-edzes", "dumbbell.fill") }
        #endif
        return switch today.kind {
        case .rest: ("piheno", "pc-obj-sleep", "moon.zzz.fill")
        // a past or future rest day comes with its own kind, only its fixed title says so (`EdzesFulBuild`)
        case .past where today.title == "Pihenőnap", .future where today.title == "Pihenőnap": ("piheno", "pc-obj-sleep", "moon.zzz.fill")
        case .sport: ("sport", "pc-obj-sport", "figure.volleyball")
        // nothing to train with yet: the one who picks a weight, not a lift that is not planned
        case .none: ("terem", "pc-obj-edzes", "dumbbell.fill")
        case .unreachable: ("nincsnet", "pc-obj-edzes", "dumbbell.fill")
        case .done: ("kesz", "pc-obj-edzes", "dumbbell.fill")
        default: (today.scene ?? TrainScene.anyWorkout, "pc-obj-edzes", "dumbbell.fill")
        }
    }

    private var pillText: String { today.label.prefix(1).uppercased() + today.label.dropFirst() }

    /// „mai edzés", „ma", „megvolt" are obvious from the title, the object and the buttons: only the odd ones
    /// (pótlás, past, future …) keep their pill; the rest is spoken with the title.
    private var showsLabelPill: Bool {
        switch today.kind {
        case .workout, .rest, .sport, .done: false
        default: true
        }
    }

    /// The one quiet line that carries something the title cannot (A5 parity: Atlas's workout, a picked day's
    /// „Kimaradt" or planned time, the next session on a rest day, no connection, nothing planned).
    private var line: String? { PEdzesText.line(today) }

    private var spoken: String {
        var parts = [dayLine, showsLabelPill ? nil : pillText, today.title, today.focus, today.line]
        parts += today.facts.map { "\($0.label): \($0.value)" }
        if today.progress != nil { parts.append("fut") }
        return PEdzesText.atlas(parts.compactMap { $0 }.joined(separator: ", "))
    }

    var body: some View {
        PEdzesDayPlate(title: PEdzesText.atlas(today.title), titleSpoken: spoken, scene: object.scene, object: object.name, fallback: object.symbol) {
            if showsLabelPill || today.badge != nil {
                HStack(spacing: 6) {
                    if showsLabelPill { PCStatusPill(pillText, hue: tone) }
                    if let badge = today.badge { PCStatusPill(badge, hue: .neutral) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            if let line {
                Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if let p = today.progress {
                PCBar(fraction: p, hue: PEdzes.gym, height: 10).padding(.trailing, 6)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(Int((p * 100).rounded())) százalék megvan")
            }
            if let ageText { Text(ageText).font(PCFont.footnote).foregroundStyle(PC.ink2) }
        } acts: {
            switch today.primary {
            case .start: PCRoundButton("play.fill", label: "Indítás", filled: true, size: 56, action: actions.start)
            case .resume: PCRoundButton("play.fill", label: "Folytatom", filled: true, size: 56, action: actions.start)
            case .result: PCRoundButton("medal.fill", label: "Megnézem a mai eredményt", filled: true, size: 56, action: actions.result)
            case .none: EmptyView()
            }
            PEdzesRoundActs(today: today, actions: actions)
        }
    }
}

/// The quiet actions of a day: another day's session, that day's movement, back to the planned one.
private struct PEdzesRoundActs: View {
    let today: EdzesFulToday
    let actions: EdzesFulActions
    var body: some View {
        // the swap, not the calendar: the header's calendar picks the day to look at, this one changes today's session
        if today.canPickOtherDay {
            PCRoundButton("arrow.left.arrow.right", label: PEdzesText.otherDay(today), size: 48, action: actions.otherDay)
        }
        if today.movement { PCRoundButton("figure.mixed.cardio", label: "Aznapi mozgás", size: 48, action: actions.movement) }
        // Atlas's own workout: back to the planned one („Inkább a tervezettet csinálom", mezo-r36n9.449)
        if today.canTakeToday { PCRoundButton("arrow.uturn.backward", label: PEdzesText.takeToday(today), size: 48, action: actions.takeToday) }
    }
}

/// That day's sport, the training card's twin: its name, its object and one check that logs it. The card opens the
/// sport's details.
private struct PEdzesSportCard: View {
    let row: EdzesFulSport.Row
    let isFuture: Bool
    /// Set when the day has no training: the day's own quiet actions then live here.
    let today: EdzesFulToday?
    let actions: EdzesFulActions

    private var object: (scene: String, name: String, symbol: String) {
        let kind = SportKind(wire: row.kind)
        let scene = TrainScene.sport(kind, label: row.name)
        return switch kind {
        case .volleyball: (scene, "pc-obj-ropi", "volleyball.fill")
        case .running, .hike: (scene, "pc-obj-futas", "figure.run")
        default: (scene, "pc-obj-sport", "stopwatch.fill")
        }
    }

    var body: some View {
        PEdzesDayPlate(title: row.name,
                       titleSpoken: "Sport: \(row.name), \(row.when), \(row.done ? "megvolt" : "még nem volt meg")\(row.detail.map { ", \($0)" } ?? "")",
                       scene: object.scene, object: object.name, fallback: object.symbol, opens: true) {
            EmptyView()
        } acts: {
            if row.done {
                Image(systemName: "checkmark").font(.system(size: 21, weight: .bold, design: .rounded)).foregroundStyle(PCHue.recovery.text)
                    .frame(width: 56, height: 56).background { PCPressed(radius: 28, tint: .recovery) }
                    .accessibilityLabel("Megvolt")
            } else if !isFuture {
                PCRoundButton("checkmark", label: "Megvolt, rögzítem", filled: true, size: 56) { actions.logSport(row.planned) }
            }
            if let today { PEdzesRoundActs(today: today, actions: actions) }
        }
        .pcTap(perform: actions.openSport)
        .accessibilityAction(named: "Sport részletei", actions.openSport)
    }
}

/// That day's sport of the shared week: its name, its start and length, one check that logs it; the card opens its page.
private struct PHetSportCard: View {
    let item: HetAlkalom
    let isFuture: Bool
    /// Set when the day has no training: the day's own quiet actions then live here.
    let today: EdzesFulToday?
    let actions: EdzesFulActions
    let open: () -> Void
    let log: () -> Void

    var body: some View {
        let kind = item.sport ?? .other
        let object = PSportText.object(kind)
        PEdzesDayPlate(title: item.name, titleSpoken: "Sport: \(item.spoken)", scene: TrainScene.sport(kind, label: item.name),
                       object: object.name, fallback: object.symbol, opens: true) {
            if item.state == .skipped || item.state == .missed {
                PCStatusPill(item.state == .skipped ? "Kihagyva" : "Kimaradt", hue: .neutral)
            } else if !item.when.isEmpty {
                Text(item.when).font(PCFont.bodyStrong).foregroundStyle(PC.ink2).accessibilityHidden(true)
            }
        } acts: {
            switch item.state {
            case .done:
                Image(systemName: "checkmark").font(.system(size: 21, weight: .bold, design: .rounded)).foregroundStyle(PCHue.recovery.text)
                    .frame(width: 56, height: 56).background { PCPressed(radius: 28, tint: .recovery) }
                    .accessibilityLabel("Megvolt")
            case .recorded: PCRoundButton("pencil", label: "Kiegészítem", filled: true, size: 56, action: log)
            case .planned, .missed:
                if !isFuture { PCRoundButton("checkmark", label: "Megvolt, rögzítem", filled: true, size: 56, action: log) }
            case .skipped: EmptyView()
            }
            if let today { PEdzesRoundActs(today: today, actions: actions) }
        }
        .pcTap(perform: open)
        .accessibilityAction(named: "Az alkalom megnyitása", open)
    }
}

/// Today's workout is on its way: quiet bones in the hero's shape, never a made-up number.
private struct PEdzesHeroSkeleton: View {
    @Environment(\.pcOnLandscape) private var bare
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCBone(width: 200, height: 28)
            Spacer(minLength: 12)
            PCBone(width: 56, height: 56, radius: 28)
        }
        .padding(PC.tilePadding + 2)
        .padding(.top, bare ? 13 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: bare ? 201 : nil)
        .pcCard(padding: PC.tilePadding + 2) { if bare { Color.clear } else { PCRaised() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a mai edzésedet")
    }
}
