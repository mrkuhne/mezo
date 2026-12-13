import SwiftUI
import BoopCore
import BoopDesign

/// **The hero** — today's workout (or rest day, sport day, a past / future day, the loading and unreachable states)
/// as the reference's photo card: the mood photograph with the small-caps label, the name in serif, the muscles and
/// the white „Indítás" pill on the picture; under it, on pearl glass, the three facts as serif numbers, the running
/// progress and the quiet secondary acts. Kept under its old name: the stateful host and the tests know it.
struct EdzesPosterScene: View {
    let today: EdzesFulToday
    var ageText: String? = nil
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    private var stacked: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        if today.kind == .loading { skeleton.rzHeroPane() } else { card }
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

    // MARK: the photo card

    private var eyebrow: String {
        [today.label.uppercased(), today.badge].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var primaryTitle: (String, String, () -> Void)? {
        switch today.primary {
        case .start: ("Indítás", "play.fill", actions.start)
        case .resume: ("Folytatás", "play.fill", actions.start)
        case .result: ("Megnézem a mai eredményt", "medal.fill", actions.result)
        case .none: nil
        }
    }

    private var hasActs: Bool { today.canPickOtherDay || today.movement || today.canTakeToday }
    private var hasFooter: Bool { !today.facts.isEmpty || today.progress != nil || hasActs || ageText != nil }

    @ViewBuilder private var card: some View {
        let p = primaryTitle
        if hasFooter {
            RZPhotoCard(photo: .edzes, eyebrow: eyebrow, title: today.title, detail: today.focus ?? today.line,
                        button: p?.0, buttonSymbol: p?.1, action: p?.2) { footer }
        } else {
            RZPhotoCard(photo: .edzes, eyebrow: eyebrow, title: today.title, detail: today.focus ?? today.line,
                        button: p?.0, buttonSymbol: p?.1, action: p?.2)
        }
    }

    private var footer: some View {
        VStack(spacing: 16) {
            if !today.facts.isEmpty { facts }
            if let p = today.progress { progress(p) }
            if hasActs { acts }
            if let ageText { Text(ageText).font(.footnote).foregroundStyle(RZ.ink3) }
        }
        .frame(maxWidth: .infinity)
    }

    private var facts: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .center, spacing: 12))
                             : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return layout {
            ForEach(Array(today.facts.enumerated()), id: \.element.id) { i, f in
                if i > 0 && !stacked { Rectangle().fill(RZ.hairline).frame(width: 1, height: 40) }
                VStack(spacing: 3) {
                    Text(f.value).font(RZType.number(30, relativeTo: .title)).monospacedDigit()
                        .foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.6)
                    Text(f.label).rzLabel(RZ.copperText).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func progress(_ p: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                RZTag("FUT", color: RZ.copperText)
                Text("\(Int((p * 100).rounded())) % megvan").font(.footnote.weight(.semibold)).foregroundStyle(RZ.ink2)
            }
            RZMeter(value: p, hue: EdzesFulHue.gym.strong)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Fut az edzés, \(Int((p * 100).rounded())) százalék megvan")
    }

    // MARK: the acts

    /// Másik nap · Aznapi mozgás · Mégis a mai napot csinálom — white pills under the photo.
    private var acts: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { secondary }
            VStack(spacing: 10) { secondary }
        }
    }

    @ViewBuilder private var secondary: some View {
        let hasPrimary = today.primary != .none
        if today.canPickOtherDay {
            RZPillButton(hasPrimary ? "Másik nap" : "Másik napot csinálok ma", symbol: "arrow.left.arrow.right",
                         style: .secondary, action: actions.otherDay)
        }
        if today.movement {
            RZPillButton("Aznapi mozgás", symbol: "figure.mixed.cardio", style: .secondary, action: actions.movement)
        }
        if today.canTakeToday {
            RZPillButton("Mégis a mai napot csinálom", style: .quiet, action: actions.takeToday)
        }
    }
}

/// **Heti terhelés** — the Kardió and Izom load as two pearl gauge coins side by side (each against the band the past
/// weeks set), and the week's sport as capsule rows with a check marker on the right.
struct EdzesWeekCarousel: View {
    let loads: [EdzesFulLoad]
    let sport: EdzesFulSport
    let actions: EdzesFulActions
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: RZ.Space.xl) {
            VStack(alignment: .leading, spacing: RZ.Space.m) {
                RZSectionHead("Heti terhelés", eyebrow: "Ezen a héten")
                if !loads.isEmpty { loadPane }
            }
            sportSection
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
        return VStack(spacing: 10) {
            // 130 pt: a pearl coin (the rose-gold jewel starts at 150 and is kept for a page's one crest)
            RZGaugeMedal(value: min(max(Double(l.value) / top, 0), 1), text: "\(l.value)", hue: EdzesFulHue.gym.strong,
                         hue2: EdzesFulHue.gym.light, band: l.status == .calibrating ? nil : lo...max(lo, hi), size: 130)
            VStack(spacing: 5) {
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

    private var sportSection: some View {
        VStack(alignment: .leading, spacing: RZ.Space.m) {
            RZSectionHead("Sport a héten", eyebrow: "Mozgás") {
                RZValue("\(sport.done)", unit: sport.planned > 0 ? "/ \(sport.planned) alkalom" : "alkalom")
                    .accessibilityElement(children: .combine)
            }
            if sport.rows.isEmpty {
                Text("Ezen a héten nincs tervezett sport.").font(.subheadline).foregroundStyle(RZ.ink2)
                    .padding(.horizontal, 4)
            } else {
                VStack(spacing: RZ.Space.m) { ForEach(sport.rows) { row($0) } }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { sportActs }
                VStack(spacing: 10) { sportActs }
            }
        }
    }

    @ViewBuilder private var sportActs: some View {
        RZPillButton("Részletek", symbol: "chevron.right", style: .secondary, action: actions.openSport)
        RZPillButton("Rögzítés", symbol: "plus", style: .secondary, action: actions.logSport)
    }

    private func row(_ r: EdzesFulSport.Row) -> some View {
        RZPillRow(symbol: "figure.run", medal: .hue(EdzesFulHue.sport.strong), title: r.name, detail: r.detail) {
            HStack(spacing: 8) {
                Text(r.when).font(.footnote).foregroundStyle(RZ.ink2).multilineTextAlignment(.trailing).lineLimit(2)
                Image(systemName: r.done ? "checkmark.circle.fill" : "circle")
                    .font(.title2).foregroundStyle(r.done ? RZ.copper : RZ.ink3).accessibilityHidden(true)
            }
        }
        .accessibilityValue(r.done ? "megvolt" : "tervezve")
    }
}

extension EdzesFulToday {
    /// Today gets the poster art when there is a workout to start, resume or see, or when it is a rest day;
    /// an empty day or a loading/unreachable state shows the hero without it.
    var showsPoster: Bool { kind == .rest || (primary != .none && (kind == .workout || kind == .potlas)) }
}
