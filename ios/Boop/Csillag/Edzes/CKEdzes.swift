import SwiftUI
import BoopCore
import BoopDesign

// **Edzés in the Csillagkép look** (`mezo-r36n9.436`). One question — „Mit edzek, hogyan teljesítek, fejlődöm?" — in
// three depths: the day's session with its one action (glance); the mezociklus, the week's load, sport and the
// muscles (explore); the shipped flows behind every tap (deep: briefing → player → ceremony, another day, the
// movement page, mezo pages, builder, sport room, gym sheet). A face only: `EdzesFulModel` in, `EdzesFulActions` out —
// exactly what the shipped `EdzesFulView` takes, so the room's logic, covers and sheets stay as they are.

struct CKEdzesFace: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    @Environment(\.ckActive) private var active
    @State private var musclesOpen = false
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(CKDay.self) private var ckDay: CKDay?

    private var today: String { model.week.first(where: \.isToday)?.date ?? EdzesFulBuild.ymd(Date()) }
    private var selected: String { model.week.first(where: \.isSelected)?.date ?? today }
    private var shown: Date { CKWeek.date(selected) ?? Date() }

    var body: some View {
        CKPage(tab: .edzes, dateLine: CKWeek.dateLine(shown), active: active, onCalendar: actions.calendar,
               onToday: selected == today ? nil : { actions.pickDay(today) }) {
            CKHeader(page: "Edzés", days: days, hue: CK.amber,
                     onPick: actions.pickDay,
                     onWeek: { step in actions.pickDay(CKWeek.ymd(CKWeek.shifted(shown, weeks: step, future: true))) })
        } content: {
            VStack(alignment: .leading, spacing: CK.section) {
                if model.today.kind == .loading {
                    CKEdzesLoading()
                } else if model.mezo != nil || model.today.kind != .none {
                    // with no mezociklus and nothing today the build notice says it all (shipped rule)
                    CKSession(today: model.today, ageText: model.ageText, actions: actions, sex: testadatok?.profile?.sex)
                }
                if let mezo = model.mezo {
                    CKMezo(mezo: mezo, onOpen: actions.openMezo)
                } else {
                    CKNotice(title: RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása",
                             text: RutinFeature.enabled ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
                                : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül.",
                             action: RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", onAction: actions.buildOrStart)
                        .padding(16).ckPanel()
                }
                free
                CKWeekLoad(loads: model.loads, sport: model.sport, actions: actions)
                CKMuscles(muscles: model.muscles, onOpen: { musclesOpen = true })
            }
            .padding(.horizontal, CK.margin)
            .padding(.top, 14)
        }
        // the figure follows the profile's sex; read it if no other page has yet (it is the Test page's store)
        .task { if testadatok?.profile == nil { await testadatok?.load() } }
        #if DEBUG
        .task(id: model.muscles.contains { $0.level > 0 }) {
            guard UserDefaults.standard.string(forKey: "ckDetail") == "muscles", !musclesOpen,
                  model.muscles.contains(where: { $0.level > 0 }) else { return }
            try? await Task.sleep(for: .seconds(1.5))
            musclesOpen = true
        }
        #endif
        .navigationDestination(isPresented: $musclesOpen) {
            CKMusclePage(muscles: model.muscles, onBack: { musclesOpen = false }).vkPage()
        }
        // the shared day: a past day follows the other pages; a planned future day stays this page's own
        .onChange(of: ckDay?.ymd, initial: true) { _, shared in
            let want = shared ?? today
            if selected > today, shared == nil { return }
            if want != selected { actions.pickDay(want) }
        }
        .onChange(of: selected) { _, d in ckDay?.share(d, today: today) }
    }

    /// The shared strip: the gym mark as the day's node (done, planned, missed), a dot for a sport that day.
    private var days: [CKWeekDay] {
        model.week.map { d in
            let mark: CKNode.State = switch d.gym {
            case .done: .done
            case .planned: d.isToday ? .now : .planned
            case .missed: .missed
            case .rest: .none
            }
            return CKWeekDay(date: d.date, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                             enabled: true, mark: mark, dot: d.sport == .done || d.sport == .planned, ring: nil,
                             accessibility: d.accessibility)
        }
    }

    /// „Szabadon": a workout or a sport outside the block.
    private var free: some View {
        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("Szabadon")
            HStack(alignment: .top, spacing: CK.gap) {
                door("dumbbell", CK.amber, "Egyedi edzés", "Egy saját edzésed, a blokkon kívül.", "Választok", actions.customWorkout)
                door("figure.run", CK.sky, "Egyedi sport", "Futás, röplabda, bármi, amit mozogtál.", "Rögzítem", actions.customSport)
            }
            // the gym's kit (the shipped head button; the one-line top row has no room for page tools, owner 2026-12-13)
            Button(action: actions.openSettings) { Label("Mi van a termemben", systemImage: "slider.horizontal.3") }
                .buttonStyle(CKSecondaryButtonStyle(compact: true))
                .accessibilityHint("Megnyitja a terem felszerelését")
        }
    }

    private func door(_ symbol: String, _ hue: Color, _ title: String, _ line: String, _ cta: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: symbol).font(.title3.weight(.light)).foregroundStyle(hue).accessibilityHidden(true)
                Text(title).font(.ckDisplay(19, .regular, relativeTo: .headline)).foregroundStyle(CK.ink)
                Text(line).font(.footnote).foregroundStyle(CK.ink2).fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                HStack(spacing: 5) {
                    Text(cta).font(.subheadline.weight(.semibold))
                    Image(systemName: "arrow.right").font(.caption.weight(.bold))
                }
                .foregroundStyle(hue)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .ckPanel()
        }
        .buttonStyle(CKPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityHint(line)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - glance — the day's session

/// What the day holds and the one thing to do about it: the label and where it sits in the block, the title and the
/// muscles, the facts as fixed numbers, the running progress, then the same acts the shipped card and poster offer.
private struct CKSession: View {
    let today: EdzesFulToday
    let ageText: String?
    let actions: EdzesFulActions
    var sex: String? = nil

    /// A gym day (planned, running, made up or done) carries the constellation figure; rest, sport and the rest do not.
    private var gym: Bool { [.workout, .potlas, .done, .past, .future].contains(today.kind) }

    private var hue: Color { today.kind == .rest ? CK.mint : today.kind == .sport ? CK.sky : CK.amber }
    private var symbol: String {
        switch today.kind {
        case .rest: "moon.zzz"
        case .sport: "figure.run"
        case .done, .past: "checkmark"
        case .unreachable: "wifi.slash"
        default: "dumbbell"
        }
    }
    /// The orbit fills as the session does: empty before, the progress while it runs, full when done.
    private var orbit: Double? {
        if let p = today.progress { return p }
        switch today.kind { case .done, .past: return today.primary == .result || today.movement ? 1 : nil; default: return nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if gym, sex == "F" || sex == "M" { CKFigurePlate(sex: sex).padding(.horizontal, -CK.margin).padding(.top, -6).padding(.bottom, -40) }
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(today.label).ckLabel(hue)
                        if today.progress != nil { CKChip("fut", hue: hue, filled: true) }
                    }
                    Text(today.title).font(.ckDisplay(36, .light, relativeTo: .largeTitle)).foregroundStyle(CK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let text = today.focus ?? today.line {
                        Text(text).ckBody().fixedSize(horizontal: false, vertical: true)
                    }
                    if let badge = today.badge {
                        Text(badge).font(.ckFixed(12)).foregroundStyle(CK.ink3)
                    } else if let ageText {
                        Text(ageText).font(.footnote).foregroundStyle(CK.ink3)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CKOrbit(value: orbit, hue: hue, line: 5) {
                    if let p = today.progress {
                        VStack(spacing: -1) {
                            Text("\(Int((p * 100).rounded()))").font(.ckFixed(26)).foregroundStyle(CK.ink).contentTransition(.numericText())
                            Text("%").font(.caption2).foregroundStyle(CK.ink3)
                        }
                    } else {
                        Image(systemName: symbol).font(.title.weight(.ultraLight)).foregroundStyle(hue)
                    }
                }
                .frame(width: 104, height: 104)
                .accessibilityHidden(today.progress == nil)
                .accessibilityLabel(today.progress.map { "\(Int(($0 * 100).rounded())) százalék megvan" } ?? "")
            }
            if !today.facts.isEmpty {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(today.facts.enumerated()), id: \.element.id) { i, f in
                        if i > 0 { Rectangle().fill(CK.hairline).frame(width: 1, height: 36) }
                        VStack(spacing: 3) {
                            Text(f.value).font(.ckFixed(19, .regular)).foregroundStyle(CK.ink).lineLimit(1).minimumScaleFactor(0.8)
                            Text(f.label).font(.caption).foregroundStyle(CK.ink3).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            acts
        }
    }

    @ViewBuilder private var acts: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                switch today.primary {
                case .start: Button(action: actions.start) { Label("Indítás", systemImage: "play.fill") }.buttonStyle(CKPrimaryButtonStyle())
                case .resume: Button(action: actions.start) { Label("Folytatom", systemImage: "play.fill") }.buttonStyle(CKPrimaryButtonStyle())
                case .result: Button(action: actions.result) { Label("Megnézem a mai eredményt", systemImage: "medal") }.buttonStyle(CKSecondaryButtonStyle())
                case .none: EmptyView()
                }
                if today.canPickOtherDay && today.primary != .none {
                    Button(action: actions.otherDay) { Label("Másik nap", systemImage: "arrow.left.arrow.right") }
                        .buttonStyle(CKSecondaryButtonStyle())
                }
            }
            if today.movement && today.primary == .none {
                Button(action: actions.movement) { Label("Aznapi mozgás", systemImage: "figure.mixed.cardio") }
                    .buttonStyle(CKSecondaryButtonStyle())
            }
            if today.movement && today.primary != .none { link("Aznapi mozgás", actions.movement) }
            if today.canPickOtherDay && today.primary == .none { link("Másik napot csinálok ma", actions.otherDay) }
            if today.canTakeToday { link("Mégis a mai napot csinálom", actions.takeToday) }
        }
    }

    private func link(_ text: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(text).font(.subheadline.weight(.medium)).foregroundStyle(CK.cyan)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(CK.ink3)
            }
            .frame(maxWidth: .infinity, minHeight: CK.hit, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - explore — the mezociklus

private struct CKMezo: View {
    let mezo: EdzesFulMezo
    let onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("Mezociklus", detail: "\(mezo.week). hét / \(mezo.weeks)", action: onOpen)
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(mezo.title).font(.ckDisplay(22, .regular, relativeTo: .title3)).foregroundStyle(CK.ink)
                            .multilineTextAlignment(.leading)
                        Text([mezo.split, mezo.dateText].compactMap { $0 }.joined(separator: " · ")).font(.footnote).foregroundStyle(CK.ink3)
                    }
                    weeks
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .ckPanel()
            }
            .buttonStyle(CKPressStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Mezociklus: \(mezo.title), \(mezo.week). hét a \(mezo.weeks)-ből. \(mezo.phases[safe: mezo.week - 1] ?? "")")
            .accessibilityHint("Megnyitja a mezociklus részleteit")
            .accessibilityAddTraits(.isButton)
        }
    }

    /// The block as a path of weeks: each week a node at its load's height, joined by a line; this week lit and named.
    private var weeks: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let n = max(mezo.loads.count, 1)
                let step = geo.size.width / CGFloat(n)
                let point: (Int) -> CGPoint = { i in
                    CGPoint(x: step * (CGFloat(i) + 0.5), y: geo.size.height - 8 - (geo.size.height - 16) * CGFloat(mezo.loads[i]))
                }
                ZStack {
                    Path { p in
                        for i in mezo.loads.indices { i == 0 ? p.move(to: point(i)) : p.addLine(to: point(i)) }
                    }
                    .stroke(CK.hairline, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                    Path { p in
                        for i in mezo.loads.indices where i < mezo.week { i == 0 ? p.move(to: point(i)) : p.addLine(to: point(i)) }
                    }
                    .stroke(CK.amber.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                    ForEach(mezo.loads.indices, id: \.self) { i in
                        let n = i + 1
                        CKNode(n == mezo.week ? .now : n < mezo.week ? .done : mezo.phases[safe: i] == "Pihenőhét" ? .missed : .planned,
                               hue: CK.amber, size: n == mezo.week ? 14 : 9)
                            .position(point(i))
                    }
                }
            }
            .frame(height: 70)
            HStack(spacing: 0) {
                ForEach(mezo.loads.indices, id: \.self) { i in
                    let n = i + 1
                    Text(n == mezo.week ? (mezo.phases[safe: i] ?? "\(n).") : "\(n).")
                        .font(n == mezo.week ? .caption2.weight(.semibold) : .ckFixed(10))
                        .foregroundStyle(n == mezo.week ? CK.amber : CK.ink3)
                        .lineLimit(1).fixedSize()
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }
}

// MARK: - explore — the week: load against the usual band, and sport

private struct CKWeekLoad: View {
    let loads: [EdzesFulLoad]
    let sport: EdzesFulSport
    let actions: EdzesFulActions

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("A heted")
            if !loads.isEmpty {
                HStack(alignment: .top, spacing: CK.gap) { ForEach(loads) { load($0) } }
            }
            sportBlock
        }
    }

    private func status(_ l: EdzesFulLoad) -> (String, CKStatus.Tone) {
        switch l.status {
        case .calibrating: ("Tanulom", .learning)
        case .low: ("Alacsony", .plain)
        case .optimal: ("Optimális", .good)
        case .high: ("Magas", .off)
        }
    }

    private func load(_ l: EdzesFulLoad) -> some View {
        let (word, tone) = status(l)
        let cardio = l.title.lowercased().contains("kard")
        let top = Double(max(1, l.top))
        return VStack(alignment: .leading, spacing: 12) {
            Text(l.title + " terhelés").ckLabel()
            CKOrbit(value: Double(l.value) / top,
                    band: l.status == .calibrating ? nil : (Double(l.low) / top)...(Double(l.high) / top),
                    hue: cardio ? CK.rose : CK.amber, line: 5) {
                Text("\(l.value)").font(.ckFixed(26)).foregroundStyle(CK.ink).contentTransition(.numericText())
            }
            .frame(width: 104, height: 104)
            .frame(maxWidth: .infinity)
            CKStatus(word, tone: tone)
            Text(l.status == .calibrating ? "Kell még néhány hét adat" : "Optimális sáv: \(l.low)–\(l.high)")
                .font(.caption).foregroundStyle(CK.ink3).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ckPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.accessibility)
    }

    private var sportBlock: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Sport a héten").ckLabel()
                Spacer()
                Text("\(sport.done)").font(.ckFixed(22)).foregroundStyle(CK.ink)
                Text(sport.planned > 0 ? "/ \(sport.planned) alkalom" : "alkalom").font(.footnote).foregroundStyle(CK.ink2)
            }
            .accessibilityElement(children: .combine)
            if sport.rows.isEmpty {
                Text("Ezen a héten nincs tervezett sport.").ckBody()
            } else {
                VStack(spacing: 10) {
                    ForEach(sport.rows.prefix(3)) { r in
                        HStack(spacing: 12) {
                            CKNode(r.done ? .done : .planned, hue: CK.sky, size: 11)
                            Text(r.name).font(.body).foregroundStyle(CK.ink)
                            Spacer()
                            Text(r.when).font(.footnote).foregroundStyle(CK.ink2)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(r.name), \(r.when)\(r.done ? ", kész" : "")")
                    }
                }
            }
            HStack(spacing: 10) {
                Button("Részletek", action: actions.openSport).buttonStyle(CKSecondaryButtonStyle())
                Button(action: actions.logSport) { Label("Rögzítés", systemImage: "plus") }.buttonStyle(CKSecondaryButtonStyle())
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ckPanel()
    }
}

