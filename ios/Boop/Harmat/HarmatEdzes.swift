import SwiftUI
import BoopCore
import BoopDesign

// **Edzés in the Harmat look** (`mezo-r36n9.433`). `EdzesRoom` keeps every store, flow and cover; this file replaces
// only the face `EdzesFulView(model:actions:)`. Role: „Mit edzek, hogyan fejlődöm, és mi a következő lépés?"
// Glance = today's session and its one action; explore = the mezociklus, the week's load and sport; deep = the load
// per muscle group and the two free entries.

struct HarmatEdzesView: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(HarmatDay.self) private var harmatDay: HarmatDay?

    private var selected: String { model.week.first(where: \.isSelected)?.date ?? HarmatDate.string(Date()) }
    private var today: String { model.week.first(where: \.isToday)?.date ?? HarmatDate.string(Date()) }
    private var shown: Date { HarmatDate.date(selected) ?? Date() }

    /// A training day is a warm day; a rest or finished day cools down.
    private var warmth: Double {
        switch model.today.kind {
        case .workout, .potlas: model.today.progress == nil ? 0.7 : 0.85
        case .sport: 0.65
        case .rest, .done, .past: 0.3
        default: 0.45
        }
    }

    private var days: [VKWeekDay] {
        model.week.map { d in
            let mark: VKWeekDay.Mark = switch d.gym { case .done: .done; case .planned: .planned; case .missed: .missed; case .rest: .none }
            let dot: Color? = switch d.sport { case .done: HM.sky; case .planned: HM.sky.opacity(0.45); case .missed: HM.coral; case .rest: nil }
            return VKWeekDay(date: d.date, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                             mark: mark, dot: dot, accessibility: d.accessibility)
        }
    }

    var body: some View {
        HMPage(page: "Edzés", dateChip: HarmatDate.chip(shown), warmth: warmth, onCalendar: actions.calendar) {
            HMHeader(page: "Edzés", dateLine: HarmatDate.line(shown, today: selected == today), days: days,
                     onPick: actions.pickDay,
                     onWeek: { step in actions.pickDay(EdzesFulBuild.shifted(selected, days: 7 * step)) },
                     onCalendar: actions.calendar) {
                HMRoundButton("slider.horizontal.3", label: "Mi van a termemben", action: actions.openSettings)
            }
        } content: {
            VStack(spacing: 24) {
                if model.today.kind == .loading {
                    HMSkeleton("Töltöm a mai edzésedet", heights: [260, 150]).hmAppear(0)
                } else {
                    HarmatEdzesToday(today: model.today, ageText: model.ageText, hasMezo: model.mezo != nil, actions: actions,
                                     art: HarmatArt.image(model.today.kind == .rest ? .pihen : .edzes, sex: testadatok?.profile?.sex))
                        .hmAppear(0)
                }
                mezo.hmAppear(1)
                week.hmAppear(2)
                muscles.hmAppear(3)
                free.hmAppear(4)
            }
            .padding(.top, 20)
        }
        .onChange(of: harmatDay?.picked, initial: true) { _, d in
            let want = d ?? today
            if want != selected { actions.pickDay(want) }
        }
        .onChange(of: selected) { _, d in harmatDay?.picked = d == today ? nil : d }
    }

    // MARK: Explore — the mezociklus

    @ViewBuilder private var mezo: some View {
        if let m = model.mezo {
            VStack(alignment: .leading, spacing: 12) {
                HMSectionHead("Mezociklus", note: "\(m.week). hét / \(m.weeks)", door: "Megnyitom", action: actions.openMezo)
                    .padding(.horizontal, HM.margin)
                Button(action: actions.openMezo) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.title).font(.hmTitle).foregroundStyle(HM.ink).multilineTextAlignment(.leading)
                            Text([m.split, m.dateText].compactMap { $0 }.joined(separator: " · "))
                                .font(.footnote).foregroundStyle(HM.ink3)
                        }
                        HMBars(m.loads.enumerated().map { i, v in
                            HMBars.Bar(id: i, value: v, label: "\(i + 1)", highlighted: i == m.week - 1)
                        }, tone: .warm, height: 64)
                        if let phase = m.phases[safe: m.week - 1], !phase.isEmpty {
                            Text("Ez a hét: \(phase)").font(.hmCaption).foregroundStyle(HM.coralText)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .hmPanel()
                }
                .buttonStyle(HMPress(tick: false))
                .padding(.horizontal, HM.margin)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Mezociklus: \(m.title), \(m.week). hét a \(m.weeks)-ből. \(m.phases[safe: m.week - 1] ?? "")")
                .accessibilityHint("Megnyitja a mezociklus részleteit")
                .accessibilityAddTraits(.isButton)
            }
        } else {
            HMNotice(symbol: "calendar.badge.plus",
                     title: RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása",
                     line: RutinFeature.enabled
                        ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
                        : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül.",
                     tone: .warm, actionTitle: RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás",
                     action: actions.buildOrStart)
                .padding(.horizontal, HM.margin)
        }
    }

    // MARK: Explore — the week: load gauges and sport

    private var week: some View {
        VStack(alignment: .leading, spacing: 12) {
            HMSectionHead("A heted").padding(.horizontal, HM.margin)
            if !model.loads.isEmpty {
                HStack(alignment: .top, spacing: HM.gap) {
                    ForEach(model.loads) { load($0) }
                }
                .padding(.horizontal, HM.margin)
            }
            sport.padding(.horizontal, HM.margin)
        }
    }

    private func load(_ l: EdzesFulLoad) -> some View {
        let (word, tone): (String, HMTone) = switch l.status {
        case .calibrating: ("Tanulom", .quiet)
        case .low: ("Alacsony", .plain)
        case .optimal: ("Optimális", .good)
        case .high: ("Magas", .warm)
        }
        let top = Double(max(1, l.top))
        return VStack(alignment: .leading, spacing: 10) {
            Text(l.title + " terhelés").font(.hmLabel).foregroundStyle(HM.ink2).lineLimit(1).minimumScaleFactor(0.8)
            Text(word).font(.hmTitle).foregroundStyle(tone.text)
            ZStack {
                if l.status != .calibrating {
                    Circle().trim(from: min(1, Double(l.low) / top), to: min(1, Double(l.high) / top))
                        .stroke(HM.emerald.opacity(0.28), style: StrokeStyle(lineWidth: 15, lineCap: .butt))
                        .rotationEffect(.degrees(-90)).padding(4.5)
                }
                HMRing(min(1, Double(l.value) / top), tone: tone == .good ? .good : .warm, width: 9) {
                    Text("\(l.value)").font(.hmNumberL).monospacedDigit().foregroundStyle(HM.ink).contentTransition(.numericText())
                }
            }
            .frame(width: 104, height: 104).frame(maxWidth: .infinity)
            Text(l.status == .calibrating ? "Még tanulom, kell néhány hét adat" : "Optimális sáv: \(l.low)–\(l.high)")
                .font(.hmCaption).foregroundStyle(HM.ink3).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hmPanel(padding: 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.accessibility)
    }

    private var sport: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Sport a héten").font(.hmHeadline).foregroundStyle(HM.ink)
                Spacer()
                Text("\(model.sport.done)").font(.hmNumberL).monospacedDigit().foregroundStyle(HM.ink)
                Text(model.sport.planned > 0 ? "/ \(model.sport.planned) alkalom" : "alkalom").font(.hmLabel).foregroundStyle(HM.ink3)
            }
            .accessibilityElement(children: .combine)
            if model.sport.rows.isEmpty {
                Text("Ezen a héten nincs tervezett sport.").font(.subheadline).foregroundStyle(HM.ink2)
            } else {
                VStack(spacing: 10) {
                    ForEach(model.sport.rows.prefix(3)) { r in
                        HStack(spacing: 10) {
                            Image(systemName: r.done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(r.done ? HM.emerald : HM.ink3).accessibilityHidden(true)
                            Text(r.name).font(.subheadline.weight(.semibold)).foregroundStyle(HM.ink)
                            Spacer()
                            Text(r.when).font(.footnote).foregroundStyle(HM.ink2)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(r.name), \(r.when)" + (r.done ? ", kész" : ""))
                    }
                }
            }
            HStack(spacing: 10) {
                HMPillButton("Részletek", symbol: "arrow.right", kind: .quiet, action: actions.openSport)
                HMPillButton("Rögzítés", symbol: "plus", kind: .quiet, action: actions.logSport)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hmPanel()
    }

    // MARK: Deep — muscles, free entries

    @Environment(\.dynamicTypeSize) private var typeSize

    private var muscles: some View {
        VStack(alignment: .leading, spacing: 12) {
            HMSectionHead("Izmok terhelése", note: "terem · sport").padding(.horizontal, HM.margin)
            Group {
                if model.muscles.isEmpty {
                    Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
                        .font(.subheadline).foregroundStyle(HM.ink2).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .leading),
                                             count: typeSize.isAccessibilitySize ? 1 : 2), alignment: .leading, spacing: 20) {
                        ForEach(model.muscles) { muscle($0) }
                    }
                }
            }
            .hmPanel()
            .padding(.horizontal, HM.margin)
        }
    }

    private func muscle(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        let gym = Double(m.gymShare) / Double(total)
        return HStack(alignment: .center, spacing: 10) {
            VKMuscleMark(muscles: m.tokens, level: 1, first: HM.coral, second: HM.sky, firstShare: gym, crop: true)
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(HM.ink).lineLimit(1).minimumScaleFactor(0.8)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(Int((min(m.level, 1) * 100).rounded())) %").font(.hmNumberS).monospacedDigit().foregroundStyle(HM.ink2)
                    Text("terhelés").font(.caption).foregroundStyle(HM.ink3)
                }
                .lineLimit(1).minimumScaleFactor(0.8)
                GeometryReader { geo in
                    let used = geo.size.width * min(1, max(0, m.level))
                    ZStack(alignment: .leading) {
                        Capsule().fill(HM.track)
                        HStack(spacing: 0) {
                            Rectangle().fill(HM.coral).frame(width: used * gym)
                            Rectangle().fill(HM.sky).frame(width: used * (1 - gym))
                        }
                        .clipShape(Capsule())
                    }
                }
                .frame(height: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }

    private var free: some View {
        VStack(alignment: .leading, spacing: 12) {
            HMSectionHead("Szabadon").padding(.horizontal, HM.margin)
            HStack(alignment: .top, spacing: HM.gap) {
                freeCard("dumbbell.fill", .warm, "Egyedi edzés", "Egy saját edzésed, a blokkon kívül.", "Választok",
                         actions.customWorkout)
                freeCard("figure.run", .water, "Egyedi sport", "Futás, röplabda, bármi, amit mozogtál.", "Rögzítem",
                         actions.customSport)
            }
            .padding(.horizontal, HM.margin)
        }
    }

    private func freeCard(_ symbol: String, _ tone: HMTone, _ title: String, _ line: String, _ cta: String,
                          _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HMIcon(symbol, tone: tone, size: 44)
                Text(title).font(.hmHeadline).foregroundStyle(HM.ink)
                Text(line).font(.footnote).foregroundStyle(HM.ink2).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    Text(cta).font(.hmLabel)
                    Image(systemName: "arrow.right").font(.caption.weight(.semibold))
                }
                .foregroundStyle(HM.emeraldText)
            }
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
            .hmPanel(padding: 16)
        }
        .buttonStyle(HMPress())
        .accessibilityElement(children: .combine)
    }
}

