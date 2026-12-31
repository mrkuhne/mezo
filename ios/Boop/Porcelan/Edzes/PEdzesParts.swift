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
        if let mezo { tile(mezo) } else { build }
    }

    private func tile(_ m: EdzesFulMezo) -> some View {
        Button(action: onOpen) {
            PCTile(padding: PCCalm.padding) {
                VStack(alignment: .leading, spacing: 18) {
                    PCCardHead(fallback: "calendar", hue: PEdzes.gym, name: m.title, status: "\(m.week). hét · \(m.weeks) hetes blokk")
                    PEdzesWeekBars(mezo: m)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mezociklus: \(m.title), \(m.week). hét · \(m.weeks) hetes blokk. \([m.phases[safe: m.week - 1], m.split, m.dateText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))")
        .accessibilityAddTraits(.isHeader)
        .accessibilityHint("Megnyitja a mezociklus részleteit")
        .accessibilityAddTraits(.isButton)
    }

    /// No running mezociklus: the card that opens the one place to build a new one or start one he has.
    private var build: some View {
        PCTile(padding: PCCalm.padding) {
            VStack(alignment: .leading, spacing: 18) {
                PCCardHead(fallback: "calendar.badge.plus", hue: PEdzes.gym, name: "Építsd fel a Rutinod",
                           status: "Most nincs futó blokkod", end: .none)
                // what the Rutin is for, on the card again (owner, 2026-12-31: „hiányoznak a feliratok a kártyákról")
                Text(PEdzesText.rutinAbout).font(PCCalm.says).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                if hasPrimary {
                    PCQuietButton(title: "Rutin építése", action: onBuild)
                } else {
                    PCPrimaryButton("Rutin építése", symbol: "plus", action: onBuild)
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

/// Two equal doors: an object, a name and one short line on what it is for (owner, 2026-12-31); the plus says they
/// add something outside the plan.
struct PEdzesFree: View {
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: PC.gap)) : AnyLayout(HStackLayout(spacing: PC.gap))
        layout {
            door("Egyedi edzés", "pc-obj-edzes", "dumbbell.fill", PEdzes.gym, about: PEdzesText.customWorkoutAbout, actions.customWorkout)
            door("Egyedi sport", "pc-obj-futas", "figure.run", PEdzes.sport, about: PEdzesText.customSportAbout, actions.customSport)
        }
    }

    /// The door's line. Side by side both keep room for two lines, so the pair stays one height whichever wraps; at the
    /// largest sizes the doors stand under each other and the line takes what it needs.
    @ViewBuilder private func aboutLine(_ text: String) -> some View {
        let line = Text(text).font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
        if typeSize.isAccessibilitySize {
            line.fixedSize(horizontal: false, vertical: true)
        } else {
            line.lineLimit(2, reservesSpace: true).minimumScaleFactor(0.8)
        }
    }

    private func door(_ title: String, _ object: String, _ fallback: String, _ hue: PCHue, about: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PCTile(padding: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        PCObject(object, fallback: fallback, hue: hue, size: 26, plinth: false)
                        Spacer(minLength: 0)
                        PCQuietChevron("plus")
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(PCCalm.says).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
                        aboutLine(about)
                    }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityHint(about)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - A heted: the two load dials on one card

/// Izom and Kardió side by side on one card (owner, 2026-12-17: no carousel, no sport card next to them; the day deck and
/// „Egyedi sport" carry the sport).
struct PEdzesHeted: View {
    let loads: [EdzesFulLoad]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if !loads.isEmpty {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 20)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
            PCTile(padding: PCCalm.padding) {
                VStack(alignment: .leading, spacing: 18) {
                    PCCardHead(fallback: "bolt.fill", hue: PEdzes.gym, name: "A heted terhelése", end: .none)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                    // two sentences: under the head at the card's full width, not beside the icon
                    Text(PEdzesText.loadAbout).font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    layout { ForEach(loads) { dial($0) } }
                    if loads.contains(where: { $0.status == .calibrating }) {
                        // once for both dials: what the weeks are counted for (mezo-r36n9.526)
                        Text("Három hét után a saját szokásos terhelésedhez mérlek.")
                            .font(PCCalm.says).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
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

    private func dial(_ l: EdzesFulLoad) -> some View {
        let st = status(l)
        let cardio = l.title.lowercased().contains("kard")
        return VStack(spacing: 6) {
            PCDial(value: Double(l.value), max: Double(max(1, l.top)), hue: cardio ? .protein : PEdzes.gym,
                   band: l.status == .calibrating ? nil : Double(l.low)...Double(l.high), size: 104, valueText: "\(l.value)",
                   accessibilityName: l.title)
            Text(l.title).font(PCCalm.says).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
            if l.status == .calibrating, let weeks = l.learnedWeeks {
                // the count in the place of the „Tanulom" pill: the weeks there are of the three the band needs
                PCWaitLine(WaitProgress.collecting(have: weeks, need: EdzesFulLoad.weeksNeeded, .week),
                           hue: cardio ? .protein : PEdzes.gym, stacked: true)
            } else {
                Text(st.text).font(PCCalm.state).foregroundStyle(st.hue.text)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.accessibility)
    }
}

// MARK: - The week plan (an expandable section: each day opens what the strip opens)

struct PEdzesWeekPlan: View {
    let days: [EdzesFulDay]
    @Binding var open: Bool
    let onPick: (String) -> Void
    /// The Sport page (its week plan, log and history): today's tab reached it from „A heted"'s sport slide, which
    /// the owner removed (round 5); its door lives here, by the week's sport lane (A5 parity).
    let onSport: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PCTile(padding: 0) {
            VStack(spacing: 0) {
                Button {
                    withAnimation(reduceMotion ? PCMotion.fade : PCMotion.component) { open.toggle() }
                } label: {
                    PCCardHead(fallback: "checklist", hue: PEdzes.gym, name: "A heti terv", status: state,
                               end: .symbol(open ? "chevron.up" : "chevron.down"))
                        .padding(.horizontal, PCCalm.rowInset).padding(.vertical, PCCalm.padding)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("A heti terv" + (state.map { ", \($0)" } ?? ""))
                .accessibilityHint(open ? "Összecsukja a hetet" : "Megnyitja a hetet")
                .accessibilityAddTraits([.isButton, .isHeader])
                if open {
                    VStack(spacing: 0) {
                        ForEach(days) { d in
                            Button { onPick(d.date) } label: { row(d) }
                                .buttonStyle(PCPress())
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(d.accessibility)
                                .accessibilityAddTraits(d.isSelected ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                    .padding(.bottom, 10)
                    .transition(.opacity)
                }
                PCQuietButton(title: "A sport oldala", chevron: true, action: onSport)
                    .accessibilityHint("A sport heti terve, rögzítése és előzményei")
                    .padding(.horizontal, PCCalm.rowInset).padding(.bottom, PCCalm.padding)
            }
        }
    }

    /// How the week's trainings stand: done of planned; nothing when the week has none.
    private var state: String? {
        let all = days.filter { $0.gym != .rest }.count
        return all == 0 ? nil : "\(days.filter { $0.gym == .done }.count) / \(all) edzés kész"
    }

    private func name(_ d: EdzesFulDay) -> String { PEdzesText.weekRowName(d) }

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
                PCSymbol(d.sport == .done ? "figure.run.circle.fill" : "figure.run.circle").font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(d.sport == .missed ? PC.worse : PEdzes.sport.strong).accessibilityHidden(true)
            }
            PCSymbol(symbol, size: 20).foregroundStyle(color)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

// MARK: - The muscles

/// This week's load per muscle group, gym and sport together. No figure and no colour key
/// (owner, 2026-12-17); VoiceOver says which part is gym and which is sport. The accurate muscle map (`VKMuscleMark`) is drawn on a male body, so it is shown only for
/// "M" — for everyone else the same rows read as name, percentage and the two-colour bar.
struct PEdzesMuscles: View {
    let muscles: [EdzesFulMuscle]
    let sex: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCTile(padding: PCCalm.padding) {
            VStack(alignment: .leading, spacing: 18) {
                // empty: the state in the card's colour; with rows: the quiet line on what they are for
                PCCardHead(fallback: "figure.arms.open", hue: PEdzes.gym, name: "Izmok terhelése",
                           status: muscles.isEmpty ? "Ezen a héten még nincs terhelés" : PEdzesText.musclesAbout,
                           quiet: !muscles.isEmpty, end: .none)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                if !muscles.isEmpty {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .topLeading),
                                             count: typeSize.isAccessibilitySize ? 1 : 2), alignment: .leading, spacing: 20) {
                        ForEach(muscles) { row($0) }
                    }
                }
            }
        }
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
        // the colour key is gone (owner, round 5): VoiceOver says the gym and sport parts
        .accessibilityValue(m.gymShare + m.sportShare > 0 ? "terem \(m.gymShare) százalék, sport \(m.sportShare) százalék" : "")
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
