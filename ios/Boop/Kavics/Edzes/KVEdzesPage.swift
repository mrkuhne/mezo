import SwiftUI
import BoopDesign
import BoopCore

/// **Edzés** in the Kavics look (`mezo-r36n9.435`, brief „Mit edzek, hogy fejlődöm?”): the same `EdzesFulModel` and
/// `EdzesFulActions` the room builds for the old face, drawn on the ivory ground. Glance: today's workout in all its
/// variants. Explore: the mezociklus (or the Rutin builder), the two free doors, the week's load and the sport.
/// Deep: the eight muscle groups. The room (`EdzesRoom`) still owns every sheet, cover and timing guard.
struct KVEdzesPage: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    @Environment(KVShell.self) private var kvShell: KVShell?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var today: String { model.week.first(where: \.isToday)?.date ?? EdzesFulBuild.ymd(Date()) }
    private var selected: String { model.week.first(where: \.isSelected)?.date ?? today }
    private var isToday: Bool { selected == today }

    var body: some View {
        #if DEBUG
        ScrollViewReader { proxy in
            page.task {
                // simulator review: `-edzesFulScroll loads|muscles|bottom` (the old flag)
                guard let to = UserDefaults.standard.string(forKey: "edzesFulScroll") else { return }
                try? await Task.sleep(for: .milliseconds(900))
                withAnimation(.easeInOut(duration: 0.4)) { proxy.scrollTo(to, anchor: to == "bottom" ? .bottom : .top) }
            }
        }
        #else
        page
        #endif
    }

    private var page: some View {
        KVPage(head: head,
               onPickDay: { pick($0) },
               onWeek: { delta in pick(EdzesFulBuild.shifted(selected, days: 7 * delta)) },
               onCalendar: { actions.calendar() },
               onToday: { pick(today) }) {
            VStack(alignment: .leading, spacing: 0) {
                hero.kvArrive(0)
                program.kvArrive(1)
                free.kvArrive(2)
                week.kvArrive(3).id("loads")
                muscles.kvArrive(4).id("muscles")
                Color.clear.frame(height: 1).id("bottom")
            }
            .padding(.top, KV.s8)
        }
        .kvFollowDay(mine: isToday ? nil : selected) { day in pick(day ?? today) }
        .onChange(of: selected) { _, now in kvShell?.day = now == today ? nil : now }
    }

    /// The page's own pick; the shared day follows in `onChange` (every route — strip, swipe, calendar — ends here).
    private func pick(_ ymd: String) { if ymd != selected { actions.pickDay(ymd) } }

    // MARK: Header and the week strip

    private var head: KVHead {
        let date = KVDates.date(selected) ?? Date()
        let days = Dictionary(model.week.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        var strip = KVDates.week(selected: selected, today: today, futureOpen: true,
            mark: { id in
                guard let d = days[id] else { return .none }
                switch d.gym { case .done: return .done; case .planned: return .planned; case .missed: return .missed; case .rest: return .dot }
            },
            word: { id, _ in
                guard let d = days[id] else { return "" }
                var words: [String] = []
                switch d.gym { case .done: words.append("edzés megvolt"); case .planned: words.append("edzés tervezve")
                case .missed: words.append("edzés kimaradt"); case .rest: break }
                switch d.sport { case .done: words.append("sport megvolt"); case .planned: words.append("sport tervezve")
                case .missed: words.append("sport kimaradt"); case .rest: break }
                return words.joined(separator: ", ")
            })
        for i in strip.indices {
            guard let d = days[strip[i].id] else { continue }
            switch d.sport {
            case .done: strip[i].lane = KVHue.mist.strong
            case .planned: strip[i].lane = KVHue.mist.soft
            case .missed: strip[i].lane = KVHue.brick.soft
            case .rest: strip[i].lane = nil
            }
        }
        return KVHead(tab: .edzes, dateTitle: KVDates.title(date), dateShort: KVDates.short(date), isToday: isToday, week: strip)
    }

    // MARK: 0 · today's workout

    @ViewBuilder private var hero: some View {
        let t = model.today
        if t.kind == .loading {
            KVEdzesLoadingHero().padding(.horizontal, KV.margin)
        } else if model.mezo != nil || t.kind != .none {
            KVEdzesHero(today: t, ageText: model.ageText, isToday: isToday, actions: actions)
                .padding(.horizontal, KV.margin)
        }
    }

    // MARK: 01 · program

    private var program: some View {
        VStack(alignment: .leading, spacing: 0) {
            KVSectionLabel(index: 1, title: "Program", hue: .clay) {
                Button(action: actions.openSettings) {
                    HStack(spacing: 4) {
                        Text("Termem").font(KVType.callout)
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(KVHue.clay.ink)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.kvPress)
                .accessibilityLabel("Mi van a termemben")
                .accessibilityHint("Megnyitja a terem eszközeinek beállítását.")
            }
            Group {
                if let mezo = model.mezo {
                    KVEdzesMezoCard(mezo: mezo, onOpen: actions.openMezo)
                } else {
                    KVEdzesBuildCard(onOpen: actions.buildOrStart)
                }
            }
            .padding(.horizontal, KV.margin)
        }
    }

    // MARK: 02 · free

    private var free: some View {
        VStack(alignment: .leading, spacing: 0) {
            KVSectionLabel(index: 2, title: "Szabadon", hue: .clay)
            let cards = Group {
                KVEdzesFreeTile(title: "Egyedi edzés", line: "Egy saját edzésed, a blokkon kívül.", cta: "Választok",
                                hue: .clay, action: actions.customWorkout) { KVIcon(glyph: .edzes, size: 24) }
                KVEdzesFreeTile(title: "Egyedi sport", line: "Futás, röplabda, bármi, amit mozogtál.", cta: "Rögzítem",
                                hue: .mist, action: actions.customSport) {
                    Image(systemName: "figure.run").font(.system(size: 21, weight: .regular))
                }
            }
            if typeSize.isAccessibilitySize {
                VStack(spacing: KV.s12) { cards }.padding(.horizontal, KV.margin)
            } else {
                HStack(alignment: .top, spacing: KV.s12) { cards }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, KV.margin)
            }
        }
    }

    // MARK: 03 · the week

    private var week: some View {
        VStack(alignment: .leading, spacing: 0) {
            KVSectionLabel(index: 3, title: "A heted", hue: .clay)
            VStack(alignment: .leading, spacing: KV.s12) {
                if !model.loads.isEmpty {
                    if typeSize.isAccessibilitySize {
                        VStack(spacing: KV.s12) { ForEach(model.loads) { KVEdzesLoadTile(load: $0) } }
                    } else {
                        HStack(alignment: .top, spacing: KV.s12) { ForEach(model.loads) { KVEdzesLoadTile(load: $0) } }
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                KVEdzesSportCard(sport: model.sport, onDetails: actions.openSport, onLog: actions.logSport)
            }
            .padding(.horizontal, KV.margin)
        }
    }

    // MARK: 04 · muscles

    private var muscles: some View {
        VStack(alignment: .leading, spacing: 0) {
            KVSectionLabel(index: 4, title: "Izmok terhelése", hue: .clay) {
                HStack(spacing: 10) {
                    legend("terem", .clay)
                    legend("sport", .mist)
                }
                .accessibilityHidden(true)
            }
            KVEdzesMuscles(muscles: model.muscles)
                .padding(.horizontal, KV.margin)
        }
    }

    private func legend(_ text: String, _ hue: KVHue) -> some View {
        HStack(spacing: 4) {
            Circle().fill(hue.strong).frame(width: 7, height: 7)
            Text(text).font(KVType.caption).foregroundStyle(KV.ink3)
        }
    }
}

// MARK: - The hero

/// Today's workout (or rest, sport, done …) as the page's one hero. Raised while it is today's (it acts), flat when
/// another day is read.
private struct KVEdzesHero: View {
    let today: EdzesFulToday
    let ageText: String?
    let isToday: Bool
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var running: Bool { today.progress != nil }
    private var showsArt: Bool { !running && !typeSize.isAccessibilitySize }

    private var labelText: String { [today.label, today.badge].compactMap { $0 }.joined(separator: " · ") }

    private var sub: String? { today.focus ?? today.line }

    var body: some View {
        VStack(alignment: .leading, spacing: KV.s16) {
            HStack(alignment: .top, spacing: KV.s12) {
                head
                if showsArt {
                    KVHeroArt(name: "kv-hero-edzes", hue: .clay, height: 104)
                        .frame(width: 104, height: 104)
                }
            }
            if let p = today.progress { progress(p) }
            if !today.facts.isEmpty { facts }
            actionsBlock
            if let ageText {
                Text(ageText).font(KVType.caption).foregroundStyle(KV.ink3)
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if isToday { KVRaisedShape(radius: KV.rCard, tint: KVHue.clay.tint) }
            else { RoundedRectangle(cornerRadius: KV.rCard, style: .continuous).fill(KVHue.clay.tint) }
        }
        .animation(KVMotion.pick(KVMotion.component, reduce: reduceMotion), value: today)
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if today.kind == .done {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(KVHue.clay.ink)
                }
                if today.kind == .unreachable {
                    Image(systemName: "wifi.slash").font(.system(size: 11, weight: .semibold)).foregroundStyle(KVHue.brick.ink)
                }
                Text(labelText).kvLabel(KVHue.clay.ink).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                if running { KVChip(text: "Fut", hue: .clay) }
            }
            Text(today.title).font(KVType.title).foregroundStyle(KV.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let sub {
                Text(sub).font(KVType.body).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func progress(_ p: Double) -> some View {
        let text = "\(Int((p * 100).rounded())) %"
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                KVNumber(text: text, font: KVType.numL)
                Text("megvan").font(KVType.callout).foregroundStyle(KV.ink2)
            }
            KVTrack(value: p, hue: .clay, height: 10)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Int((p * 100).rounded())) százalék megvan")
    }

    private var facts: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: KV.s12) { ForEach(today.facts) { KVFact(label: $0.label, value: $0.value) } }
            } else {
                HStack(alignment: .top, spacing: KV.s12) { ForEach(today.facts) { KVFact(label: $0.label, value: $0.value) } }
            }
        }
    }

    @ViewBuilder private var actionsBlock: some View {
        VStack(alignment: .leading, spacing: KV.s8) {
            switch today.primary {
            case .start:
                KVPillButton(title: "Indítás", kind: .primary, symbol: "play.fill", wide: true, action: actions.start)
            case .resume:
                KVPillButton(title: "Folytatom", kind: .primary, symbol: "play.fill", wide: true, action: actions.start)
            case .result:
                KVPillButton(title: "Megnézem a mai eredményt", kind: .secondary, symbol: "medal", wide: true,
                             action: actions.result)
            case .none:
                EmptyView()
            }
            let quiet = today.primary != .none
            ViewThatFits(in: .horizontal) {
                HStack(spacing: KV.s8) { extras(quiet) }
                VStack(alignment: .leading, spacing: KV.s4) { extras(quiet) }
            }
        }
    }

    /// „Másik nap”, „Aznapi mozgás”, „Mégis a mai napot csinálom” — quiet next to a primary action, raised without one.
    @ViewBuilder private func extras(_ quiet: Bool) -> some View {
        let kind: KVPillButton.Kind = quiet ? .quiet : .secondary
        if today.canPickOtherDay {
            KVPillButton(title: today.primary == .none ? "Másik napot csinálok ma" : "Másik nap", kind: kind,
                         symbol: "arrow.left.arrow.right", hue: .clay, action: actions.otherDay)
        }
        if today.movement {
            KVPillButton(title: "Aznapi mozgás", kind: kind, symbol: "figure.mixed.cardio", hue: .clay,
                         action: actions.movement)
        }
        if today.canTakeToday {
            KVPillButton(title: "Mégis a mai napot csinálom", kind: .quiet, hue: .clay, action: actions.takeToday)
        }
    }
}

