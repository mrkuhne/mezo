import SwiftUI
import BoopCore
import BoopDesign

// The blocks of Ma in the Kavics look: section frame, Atlas' message, the three dials, the loading look, the day's
// bento and the day's arc. Data and actions come from the page; nothing here loads or decides anything new.

extension ScoreKind {
    /// Terhelés clay, Regeneráció sage, Alvás lavender (spec §3).
    var kvMaHue: KVHue {
        switch self { case .terheles: .clay; case .regeneracio: .sage; case .alvas: .lavender }
    }
}

/// A numbered section: the label, then what belongs to it.
struct KVMaSection<Content: View, Trailing: View>: View {
    let index: Int
    let title: String
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // the label carries the page margin itself; the page column already has it
            KVSectionLabel(index: index, title: title, hue: .sage, trailing: trailing)
                .padding(.horizontal, -KV.margin)
            content()
        }
    }
}

extension KVMaSection where Trailing == EmptyView {
    init(index: Int, title: String, @ViewBuilder content: @escaping () -> Content) {
        self.init(index: index, title: title, trailing: { EmptyView() }, content: content)
    }
}

private extension View {
    /// A raised tile that fills the room its row gives it (so two half tiles are equally tall).
    func kvMaFill(radius: CGFloat, tint: Color? = nil) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .kvRaised(radius: radius, tint: tint, lift: 0.8)
            .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

// MARK: - Atlas' message

/// The hero: Atlas' daily message on one sage card, the still life in the corner, the one action under it and the
/// quiet „tegnapodról” row.
struct KVMaHero: View {
    let title: String
    let text: String
    let time: String?
    var today = true
    /// The first sentence of yesterday's review, when it exists.
    var yesterday: String?
    let onOpen: () -> Void
    let onYesterday: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var spoken: String {
        "Atlas" + (time.map { ", " + (today ? "ma " : "") + $0 } ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: KV.s16) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: KV.s12) {
                    HStack(alignment: .top, spacing: KV.s12) {
                        VStack(alignment: .leading, spacing: KV.s12) {
                            HStack(spacing: 8) {
                                KVAtlasMark(size: 22)
                                if let time { Text(time).kvLabel(KV.ink2).lineLimit(1) }
                            }
                            Text(title).font(KVType.title).foregroundStyle(KV.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        if !typeSize.isAccessibilitySize {
                            KVHeroArt(name: "kv-hero-ma", hue: .sage, height: 100)
                                .frame(maxWidth: 104).padding(.trailing, -KV.s8)
                        }
                    }
                    Text(text).font(KVType.body).lineSpacing(3).foregroundStyle(KV.ink2)
                        .multilineTextAlignment(.leading).lineLimit(5).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.kvPress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(spoken). Atlas üzenete: \(title). \(text)")
            .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            .accessibilityAddTraits(.isButton)

            HStack {
                KVRoundButton(symbol: "bubble.left", label: "Beszéljük meg", hint: "Megnyitja a beszélgetést Atlasszal",
                              size: 52, primary: true, action: onOpen)
                Spacer(minLength: 0)
            }

            if let yesterday {
                KVHair()
                Button(action: onYesterday) {
                    HStack(spacing: 12) {
                        Image(systemName: "moon.stars").font(.system(size: 16, weight: .regular))
                            .foregroundStyle(KVHue.sage.ink).accessibilityHidden(true)
                        Text(yesterday).font(KVType.callout).foregroundStyle(KV.ink2).lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(KV.ink3)
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.kvPress)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Atlas a tegnapodról: \(yesterday)")
                .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
            }
        }
        .padding(KV.s20)
        .kvRaised(tint: KVHue.sage.tint)
    }
}

// MARK: - The three dials

/// Terhelés · Regeneráció · Alvás as three raised tiles with an inlaid ring each. At the largest text sizes the tiles
/// become rows.
struct KVMaDials: View {
    let rings: [ScoreRing]
    let waiting: Bool
    let enabled: Bool
    let onScore: (ScoreKind) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: KV.s12)) : AnyLayout(HStackLayout(alignment: .top, spacing: KV.s12))
        layout {
            ForEach(rings) { tile($0, stacked: stacked) }
        }
        .fixedSize(horizontal: false, vertical: !stacked)
    }