// MARK: - explore — the muscles

/// How used up each muscle group is now, gym and sport together: the drawn body (the shipped vector map, cropped to
/// the group) in the two layer hues, the share as a number and ten ticks.
private struct CKMuscles: View {
    let muscles: [EdzesFulMuscle]
    var onOpen: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                CKSectionHead("Izmok terhelése")
                Spacer()
                HStack(spacing: 10) { dot("terem", CK.amber); dot("sport", CK.sky) }
            }
            if !muscles.isEmpty, let onOpen {
                // the whole body, front and back: the deep view of the same numbers
                Button(action: onOpen) {
                    HStack(spacing: 14) {
                        CKBodyMap(marks: muscles.map(\.ckMark), first: CK.amber, second: CK.sky).frame(height: 92).fixedSize()
                        VStack(alignment: .leading, spacing: 4) {
                            Text("A tested térképe").font(.body.weight(.medium)).foregroundStyle(CK.ink)
                            Text("Elöl és hátul, izomcsoportonként").font(.footnote).foregroundStyle(CK.ink2)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(CK.ink3)
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(CKPressStyle())
                .ckPanel()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("A tested térképe")
                .accessibilityHint("Megnyitja az izmok terhelését a testen")
                .accessibilityAddTraits(.isButton)
            }
            if muscles.isEmpty {
                Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
                    .ckBody().fixedSize(horizontal: false, vertical: true)
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading).ckPanel()
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .leading),
                                         count: typeSize.isAccessibilitySize ? 1 : 2), alignment: .leading, spacing: 22) {
                    ForEach(muscles) { row($0) }
                }
                .padding(16)
                .ckPanel()
            }
        }
    }

    private func dot(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 4) { Circle().fill(c).frame(width: 6, height: 6); Text(t).font(.caption).foregroundStyle(CK.ink3) }
    }

    private func row(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        let lit = Int((max(0, min(1, m.level)) * 10).rounded())
        let gym = Int((Double(lit) * Double(m.gymShare) / Double(total)).rounded())
        return HStack(alignment: .center, spacing: 10) {
            VKMuscleMark(muscles: m.tokens, level: 1, first: CK.amber, second: CK.sky,
                         firstShare: Double(m.gymShare) / Double(total), crop: true)
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(m.name).font(.subheadline.weight(.medium)).foregroundStyle(CK.ink).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 2)
                    Text("\(Int((min(m.level, 1) * 100).rounded()))%").font(.ckFixed(13)).foregroundStyle(CK.ink2)
                }
                HStack(spacing: 3) {
                    ForEach(0..<10, id: \.self) { i in
                        Capsule().fill(i < gym ? AnyShapeStyle(CK.amber) : i < lit ? AnyShapeStyle(CK.sky) : AnyShapeStyle(CK.track))
                            .frame(height: 4)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }
}

