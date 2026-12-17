import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the Edzés page's shelves: the block, the free cards, „A heted", the week plan, the muscles.

// MARK: - The block (mezociklus, or the card that builds one)

struct PEdzesBlock: View {
    let mezo: EdzesFulMezo?
    /// Today's hero already carries the one teal action: the build card then asks quietly.
    let hasPrimary: Bool
    let onOpen: () -> Void
    let onBuild: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Mezociklus")
            if let mezo { tile(mezo) } else { build }
        }
    }

    private func tile(_ m: EdzesFulMezo) -> some View {
        Button(action: onOpen) {
            PCTile {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 8) {
                        Text(m.title).font(PCFont.display(22, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                            .padding(.top, 6).accessibilityHidden(true)
                    }
                    PEdzesWeekBars(mezo: m)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mezociklus: \(m.title), \(m.week). hét a \(m.weeks)-ből. \([m.phases[safe: m.week - 1], m.split, m.dateText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))")
        .accessibilityHint("Megnyitja a mezociklus részleteit")
        .accessibilityAddTraits(.isButton)
    }

    /// No running mezociklus: the card that opens the one place to build a new one or start one he has.
    private var build: some View {
        let rutin = RutinFeature.enabled
        return PCTile {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    PCGlyphSeat("calendar.badge.plus", hue: PEdzes.gym, size: 46)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rutin ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása")
                            .font(PCFont.display(22, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if hasPrimary {
                    PCRoundButton("plus", label: rutin ? "Rutin építése" : "Építés vagy indítás", action: onBuild)
                } else {
                    PCPrimaryButton(rutin ? "Rutin építése" : "Építés vagy indítás", symbol: "plus", action: onBuild)
                }
            }
        }
    }
}

/// One bar per week of the block: the current one lit warm with its phase, the deload week dashed, past weeks tinted,
/// future weeks pressed in.
private struct PEdzesWeekBars: View {
    let mezo: EdzesFulMezo

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(mezo.loads.enumerated()), id: \.offset) { i, load in
                let n = i + 1
                VStack(spacing: 6) {
                    GeometryReader { g in
                        VStack {
                            Spacer(minLength: 0)
                            bar(n: n, isDeload: mezo.phases[safe: i] == "Pihenőhét")
                                .frame(height: max(10, g.size.height * load))
                        }
                    }
                    Text("\(n)")
                        .font(.system(.caption2, design: .rounded).weight(n == mezo.week ? .bold : .medium))
                        .foregroundStyle(n == mezo.week ? PC.warmDeep : PC.ink3)
                        .lineLimit(1).fixedSize()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 92)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func bar(n: Int, isDeload: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        if n == mezo.week {
            shape.fill(LinearGradient(colors: [PC.warm, PC.load], startPoint: .top, endPoint: .bottom))
                .overlay(shape.strokeBorder(LinearGradient(colors: [PC.rim, PC.rim.opacity(0)], startPoint: .top, endPoint: .center), lineWidth: 1))
                .shadow(color: PC.load.opacity(0.4), radius: 8, y: 4)
        } else if isDeload {
            shape.strokeBorder(PC.ink3.opacity(0.6), style: StrokeStyle(lineWidth: 1.4, dash: [3, 3]))
        } else if n < mezo.week {
            shape.fill(PC.load.opacity(0.38))
        } else {
            shape.fill(PCSkin.edzes.well.shadow(.inner(color: PC.shade(0.2), radius: 2.5, x: 1.5, y: 1.5)))
        }
    }
}

// MARK: - Free cards (Egyedi edzés, Egyedi sport)

/// Two equal doors, an object and a word each; the plus says they add something outside the plan.
struct PEdzesFree: View {
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: PC.gap)) : AnyLayout(HStackLayout(spacing: PC.gap))
        layout {
            door("Egyedi edzés", "pc-obj-edzes", "dumbbell.fill", PEdzes.gym, hint: "Egy saját edzésed, a blokkon kívül.", actions.customWorkout)
            door("Egyedi sport", "pc-obj-futas", "figure.run", PEdzes.sport, hint: "Futás, röplabda, bármi, amit mozogtál.", actions.customSport)
        }
    }

    private func door(_ title: String, _ object: String, _ fallback: String, _ hue: PCHue, hint: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PCTile(padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        PCObject(object, fallback: fallback, hue: hue, size: 68, plinth: false)
                        Spacer(minLength: 0)
                        Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(PC.actionText)
                            .frame(width: 32, height: 32).background(Circle().fill(PC.actionSoft))
                    }
                    Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - A heted: the two load dials and the week's sport

struct PEdzesHeted: View {
    let loads: [EdzesFulLoad]
    let sport: EdzesFulSport
    let actions: EdzesFulActions

    private enum Slide: Identifiable {
        case load(EdzesFulLoad), sport
        var id: String { if case .load(let l) = self { return l.id }; return "sport" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("A heted")
            PCCarousel(items: loads.map(Slide.load) + [.sport], pageWidthFraction: 0.86) { s in
                switch s {
                case .load(let l): loadSlide(l)
                case .sport: sportSlide
                }
            }
        }
    }

    private func status(_ l: EdzesFulLoad) -> (text: String, hue: PCHue) {
        switch l.status {
        case .calibrating: ("Tanulom", .neutral)
        case .low: ("Alacsony", .neutral)
        case .optimal: ("Optimális", .recovery)
        case .high: ("Magas", PEdzes.cardio)
        }
    }

    private func loadSlide(_ l: EdzesFulLoad) -> some View {
        let st = status(l)
        let cardio = l.title.lowercased().contains("kard")
        let calibrating = l.status == .calibrating
        return PCTile(tint: cardio ? .protein : PEdzes.gym) {
            VStack(spacing: 14) {
                HStack {
                    Text(l.title).font(PCFont.tile).foregroundStyle(PC.ink)
                    Spacer(minLength: 6)
                    if l.status != .optimal { PCStatusPill(st.text, hue: st.hue) }
                }
                PCDial(value: Double(l.value), max: Double(max(1, l.top)), hue: cardio ? PEdzes.cardio : PEdzes.gym,
                       band: calibrating ? nil : Double(l.low)...Double(l.high), size: 168, valueText: "\(l.value)",
                       accessibilityName: l.title)
            }
            .frame(maxWidth: .infinity, minHeight: 250, alignment: .top)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.accessibility)
    }

    private var sportSlide: some View {
        PCTile(tint: PEdzes.sport) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(sport.done)").font(PCFont.number(46, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                        if sport.planned > 0 { Text("/ \(sport.planned)").font(PCFont.number(20, .medium, relativeTo: .title3)).foregroundStyle(PC.ink2) }
                    }
                    Spacer(minLength: 6)
                    PCObject("pc-obj-ropi", fallback: "figure.volleyball", hue: PEdzes.sport, size: 62, plinth: false)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(sport.planned > 0 ? "Sport a héten: \(sport.done) a \(sport.planned) tervezett sport alkalomból" : "\(sport.done) sport alkalom")
                if sport.rows.isEmpty {
                    Text("Ezen a héten nincs tervezett sport.").font(PCFont.body).foregroundStyle(PC.ink2)
                } else {
                    PCWell(padding: 12) {
                        VStack(spacing: 10) {
                            ForEach(sport.rows.prefix(3)) { r in
                                HStack(spacing: 10) {
                                    Image(systemName: r.done ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(r.done ? PC.better : PC.ink3).accessibilityHidden(true)
                                    Text(r.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1)
                                    Spacer(minLength: 6)
                                    Text(r.when).font(PCFont.footnote).foregroundStyle(PC.ink2).lineLimit(1)
                                }
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("\(r.name), \(r.when)\(r.detail.map { ", \($0)" } ?? ""), \(r.done ? "megvolt" : "még nem")")
                            }
                        }
                    }
                }
                Spacer(minLength: 4)
                HStack(spacing: 10) {
                    PCRoundButton("arrow.right", label: "Sport részletei", action: actions.openSport)
                    PCRoundButton("plus", label: "Sport rögzítése", action: actions.logSport)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 300, alignment: .topLeading)
        }
    }
}

// MARK: - The week plan (an expandable section: each day opens what the strip opens)

struct PEdzesWeekPlan: View {
    let days: [EdzesFulDay]
    @Binding var open: Bool
    let onPick: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                PCGroupHead("A heti terv")
                PCRoundButton(open ? "chevron.up" : "chevron.down", label: open ? "A heti terv összecsukása" : "A heti terv megnyitása", size: 40) {
                    withAnimation(reduceMotion ? PCMotion.fade : PCMotion.component) { open.toggle() }
                }
            }
            if open {
                PCTray {
                    ForEach(Array(days.enumerated()), id: \.element.id) { i, d in
                        if i > 0 { PCRule() }
                        Button { onPick(d.date) } label: { row(d) }
                            .buttonStyle(PCPress(tick: false))
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(d.accessibility)
                            .accessibilityAddTraits(d.isSelected ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            }
        }
    }

    private func name(_ d: EdzesFulDay) -> String {
        let n = EdzesFulBuild.weekdayIndex(d.date).map { EdzesFulBuild.dayNames[$0] } ?? d.letter
        return n.prefix(1).uppercased() + n.dropFirst() + " · \(d.number)."
    }

    private func row(_ d: EdzesFulDay) -> some View {
        let (symbol, color): (String, Color) = switch d.gym {
        case .done: ("checkmark.circle.fill", PC.better)
        case .planned: ("circle", PEdzes.gym.strong)
        case .missed: ("xmark.circle", PC.worse)
        case .rest: ("minus", PC.ink3)
        }
        return HStack(spacing: 12) {
            Text(name(d)).font(PCFont.bodyStrong).foregroundStyle(d.isSelected ? PC.actionText : PC.ink)
            Spacer(minLength: 8)
            // the sport lane: the same mark language in blue (the row's label says it in words)
            if d.sport != .rest {
                Image(systemName: d.sport == .done ? "figure.run.circle.fill" : "figure.run.circle").font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(d.sport == .missed ? PC.worse : PEdzes.sport.strong).accessibilityHidden(true)
            }
            Image(systemName: symbol).font(.system(size: 20, weight: .semibold)).foregroundStyle(color).accessibilityHidden(true)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

// MARK: - The muscles

/// This week's load per muscle group, gym and sport together. The body figure is illustration chosen from the
/// profile's sex field only; the accurate muscle map (`VKMuscleMark`) is drawn on a male body, so it is shown only for
/// "M" — for everyone else the same rows read as name, percentage and the two-colour bar.
struct PEdzesMuscles: View {
    let muscles: [EdzesFulMuscle]
    let sex: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var bodyArt: (name: String, symbol: String) {
        switch sex {
        case "F": ("pc-body-female", "figure.stand")
        case "M": ("pc-body-male", "figure.stand")
        default: ("pc-body-neutral", "figure.stand")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Izmok terhelése")
            HStack(spacing: 14) {
                if !typeSize.isAccessibilitySize { PCObject(bodyArt.name, fallback: bodyArt.symbol, hue: PEdzes.gym, size: 84) }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 14) {
                        dot("terem", "dumbbell.fill", PEdzes.gym)
                        dot("sport", "figure.run", PEdzes.sport)
                    }
                }
                Spacer(minLength: 0)
            }
            if muscles.isEmpty {
                PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
                    Text("Ezen a héten még nincs terhelés.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .topLeading),
                                             count: typeSize.isAccessibilitySize ? 1 : 2), alignment: .leading, spacing: 20) {
                        ForEach(muscles) { row($0) }
                    }
                }
            }
        }
    }

    /// The legend: the icon in its bar's colour; the word is spoken.
    private func dot(_ t: String, _ symbol: String, _ hue: PCHue) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(hue.strong).frame(width: 16, height: 8)
            Image(systemName: symbol).font(.footnote.weight(.semibold)).foregroundStyle(hue.text)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t)
    }

    private func row(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        let gymPart = Double(m.gymShare) / Double(total)
        return HStack(alignment: .center, spacing: 10) {
            if sex == "M" {
                VKMuscleMark(muscles: m.tokens, level: 1, first: PEdzes.gym.strong, second: PEdzes.sport.strong,
                             firstShare: gymPart, crop: true)
                    .frame(width: 44, height: 44)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(m.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(Int((min(m.level, 1) * 100).rounded())) %").font(PCFont.number(15, .semibold, relativeTo: .subheadline))
                        .foregroundStyle(PC.ink2)
                }
                .lineLimit(1).minimumScaleFactor(0.8)
                PEdzesSegments(used: m.level, gymPart: gymPart)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }
}

/// Ten pills: the used-up part lit — gym first, then sport — the rested part pressed in.
private struct PEdzesSegments: View {
    let used: Double
    let gymPart: Double
    private let count = 10

    var body: some View {
        let lit = Int((max(0, min(1, used)) * Double(count)).rounded())
        let gym = Int((Double(lit) * gymPart).rounded())
        HStack(spacing: 3) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i < gym ? PEdzes.gym.strong : i < lit ? PEdzes.sport.strong : PC.ink3.opacity(0.2))
                    .frame(height: 8)
            }
        }
        .frame(maxWidth: 140)
        .accessibilityHidden(true)
    }
}

