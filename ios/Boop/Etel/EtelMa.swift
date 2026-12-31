import SwiftUI
import BoopCore
import BoopDesign

// The `Ma` tab of the Étel room in three tiers (mezo-r36n9.184, decision #120): a hero card (the kcal ring and the
// three macro bars; swipe it for the day's curve), the ways to record a meal, one glass card per plan window (a
// logged meal opens its own page), then the small cards — drinks, water, supplements — and the ask row.
// Adherence-neutral: over budget is a negative number in the normal colour, never red, and nothing counts a streak.

struct EtelMa: View {
    let store: EtelStore
    let onToast: (String) -> Void
    let onRetry: () -> Void
    /// Opens the composer at an entrance (nil = the picker).
    let onCapture: (MealStart.Entrance) -> Void
    /// Opens the composer on a prepared start: a window's „+" at that window's time, or a logged meal to correct.
    let onCompose: (MealStart) -> Void
    /// Takes a logged meal off the page with a few seconds of Visszavonás (the room defers the server delete).
    let onDelete: (BoopCore.Meal, String) -> Void
    let onCard: (PendingCardAction, PendingDraft) -> Void
    /// Opens one of the settings, skip or list sheets (page level).
    let onSheet: (EtelSheet) -> Void
    /// Asks Boop about the day's food (the page's last row).
    var onAsk: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    /// The logged meal whose own page is open.
    @State private var detailMeal: BoopCore.Meal?
    @ScaledMetric(relativeTo: .body) private var heroHeight: CGFloat = 268

    private let hue = Hue.fuel
    private var guidance: Bool { store.day?.fuelMode == "GUIDANCE" }
    private var online: Bool { ritmus?.online ?? true }

    var body: some View {
        PendingMealCards(store: store, onSave: { onCard(.save, $0) }, onEdit: { onCard(.edit, $0) },
                         onRetry: { onCard(.retry, $0) }, onDiscard: { onCard(.discard, $0) },
                         onRetryPhoto: { onCard(.retryPhoto, $0) })
        highlight
        heroCard
        capture
        windowCards
            .navigationDestination(item: $detailMeal) { m in
                MealDetailPage(store: store, initial: m, label: label(of: m), onSaved: { onRetry() },
                               onDelete: onDelete, onClose: { detailMeal = nil })
                    .vkPage()
            }
            #if DEBUG
            // Review hook (`-etelSheet meal`): opens the day's last meal, the same way its row does.
            .task(id: store.day?.meals.last?.id) {
                guard UserDefaults.standard.string(forKey: "etelSheet") == "meal", let m = store.day?.meals.last else { return }
                try? await Task.sleep(for: .milliseconds(1200))
                detailMeal = m
            }
            #endif
        if let day = store.day, !etelDrinks(day).isEmpty {
            card("ITALOK", trailing: "\(huInt(etelDrinkKcal(day))) kcal") { drinks(etelDrinks(day)) }.etelTone(.drink)
        }
        card("VÍZ", state: dayState("A vízbevitelt most nem látom.")) { water }.etelTone(.drink)
        card("KIEGÉSZÍTŐK", state: supplementState) { supplements }
        NKAskRow(hue: hue, text: "Kérdezd meg Boopot az étkezésedről") { onAsk() }
    }

    // MARK: - A glass card: the small-caps head on the card, the block's own loading and failed states inside

    private func card<C: View>(_ label: String, trailing: String? = nil, state: NKBlockState = .ready,
                               @ViewBuilder _ content: () -> C) -> some View {
        NKSectionCard(label, hue: hue, trailing: trailing.map(NKCardTrailing.text) ?? .none, state: state, content: content)
    }

    private func label(of m: BoopCore.Meal) -> String {
        guard let day = store.day else { return etelSlotLabel(m.slot) }
        return etelMealLabel(m, plan: store.plan, day: day)
    }

    // MARK: - The hero: the kcal ring and the macro bars; page 2 the day's curve

    @ViewBuilder private var heroCard: some View {
        if let day = store.day {
            NKPagedHero(pages: [AnyView(heroRingPage(day)), AnyView(heroCurvePage(day))],
                        height: min(heroHeight, 420))
                .etelTone(.hero)
        } else {
            card("MA EDDIG", state: dayState("A mai számaidat most nem látom.")) { EmptyView() }.etelTone(.hero)
        }
    }