/// Today's session: the page's glance. The sculpted figure stands on the right of the panel when the look has one for
/// the profile (never a muscle map — the map is `VKMuscleMark`, from data).
struct HarmatEdzesToday: View {
    let today: EdzesFulToday
    let ageText: String?
    let hasMezo: Bool
    let actions: EdzesFulActions
    let art: Image?

    private var tone: HMTone {
        switch today.kind {
        case .workout, .potlas, .sport: .warm
        case .done, .rest, .past: .good
        default: .plain
        }
    }
    private var symbol: String {
        switch today.kind {
        case .rest: "moon.zzz.fill"
        case .sport: "figure.volleyball"
        case .done, .past: "checkmark"
        default: "dumbbell.fill"
        }
    }

    /// Round 2: the reference's workout card — label, name and focus inside the card, the facts as a short list on
    /// the left, the athlete standing on the card's floor on the right, the wide action under it.
    var body: some View {
        if hasMezo || today.kind != .none {
            panel.padding(.horizontal, HM.margin)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(today.label).font(.hmCaption).foregroundStyle(HM.ink3)
                HMVerdict([HMWord(today.title)])
            }
            .padding(.horizontal, HM.margin)
        }
    }

    private var panel: some View {
        let shape = RoundedRectangle(cornerRadius: HM.rPanel, style: .continuous)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .bottom, spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Text(today.label).font(.hmCaption).foregroundStyle(HM.ink3).lineLimit(1)
                        if today.progress != nil { HMChip("fut", symbol: "play.fill", selected: true, tone: .warm) }
                        if let badge = today.badge { HMChip(badge, tone: .quiet) }
                    }
                    Text(today.title).font(.hmVerdict).foregroundStyle(HM.ink).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let focus = today.focus ?? today.line {
                        Text(focus).font(.caption).foregroundStyle(HM.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                    if today.badge == nil, let ageText { Text(ageText).font(.caption2).foregroundStyle(HM.ink3) }
                    if !today.facts.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(today.facts) { f in
                                HStack(spacing: 8) {
                                    Image(systemName: f.icon).font(.caption.weight(.bold)).foregroundStyle(HM.emeraldText)
                                        .frame(width: 26, height: 26).background(Circle().fill(HM.mintSoft))
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 0) {
                                        Text(f.value).font(.hmNumberS).monospacedDigit().foregroundStyle(HM.ink)
                                            .lineLimit(1).minimumScaleFactor(0.8)
                                        Text(f.label).font(.caption2).foregroundStyle(HM.ink3)
                                    }
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                        .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                figure
            }
            if let p = today.progress {
                VStack(alignment: .leading, spacing: 6) {
                    HMMeter(p, tone: .warm, height: 8)
                    Text("\(Int((p * 100).rounded())) % megvan").font(.hmCaption).foregroundStyle(HM.ink3)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(Int((p * 100).rounded())) százalék megvan")
            }
            acts
        }
        .padding(18)
        .background(shape.fill(LinearGradient(colors: [HM.panelSheen, .clear], startPoint: .top, endPoint: .bottom)))
        .background(alignment: .topTrailing) {
            Circle().fill(LinearGradient(colors: [tone.soft, tone.soft.opacity(0.1)], startPoint: .top, endPoint: .bottom))
                .frame(width: 210, height: 210).offset(x: 40, y: 10)
        }
        .background(shape.fill(HM.panel))
        .clipShape(shape)
        .overlay(shape.strokeBorder(HM.panelEdge, lineWidth: 1))
        .compositingGroup()
        .shadow(color: HM.shadow(1), radius: 22, y: 10)
    }

    @ViewBuilder private var figure: some View {
        if let art {
            art.resizable().scaledToFit().frame(width: 150, height: 236, alignment: .bottom)
                .accessibilityHidden(true)
        } else {
            // the neutral fallback: no person, the session's sign
            Image(systemName: symbol).font(.system(size: 46, weight: .semibold)).foregroundStyle(tone.mark.opacity(0.7))
                .frame(width: 120, height: 150)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var acts: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                switch today.primary {
                case .start: HMPillButton("Indítás", symbol: "play.fill", kind: .go, wide: true, action: actions.start)
                case .resume: HMPillButton("Folytatom", symbol: "play.fill", kind: .warm, wide: true, action: actions.start)
                case .result: HMPillButton("Megnézem a mai eredményt", symbol: "medal.fill", kind: .quiet, wide: true, action: actions.result)
                case .none: EmptyView()
                }
                if today.canPickOtherDay && today.primary != .none {
                    HMPillButton("Másik nap", symbol: "arrow.left.arrow.right", kind: .quiet, action: actions.otherDay)
                }
            }
            if today.movement && today.primary == .none {
                HMPillButton("Aznapi mozgás", symbol: "figure.mixed.cardio", kind: .quiet, wide: true, action: actions.movement)
            }
            if today.movement && today.primary != .none { link("Aznapi mozgás", actions.movement) }
            if today.canPickOtherDay && today.primary == .none { link("Másik napot csinálok ma", actions.otherDay) }
            if today.canTakeToday { link("Mégis a mai napot csinálom", actions.takeToday) }
        }
    }

    private func link(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.hmLabel).foregroundStyle(HM.emeraldText).frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(HMPress())
    }
}
