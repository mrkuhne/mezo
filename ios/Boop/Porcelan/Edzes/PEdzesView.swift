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
    static let sport = PCHue(strong: PC.fat, soft: PC.fat.opacity(0.16), text: PC.ink)
    static let cardio = PCHue(strong: PC.coral, soft: PC.warmSoft, text: PC.warmDeep)
}

struct PEdzesView: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(\.openAccount) private var openAccount
    @State private var weekListOpen = false

    /// Budapest's today — the same calendar the room's strip and dials use.
    private var todayYmd: String { EdzesFulBuild.ymd(Date()) }
    private var selectedYmd: String { model.week.first(where: \.isSelected)?.date ?? todayYmd }
    private var shownIsToday: Bool { selectedYmd == todayYmd }

    /// From the profile's sex field only (never a name or a photo): "F" → female, "M" → male, else neutral.
    private var sex: String? { testadatok?.profile?.sex }

    var body: some View {
        PCPage(tab: .edzes, lean: .warm) {
            PCHeader(isToday: shownIsToday, onCalendar: actions.calendar, onSettings: openAccount, onToday: backToToday) {
                // Edzés keeps its own control: „Mi van a termemben" (the gym's equipment sheet)
                PCRoundButton("slider.horizontal.3", label: "Mi van a termemben", size: 40, action: actions.openSettings)
            }
        } content: {
            PCWeekStrip(days: stripDays, hue: PEdzes.gym, onPick: { actions.pickDay($0) },
                        onShift: { w in actions.pickDay(EdzesFulBuild.shifted(selectedYmd, days: 7 * w)) })
                .padding(.bottom, -8)
            hero
            PEdzesBlock(mezo: model.mezo, hasPrimary: model.today.primary != .none, onOpen: actions.openMezo,
                        onBuild: actions.buildOrStart)
            PEdzesFree(actions: actions)
            PEdzesHeted(loads: model.loads, sport: model.sport, actions: actions)
            PEdzesWeekPlan(days: model.week, open: $weekListOpen, onPick: actions.pickDay)
            PEdzesMuscles(muscles: model.muscles, sex: sex)
        }
        .task(id: chrome?.day) { pull() }
        .onChange(of: selectedYmd) { _, new in push(new) }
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

    // MARK: - Strip

    /// The room's own week (gym mark + sport lane) as the shared strip's days.
    private var stripDays: [VKWeekDay] {
        model.week.map { d in
            VKWeekDay(date: d.date, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                      mark: Self.mark(d.gym), dot: Self.dot(d.sport), accessibility: d.accessibility)
        }
    }

    private static func mark(_ m: EdzesFulDay.Mark) -> VKWeekDay.Mark {
        switch m {
        case .done: .done
        case .planned: .planned
        case .missed: .missed
        case .rest: .none
        }
    }

    private static func dot(_ m: EdzesFulDay.Mark) -> Color? {
        switch m {
        case .done: PEdzes.sport.strong
        case .planned: PEdzes.sport.strong.opacity(0.45)
        case .missed: PC.worse.opacity(0.7)
        case .rest: nil
        }
    }

    // MARK: - Hero

    @ViewBuilder private var hero: some View {
        let today = model.today
        if today.kind == .loading {
            PEdzesHeroSkeleton().transition(.opacity)
        } else if model.mezo != nil || today.kind != .none {
            // With no mezociklus and nothing today the build card says it all (shipping rule): no second „nincs edzés".
            PEdzesHero(today: today, dayLine: "\(model.dayTitle) · \(model.dateLine)", ageText: model.ageText, actions: actions)
                .transition(.opacity)
        }
    }
}

// MARK: - Hero

/// Today's session (or rest, sport, a past or future day) on its plinth, with the day's one teal action.
private struct PEdzesHero: View {
    let today: EdzesFulToday
    let dayLine: String
    let ageText: String?
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    private var tone: PCHue {
        switch today.kind {
        case .rest, .done, .past: .recovery
        case .sport: PEdzes.sport
        case .unreachable, .none: .neutral
        default: PEdzes.gym
        }
    }

