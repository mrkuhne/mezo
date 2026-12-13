import SwiftUI
import BoopCore
import BoopDesign

/// **The hero** — today's workout (or rest day, sport day, a past / future day, the loading and unreachable states)
/// on the page's one hero pane: the small-caps label, the name big, the three facts, the running progress, the one
/// copper primary button and the quiet secondary acts. The drawn dumbbell (or the rest art) sits modestly at the
/// right, never under text. Kept under its old name: the stateful host and the tests know it.
struct EdzesPosterScene: View {
    let today: EdzesFulToday
    var ageText: String? = nil
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isRest: Bool { today.kind == .rest }
    private var icon: String {
        switch today.kind {
        case .rest: "moon.zzz.fill"
        case .sport: "figure.volleyball"
        case .done, .past: "checkmark"
        default: "dumbbell.fill"
        }
    }
    private var stacked: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        Group {
            if today.kind == .loading { skeleton } else { content }
        }
        .rzHeroPane()
    }

    // MARK: loading

    private var skeleton: some View {
        VKSkeleton("Töltöm a mai edzésedet") {
            VStack(alignment: .leading, spacing: 18) {
                VKBone(90, height: 12); VKBone(250, height: 34); VKBone(130)
                HStack(spacing: 24) { ForEach(0..<3, id: \.self) { _ in VKBone(height: 40, radius: 12) } }
                VKBone(height: 48)
            }
            .vkShimmer()
        }
    }

    // MARK: the workout

    private var content: some View {
        VStack(alignment: .leading, spacing: RZ.Space.l) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    labelRow
                    VStack(alignment: .leading, spacing: 6) {
                        Text(today.title).font(RZType.hero).foregroundStyle(RZ.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if let f = today.focus ?? today.line {
                            Text(f).font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                if today.showsPoster && !stacked {
                    Spacer(minLength: 0)
                    // Rosé: the day's emblem struck as a large medallion (copper for a workout, teal for rest)
                    // instead of the glossy 3D object of the old look
                    RZMedal(isRest ? "moon.zzz" : "dumbbell", size: 76, style: isRest ? .teal : .copper)
                        .rotationEffect(.degrees(isRest ? 0 : -12))
                }
            }
            if !today.facts.isEmpty { facts }
            if let p = today.progress { progress(p) }
            acts
            if let ageText { Text(ageText).font(.footnote).foregroundStyle(RZ.ink3) }
        }
    }

    private var labelRow: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                             : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        return layout {
            RZMedal(icon, size: 30, style: isRest ? .teal : .copper)
            Text(today.label.uppercased()).rzLabel(RZTone.edzes.accent).lineLimit(2)
            if today.progress != nil { RZTag("FUT", color: RZ.copperText) }
            if let badge = today.badge { RZTag(badge, color: RZ.ink2) }
        }
        .accessibilityElement(children: .combine)
    }

    private var facts: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                             : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return layout {
            ForEach(Array(today.facts.enumerated()), id: \.element.id) { i, f in
                if i > 0 && !stacked { Rectangle().fill(RZ.hairline).frame(width: 1, height: 34) }
                VStack(spacing: 2) {
                    Text(f.value).font(RZType.number(22, relativeTo: .title2)).monospacedDigit()
                        .foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.7)
                    Text(f.label).font(.caption).foregroundStyle(RZ.ink2).lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .rzWell()
    }

    private func progress(_ p: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            RZMeter(value: p, hue: EdzesFulHue.gym.strong)
            Text("\(Int((p * 100).rounded())) % megvan").font(.footnote.weight(.semibold)).foregroundStyle(RZ.ink2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Int((p * 100).rounded())) százalék megvan")
    }

    // MARK: the acts

    @ViewBuilder private var acts: some View {
        VStack(spacing: 8) {
            switch today.primary {
            case .start: RZPillButton("Indítás", symbol: "play.fill", action: actions.start)
            case .resume: RZPillButton("Folytatom", symbol: "play.fill", action: actions.start)
            case .result: RZPillButton("Megnézem a mai eredményt", symbol: "medal.fill", action: actions.result)
            case .none: EmptyView()
            }
            let hasPrimary = today.primary != .none
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { secondary(hasPrimary) }
                VStack(spacing: 8) { secondary(hasPrimary) }
            }
        }
    }

    /// Másik nap · Aznapi mozgás · Mégis a mai napot csinálom — secondary pills beside a primary, quiet ones under it.
    @ViewBuilder private func secondary(_ hasPrimary: Bool) -> some View {
        if today.canPickOtherDay {
            RZPillButton(hasPrimary ? "Másik nap" : "Másik napot csinálok ma", symbol: "arrow.left.arrow.right",
                         style: hasPrimary ? .secondary : .quiet, action: actions.otherDay)
        }
        if today.movement {
            RZPillButton("Aznapi mozgás", symbol: "figure.mixed.cardio", style: hasPrimary ? .quiet : .secondary, action: actions.movement)
        }
        if today.canTakeToday {
            RZPillButton("Mégis a mai napot csinálom", style: .quiet, action: actions.takeToday)
        }
    }
}