    /// Brick when the load is outside its target band; the other rings keep their hue.
    private func ringHue(_ ring: ScoreRing, _ hue: KVHue) -> KVHue {
        guard let band = ring.band, let p = ring.percent else { return hue }
        return band.contains(p) ? hue : .brick
    }

    private func tile(_ ring: ScoreRing, stacked: Bool) -> some View {
        let hue = ring.kind.kvMaHue
        let inner = (stacked ? AnyLayout(HStackLayout(spacing: KV.s16)) : AnyLayout(VStackLayout(spacing: KV.s8))) {
            KVRing(value: ring.fraction, hue: ringHue(ring, hue), size: 78, line: 9,
                   band: ring.band.map { Double($0.lowerBound) / 100...Double($0.upperBound) / 100 }) {
                Text(ring.percent.map { "\($0)" } ?? "–").font(KVType.numM).foregroundStyle(KV.ink)
                    .contentTransition(.numericText())
            }
            VStack(alignment: stacked ? .leading : .center, spacing: 3) {
                Text(ring.kind.title).font(KVType.callout).foregroundStyle(KV.ink).lineLimit(1).minimumScaleFactor(0.7)
                if waiting {
                    KVBone(width: 56, height: 10).padding(.top, 4)
                } else if ring.kind == .alvas {
                    Text(ring.caption).font(KVType.caption).foregroundStyle(KV.ink2)
                        .multilineTextAlignment(stacked ? .leading : .center)
                        .lineLimit(stacked ? 4 : 3).fixedSize(horizontal: false, vertical: true)
                }
            }
            if stacked { Spacer(minLength: 0) }
        }
        return Button { onScore(ring.kind) } label: {
            inner
                .padding(.vertical, KV.s16).padding(.horizontal, KV.s8)
                .frame(maxWidth: .infinity)
                .kvMaFill(radius: KV.rTile)
        }
        .buttonStyle(.kvPress)
        .vkZoomSource(ShellPage.score(ring.kind), radius: KV.rTile)
        .disabled(!enabled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
        .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Loading

/// While the first brief loads: the shape of what is coming (never made-up numbers).
struct KVMaSkeleton: View {
    var body: some View {
        VStack(spacing: KV.s12) {
            KVSkeletonCard(lines: 4)
            KVSkeletonCard(lines: 2)
            KVSkeletonCard(lines: 2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap betöltése folyamatban")
        .transition(.opacity)
    }
}

// MARK: - A mai napod

/// Kaja, Mozgás, Egészség as a bento: the food on a full-width tile, the other two side by side under it.
struct KVMaToday: View {
    let brief: Brief
    let kajaPoints: Int?
    let today: Bool
    let vitals: VitalsStore?
    let onKaja: () -> Void
    let onSport: () -> Void
    let onHealth: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        VStack(spacing: KV.s12) {
            KVMaFoodTile(brief: brief, points: kajaPoints, onOpen: onKaja)
                .vkZoomSource(ShellPage.room(RoomEntry(.fuel)), radius: KV.rCard)
            if today {
                (stacked ? AnyLayout(VStackLayout(spacing: KV.s12)) : AnyLayout(HStackLayout(alignment: .top, spacing: KV.s12))) {
                    KVMaSportTile(brief: brief, today: today, onOpen: onSport)
                    KVMaHealthTile(vitals: vitals, onOpen: onHealth)
                }
                .fixedSize(horizontal: false, vertical: !stacked)
            } else {
                KVMaSportTile(brief: brief, today: today, onOpen: onSport)
            }
        }
    }
}

/// Kaja: the score as an inlaid ring, the energy against the budget, the three macros.
private struct KVMaFoodTile: View {
    let brief: Brief
    let points: Int?
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let d = brief.day
        let kcalFraction = Double(d.kcalSoFar) / max(Double(d.kcalTarget), 1)
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: KV.s16) {
                HStack {
                    KVIcon(glyph: .etel, size: 22).foregroundStyle(KVHue.honey.ink).accessibilityHidden(true)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(KV.ink3)
                }
                HStack(spacing: KV.s16) {
                    KVRing(value: points.map { min(max(Double($0) / 100, 0), 1) } ?? min(max(kcalFraction, 0), 1),
                           hue: .honey, size: 72, line: 9) {
                        Text(points.map { "\($0)" } ?? "\(Int((min(max(kcalFraction, 0), 9.99) * 100).rounded()))%")
                            .font(KVType.numM).foregroundStyle(KV.ink).contentTransition(.numericText())
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(maThousands(d.kcalSoFar)).font(KVType.numM).foregroundStyle(KV.ink)
                                .contentTransition(.numericText())
                            Text("/ \(maThousands(d.kcalTarget)) kcal").font(KVType.caption).foregroundStyle(KV.ink2)
                        }
                        .lineLimit(1).minimumScaleFactor(0.7)
                        KVTrack(value: kcalFraction, hue: .honey)
                    }
                }
                macros(d)
            }
            .padding(KV.s20)
            .kvMaFill(radius: KV.rCard, tint: KVHue.honey.tint)
        }
        .buttonStyle(.kvPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kaja: \(d.kcalSoFar) a \(d.kcalTarget) kilokalóriából. Fehérje \(d.proteinG) gramm, szénhidrát \(d.carbsG) gramm, zsír \(d.fatG) gramm\(points.map { ". \($0) pont" } ?? "")")
        .accessibilityHint("Megnyitja az Étel fület")
        .accessibilityAddTraits(.isButton)
    }

    private func macros(_ d: Brief.Day) -> some View {
        let items: [(String, Int, Double, KVHue)] = [
            ("F", d.proteinG, Double(d.proteinG) / max(Double(d.proteinTarget), 1), .clay),
            ("Sz", d.carbsG, Double(d.carbsG) / max(Double(d.kcalTarget) * 0.5 / 4, 1), .honey),
            ("Zs", d.fatG, Double(d.fatG) / max(Double(d.kcalTarget) * 0.3 / 9, 1), .mist),
        ]
        let stacked = typeSize.isAccessibilitySize
        return (stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: KV.s12)) : AnyLayout(HStackLayout(alignment: .top, spacing: KV.s16))) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, m in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(m.0).font(KVType.label).foregroundStyle(m.3.ink)
                        Text("\(m.1) g").font(KVType.numS).foregroundStyle(KV.ink).contentTransition(.numericText())
                            .lineLimit(1).minimumScaleFactor(0.7)
                        if stacked { Spacer(minLength: 0) }
                    }
                    // the target sits at 80 % of the groove, so going past it is visible
                    KVTrack(value: min(m.2, 1.25) * 0.8, hue: m.3, height: 6, target: 0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// Mozgás: today's workout — or the first sport — with „Indítás” at hand on today's view, „Kész” when done.
private struct KVMaSportTile: View {
    let brief: Brief
    let today: Bool
    let onOpen: () -> Void

    private struct Item {
        let title: String; let detail: String; let time: String?; let done: Bool; let gym: Bool
        var count: Int? = nil
        var minutes: Int? = nil
    }

    private var item: Item? {
        let d = brief.day
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            let detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: " · ")
            return Item(title: s.title, detail: detail, time: s.time ?? s.plannedTime, done: s.done, gym: true,
                        count: s.exercises.isEmpty ? nil : s.exercises.count, minutes: minutes)
        }
        if let sp = d.sport.first {
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            return Item(title: SportKind(wire: sp.sport).name, detail: minutes.map { "\($0) perc" } ?? "", time: sp.time,
                        done: sp.done, gym: false, minutes: minutes)
        }
        return nil
    }

    private var accessibility: String {
        let d = brief.day
        var parts = ["Mozgás"]
        if let it = item { parts.append("\(it.title)\(it.time.map { ", \($0)" } ?? "")\(it.detail.isEmpty ? "" : ", \(it.detail)")\(it.done ? ", kész" : "")") }
        else { parts.append("ma pihenőnap") }
        if let steps = d.steps { parts.append("\(steps) lépés a \(d.stepsGoal)-ből") }
        return parts.joined(separator: ". ")
    }

    var body: some View {
        let d = brief.day
        let it = item
        VStack(alignment: .leading, spacing: KV.s12) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        KVIcon(glyph: .edzes, size: 22).foregroundStyle(KVHue.clay.ink).accessibilityHidden(true)
                        Spacer(minLength: 0)
                        if let t = it?.time { Text(t).font(KVType.numS).foregroundStyle(KV.ink2) }
                    }
                    Text(it?.title ?? "Ma pihenőnap").font(KVType.headline).foregroundStyle(KV.ink)
                        .multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.85)
                        .padding(.top, 4)
                    if let it, !it.detail.isEmpty {
                        HStack(spacing: 5) {
                            if it.gym, let n = it.count {
                                Image(systemName: "list.number").font(.system(size: 11, weight: .semibold))
                                Text("\(n)").font(KVType.caption)
                            }
                            if let m = it.minutes {
                                Image(systemName: "clock").font(.system(size: 11, weight: .semibold))
                                Text("\(m) p").font(KVType.caption)
                            }
                        }
                        .foregroundStyle(KV.ink2)
                    }
                    if let steps = d.steps {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 5) {
                                Image(systemName: "figure.walk").font(.system(size: 11, weight: .semibold))
                                Text(maThousands(steps)).font(KVType.caption)
                            }
                            .foregroundStyle(KV.ink2)
                            KVTrack(value: min(Double(steps) / Double(max(d.stepsGoal, 1)), 1.25) * 0.8, hue: .clay, height: 6,
                                    target: 0.8)
                        }
                        .padding(.top, 6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.kvPress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibility)
            .accessibilityHint("Megnyitja az Edzés fület")
            .accessibilityAddTraits(.isButton)
            Spacer(minLength: 0)
            if let it, it.done {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 24)).foregroundStyle(KVHue.sage.strong)
                    .frame(minHeight: 44).accessibilityLabel("Kész")
            } else if it != nil, today {
                HStack {
                    Spacer(minLength: 0)
                    KVRoundButton(symbol: "play.fill", label: "Indítás", hint: "Megnyitja az Edzés fület", size: 48,
                                  primary: true, action: onOpen)
                }
            }
        }
        .padding(KV.s16)
        .kvMaFill(radius: KV.rTile, tint: KVHue.clay.tint)
    }
}