/// The day's card while the plan loads.
private struct KVEdzesLoadingHero: View {
    var body: some View {
        VStack(alignment: .leading, spacing: KV.s16) {
            KVBone(width: 120, height: 11)
            KVBone(width: 220, height: 28, radius: 10)
            KVBone(width: 150)
            HStack(spacing: KV.s16) { KVBone(height: 34, radius: 10); KVBone(height: 34, radius: 10); KVBone(height: 34, radius: 10) }
            KVBone(height: 48, radius: 24)
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KVHue.clay.tint)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a mai edzésedet")
    }
}

// MARK: - 01 · program

/// The running mezociklus: one raised card that opens the list.
private struct KVEdzesMezoCard: View {
    let mezo: EdzesFulMezo
    let onOpen: () -> Void

    private func phase(_ i: Int) -> String? { mezo.phases.indices.contains(i) ? mezo.phases[i] : nil }
    private var deloads: Set<Int> { Set(mezo.phases.indices.filter { mezo.phases[$0] == "Pihenőhét" }) }
    private var meta: String { [mezo.split, mezo.dateText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ") }

    var body: some View {
        KVCardButton(action: onOpen) {
            VStack(alignment: .leading, spacing: KV.s12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Mezociklus · \(mezo.week). hét / \(mezo.weeks)").kvLabel(KVHue.clay.ink)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(KV.ink3)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(mezo.title).font(KVType.headline).foregroundStyle(KV.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if !meta.isEmpty {
                        Text(meta).font(KVType.callout).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                KVMiniBars(values: mezo.loads.map { Optional($0) }, highlight: mezo.week - 1, hue: .clay, dashed: deloads)
                    .frame(height: 64)
                    .padding(.top, 4)
                if let now = phase(mezo.week - 1) {
                    HStack(spacing: 6) {
                        Text("Most: \(now)").font(KVType.caption).foregroundStyle(KV.ink2)
                        if !deloads.isEmpty {
                            Text("· szaggatott = pihenőhét").font(KVType.caption).foregroundStyle(KV.ink3)
                        }
                    }
                }
            }
            .padding(KV.s20)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mezociklus: \(mezo.title), \(mezo.week). hét a \(mezo.weeks)-ből. \(phase(mezo.week - 1) ?? "")")
        .accessibilityHint("Megnyitja a mezociklus részleteit")
        .accessibilityAddTraits(.isButton)
    }
}

/// No running mezociklus: the card that builds one.
private struct KVEdzesBuildCard: View {
    let onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            KVIcon(glyph: .edzes, size: 26).foregroundStyle(KVHue.clay.ink)
            Text("Mezociklus").kvLabel(KVHue.clay.ink)
            Text(RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása")
                .font(KVType.title).foregroundStyle(KV.ink).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(RutinFeature.enabled
                 ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
                 : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül.")
                .font(KVType.body).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
            KVPillButton(title: RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", kind: .primary,
                         symbol: "plus", action: onOpen)
                .padding(.top, KV.s4)
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KV.well.opacity(0.55))
    }
}

// MARK: - 02 · free

private struct KVEdzesFreeTile<Icon: View>: View {
    let title: String
    let line: String
    let cta: String
    let hue: KVHue
    let action: () -> Void
    @ViewBuilder var icon: () -> Icon

    var body: some View {
        KVCardButton(radius: KV.rTile, tint: hue.tint, action: action) {
            VStack(alignment: .leading, spacing: 6) {
                icon().foregroundStyle(hue.ink).frame(height: 28, alignment: .leading)
                Text(title).font(KVType.bodyStrong).foregroundStyle(KV.ink).padding(.top, 4)
                Text(line).font(KVType.caption).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                HStack(spacing: 4) {
                    Text(cta).font(KVType.callout)
                    Image(systemName: "arrow.right").font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(hue.ink)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityHint(line)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - 03 · the week

/// Kardió or Izom terhelés: read-only, so a flat tile with the inlaid ring.
private struct KVEdzesLoadTile: View {
    let load: EdzesFulLoad

    private var word: String {
        switch load.status { case .calibrating: "Tanulom"; case .low: "Alacsony"; case .optimal: "Optimális"; case .high: "Magas" }
    }
    private var wordColor: Color {
        switch load.status {
        case .calibrating: KV.ink3
        case .low: KV.ink2
        case .optimal: KVHue.sage.ink
        case .high: KVHue.brick.ink
        }
    }
    private var footer: String {
        load.status == .calibrating ? "Még tanulom, kell néhány hét adat" : "Optimális sáv: \(load.low)–\(load.high)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            Text("\(load.title) terhelés").kvLabel(KV.ink2).fixedSize(horizontal: false, vertical: true)
            KVRing(value: load.value > 0 ? Double(load.value) / Double(max(1, load.top)) : nil,
                   hue: load.status == .high ? .brick : .clay, size: 84) {
                Text("\(load.value)").font(KVType.numM).foregroundStyle(KV.ink)
            }
            .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 3) {
                Text(word).font(KVType.bodyStrong).foregroundStyle(wordColor)
                Text(footer).font(KVType.caption).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .kvFlat(radius: KV.rTile, tint: KV.surfaceLo)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(load.accessibility)
    }
}

/// „Sport a héten”: this week's sport rows, the way to the Sport room and the way to log one.
private struct KVEdzesSportCard: View {
    let sport: EdzesFulSport
    let onDetails: () -> Void
    let onLog: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: KV.s16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Sport a héten").kvLabel(KVHue.mist.ink)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    KVNumber(text: "\(sport.done)", font: KVType.numXL)
                    Text(sport.planned > 0 ? "/ \(sport.planned) alkalom" : "alkalom")
                        .font(KVType.callout).foregroundStyle(KV.ink2)
                }
                .accessibilityElement(children: .combine)
            }
            if sport.rows.isEmpty {
                Text("Ezen a héten nincs tervezett sport.").font(KVType.body).foregroundStyle(KV.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(sport.rows.prefix(3).enumerated()), id: \.element.id) { i, r in
                        if i > 0 { KVHair() }
                        HStack(spacing: 12) {
                            Image(systemName: r.done ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 18, weight: .regular))
                                .foregroundStyle(r.done ? KVHue.sage.strong : KV.ink3)
                            Text(r.name).font(KVType.body).foregroundStyle(KV.ink)
                            Spacer(minLength: 8)
                            Text(r.when).font(KVType.caption).foregroundStyle(KV.ink2).multilineTextAlignment(.trailing)
                        }
                        .frame(minHeight: 46)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(r.name), \(r.when), \(r.done ? "megvolt" : "tervezett")")
                    }
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: KV.s8) { buttons(wide: true) }
                VStack(spacing: KV.s8) { buttons(wide: true) }
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvRaised()
    }

    @ViewBuilder private func buttons(wide: Bool) -> some View {
        KVPillButton(title: "Részletek", kind: .secondary, symbol: "arrow.right", wide: wide, action: onDetails)
        KVPillButton(title: "Rögzítés", kind: .secondary, symbol: "plus", wide: wide, action: onLog)
    }
}

// MARK: - 04 · muscles

private struct KVEdzesMuscles: View {
    let muscles: [EdzesFulMuscle]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if muscles.isEmpty {
                Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
                    .font(KVType.body).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: KV.s16, alignment: .topLeading),
                                         count: typeSize.isAccessibilitySize ? 1 : 2),
                          alignment: .leading, spacing: KV.s20) {
                    ForEach(muscles) { row($0) }
                }
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KV.surfaceLo)
    }

    private func row(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        let pct = Int((min(m.level, 1) * 100).rounded())
        let lit = Int((max(0, min(1, m.level)) * 10).rounded())
        let gym = Int((Double(lit) * Double(m.gymShare) / Double(total)).rounded())
        return HStack(alignment: .center, spacing: 10) {
            VKMuscleMark(muscles: m.tokens, level: 1, first: KVHue.clay.strong, second: KVHue.mist.strong,
                         firstShare: Double(m.gymShare) / Double(total), crop: true)
                .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 4) {
                Text(m.name).font(KVType.bodyStrong).foregroundStyle(KV.ink).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(pct) %").font(KVType.numM).foregroundStyle(KV.ink2).lineLimit(1).minimumScaleFactor(0.8)
                    .contentTransition(.numericText())
                KVPills(count: 10, first: gym, second: max(0, lit - gym), hue: .clay, secondHue: .mist)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }
}
