import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Fényasztal (mezo-r36n9.434): **Edzés** on the light table. `EdzesFulView` stays the pure page the Edzés room
/// feeds (model + actions); this is only its second composition: the muscle hologram on the stage with the week's loads
/// beside it, the doors to the rooms the tab owns, then today's workout, the mezociklus, the week and the muscles as a
/// wall of instruments. Every act is one of the old `EdzesFulActions`.
extension EdzesFulView {
    var faBody: some View { FAEdzesPage(model: model, actions: actions) }
}

private struct FAEdzesPage: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    @State private var arrived = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: Day, week

    private var selected: Date {
        model.week.first(where: \.isSelected).flatMap { faDate($0.date) } ?? Date()
    }

    private func mark(_ m: EdzesFulDay.Mark) -> FADayMark {
        switch m {
        case .done: .done
        case .planned: .planned
        case .missed: .missed
        case .rest: .dot
        }
    }

    private func sportMark(_ m: EdzesFulDay.Mark) -> FADayMark {
        switch m {
        case .done: .done
        case .planned: .planned
        case .missed: .missed
        case .rest: .none
        }
    }

    private var week: [FAWeekDay] {
        let by = Dictionary(model.week.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        return faWeek(of: selected, future: true,
                      mark: { by[$0].map { mark($0.gym) } ?? .none },
                      second: { by[$0].map { sportMark($0.sport) } ?? .none })
    }

    var body: some View {
        FAPage(page: "Edzés", day: selected, week: week,
               onPick: { actions.pickDay(maDayString($0)) },
               onWeek: { actions.pickDay(maDayString(faWeekStep(from: selected, by: $0, future: true))) },
               onCalendar: actions.calendar,
               controls: {
                   FAIconButton("slider.horizontal.3", label: "Mi van a termemben", action: actions.openSettings)
                       .accessibilityHint("Megnyitja a termed felszerelését")
               }) { proxy in
            stage(proxy)
            FADoors(doors: doors)
            VStack(spacing: FA.gap) {
                todayPanel.faArrive(0, shown: arrived)
                mezoPanel.faArrive(1, shown: arrived)
                weekPanels.faArrive(2, shown: arrived)
                musclesPanel.faArrive(3, shown: arrived)
            }
            .padding(.horizontal, FA.margin)
        }
        .task { arrived = true }
    }

    // MARK: Stage

    private var cardio: EdzesFulLoad? { model.loads.first { $0.title.lowercased().contains("kard") } }
    private var muscle: EdzesFulLoad? { model.loads.first { !$0.title.lowercased().contains("kard") } }

    /// The week's muscle load as the hologram's heat: each group's body-map tokens at the group's level. Nothing invented.
    private var heat: [NKBodyHeat] {
        model.muscles.flatMap { m in m.tokens.map { NKBodyHeat(muscle: $0, level: m.level) } }
    }

    private var topMuscleToken: String? {
        model.muscles.max { $0.level < $1.level }.flatMap { $0.level > 0 ? $0.tokens.first : nil }
    }

    private func stage(_ proxy: ScrollViewProxy) -> some View {
        let t = model.today
        let loading = t.kind == .loading
        return FAHoloStage(left: [loadCallout("cardio", "Kardió terhelés", cardio, UnitPoint(x: 0.3, y: 0.32),
                                              anchor: FAMuscleHolo.anchor("chest-mid")),
                                  loadCallout("izom", "Izom terhelés", muscle, UnitPoint(x: 0.3, y: 0.45),
                                              anchor: topMuscleToken.flatMap { FAMuscleHolo.anchor($0) })],
                           right: [weekSessionsCallout, todayCallout(t, proxy)],
                           waiting: loading) {
            FAMuscleHolo(heat, sides: [.front, .back], paused: scenePhase != .active)
        }
        .padding(.horizontal, FA.margin)
    }

    private func loadCallout(_ id: String, _ title: String, _ l: EdzesFulLoad?, _ fallback: UnitPoint, anchor: UnitPoint?) -> FACallout {
        let top = Double(max(1, l?.top ?? 1))
        let band: ClosedRange<Double>? = l.flatMap { $0.status == .calibrating ? nil : (Double($0.low) / top)...(Double($0.high) / top) }
        return FACallout(id, title: title, value: l.map { "\($0.value)" },
                         tone: l.map(tone) ?? .nodata, fraction: l.map { min(Double($0.value) / top, 1) }, band: band,
                         anchor: anchor ?? fallback, voice: l.map(voiceText))
    }

    /// Heti edzések: the gym days of the week strip, kept against the ones planned or missed.
    private var weekSessionsCallout: FACallout {
        let done = model.week.filter { $0.gym == .done }.count
        let total = model.week.filter { $0.gym == .done || $0.gym == .planned || $0.gym == .missed }.count
        return FACallout("heti", title: "Heti edzések", value: total > 0 ? "\(done)" : "–", unit: total > 0 ? "/\(total)" : nil,
                         fraction: total > 0 ? Double(done) / Double(total) : nil,
                         anchor: FAMuscleHolo.anchor("quad") ?? UnitPoint(x: 0.7, y: 0.7),
                         voice: total > 0 ? "\(done) edzés kész, \(total)-ből" : "nincs tervezett edzés")
    }

    /// Mai edzés: the day's workout name under its start time; opens (scrolls to) the Mai edzés panel below.
    private func todayCallout(_ t: EdzesFulToday, _ proxy: ScrollViewProxy) -> FACallout {
        let time = t.facts.first { $0.label == "kezdés" }?.value
        let name: String? = t.kind == .loading || t.title.isEmpty ? nil : t.title
        return FACallout("mai", title: "Mai edzés", value: t.kind == .loading ? nil : (time ?? "ma"),
                         caption: name ?? (t.kind == .rest ? "pihenő" : nil),
                         glyph: name == nil && t.kind == .rest ? "moon.zzz" : nil,
                         anchor: UnitPoint(x: 0.7, y: 0.35),
                         hint: "A mai edzés részleteihez görget",
                         voice: t.kind == .rest ? "Pihenőnap" : nil,
                         action: t.kind == .loading ? nil : {
                             withAnimation(reduceMotion ? nil : FAMotion.nav) { proxy.scrollTo("mai", anchor: .top) }
                         })
    }

    private func statusWord(_ l: EdzesFulLoad) -> String {
        switch l.status {
        case .calibrating: "Tanulom"
        case .low: "Alacsony"
        case .optimal: "Optimális"
        case .high: "Magas"
        }
    }

    private func tone(_ l: EdzesFulLoad) -> FATone {
        switch l.status {
        case .optimal: .ok
        case .high, .low: .warm
        default: .normal
        }
    }

    /// The words the screen no longer writes: the status and the optimal band, for VoiceOver.
    private func voiceText(_ l: EdzesFulLoad) -> String {
        l.status == .calibrating ? "Még tanulom, kell néhány hét adat" : "\(statusWord(l)), optimális sáv \(l.low)–\(l.high)"
    }

    private static let months = ["január": "jan.", "február": "febr.", "március": "márc.", "április": "ápr.", "május": "máj.",
                                 "június": "jún.", "július": "júl.", "augusztus": "aug.", "szeptember": "szept.",
                                 "október": "okt.", "november": "nov.", "december": "dec."]

    /// „5 napos" / „január 22.-ig" → „5 nap" / „jan. 22.".
    private func compact(_ t: String) -> String {
        var r = t.replacingOccurrences(of: " napos", with: " nap")
        for (k, v) in Self.months { r = r.replacingOccurrences(of: k, with: v) }
        for suf in ["-ig", "-tól", "-től"] { r = r.replacingOccurrences(of: suf, with: "") }
        return r
    }

    // MARK: Doors

    private var doors: [FADoor] {
        var out: [FADoor] = []
        if let m = model.mezo {
            out.append(FADoor(id: "mezo", title: "Mezociklus", icon: "chart.bar", value: "\(m.week)/\(m.weeks)",
                              image: "fa-tile-mezo", hint: "Megnyitja a mezociklus részleteit", action: actions.openMezo))
        } else {
            out.append(FADoor(id: "mezo", title: "Mezociklus", icon: "calendar.badge.plus",
                              image: "fa-tile-mezo", hint: buildHint, action: actions.buildOrStart))
        }
        out.append(FADoor(id: "egyedi", title: "Egyedi edzés", icon: "dumbbell",
                          image: "fa-tile-egyedi", hint: "Megnyitja a saját edzéseidet", action: actions.customWorkout))
        out.append(FADoor(id: "sport", title: "Egyedi sport", icon: "figure.run",
                          image: "fa-tile-sport", hint: "Megnyitja a sportrögzítőt", action: actions.customSport))
        return out
    }

    private var buildHint: String { RutinFeature.enabled ? "Megnyitja a Rutin építését" : "Megnyitja a mezociklus építését" }

    // MARK: Mai edzés

    @ViewBuilder private var todayPanel: some View {
        let t = model.today
        if t.kind == .loading {
            FASkeletonPanel("Mai edzés", icon: "dumbbell", lines: 4)
                .accessibilityElement(children: .ignore).accessibilityLabel("A mai edzésed betöltése folyamatban")
                .id("mai")
        } else if t.showsPoster || model.mezo != nil || t.kind != .none {
            todayCard(t).id("mai")
        } else {
            // no mezociklus and nothing today: the build panel below says it all
            Color.clear.frame(height: 0).id("mai")
        }
    }

    private func todayIcon(_ t: EdzesFulToday) -> String {
        switch t.kind {
        case .rest: "moon.zzz"
        case .sport: "figure.volleyball"
        case .done, .past: "checkmark"
        default: "dumbbell"
        }
    }

    private func todayCard(_ t: EdzesFulToday) -> some View {
        let label = t.label.isEmpty ? "Mai edzés" : t.label.prefix(1).uppercased() + t.label.dropFirst().lowercased()
        return FAPanel(label, icon: todayIcon(t), trailing: t.badge ?? model.ageText, style: .active) {
            VStack(alignment: .leading, spacing: 12) {
                if t.progress != nil { FAChip("Fut", icon: "play.fill", tone: .ok) }
                VStack(alignment: .leading, spacing: 4) {
                    Text(t.title).font(FAFont.display).foregroundStyle(FA.ink).fixedSize(horizontal: false, vertical: true)
                    if let sub = t.focus ?? t.line {
                        Text(sub).font(FAFont.body).foregroundStyle(FA.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                if !t.facts.isEmpty {
                    FAPair {
                        fact(t.facts[0])
                    } right: {
                        if t.facts.count > 1 { fact(t.facts[1]) }
                        if t.facts.count > 2 { fact(t.facts[2]) }
                    }
                }
                if let p = t.progress {
                    FAProgress(min(max(p, 0), 1), tone: .ok, height: 5)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(Int((p * 100).rounded())) százalék megvan")
                }
                acts(t)
            }
        }
    }

    /// One fact as an icon and its value; the label words go to VoiceOver.
    private func fact(_ f: EdzesFulFact) -> some View {
        let icon: String
        switch f.label.lowercased() {
        case "kezdés": icon = "clock"
        case "kb. hossz": icon = "timer"
        case "gyakorlat": icon = "list.bullet"
        default: icon = "circle.fill"
        }
        return HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 13)).foregroundStyle(FA.ink3).accessibilityHidden(true)
            Text(f.value).font(FAFont.num(17, .regular, relativeTo: .body)).monospacedDigit().foregroundStyle(FA.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(f.label): \(f.value)")
    }

    @ViewBuilder private func acts(_ t: EdzesFulToday) -> some View {
        VStack(spacing: 8) {
            switch t.primary {
            case .start:
                Button { FAHaptics.tap(); actions.start() } label: { Label("Indítás", systemImage: "play.fill") }
                    .buttonStyle(.fa(.primary, wide: true)).accessibilityHint("Megnyitja az edzés eligazítását")
            case .resume:
                Button { FAHaptics.tap(); actions.start() } label: { Label("Folytatom", systemImage: "play.fill") }
                    .buttonStyle(.fa(.primary, wide: true)).accessibilityHint("Folytatja a megkezdett edzést")
            case .result:
                Button { FAHaptics.tap(); actions.result() } label: { Label("Eredmény", systemImage: "medal") }
                    .buttonStyle(.fa(.secondary, wide: true))
                    .accessibilityLabel("Megnézem a mai eredményt").accessibilityHint("Megnyitja az eredményoldalt")
            case .none:
                EmptyView()
            }
            if t.canPickOtherDay || t.movement || t.canTakeToday {
                HStack(spacing: 8) {
                    if t.canPickOtherDay {
                        FAIconButton("arrow.left.arrow.right", label: t.primary == .none ? "Másik napot csinálok ma" : "Másik nap") {
                            FAHaptics.tap(); actions.otherDay()
                        }
                        .accessibilityHint("Másik edzésnapot választasz mára")
                    }
                    if t.movement {
                        FAIconButton("figure.mixed.cardio", label: "Aznapi mozgás") { FAHaptics.tap(); actions.movement() }
                            .accessibilityHint("Megnyitja az aznapi mozgás oldalt")
                    }
                    if t.canTakeToday {
                        Button { FAHaptics.tap(); actions.takeToday() } label: { Label("Mégis ma", systemImage: "arrow.uturn.backward") }
                            .buttonStyle(.fa(.ghost, wide: true)).accessibilityLabel("Mégis a mai napot csinálom")
                    }
                    if !t.canTakeToday { Spacer(minLength: 0) }
                }
            }
        }
    }

    // MARK: Mezociklus

    @ViewBuilder private var mezoPanel: some View {
        Group {
            if let m = model.mezo { mezoCard(m) } else { buildCard }
        }
        .id("mezo")
    }

    private func mezoCard(_ m: EdzesFulMezo) -> some View {
        let deload = Set(m.phases.enumerated().filter { $0.element == "Pihenőhét" }.map(\.offset))
        return Button { FAHaptics.tap(); actions.openMezo() } label: {
            FAPanel("Mezociklus", icon: "chart.bar", arrow: true) {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(m.title).font(FAFont.headline).foregroundStyle(FA.ink).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        let sub = [m.split, m.dateText].compactMap { $0 }.map(compact).filter { !$0.isEmpty }.joined(separator: " · ")
                        if !sub.isEmpty { Text(sub).font(FAFont.caption).foregroundStyle(FA.ink2).multilineTextAlignment(.leading) }
                    }
                    FABars(m.loads.map { Optional($0) }, highlight: m.week - 1, dashed: deload, maxValue: 1, spacing: 5)
                        .frame(height: 64)
                    FASegments(total: m.weeks, done: max(0, m.week - 1), current: m.week - 1)
                        .accessibilityHidden(true)
                    HStack(spacing: 5) {
                        ForEach(Array(m.loads.indices), id: \.self) { i in
                            let n = i + 1
                            Text(n == m.week ? (m.phases[safe: i] ?? "\(n).") : "\(n).")
                                .font(FAFont.micro).foregroundStyle(n == m.week ? FA.light : FA.ink3)
                                .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity)
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(FAPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mezociklus: \(m.title), \(m.week). hét a \(m.weeks)-ből. \(m.phases[safe: m.week - 1] ?? "")")
        .accessibilityHint("Megnyitja a mezociklus részleteit")
        .accessibilityAddTraits(.isButton)
    }

    /// No running mezociklus: the one page where he builds a new one or starts one he has.
    private var buildCard: some View {
        FAPanel("Mezociklus", icon: "calendar.badge.plus") {
            VStack(alignment: .leading, spacing: 10) {
                Text(RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása")
                    .font(FAFont.headline).foregroundStyle(FA.ink).fixedSize(horizontal: false, vertical: true)
                Text(RutinFeature.enabled
                     ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
                     : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül.")
                    .font(FAFont.body).foregroundStyle(FA.ink2).fixedSize(horizontal: false, vertical: true)
                Button { FAHaptics.tap(); actions.buildOrStart() } label: {
                    Label(RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", systemImage: "plus")
                }
                .buttonStyle(.fa(.primary, wide: true)).accessibilityHint(buildHint)
            }
        }
    }

    // MARK: A heted

    private var weekPanels: some View {
        VStack(spacing: FA.gap) {
            if !model.loads.isEmpty {
                FAPanel("A heted", icon: "calendar.day.timeline.left") {
                    FAPair {
                        loadInstrument(cardio, name: "Kardió")
                    } right: {
                        loadInstrument(muscle, name: "Izom")
                    }
                    .padding(.horizontal, -4)
                }
            }
            sportPanel
        }
        .id("heted")
    }

    @ViewBuilder private func loadInstrument(_ l: EdzesFulLoad?, name: String) -> some View {
        if let l {
            let top = Double(max(1, l.top))
            VStack(spacing: 6) {
                Text(name).font(FAFont.title).foregroundStyle(FA.ink).lineLimit(1).minimumScaleFactor(0.7)
                FAGauge(value: min(Double(l.value) / top, 1),
                        band: l.status == .calibrating ? nil : (Double(l.low) / top)...(Double(l.high) / top),
                        tone: tone(l), lineWidth: 5) {
                    Text("\(l.value)").font(FAFont.num(30, .light, relativeTo: .title)).monospacedDigit()
                        .foregroundStyle(FA.ink).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 14)
                }
                .frame(maxWidth: 124)
                if l.status == .calibrating { Text("tanulom").faMicro(FA.ink2) }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(l.accessibility). \(voiceText(l))")
        }
    }

    private var sportPanel: some View {
        let s = model.sport
        return FAPanel("Sport a héten", icon: "figure.run") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    FAReadout("\(s.done)", unit: s.planned > 0 ? "/\(s.planned)" : nil, size: 34)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(s.planned > 0 ? "\(s.done) alkalom a \(s.planned)-ből" : "\(s.done) alkalom")
                    Spacer(minLength: 0)
                    FAIconButton("chevron.right", label: "Részletek") { FAHaptics.tap(); actions.openSport() }
                        .accessibilityHint("Megnyitja a Sport szobát")
                    FAIconButton("plus", label: "Rögzítés") { FAHaptics.tap(); actions.logSport() }
                        .accessibilityHint("Megnyitja a sportrögzítőt")
                }
                if s.planned > 0 {
                    FAProgress(min(Double(s.done) / Double(s.planned), 1), tone: .ok, height: 5).accessibilityHidden(true)
                }
                if s.rows.isEmpty {
                    Text("Nincs tervezve").font(FAFont.body).foregroundStyle(FA.ink2)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(s.rows.prefix(3)) { r in
                            FACheckRow(r.name, mark: r.done ? .ok : .idle, trailing: r.when)
                        }
                    }
                }
            }
        }
    }

    // MARK: Izmok

    @Environment(\.dynamicTypeSize) private var typeSize

    private var musclesPanel: some View {
        FAPanel("Izmok terhelése", icon: "figure.strengthtraining.traditional") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    legend("terem", FA.light)
                    legend("sport", FA.second)
                }
                if model.muscles.isEmpty {
                    Text("Még nincs terhelés")
                        .font(FAFont.body).foregroundStyle(FA.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .leading),
                                             count: typeSize.isAccessibilitySize ? 1 : 2), alignment: .leading, spacing: 16) {
                        ForEach(model.muscles) { muscleRow($0) }
                    }
                }
            }
        }
        .id("izmok")
    }

    private func legend(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 4) { Circle().fill(c).frame(width: 7, height: 7); Text(t).faMicro(FA.ink2) }
            .accessibilityHidden(true)
    }

    private func muscleRow(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        let gymPart = Double(m.gymShare) / Double(total)
        return HStack(alignment: .center, spacing: 8) {
            VKMuscleMark(muscles: m.tokens, level: 1, first: FA.light, second: FA.second, firstShare: gymPart, crop: true)
                .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(m.name).font(FAFont.title).foregroundStyle(FA.ink).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(Int((min(m.level, 1) * 100).rounded())) %").font(FAFont.caption).monospacedDigit()
                    .foregroundStyle(FA.ink2).lineLimit(1).minimumScaleFactor(0.7)
                segments(used: m.level, gymPart: gymPart)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }

    /// Ten pills: the used part lit, the gym first and the sport after it, the rested part dim.
    private func segments(used: Double, gymPart: Double) -> some View {
        let lit = Int((max(0, min(1, used)) * 10).rounded())
        let gym = Int((Double(lit) * gymPart).rounded())
        return HStack(spacing: 2) {
            ForEach(0..<10, id: \.self) { i in
                Capsule().fill(i < gym ? FA.light : i < lit ? FA.second : FA.track).frame(height: 6)
            }
        }
    }
}