    private var object: (name: String, symbol: String) {
        switch today.kind {
        case .rest: ("pc-obj-sleep", "moon.zzz.fill")
        case .sport: ("pc-obj-sport", "figure.volleyball")
        case .done, .past: ("pc-obj-edzes", "checkmark")
        case .unreachable: ("pc-obj-edzes", "wifi.exclamationmark")
        default: ("pc-obj-edzes", "dumbbell.fill")
        }
    }

    private var pillText: String { today.label.prefix(1).uppercased() + today.label.dropFirst() }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            let wide = !typeSize.isAccessibilitySize
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(dayLine).pcLabel()
                    HStack(spacing: 6) {
                        PCStatusPill(pillText, hue: tone)
                        if today.progress != nil { PCStatusPill("Fut", hue: PEdzes.gym) }
                        if let badge = today.badge { PCStatusPill(badge, hue: .neutral) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Text(today.title).font(PCFont.display(30, .semibold, relativeTo: .title))
                        .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let sub = today.focus ?? today.line {
                        Text(sub).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                if wide { PCObject(object.name, fallback: object.symbol, hue: tone, size: 108) }
            }
            if !today.facts.isEmpty { facts }
            if let p = today.progress { progress(p) }
            acts
            if let ageText { Text(ageText).font(PCFont.footnote).foregroundStyle(PC.ink3) }
        }
        .padding(PC.tilePadding + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                PCRaised(floating: true)
                RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)
                    .fill(RadialGradient(colors: [tone.soft, .clear], center: .topTrailing, startRadius: 0, endRadius: 320))
            }
        }
    }

    /// Start time, length, exercise count — each a reading with its small label, pressed into a well.
    private var facts: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return PCWell {
            layout {
                ForEach(today.facts) { f in
                    PCStat(f.label, value: f.value, size: 20).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func progress(_ p: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PCBar(fraction: p, hue: PEdzes.gym, height: 10)
            Text("\(Int((p * 100).rounded())) % megvan").font(PCFont.footnote).foregroundStyle(PC.ink3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Int((p * 100).rounded())) százalék megvan")
    }

    @ViewBuilder private var acts: some View {
        VStack(spacing: 6) {
            switch today.primary {
            case .start: PCPrimaryButton("Indítás", symbol: "play.fill", action: actions.start)
            case .resume: PCPrimaryButton("Folytatom", symbol: "play.fill", action: actions.start)
            case .result: PCPrimaryButton("Megnézem a mai eredményt", symbol: "medal.fill", action: actions.result)
            case .none: EmptyView()
            }
            if today.canPickOtherDay && today.primary != .none {
                PCSecondaryButton("Másik nap", symbol: "arrow.left.arrow.right", action: actions.otherDay)
            }
            if today.movement && today.primary == .none {
                PCSecondaryButton("Aznapi mozgás", symbol: "figure.mixed.cardio", action: actions.movement)
            }
            if today.movement && today.primary != .none { link("Aznapi mozgás", action: actions.movement) }
            if today.canPickOtherDay && today.primary == .none { link("Másik napot csinálok ma", action: actions.otherDay) }
            if today.canTakeToday { link("Mégis a mai napot csinálom", action: actions.takeToday) }
        }
        .frame(maxWidth: .infinity)
    }

    private func link(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(text).font(.system(.subheadline, design: .rounded).weight(.semibold))
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).accessibilityHidden(true)
            }
            .foregroundStyle(PC.actionText)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
    }
}

/// Today's workout is on its way: quiet bones in the hero's shape, never a made-up number.
private struct PEdzesHeroSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCBone(width: 90, height: 11)
            PCBone(width: 230, height: 28)
            PCBone(width: 130, height: 12)
            HStack(spacing: 12) { ForEach(0..<3, id: \.self) { _ in PCBone(height: 44, radius: PC.smallRadius) } }
            PCBone(height: 52, radius: 26)
        }
        .padding(PC.tilePadding + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PCRaised(floating: true) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a mai edzésedet")
    }
}
