import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Horizont — Edzés, „Mit kell ma csinálnom, és hogyan haladok?”
//
// Glance: the Gerinc ridge with today's session (or rest, or sport), its facts and the one big start button.
// Explore: the block's weeks as rising columns, the two free doors (own workout, own sport), the week's load gauges
// with the sport list, the muscles. Deep dive: the player, the result, the block, the day picker — unchanged.
// A pure view over `EdzesFulModel` + `EdzesFulActions`, exactly like `EdzesFulView`; nothing is computed here.

struct HZEdzesView: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    @Environment(HZDayStore.self) private var hzDay: HZDayStore?
    @Environment(\.hzChrome) private var hzChrome
    @Environment(\.openAccount) private var openAccount

    private var selectedDate: String? { model.week.first(where: \.isSelected)?.date }
    private var todayDate: String? { model.week.first(where: \.isToday)?.date }
    private var isToday: Bool { selectedDate == nil || selectedDate == todayDate }
    private var dateLine: String { selectedDate.flatMap(HZDates.date).map(HZDates.line) ?? "\(model.dayTitle) · \(model.dateLine)" }

    var body: some View {
        HZPageScroll(title: "Edzés", dateLine: dateLine, onCalendar: actions.calendar) {
            HZHeader(title: "Edzés", dateLine: dateLine, isToday: isToday, week: week, hue: HZ.amber,
                     onPick: pick, onToday: { if let t = todayDate { pick(t) } },
                     onCalendar: actions.calendar, onAccount: { openAccount() }) {
                Button(action: actions.openSettings) {
                    HStack(spacing: 6) {
                        HZGlyph.edzes.view(size: 15)
                        Text("Termem").font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(HZ.ink)
                    .padding(.horizontal, 12).frame(minHeight: 36)
                    .background(Capsule().fill(HZ.panel)).overlay(Capsule().strokeBorder(HZ.hairline))
                    .frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(HZPressStyle())
                .accessibilityLabel("Mi van a termemben")
            }
            if model.today.kind == .loading {
                HZSkeletonPanel(height: 340, surface: .night)
                HZSkeletonPanel(height: 160)
            } else if model.mezo != nil || model.today.kind != .none {
                hero
            }
            if let mezo = model.mezo { block(mezo) } else { buildCard }
            freeDoors
            loads
            muscles
        }
        .onAppear(perform: adoptSharedDay)
        .onChange(of: hzDay?.selected) { _, _ in adoptSharedDay() }
    }

    // MARK: - day

    private var week: [VKWeekDay] {
        model.week.map { d in
            let mark: VKWeekDay.Mark = switch d.gym {
            case .done: .done
            case .planned: .planned
            case .missed: .missed
            case .rest: .none
            }
            return VKWeekDay(date: d.date, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                             mark: mark, dot: d.sport == .rest ? nil : HZ.green, accessibility: d.accessibility)
        }
    }

    private func pick(_ ymd: String) {
        actions.pickDay(ymd)
        hzDay?.set(ymd == todayDate ? nil : ymd)
    }

    /// Edzés shows the block's week: a shared day outside it stays where it is („Napló mutatja” lives on Napló).
    private func adoptSharedDay() {
        let want = hzDay?.selected ?? todayDate
        guard let want, want != selectedDate, model.week.contains(where: { $0.date == want }) else { return }
        actions.pickDay(want)
    }

    // MARK: - glance: the ridge and today's session

    private var hero: some View {
        let t = model.today
        return HZWorldHero(world: .edzes, height: 380, scroll: hzChrome?.scrollY ?? 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    HZLabel(t.label, color: .white.opacity(0.8))
                    if t.progress != nil {
                        Text("FUT").font(.caption2.weight(.heavy)).tracking(1).foregroundStyle(.black.opacity(0.8))
                            .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(HZ.amber))
                    }
                }
                HZHeadline(t.title, font: HZFont.display)
                if let focus = t.focus {
                    Text(focus).font(HZFont.subhead).foregroundStyle(.white.opacity(0.86))
                } else if let line = t.line {
                    Text(line).font(HZFont.subhead).foregroundStyle(.white.opacity(0.86)).fixedSize(horizontal: false, vertical: true)
                }
                if let badge = t.badge {
                    Text(badge).font(.caption.weight(.semibold)).foregroundStyle(HZ.amber)
                } else if let age = model.ageText {
                    Text(age).font(.caption).foregroundStyle(.white.opacity(0.6))
                }
                if !t.facts.isEmpty {
                    HStack(spacing: HZSpace.l) {
                        ForEach(t.facts) { f in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(f.value).font(HZFont.numberM).foregroundStyle(.white)
                                Text(f.label).font(.caption2).foregroundStyle(.white.opacity(0.7))
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.top, 2)
                }
                if let p = t.progress {
                    HZBar(p, colors: [Color(hex: 0xFFD08A), HZ.amber], height: 6)
                    Text("\(Int((p * 100).rounded())) % megvan").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
                }
                primary(t).padding(.top, 4)
                links(t)
            }
        }
    }

    @ViewBuilder private func primary(_ t: EdzesFulToday) -> some View {
        switch t.primary {
        case .start, .resume:
            HStack(spacing: HZSpace.m) {
                HZPlayButton(t.primary == .resume ? "Folytatom" : "Indítás", size: 64, action: actions.start)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.primary == .resume ? "Folytatom" : "Indítás").font(HZFont.title3).foregroundStyle(.white)
                    if t.canPickOtherDay {
                        Button("Másik nap", action: actions.otherDay)
                            .font(.caption.weight(.semibold)).foregroundStyle(HZ.amber).frame(minHeight: 32)
                    }
                }
            }
        case .result:
            HZPrimaryButton("Megnézem a mai eredményt", action: actions.result)
        case .none:
            EmptyView()
        }
    }

    @ViewBuilder private func links(_ t: EdzesFulToday) -> some View {
        let items: [(String, () -> Void)] = [
            t.movement ? ("Aznapi mozgás", actions.movement) : nil,
            t.canPickOtherDay && t.primary == .none ? ("Másik napot csinálok ma", actions.otherDay) : nil,
            t.canPickOtherDay && t.primary == .result ? ("Másik nap", actions.otherDay) : nil,
            t.canTakeToday ? ("Mégis a mai napot csinálom", actions.takeToday) : nil,
        ].compactMap { $0 }
        if !items.isEmpty {
            HStack(spacing: 8) {
                ForEach(items, id: \.0) { title, run in
                    Button(action: run) {
                        Text(title).font(.caption.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 12).frame(minHeight: 34)
                            .background(Capsule().fill(.white.opacity(0.14)))
                            .frame(minHeight: 44).contentShape(.rect)
                    }
                    .buttonStyle(HZPressStyle())
                }
            }
        }
    }

    // MARK: - explore: the block

    private func block(_ mezo: EdzesFulMezo) -> some View {
        Button(action: actions.openMezo) {
            VStack(alignment: .leading, spacing: HZSpace.m) {
                HStack {
                    HZSectionHead("Mezociklus")
                    Spacer()
                    Text("\(mezo.week). hét / \(mezo.weeks)").font(.caption.weight(.semibold)).foregroundStyle(HZ.amberText)
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(HZ.ink3)
                }
                Text(mezo.title).font(HZFont.title).foregroundStyle(HZ.ink)
                Text([mezo.split, mezo.dateText].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(HZ.ink2)
                HZColumns(mezo.loads.enumerated().map { i, v in
                    HZColumn(id: "\(i)", value: v, label: i + 1 == mezo.week ? (mezo.phases[safe: i] ?? "\(i + 1).") : "\(i + 1).",
                             selected: i + 1 == mezo.week,
                             accessibility: "\(i + 1). hét" + (mezo.phases[safe: i].map { ", \($0)" } ?? ""))
                }, max: 1, height: 96)
            }
            .hzPanel(.night)
        }
        .buttonStyle(HZPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mezociklus: \(mezo.title), \(mezo.week). hét a \(mezo.weeks)-ből. \(mezo.phases[safe: mezo.week - 1] ?? "")")
        .accessibilityAddTraits(.isButton)
    }

    private var buildCard: some View {
        VStack(alignment: .leading, spacing: HZSpace.m) {
            HZLabel("Mezociklus", color: HZ.amberText)
            Text(RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása")
                .font(HZFont.title).foregroundStyle(HZ.ink)
            Text(RutinFeature.enabled ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
                 : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül.")
                .font(HZFont.subhead).foregroundStyle(HZ.ink2).fixedSize(horizontal: false, vertical: true)
            HZPrimaryButton(RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", action: actions.buildOrStart)
        }
        .hzPanel(.day)
    }

    // MARK: - explore: the two free doors

    private var freeDoors: some View {
        HStack(alignment: .top, spacing: HZSpace.gap) {
            door("Egyedi edzés", "Egy saját edzésed, a blokkon kívül.", "Választok", .edzes, HZ.amberText, actions.customWorkout)
            door("Egyedi sport", "Futás, röplabda, bármi, amit mozogtál.", "Rögzítem", .flame, HZ.greenText, actions.customSport)
        }
    }

    private func door(_ title: String, _ line: String, _ cta: String, _ glyph: HZGlyph, _ tint: Color,
                      _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(alignment: .leading, spacing: 8) {
                glyph.view(size: 22).foregroundStyle(tint)
                    .frame(width: 40, height: 40).background(Circle().fill(tint.opacity(0.14)))
                HZLabel("Szabadon")
                Text(title).font(HZFont.title3).foregroundStyle(HZ.ink)
                Text(line).font(.caption).foregroundStyle(HZ.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    Text(cta).font(.caption.weight(.semibold))
                    Image(systemName: "arrow.right").font(.caption2.weight(.bold))
                }
                .foregroundStyle(tint)
            }
            .frame(maxWidth: .infinity, minHeight: 180, alignment: .topLeading)
            .hzPanel(.day, padding: 14)
        }
        .buttonStyle(HZPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - explore: the week's load and sport

    private var loads: some View {
        VStack(alignment: .leading, spacing: HZSpace.l) {
            HZSectionHead("Heti terhelés")
            HStack(alignment: .top, spacing: HZSpace.m) {
                ForEach(model.loads) { l in
                    let (word, color) = status(l)
                    VStack(spacing: 8) {
                        HZRing(value: Double(l.value) / Double(max(l.top, 1)), center: "\(l.value)",
                               colors: l.title.hasPrefix("Kard") ? [Color(hex: 0x9DBBFF), HZ.blue] : [Color(hex: 0xFFD08A), HZ.amber],
                               lineWidth: 8)
                            .frame(width: 96, height: 96)
                            .overlay {
                                if l.status != .calibrating {
                                    HZBandTick(band: Double(l.low) / Double(max(l.top, 1)) * 100...Double(l.high) / Double(max(l.top, 1)) * 100)
                                }
                            }
                        Text(l.title).font(HZFont.subhead.weight(.semibold)).foregroundStyle(HZ.ink)
                        Text(word).font(.caption.weight(.semibold)).foregroundStyle(color)
                        Text(l.status == .calibrating ? "Még tanulom, kell néhány hét adat" : "Optimális sáv: \(l.low)–\(l.high)")
                            .font(.caption2).foregroundStyle(HZ.ink3).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(l.accessibility)
                }
            }
            Rectangle().fill(HZ.hairline).frame(height: 1)
            HStack(alignment: .firstTextBaseline) {
                HZLabel("Sport a héten")
                Spacer()
                Text("\(model.sport.done) kész · \(model.sport.planned) tervezett").font(.caption).foregroundStyle(HZ.ink2)
            }
            if model.sport.rows.isEmpty {
                Text("Ezen a héten nincs tervezett sport.").font(HZFont.subhead).foregroundStyle(HZ.ink2)
            }
            ForEach(model.sport.rows) { r in
                HZScheduleRow(time: r.when, title: r.name, line: r.detail, state: r.done ? .done : .open, tint: HZ.green)
            }
            HStack(spacing: HZSpace.s) {
                HZGhostButton("Részletek", action: actions.openSport)
                HZGhostButton("Rögzítés", action: actions.logSport)
            }
        }
        .hzPanel(.night)
        .id("loads")
    }

    private func status(_ l: EdzesFulLoad) -> (String, Color) {
        switch l.status {
        case .calibrating: ("Tanulom", HZ.ink3)
        case .low: ("Alacsony", HZ.ink2)
        case .optimal: ("Optimális", HZ.amberText)
        case .high: ("Magas", HZ.coral)
        }
    }

    // MARK: - explore: the muscles

    private var muscles: some View {
        VStack(alignment: .leading, spacing: HZSpace.m) {
            HZSectionHead("Izmok a héten")
            if model.muscles.allSatisfy({ $0.level <= 0 }) {
                Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
                    .font(HZFont.subhead).foregroundStyle(HZ.ink2).fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(model.muscles) { m in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(m.name).font(HZFont.subhead.weight(.semibold)).foregroundStyle(HZ.ink)
                            Spacer()
                            Text("\(Int((min(m.level, 1) * 100).rounded())) %").font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(HZ.ink)
                            Text("terhelés").font(.caption).foregroundStyle(HZ.ink3)
                        }
                        HZBar(min(m.level, 1), colors: [Color(hex: 0xFFD08A), HZ.amber, HZ.rose], height: 6)
                        if m.gymShare + m.sportShare > 0 {
                            Text("edzés \(m.gymShare) % · sport \(m.sportShare) %").font(.caption2).foregroundStyle(HZ.ink3)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(m.accessibility)
                }
            }
        }
        .hzPanel(.day)
        .id("muscles")
    }
}
