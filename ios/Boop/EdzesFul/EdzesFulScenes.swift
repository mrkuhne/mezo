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
        // „Ma · 3. hét · 1. nap" → „3. hét · 1. nap": that the card is today's is obvious (the date line says it too)
        let head: String? = (today.label == "ma" && (today.badge ?? "").isEmpty == false) ? nil : today.label.uppercased()
        return [head, today.badge].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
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
                // a tiny glyph (clock / timer / list) replaces the small-caps word under the number
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: f.icon).font(.footnote.weight(.semibold)).foregroundStyle(RZ.copperText)
                        .accessibilityHidden(true)
                    Text(f.value).font(RZType.number(30, relativeTo: .title)).monospacedDigit()
                        .foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(f.label): \(f.value)")
            }
        }
    }

    private func progress(_ p: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "play.fill").font(.caption2).foregroundStyle(RZ.copperText).accessibilityHidden(true)
                Text("\(Int((p * 100).rounded())) %").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(RZ.ink2)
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
            RZIconAction("calendar", label: hasPrimary ? "Másik nap" : "Másik napot csinálok ma", style: .glass,
                         action: actions.otherDay)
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
                RZSectionHead("Heti terhelés")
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

    /// The status as a coloured tag with a glyph (never colour alone): below the band, in it, above it.
    private func status(_ l: EdzesFulLoad) -> (String, String, Color) {
        switch l.status {
        case .calibrating: ("Tanulom", "hourglass", RZ.ink3)
        case .low: ("Alacsony", "arrow.down", RZ.watch)
        case .optimal: ("Optimális", "checkmark", RZ.good)
        case .high: ("Magas", "arrow.up", RZ.alert)
        }
    }

    private func gauge(_ l: EdzesFulLoad) -> some View {
        let (text, glyph, color) = status(l)
        let top = Double(max(1, l.top))
        let lo = min(max(Double(l.low) / top, 0), 1), hi = min(max(Double(l.high) / top, 0), 1)
        return VStack(spacing: 10) {
            // 130 pt: a pearl coin (the rose-gold jewel starts at 150 and is kept for a page's one crest)
            RZGaugeMedal(value: min(max(Double(l.value) / top, 0), 1), text: "\(l.value)", hue: EdzesFulHue.gym.strong,
                         hue2: EdzesFulHue.gym.light, band: l.status == .calibrating ? nil : lo...max(lo, hi), size: 130)
            VStack(spacing: 5) {
                Text(l.title + " terhelés").font(RZType.rowTitle).foregroundStyle(RZ.ink)
                    .lineLimit(2).multilineTextAlignment(.center)
                HStack(spacing: 4) {
                    Image(systemName: glyph).font(.caption2.weight(.bold)).accessibilityHidden(true)
                    Text(text).font(.caption2.weight(.bold))
                }
                .foregroundStyle(color)
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(color.opacity(0.14), in: Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.accessibility)
    }

    // MARK: sport

    private var sportSection: some View {
        VStack(alignment: .leading, spacing: RZ.Space.m) {
            RZSectionHead("Sport a héten") {
                RZValue("\(sport.done)", unit: sport.planned > 0 ? "/ \(sport.planned)" : nil)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(sport.planned > 0 ? "\(sport.done) alkalom a \(sport.planned)-ból" : "\(sport.done) alkalom")
            }
            if sport.rows.isEmpty {
                Text("Ezen a héten nincs tervezett sport.").font(.subheadline).foregroundStyle(RZ.ink2)
                    .padding(.horizontal, 4)
            } else {
                VStack(spacing: RZ.Space.m) { ForEach(sport.rows) { row($0) } }
            }
            HStack(spacing: 12) { Spacer(minLength: 0); sportActs }
        }
    }

    @ViewBuilder private var sportActs: some View {
        RZIconAction("arrow.right", label: "Részletek", style: .glass, action: actions.openSport)
        RZIconAction("plus", label: "Rögzítés", style: .copper, action: actions.logSport)
    }

    /// „tervezett, 30 perc" → „30 perc": the empty circle already says it is planned.
    private func sportDetail(_ r: EdzesFulSport.Row) -> String? {
        guard var d = r.detail else { return nil }
        if d.hasPrefix("tervezett, ") { d.removeFirst("tervezett, ".count) }
        return d.isEmpty ? nil : d
    }

    private func row(_ r: EdzesFulSport.Row) -> some View {
        RZPillRow(symbol: "figure.run", medal: .hue(EdzesFulHue.sport.strong), title: r.name, detail: sportDetail(r)) {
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