/// Egészségfigyelő: how many of the watched values are in their usual range — with its four own states.
private struct KVMaHealthTile: View {
    let vitals: VitalsStore?
    let onOpen: () -> Void
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(MorningStore.self) private var morning: MorningStore?

    var body: some View {
        let today = vitals?.today.isEmpty == false ? vitals!.today : testDay(Date())
        let summary = maHealthSummary(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: morning?.brief, today: today),
                                      load: testLoad(vitals))
        let headline = summary.map { bodySummaryText($0).headline } ?? gapHeadline
        let sub = summary.map(maHealthSub) ?? gapSub
        let waiting = if summary == nil, case .loading = gap { true } else { false }
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: KV.s8) {
                KVIcon(glyph: .test, size: 22).foregroundStyle(KVHue.lavender.ink).accessibilityHidden(true)
                if let summary {
                    KVRing(value: Double(summary.normal) / Double(max(summary.checked, 1)),
                           hue: summary.off.isEmpty ? .lavender : .brick, size: 64, line: 8) {
                        Text("\(summary.normal)/\(summary.checked)").font(KVType.numS).foregroundStyle(KV.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(.vertical, 4)
                }
                if waiting {
                    VStack(alignment: .leading, spacing: 10) { KVBone(width: 110, height: 16); KVBone(width: 130, height: 11) }
                        .padding(.top, 6)
                } else {
                    // half-width tile: the verdict reads as a line, not a headline (the Test page carries the big one)
                    Text(headline).font(KVType.bodyStrong).foregroundStyle(KV.ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    if summary == nil {
                        Text(sub).font(KVType.caption).foregroundStyle(KV.ink2)
                            .multilineTextAlignment(.leading).lineLimit(4)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(KV.s16)
            .kvMaFill(radius: KV.rTile, tint: KVHue.lavender.tint)
        }
        .buttonStyle(.kvPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészségfigyelő: \(headline). \(sub)")
        .accessibilityHint("Megnyitja a Test fület")
        .accessibilityAddTraits(.isButton)
        // the scale's values count too: read the Súly snapshot once, after the page has settled (never at launch itself)
        .task(id: suly != nil) {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await suly?.load()
        }
    }

    /// Why there is no summary: still loading, no Health data, no measurement from last night yet, or still learning.
    private enum Gap { case loading, unavailable, noMeasurement, learning(have: Int) }

    private var gap: Gap {
        guard let vitals, vitals.loaded else { return .loading }
        if vitals.unavailable { return .unavailable }
        let watched = VitalKind.watched.compactMap { vitals.readings[$0] }
        if watched.contains(where: { $0.normal != nil }) { return .noMeasurement }
        if let have = watched.compactMap(\.calibrating?.have).max() { return .learning(have: have) }
        return .unavailable
    }

    private var gapHeadline: String {
        switch gap {
        case .loading: "Betöltöm…"
        case .unavailable: "Nem látom az Egészség adataidat"
        case .noMeasurement: "Az éjszakáról még nincs mérés"
        case .learning: "Még tanulom a szokásodat"
        }
    }

    private var gapSub: String {
        switch gap {
        case .loading: "Az Egészség adataidat olvasom."
        case .unavailable: "Ha az óra és az Egészség app adatot ad, itt látod."
        case .noMeasurement: "Ha az óra szinkronizált, itt látod, a szokásos tartományban vagy-e."
        case .learning(let have): "\(have)/\(vitalsDaysNeeded) nap — egy hét után látom, mi a szokásos."
        }
    }
}

// MARK: - A nap íve

extension TimelineEntry.Kind {
    var kvHue: KVHue {
        switch self {
        case .sleep, .bedtime: .lavender
        case .checkin: .sage
        case .meal: .honey
        case .workout, .sport: .clay
        }
    }
}

/// The day's arc: a thin line with a dot per event, time, title, detail. Read-only and flat; the first four rows,
/// the rest on request.
struct KVMaArc: View {
    let entries: [TimelineEntry]
    var brief: Brief?
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if entries.isEmpty {
                Text("Ma még nem történt semmi.").font(KVType.callout).foregroundStyle(KV.ink2)
                    .padding(.vertical, KV.s8)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(entries.prefix(4).enumerated()), id: \.element.id) { i, e in
                        row(e, last: i == entries.count - 1)
                    }
                }
                if entries.count > 4 {
                    KVExpander(closedTitle: "A teljes nap", openTitle: "Kevesebb", hue: .sage, open: $open) {
                        VStack(spacing: 0) {
                            ForEach(Array(entries.dropFirst(4).enumerated()), id: \.element.id) { i, e in
                                row(e, last: i == entries.count - 5)
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, KV.s16).padding(.vertical, KV.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KV.surfaceLo)
    }

    /// The night's Alvás score on the sleep entry; the other entries carry no score of their own.
    private func score(_ e: TimelineEntry) -> Int? {
        guard e.kind == .sleep else { return nil }
        return dailyScores(brief).first { $0.kind == .alvas }?.percent.map { min($0, 100) }
    }

    private func row(_ e: TimelineEntry, last: Bool) -> some View {
        let hue = e.kind.kvHue
        return HStack(alignment: .top, spacing: 12) {
            Text(e.time).font(KVType.numS).foregroundStyle(e.planned ? KV.ink3 : KV.ink)
                .frame(width: 50, alignment: .trailing).padding(.top, 1)
            ZStack(alignment: .top) {
                if !last { Rectangle().fill(KV.sand).frame(width: 2).padding(.top, 14).frame(maxHeight: .infinity) }
                Circle().fill(e.planned ? KV.ground : hue.strong).frame(width: 10, height: 10)
                    .overlay(Circle().strokeBorder(hue.strong, lineWidth: e.planned ? 2 : 0))
                    .padding(.top, 5)
            }
            .frame(width: 12)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.title).font(KVType.bodyStrong).foregroundStyle(e.planned ? KV.ink2 : KV.ink)
                if !e.detail.isEmpty {
                    Text(e.detail).font(KVType.caption).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, KV.s16)
            Spacer(minLength: 0)
            if let s = score(e) {
                Text("\(s)").font(KVType.numS).foregroundStyle(hue.ink)
                    .accessibilityLabel("Alvás pontszám \(s)")
            }
        }
        .accessibilityElement(children: .combine)
    }
}