extension EdzesFulMuscle {
    /// The group on the body map: its tokens, how used up it is, and how much of that the gym carried.
    var ckMark: CKBodyMark {
        CKBodyMark(muscles: tokens, level: level, firstShare: Double(gymShare) / Double(max(1, gymShare + sportShare)))
    }
}

// MARK: - deep — the body map

/// **Izmok** opened up (`mezo-r36n9.436`): the representative detail page of Edzés. The week's muscle load as one
/// star chart of the body, front and back; under it every group ranked by how used up it is, and a tap lights that
/// group on the body. The same numbers the page shows — nothing new is measured here.
struct CKMusclePage: View {
    let muscles: [EdzesFulMuscle]
    let onBack: () -> Void
    @State private var selected: String?
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var ranked: [EdzesFulMuscle] { muscles.sorted { $0.level > $1.level } }
    private var fresh: [EdzesFulMuscle] { muscles.filter { $0.level < 0.34 } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CK.section) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Izmok terhelése").ckLabel(CK.amber).accessibilityAddTraits(.isHeader)
                    Text(headline).font(.ckDisplay(28, .light, relativeTo: .title)).foregroundStyle(CK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 14) { legend("terem", CK.amber); legend("sport", CK.sky); legend("pihent", CK.ink.opacity(0.25)) }
                }
                CKBodyMap(marks: muscles.map(\.ckMark), first: CK.amber, second: CK.sky,
                          selected: muscles.first { $0.id == selected }?.tokens ?? [])
                    .frame(maxWidth: .infinity).frame(height: 360)
                    .padding(.vertical, 8)
                    .animation(CK.motion(CK.component, reduce: reduce), value: selected)
                VStack(alignment: .leading, spacing: 14) {
                    CKSectionHead("Csoportonként", detail: "koppints, és a testen is látod")
                    VStack(spacing: 0) {
                        ForEach(Array(ranked.enumerated()), id: \.element.id) { i, m in
                            if i > 0 { Rectangle().fill(CK.hairline).frame(height: 1).padding(.leading, 16) }
                            Button { selected = selected == m.id ? nil : m.id } label: { row(m) }
                                .buttonStyle(CKPressStyle())
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(m.accessibility)
                                .accessibilityAddTraits(selected == m.id ? [.isButton, .isSelected] : .isButton)
                                .accessibilityHint("Kiemeli a testen")
                        }
                    }
                    .ckPanel()
                }
                Text("A sáv azt mutatja, mennyire terhelt most az izom: ahogy pihen, napról napra fogy. A színe elárulja, honnan jött: teremből vagy sportból.")
                    .ckBody().fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CK.margin)
            .padding(.top, CK.hit + 18)
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background { CKSky(hue: CK.amber, seed: 17) }
        .overlay(alignment: .topLeading) {
            CKIconButton("chevron.left", label: "Vissza", action: onBack).padding(.leading, CK.margin - 6).padding(.top, 4)
        }
    }

    /// The page's one sentence: the most used-up group, and how many are rested.
    private var headline: String {
        guard let top = ranked.first, top.level > 0 else { return "Ezen a héten még nincs terhelés." }
        let rested = fresh.count
        return "A legterheltebb most: \(top.name.lowercased())" + (rested > 0 ? ". \(rested) csoport kipihent." : ".")
    }

    private func legend(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 5) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption).foregroundStyle(CK.ink2) }
    }

    private func row(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        let lit = Int((max(0, min(1, m.level)) * 10).rounded())
        let gym = Int((Double(lit) * Double(m.gymShare) / Double(total)).rounded())
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(m.name).font(.body).foregroundStyle(CK.ink)
                    Spacer(minLength: 4)
                    Text("\(Int((min(m.level, 1) * 100).rounded()))%").font(.ckFixed(15)).foregroundStyle(selected == m.id ? CK.ink : CK.ink2)
                }
                HStack(spacing: 3) {
                    ForEach(0..<10, id: \.self) { i in
                        Capsule().fill(i < gym ? AnyShapeStyle(CK.amber) : i < lit ? AnyShapeStyle(CK.sky) : AnyShapeStyle(CK.track))
                            .frame(height: 4)
                    }
                }
            }
            Image(systemName: selected == m.id ? "scope" : "circle.dotted").font(.footnote).foregroundStyle(selected == m.id ? CK.amber : CK.ink3)
                .frame(width: 20)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(selected == m.id ? CK.amber.opacity(0.08) : .clear)
        .contentShape(Rectangle())
    }
}

// MARK: - loading

private struct CKEdzesLoading: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 12) { CKBone(width: 90, height: 10); CKBone(width: 220, height: 34); CKBone(width: 150, height: 12) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Circle().strokeBorder(CK.track, lineWidth: 5).frame(width: 104, height: 104)
            }
            HStack(spacing: 24) { ForEach(0..<3, id: \.self) { _ in CKBone(height: 36) } }
            CKBone(height: 50)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a mai edzésedet")
    }
}