// MARK: - The Nap empty / loading screens the Edzés tab shows until a brief exists

/// Before the morning brief exists the tab shows the Nap state page instead of Edzés (audit trap 4). Under Porcelán it
/// wears the same frame: one-row header (back where Nap had it, the account), the still ring, the words, the one action.
struct PEdzesWaiting<Extra: View>: View {
    let copy: NapCopy
    let progress: Double?
    let offline: Bool
    let onHome: (() -> Void)?
    let onAction: () -> Void
    let extra: Extra
    @Environment(\.openAccount) private var openAccount

    init(copy: NapCopy, progress: Double?, offline: Bool, onHome: (() -> Void)?, onAction: @escaping () -> Void,
         @ViewBuilder extra: () -> Extra) {
        self.copy = copy; self.progress = progress; self.offline = offline; self.onHome = onHome
        self.onAction = onAction; self.extra = extra()
    }

    var body: some View {
        PCPage(tab: .edzes, lean: .pale) {
            HStack(spacing: 8) {
                if let onHome { PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onHome) }
                PCWordmark()
                Spacer(minLength: 8)
                PCRoundButton("gearshape.fill", label: "Beállítások", size: 40, action: openAccount)
            }
            .frame(height: 48)
        } content: {
            VStack(spacing: 14) {
                PCDial(value: progress.map { $0 * 100 }, max: 100, hue: .neutral, size: 150,
                       valueText: copy.orb == "–" ? nil : copy.orb, unit: copy.orbCaption,
                       accessibilityName: copy.orbCaption ?? "Állapot")
                    .opacity(offline ? 0.6 : 1)
                    .accessibilityHidden(copy.orb == "–")
                Text(vkSentence(copy.caps)).pcLabel(PC.ink2)
                Text(copy.title).font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(copy.sentence).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let action = copy.action {
                    PCPrimaryButton(action, compact: true, action: onAction).padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(PC.tilePadding + 4)
            .background { PCRaised(floating: true) }
            extra
        }
    }
}