    private func heroRingPage(_ day: FoodDay) -> some View {
        let centre = etelRingCentre(day: day, plan: store.plan)
        let eaten = day.consumed.kcal, target = day.targets.kcal
        let big = typeSize.isAccessibilitySize
        let top = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16)) : AnyLayout(HStackLayout(spacing: 20))
        let bars = big ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return VStack(spacing: 18) {
            top {
                ZStack {
                    Circle().stroke(.black.opacity(0.22), lineWidth: 14)
                    Circle().trim(from: 0, to: etelRingFraction(day: day))
                        .stroke(AngularGradient(colors: [Color(hex: 0x57C785), Color(hex: 0x8CE6A6), Color(hex: 0xC6F5B8)], center: .center),
                                style: StrokeStyle(lineWidth: 14, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 2) {
                        // At the largest text sizes the ring grows and its two short lines may wrap, never "ma nincs k…" (mezo-r36n9.218).
                        Text(centre.top).nkFont(13).foregroundStyle(.etelSoft)
                            .lineLimit(big ? 2 : 1).minimumScaleFactor(big ? 0.5 : 0.6).multilineTextAlignment(.center)
                        // The ring is 166 pt (208 at accessibility sizes): at the largest text sizes the number shrinks to fit, never "1…".
                        Text(centre.number).font(.nkNumber(44)).foregroundStyle(VK.fg).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.2)
                        Text(centre.bottom).nkFont(12).foregroundStyle(.etelSoft)
                            .lineLimit(big ? 2 : 1).minimumScaleFactor(big ? 0.5 : 0.6).multilineTextAlignment(.center)
                    }
                    .padding(big ? 34 : 20)
                }
                .frame(width: big ? 208 : 166, height: big ? 208 : 166)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(guidance ? "Ma nincs keret. \(centre.number) kilokalória megvan."
                                             : "\(centre.top) \(centre.number) \(centre.bottom). \(huInt(Int(eaten.rounded()))) a \(huInt(Int(target.rounded())))-ból.")
                VStack(alignment: .leading, spacing: 14) {
                    heroStat(huInt(Int(eaten.rounded())), "megetted", sub: guidance ? nil : "a kereted \(huInt(Int(target.rounded())))")
                    heroStat("\(Int(day.consumed.p.rounded())) g", "fehérje", sub: guidance ? nil : "a célod \(Int(day.targets.p.rounded())) g", lit: true)
                }
                if !big { Spacer(minLength: 0) }
            }
            bars {
                heroMacro("Fehérje", day.consumed.p, day.targets.p, EtelPalette.dayMacro(.protein))
                heroMacro("Szénhidrát", day.consumed.c, day.targets.c, EtelPalette.dayMacro(.carbs))
                heroMacro("Zsír", day.consumed.f, day.targets.f, EtelPalette.dayMacro(.fat))
            }
        }
        .padding(.horizontal, 18)
    }

    private func heroStat(_ value: String, _ label: String, sub: String?, lit: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(.custom(Lagy.outfitFamily, size: 24, relativeTo: .title2).weight(.medium))
                .foregroundStyle(lit ? Color(hex: 0xFFC9B6) : VK.fg).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(label).nkFont(12.5, .medium).foregroundStyle(.etelSoft)
            if let sub { Text(sub).nkFont(11.5).foregroundStyle(.etelSoft).fixedSize(horizontal: false, vertical: true) }
        }
        .accessibilityElement(children: .combine)
    }

    /// One macro: the bar and "még N g" — a negative N when over, in the same colour; eaten only on a kímélő day.
    /// Under each bar: eaten of target ("120/176 g", owner 2026-11-27 — no longer "még N g"); a kímélő day shows the eaten grams only.
    private func heroMacro(_ name: String, _ eaten: Double, _ target: Double, _ color: Color) -> some View {
        let line = guidance ? "\(huInt(Int(eaten.rounded()))) g" : "\(huInt(Int(eaten.rounded())))/\(huInt(Int(target.rounded()))) g"
        return VStack(alignment: .leading, spacing: 6) {
            Text(name).nkFont(12, .medium).foregroundStyle(.etelSoft).lineLimit(1).minimumScaleFactor(0.8)
            Capsule().fill(VK.scrim(0.24)).frame(height: 9)
                .overlay(alignment: .leading) {
                    if !guidance {
                        GeometryReader { g in
                            Capsule().fill(color).frame(width: max(4, g.size.width * (target > 0 ? min(1, max(0, eaten / target)) : 0)))
                        }
                    }
                }
            Text(line).nkFont(11.5).foregroundStyle(.etelSoft).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(guidance ? "\(name): \(Int(eaten.rounded())) gramm"
                                     : "\(name): \(Int(eaten.rounded())) gramm a \(Int(target.rounded())) grammból")
    }

    @ViewBuilder private func heroCurvePage(_ day: FoodDay) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NKMono("A NAP MENETE")
            if let curve = etelDayCurve(day: day, plan: store.plan, now: store.clock) {
                // The drawing and its keys are visual; VoiceOver reads the note under them, which says the same in words.
                NKCurve(values: curve.values, labels: curve.labels, hue: hue, target: curve.target, nowIndex: curve.nowIndex, planAfterNow: true)
                    .accessibilityHidden(true)
                // At the largest text sizes the three keys stack: side by side they broke mid-word ("meg-ette-d").
                let keys = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 14))
                keys {
                    legend("megetted", dashed: false)
                    legend("a mai terv", dashed: true)
                    legend("a kereted", dashed: true, white: true)
                }
                .accessibilityHidden(true)
                Text(curve.note).nkFont(12.5).foregroundStyle(.etelSoft).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("A nap menete az első étkezés után rajzolódik ki.").nkFont(13).foregroundStyle(.etelSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
    }

    // MARK: - One glass card per plan window

    @ViewBuilder private var windowCards: some View {
        if let plan = store.plan, let day = store.day {
            let items = etelWindowItems(plan: plan, day: day)
            if let line = etelWindowsEmptyLine(items) {
                card("A MAI ÉTKEZÉSEK") { Text(line).nkFont(14).foregroundStyle(.etelSoft).fixedSize(horizontal: false, vertical: true) }
            } else {
                VStack(spacing: 22) { ForEach(items) { item in windowCard(item, window: etelWindow(of: item, plan: plan)) } }
            }
        } else {
            card("A MAI ÉTKEZÉSEK", state: planState) { EmptyView() }
        }
    }

    private func windowCard(_ item: EtelWindowItem, window w: PlanWindow?) -> some View {
        let name: String = {
            switch item {
            case .logged(let l, _): l
            case .open(let w), .skipped(let w), .quiet(let w): w.label
            }
        }()
        let now = w?.state == .now
        let tone: EtelTone = {
            if let w { return .window(w) }
            if case .logged(_, let meals) = item, let m = meals.first { return .meal(m) }
            return .base
        }()
        let big = typeSize.isAccessibilitySize
        let total = etelWindowTotal(item, window: w)
        return VStack(alignment: .leading, spacing: 4) {
            // „520 / 600 kcal" stays on one line (the owner, 2026-11-29). Short of room, MOST goes over the name, then the
            // numbers go under it; only where even a whole line is too short do the number and its budget part.
            ViewThatFits(in: .horizontal) {
                if !big {
                    headLine(name, w, total, tone, most: now ? .beside : .none)
                    if now { headLine(name, w, total, tone, most: .above) }
                }
                headStack(name, w, total, tone, now: now)
            }
            .padding(.bottom, 4)
            switch item {
            case .logged(let l, let meals):
                ForEach(Array(meals.enumerated()), id: \.element.id) { k, m in
                    // The first line parts the window's total from its meals; the rest part the meals.
                    Rectangle().fill(VK.fg.opacity(0.16)).frame(height: 0.5).padding(.leading, k > 0 && !big ? 72 : 0)
                    mealRow(m, l, tone, kcalByTime: maRowShowsKcal(mealsInCard: meals.count))
                }
            case .open(let w): openBody(w, tone)
            case .skipped(let w): skippedRow(w, tone)
            case .quiet:
                Text("Kész, a részletei nincsenek itt.").nkFont(13).foregroundStyle(.etelSoft)
            }
        }
        .padding([.horizontal, .top], 16)
        // A tidy row brings its own 12 pt below, so the card's foot matches its sides.
        .padding(.bottom, isLogged(item) ? 4 : 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nkGlass(24)
        .overlay {
            if now { RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(tone.bright, lineWidth: 2).allowsHitTesting(false) }
        }
        .etelTone(tone, quiet: !now && !isLogged(item), lit: now)
    }

    private enum Most { case none, beside, above }

    private func headLine(_ name: String, _ w: PlanWindow?, _ total: (value: String, unit: String)?, _ tone: EtelTone, most: Most) -> some View {
        HStack(alignment: .center, spacing: 10) {
            headName(name, w, tone, most: most).fixedSize()
            Spacer(minLength: 6)
            if let total { totalLine(total) }
            plus(name, w)
        }
    }

    private func headStack(_ name: String, _ w: PlanWindow?, _ total: (value: String, unit: String)?, _ tone: EtelTone, now: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                headName(name, w, tone, most: now ? .beside : .none).fixedSize()
                headName(name, w, tone, most: now ? .above : .none)
            }
            HStack(alignment: .center, spacing: 10) {
                if let total {
                    ViewThatFits(in: .horizontal) {
                        totalLine(total)
                        VStack(alignment: .leading, spacing: 1) { totalValue(total); totalUnit(total) }
                            .accessibilityElement(children: .combine)
                    }
                }
                Spacer(minLength: 6)
                plus(name, w)
            }
        }
    }

    private func headName(_ name: String, _ w: PlanWindow?, _ tone: EtelTone, most: Most) -> some View {
        let badge = Text("MOST").nkFont(10, .semibold, design: .monospaced).foregroundStyle(VK.onHue).fixedSize()
            .padding(.horizontal, 7).padding(.vertical, 3).background(Capsule().fill(tone.bright))
        return VStack(alignment: .leading, spacing: 2) {
            if most == .above { badge.padding(.bottom, 2) }
            HStack(spacing: 7) {
                Text(name).nkFont(20, design: .serif).foregroundStyle(VK.fg).fixedSize(horizontal: false, vertical: true)
                if most == .beside { badge }
            }
            if let w { Text("\(w.from)–\(w.to)").nkFont(12).foregroundStyle(.etelSoft).fixedSize() }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func totalLine(_ t: (value: String, unit: String)) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) { totalValue(t); totalUnit(t) }
            .accessibilityElement(children: .combine)
    }
    private func totalValue(_ t: (value: String, unit: String)) -> some View {
        Text(t.value).font(.custom(Lagy.outfitFamily, size: 20, relativeTo: .title3).weight(.medium))
            .foregroundStyle(VK.fg).monospacedDigit().fixedSize()
    }
    private func totalUnit(_ t: (value: String, unit: String)) -> some View {
        Text(t.unit).nkFont(12).foregroundStyle(.etelSoft).fixedSize()
    }

    private func plus(_ name: String, _ w: PlanWindow?) -> some View {
        Button { onCompose(MealStart(entrance: .pick, at: w.flatMap { etelWindowCaptureTime($0, now: store.clock) })) } label: {
            Image(systemName: "plus").nkFont(15, .semibold).foregroundStyle(VK.fg)
                .frame(width: 44, height: 44).background(Circle().fill(VK.fg.opacity(0.18)).padding(4))
        }
        .buttonStyle(PCPlain()).accessibilityLabel("Étkezés rögzítése: \(name)")
    }

    private func isLogged(_ item: EtelWindowItem) -> Bool { if case .logged = item { true } else { false } }

    /// Side by side; under each other at the accessibility sizes, where a row would break its words or cut its numbers.
    private func rowOrStack(_ spacing: CGFloat, alignment: VerticalAlignment = .center) -> AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                     : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
    }

    private func timeText(_ date: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.locale = Locale(identifier: "hu_HU")
        return f.string(from: date)
    }

    /// A logged meal inside its window's card: a tap opens its own page; swipe left or long-press to correct or delete.
    private func mealRow(_ m: BoopCore.Meal, _ label: String, _ tone: EtelTone, kcalByTime: Bool) -> some View {
        let title = mealTitle(m, slotLabel: label)
        // Where the name's longest word would break, the name goes under the picture and takes the full width.
        return ViewThatFits(in: .horizontal) {
            if !typeSize.isAccessibilitySize { tidyRow(m, title, tone, kcalByTime) }
            stackedRow(m, title, tone, kcalByTime)
        }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(timeText(m.loggedAt)), \(huInt(Int(m.macros.kcal.rounded()))) kilokalória\(mealPoints(m).map { ", \($0) pont" } ?? "")")
        .accessibilityHint("Megnyitja az étkezés oldalát")
        .modifier(MealRowActions(online: online, title: title,
                                 onOpen: { detailMeal = m },
                                 onEdit: { onCompose(MealStart(entrance: .edit, editing: m)) },
                                 onDelete: { onDelete(m, title) }))
    }

    /// Name, time and macros on the left, only the points (large) on the right. Everything hangs from the top, the
    /// points end where the window's total ends, and the arrow stands under the „+" (a 44 pt column, 10 pt gap).
    private func tidyRow(_ m: BoopCore.Meal, _ title: String, _ tone: EtelTone, _ kcalByTime: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            EtelDish(image: store.picture(of: m), art: etelFoodArt(title, slot: m.slot), tone: tone, size: 60)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .top, spacing: 10) {
                    rowName(m, title, probe: true, kcalByTime)
                    rowNumbers(m)
                    Image(systemName: "chevron.right").nkFont(12, .semibold).foregroundStyle(VK.fg.opacity(0.7)).frame(width: 44)
                }
                EtelMacroLine(p: m.macros.p, c: m.macros.c, f: m.macros.f).padding(.top, 3)
            }
        }
    }

    /// The same parts in the same places, with the name and the macros on full-width lines under the picture.
    private func stackedRow(_ m: BoopCore.Meal, _ title: String, _ tone: EtelTone, _ kcalByTime: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                EtelDish(image: store.picture(of: m), art: etelFoodArt(title, slot: m.slot), tone: tone, size: 60)
                Spacer(minLength: 0)
                rowNumbers(m)
                Image(systemName: "chevron.right").nkFont(12, .semibold).foregroundStyle(VK.fg.opacity(0.7)).frame(width: 44)
            }
            rowName(m, title, probe: false, kcalByTime)
            EtelMacroLine(p: m.macros.p, c: m.macros.c, f: m.macros.f)
        }
    }

    /// `probe`: a hidden line makes the column's ideal width its longest word, so `ViewThatFits` sees when a word would break.
    private func rowName(_ m: BoopCore.Meal, _ title: String, probe: Bool, _ kcalByTime: Bool) -> some View {
        let words: [Substring] = title.split { $0 == " " || $0 == "-" }
        let longest = String(words.max { $0.count < $1.count } ?? "")
        return VStack(alignment: .leading, spacing: 3) {
            Text(title).nkFont(15.5, .medium).foregroundStyle(VK.fg).multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
            Text(timeText(m.loggedAt) + (kcalByTime ? " · \(huInt(Int(m.macros.kcal.rounded())))\u{00A0}kcal" : ""))
                .nkFont(12).foregroundStyle(.etelSoft).monospacedDigit().fixedSize()
            // Zero high: it only has a width.
            if probe { Text(longest + "-").nkFont(15.5, .medium).fixedSize().frame(height: 0).padding(.top, -3).hidden() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func rowNumbers(_ m: BoopCore.Meal) -> some View {
        if let points = mealPoints(m) { EtelPoints(points: points) }
    }

    /// The open window's body inside its card: Boop's suggestion; on the window open now Megeszem · Kihagyom · photo,
    /// on a later one Kihagyom (its „+" is the Megeszem).
    private func openBody(_ w: PlanWindow, _ tone: EtelTone) -> some View {
        let now = w.state == .now
        return VStack(alignment: .leading, spacing: 10) {
            if let s = w.suggestion {
              rowOrStack(12, alignment: .top).callAsFunction {
                EtelDish(art: etelFoodArt(s.text, slot: w.slot), tone: tone, size: now ? 68 : 52, quiet: !now)
                VStack(alignment: .leading, spacing: 3) {
                    Text(s.text).nkFont(now ? 15 : 14, design: .serif).foregroundStyle(VK.fg.opacity(now ? 1 : 0.9))
                        .fixedSize(horizontal: false, vertical: true)
                    if now, !s.reason.isEmpty {
                        Text(s.reason).nkFont(12.5).foregroundStyle(.etelSoft).fixedSize(horizontal: false, vertical: true)
                    }
                }
              }
            }
            let buttons = typeSize.isAccessibilitySize ? AnyLayout(NKFlowRow(spacing: 8, rowSpacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            buttons {
                if w.suggestion == nil { EtelDish(art: etelFoodArt("", slot: w.slot), tone: tone, size: 52, quiet: !now) }
                if now {
                    Button { onCapture(.pick) } label: {
                        Text("Megeszem").nkFont(14, .semibold).fixedSize().foregroundStyle(NK.ground)
                            .padding(.horizontal, 16).frame(minHeight: 40).background(Capsule().fill(VK.fg.opacity(0.95)))
                    }
                    .buttonStyle(PCPlain())
                }
                if !guidance {
                    Button { onSheet(.skip(w)) } label: {
                        Text("Kihagyom").nkFont(14).fixedSize().foregroundStyle(.etelSoft)
                            .padding(.horizontal, 16).frame(minHeight: 40)
                            .background(Capsule().fill(VK.fg.opacity(0.1)).overlay(Capsule().stroke(VK.fg.opacity(0.18))))
                    }
                    .buttonStyle(PCPlain())
                    .accessibilityLabel("\(w.label) kihagyása")
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                if now {
                    Button { onCapture(.photo) } label: {
                        NKGlyph("camera-ink", VK.fg, size: 18).frame(width: 40, height: 40).background(Circle().fill(VK.fg.opacity(0.1)))
                    }
                    .buttonStyle(PCPlain()).accessibilityLabel("Fotó az étkezésről")
                }
            }
        }
    }

    /// One entry of the curve's legend: a short stroke the way the line is drawn, and what it is.
    private func legend(_ text: String, dashed: Bool, white: Bool = false) -> some View {
        HStack(spacing: 6) {
            Path { p in p.move(to: CGPoint(x: 0, y: 1)); p.addLine(to: CGPoint(x: 16, y: 1)) }
                .stroke(white ? VK.fg.opacity(0.55) : hue.glow, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: dashed ? [2, 4] : []))
                .frame(width: 16, height: 2)
            Text(text).nkFont(11.5).foregroundStyle(.etelSoft).lineLimit(1).minimumScaleFactor(0.7)
        }
        .accessibilityHidden(true)
    }

    // MARK: - The three ways to record a meal, one tap each (the barcode lives in the composer and on Kamra)

    private var capture: some View {
        HStack(spacing: 8) {
            captureTile("camera-ink", "Fotó", .photo, primary: true)
            captureTile("pen-sun", "Leírom", .text, tint: EtelTone.breakfast)
            captureTile("star-sun", "Szokásos", .usual, tint: EtelTone.afternoonSnack)
        }
    }

    private func captureTile(_ glyph: String, _ title: String, _ entrance: MealStart.Entrance, primary: Bool = false, tint: EtelTone = .base) -> some View {
        Button { onCapture(entrance) } label: {
            VStack(spacing: 7) {
                NKGlyph(glyph, primary ? Color(hex: 0x14694B) : tint.bright, size: 21)
                Text(title).nkFont(12.5, .semibold).foregroundStyle(primary ? NK.ground : VK.fg.opacity(0.9))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity).frame(height: 66)
            .background {
                let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
                if primary { shape.fill(VK.fg.opacity(0.95)) }
                else {
                    shape.fill(LinearGradient(colors: tint.paint().fill, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(shape.stroke(tint.bright.opacity(0.55)))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPlain())
        .accessibilityLabel("Étkezés rögzítése: \(title)")
    }

    // MARK: - Each block's own state

    private func dayState(_ line: String) -> NKBlockState {
        if store.day != nil { return .ready }
        if let problem = store.dayProblem { return .failed("\(line) \(etelProblemLine(problem))", { onRetry() }) }
        return .loading
    }

    private var planState: NKBlockState {
        if store.plan != nil, store.day != nil { return .ready }
        if let problem = store.planProblem ?? store.dayProblem {
            return .failed("A mai tervedet most nem látom. \(etelProblemLine(problem))", { onRetry() })
        }
        return .loading
    }

    private var supplementState: NKBlockState {
        if !store.groupsLoaded { return .loading }
        if let problem = store.groupsProblem, store.groups.isEmpty {
            return .failed("A kiegészítőidet most nem látom. \(etelProblemLine(problem))", { onRetry() })
        }
        return .ready
    }

    // MARK: - The highlight: only the kímélő day

    @ViewBuilder private var highlight: some View {
        if guidance {
            NKHighlight(hue: hue, label: "KÍMÉLŐ NAP", text: "Ma nincs kalóriakeret",
                        sub: "Azt egyél, ami jólesik, és amit a gyomrod elbír. A napot nem értékelem.",
                        actions: [NKHighlightAction("Kikapcsolom a kímélő módot", weight: .secondary) {
                            Task { onToast(await store.endKimelo().text) }
                        }])
        }
        // The "Következik: …" tip card is gone (owner, 2026-11-21, mezo-r36n9.135): the open-now meal row below already
        // says what comes next and offers its suggestion.
    }

    // MARK: - The day's drinks (`mezo-r36n9.160`): no window, no ring

    private func drinks(_ list: [BoopCore.Meal]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(list.enumerated()), id: \.element.id) { k, m in
                if k > 0 { Rectangle().fill(VK.fg.opacity(0.16)).frame(height: 0.5).padding(.leading, 52) }
                rowOrStack(12).callAsFunction {
                    EtelDish(art: etelFoodArt(mealTitle(m, slotLabel: "Ital"), slot: "drink"), tone: .drink, size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(mealTitle(m, slotLabel: "Ital")).nkFont(15, .medium).foregroundStyle(VK.fg).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        Text("\(timeText(m.loggedAt)) · \(huInt(Int(m.macros.kcal.rounded()))) kcal · \(Int(m.macros.p.rounded()))\u{00A0}g\u{00A0}fehérje")
                            .nkFont(12.5).foregroundStyle(.etelSoft)
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                    HStack(spacing: 12) {
                    Text("ital").nkFont(11, .medium, design: .monospaced).tracking(1).foregroundStyle(.etelSoft)
                        .padding(.horizontal, 8).padding(.vertical, 4).background(Capsule().fill(VK.scrim(0.22)))
                    Image(systemName: "chevron.right").nkFont(12, .semibold).foregroundStyle(VK.fg.opacity(0.7))
                    }
                }
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja az ital oldalát")
                .modifier(MealRowActions(online: online, title: mealTitle(m, slotLabel: "Ital"),
                                         onOpen: { detailMeal = m },
                                         onEdit: { onCompose(MealStart(entrance: .edit, editing: m)) },
                                         onDelete: { onDelete(m, mealTitle(m, slotLabel: "Ital")) }))
            }
        }
    }

    /// A skipped window with the way back: Visszavonom plans it again and the budget returns.
    private func skippedRow(_ w: PlanWindow, _ tone: EtelTone) -> some View {
        let big = typeSize.isAccessibilitySize
        return rowOrStack(12).callAsFunction {
            EtelDish(art: etelFoodArt("", slot: w.slot), tone: tone, size: 52).opacity(0.7)
            VStack(alignment: .leading, spacing: 3) {
                Text(w.label).nkFont(15.5, .medium).foregroundStyle(.etelSoft).lineLimit(big ? nil : 1)
                Text("\(w.from)–\(w.to) · kihagyva").nkFont(12).foregroundStyle(.etelSoft).lineLimit(big ? nil : 1)
            }
            if !big { Spacer(minLength: 6) }
            Button { Task { onToast(await store.unskip(w)) } } label: {
                Text("Visszavonom").nkFont(13, .semibold).fixedSize().foregroundStyle(VK.fg.opacity(0.9))
                    .padding(.horizontal, 12).frame(minHeight: 34).background(Capsule().fill(VK.fg.opacity(0.12)))
            }
            .buttonStyle(PCPlain()).accessibilityLabel("\(w.label) kihagyásának visszavonása")
        }
        .padding(.vertical, 12)
    }

    // MARK: - Water

    @ViewBuilder private var water: some View {
        if let day = store.day {
            let ml = Int(day.consumed.water.rounded()), target = Int(day.targets.water.rounded())
            VStack(alignment: .leading, spacing: 12) {
                rowOrStack(6, alignment: .firstTextBaseline).callAsFunction {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(huInt(ml)).font(.nkNumber(34)).foregroundStyle(VK.fg)
                        Text("/ \(huInt(target)) ml").nkFont(13, design: .monospaced).foregroundStyle(.etelSoft).lineLimit(1).minimumScaleFactor(0.5)
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                    HStack(spacing: 6) { ForEach([250, 500], id: \.self) { amount in
                        Button { Task { onToast(await store.addWater(amount)) } } label: {
                            Text("+\(amount)").nkFont(14, .semibold).fixedSize().foregroundStyle(VK.fg)
                                .padding(.horizontal, 14).frame(minHeight: 38)
                                .background(Capsule().fill(VK.fg.opacity(0.1)).overlay(Capsule().stroke(VK.fg.opacity(0.18))))
                        }
                        .buttonStyle(PCPlain()).accessibilityLabel("\(amount) milliliter víz hozzáadása")
                    } }
                }
                Capsule().fill(VK.scrim(0.24)).frame(height: 10)
                    .overlay(alignment: .leading) {
                        GeometryReader { g in
                            Capsule().fill(LinearGradient(colors: [Color(hex: 0x7FDCC0), Color(hex: 0xBDF2E2)], startPoint: .leading, endPoint: .trailing))
                                .frame(width: g.size.width * (target > 0 ? min(1, max(0, Double(ml) / Double(target))) : 0))
                                .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.8), value: ml)
                        }
                    }
            }
        }
    }

    // MARK: - Supplements

    @ViewBuilder private var supplements: some View {
        if store.groups.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Még nincs kiegészítő a listádon. Vegyél fel, amit szedsz.")
                    .nkFont(14).foregroundStyle(.etelSoft).fixedSize(horizontal: false, vertical: true)
                editListLink
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(store.groups.enumerated()), id: \.element.id) { k, g in
                    let done = store.isTaken(g)
                    if k > 0 { Rectangle().fill(VK.fg.opacity(0.16)).frame(height: 0.5).padding(.leading, 52) }
                    rowOrStack(12).callAsFunction {
                        ZStack {
                            Circle().fill(done ? EtelTone.lunch.bright : EtelPalette.honey.opacity(0.22))
                            NKGlyph(done ? "check-sage" : "spark-cream", done ? VK.onHue : EtelPalette.honey, size: 17)
                        }
                        .frame(width: 40, height: 40).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(g.label) · \(g.count)").nkFont(14.5, .medium).foregroundStyle(VK.fg)
                            Text(g.summary).nkFont(12).foregroundStyle(.etelSoft).lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        }
                        if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                        Button { Task { onToast(await store.toggle(g)) } } label: {
                            Text(done ? "Bevéve" : "Bevettem").nkFont(13.5, .semibold).fixedSize()
                                .foregroundStyle(done ? AnyShapeStyle(.etelSoft) : AnyShapeStyle(NK.ground))
                                .padding(.horizontal, 14).frame(minHeight: 34)
                                .background(Capsule().fill(done ? VK.fg.opacity(0.12) : VK.fg.opacity(0.95)))
                        }
                        .buttonStyle(PCPlain()).disabled(store.isBusy(g))
                        .accessibilityHint(done ? "Visszavonja a bevételt" : "")
                    }
                    .padding(.vertical, 11)
                    .accessibilityElement(children: .contain)
                }
                editListLink.padding(.top, 10)
            }
        }
    }

    private var editListLink: some View {
        Button { onSheet(.supplements) } label: {
            HStack(spacing: 6) {
                Text("A lista szerkesztése").nkFont(13.5, .medium).foregroundStyle(Color(hex: 0xC6F5B8))
                Image(systemName: "chevron.right").nkFont(11, .semibold).foregroundStyle(Color(hex: 0xC6F5B8))
            }
            .frame(minHeight: 38).contentShape(Rectangle())
        }
        .buttonStyle(PCPlain())
    }
}

/// The kcal stands in the window card's head. Only where the card holds several meals does each row also show its own,
/// small beside its time (the owner's pick, 2026-11-30).
func maRowShowsKcal(mealsInCard: Int) -> Bool { mealsInCard > 1 }

/// What the owner can do with a capture that is waiting.
enum PendingCardAction { case save, edit, retry, discard, retryPhoto }

/// A logged row's other routes besides the tap (spec §5.1, HIG: a swipe is never the only route): swipe left to
/// reveal Törlés (a long swipe deletes at once), long-press for Megnyitás · Javítás · Törlés, and the same three as
/// VoiceOver actions. Offline the correcting routes stay visible but disabled — they need the net.
private struct MealRowActions: ViewModifier {
    let online: Bool
    let title: String
    let onOpen: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var offset: CGFloat = 0
    @State private var revealed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let reveal: CGFloat = 88, commit: CGFloat = 200

    func body(content: Content) -> some View {
        ZStack(alignment: .trailing) {
            if offset < 0 {
                Button(role: .destructive) { close(); onDelete() } label: {
                    VStack(spacing: 3) {
                        Image(systemName: "trash").nkFont(16, .semibold)
                        Text("Törlés").nkFont(11.5, .semibold)
                    }
                    .foregroundStyle(VK.fg)
                    .frame(width: max(0, -offset)).frame(maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(red: 0.78, green: 0.33, blue: 0.30)))
                }
                .buttonStyle(PCPlain())
                .accessibilityHidden(true)
            }
            // A tap opens the page — a tap gesture, not a Button: a Button would still fire when the finger lifts after
            // a swipe inside the row. While Törlés shows, a tap closes it instead.
            content
                .offset(x: offset)
                .pcTap { if revealed { close() } else { onOpen() } }
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { onOpen() }
        }
        .clipped()
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onChanged { v in
                    guard online, abs(v.translation.width) > abs(v.translation.height) * 1.6 else { return }
                    offset = min(0, v.translation.width + (revealed ? -reveal : 0))
                }
                .onEnded { v in
                    guard online else { return }
                    let x = v.translation.width + (revealed ? -reveal : 0)
                    if x < -commit { PCHaptics.play(.primary); close(); onDelete() }
                    else if x < -reveal / 2 { if !revealed { PCHaptics.play(.choice) }; animate { offset = -reveal; revealed = true } }
                    else { close() }
                }
        )
        .contextMenu {
            PCSystemButton(action: onOpen) { Label("Megnyitás", systemImage: "doc.text") }
            PCSystemButton(action: onEdit) { Label("Javítás", systemImage: "pencil") }.disabled(!online)
            PCSystemButton(role: .destructive, action: onDelete) { Label("Törlés", systemImage: "trash") }.disabled(!online)
        }
        .accessibilityAction(named: "Javítás") { if online { onEdit() } else { offlineNote() } }
        .accessibilityAction(named: "Törlés") { if online { onDelete() } else { offlineNote() } }
    }

    /// Offline the actions stay listed (like the dimmed buttons) but say why they do nothing, instead of silence.
    private func offlineNote() {
        UIAccessibility.post(notification: .announcement, argument: "Ehhez internet kell. Ha visszajön, itt javíthatod vagy törölheted.")
    }

    private func close() { animate { offset = 0; revealed = false } }
    private func animate(_ change: () -> Void) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.86), change)
    }
}

/// A logged meal is a navigation value (its page is pushed, mezo-r36n9.358); equal meals share an id, so hashing the id is consistent.
extension BoopCore.Meal: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