/// **Heti terhelés** — the Kardió and Izom load as gauge medallions side by side in one pane (each against the band
/// the past weeks set), and the week's sport as a pane of rows under it.
struct EdzesWeekCarousel: View {
    let loads: [EdzesFulLoad]
    let sport: EdzesFulSport
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: RZ.Space.m) {
            RZSectionHead("Heti terhelés")
            if !loads.isEmpty { loadPane }
            sportPane
        }
    }

    // MARK: loads

    private var loadPane: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: RZ.Space.xl))
                                                  : AnyLayout(HStackLayout(alignment: .top, spacing: RZ.Space.m))
        return layout { ForEach(loads) { gauge($0) } }.rzPane()
    }

    private func status(_ l: EdzesFulLoad) -> (String, Color) {
        switch l.status {
        case .calibrating: ("Tanulom", RZ.ink3)
        case .low: ("Alacsony", RZ.watch)
        case .optimal: ("Optimális", RZ.good)
        case .high: ("Magas", RZ.alert)
        }
    }

    private func gauge(_ l: EdzesFulLoad) -> some View {
        let (text, color) = status(l)
        let top = Double(max(1, l.top))
        let lo = min(max(Double(l.low) / top, 0), 1), hi = min(max(Double(l.high) / top, 0), 1)
        return VStack(spacing: 8) {
            RZGaugeMedal(value: min(max(Double(l.value) / top, 0), 1), text: "\(l.value)", hue: EdzesFulHue.gym.strong,
                         hue2: EdzesFulHue.gym.light, band: l.status == .calibrating ? nil : lo...max(lo, hi), size: 120)
            VStack(spacing: 4) {
                Text(l.title + " terhelés").font(RZType.rowTitle).foregroundStyle(RZ.ink)
                    .lineLimit(2).multilineTextAlignment(.center)
                RZTag(text, color: color)
                Text(l.status == .calibrating ? "Még tanulom, kell néhány hét adat" : "Optimális sáv: \(l.low)–\(l.high)")
                    .font(.caption).foregroundStyle(RZ.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.accessibility)
    }

    // MARK: sport

    private var sportPane: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                RZMedal("figure.run", size: 40, style: .hue(EdzesFulHue.sport.strong))
                VStack(alignment: .leading, spacing: 2) {
                    Text("SPORT A HÉTEN").rzLabel(RZTone.edzes.accent)
                    RZValue("\(sport.done)", unit: sport.planned > 0 ? "/ \(sport.planned) alkalom" : "alkalom")
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            if sport.rows.isEmpty {
                Text("Ezen a héten nincs tervezett sport.").font(.subheadline).foregroundStyle(RZ.ink2)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(sport.rows.enumerated()), id: \.element.id) { i, r in
                        if i > 0 { Rectangle().fill(RZ.hairline).frame(height: 1) }
                        row(r)
                    }
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { sportActs }
                VStack(spacing: 8) { sportActs }
            }
        }
        .rzPane()
    }

    @ViewBuilder private var sportActs: some View {
        RZPillButton("Részletek", symbol: "chevron.right", style: .secondary, action: actions.openSport)
        RZPillButton("Rögzítés", symbol: "plus", style: .secondary, action: actions.logSport)
    }

    private func row(_ r: EdzesFulSport.Row) -> some View {
        HStack(spacing: 12) {
            Image(systemName: r.done ? "checkmark.circle.fill" : "circle")
                .font(.title3).foregroundStyle(r.done ? RZ.good : RZ.ink3).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(r.name).font(RZType.rowTitle).foregroundStyle(RZ.ink).lineLimit(2)
                if let d = r.detail { Text(d).font(.footnote).foregroundStyle(RZ.ink2).lineLimit(2) }
            }
            Spacer(minLength: 6)
            Text(r.when).font(.footnote).foregroundStyle(RZ.ink2).multilineTextAlignment(.trailing)
        }
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
        .accessibilityValue(r.done ? "megvolt" : "tervezve")
    }
}

extension EdzesFulToday {
    /// Today gets the poster art when there is a workout to start, resume or see, or when it is a rest day;
    /// an empty day or a loading/unreachable state shows the hero without it.
    var showsPoster: Bool { kind == .rest || (primary != .none && (kind == .workout || kind == .potlas)) }
}
