import SwiftUI
import BoopCore
import BoopDesign

/// Sport → Ma (`mezo-r36n9.203`, the approved spike's Ma): the hero for tonight's moment (before · the watch recorded
/// it · logged · skipped, or „Ma nincs sport" + the next one), the day as two kinds of blocks, the week carousel,
/// what Boop watches, and the ask row. Every word comes from `SportLogic`.
struct SportMa: View {
    let week: SportOverview
    let open: (SportRoomSheet) -> Void
    let undo: () -> Void
    let ask: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The week row's height: given (a carousel never measures its cards), growing with the text size.
    @ScaledMetric(relativeTo: .body) private var dayCardHeight: CGFloat = 112

    private var big: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        let hero = sportHero(week)
        heroCard(hero)
        dayStrip(sportStrip(week))
        weekCarousel(sportWeekCards(week))
        hints(sportHints(week))
        VKAskRow("Kérdezd meg Boopot a sportodról") { ask() }
    }

    // MARK: - Hero

    private func heroCard(_ h: SportHero) -> some View {
        VKTintCard(hue: sportBlue, padding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                let title = VStack(alignment: .leading, spacing: 4) {
                    Text(vkSentence(h.eyebrow)).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                    Text(h.title).font(.title.weight(.bold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let line = h.line {
                        Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                if big {
                    VStack(alignment: .leading, spacing: 14) { ring; title }
                } else {
                    HStack(alignment: .center, spacing: 18) { ring; title; Spacer(minLength: 0) }
                }
                if !h.figures.isEmpty { figures(h.figures) }
                if let note = h.note {
                    Text(note).font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                }
                if !h.chips.isEmpty {
                    NKFlowRow {
                        ForEach(Array(h.chips.enumerated()), id: \.offset) { _, c in SportChipView(text: c.text, on: c.on) }
                    }
                }
                switch h.moment {
                case .before:
                    pills {
                        VKButton("Ma kihagyom", primary: false) { open(.skip) }
                        VKButton("Rögzítem most") { open(.log) }
                    }
                case .recorded:
                    VKButton("Kiegészítem") { open(.log) }
                case .skipped where h.canUndo:
                    VKButton("Visszavonás", primary: false, action: undo)
                default:
                    EmptyView()
                }
            }
        }
    }

    @ViewBuilder private func pills<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        if big { VStack(spacing: 10) { c() } } else { HStack(spacing: 10) { c() } }
    }

    private func figures(_ fs: [SportFigure]) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 22) { ForEach(Array(fs.enumerated()), id: \.offset) { _, f in bigNumber(f) } }
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                      alignment: .leading, spacing: 12) {
                ForEach(Array(fs.enumerated()), id: \.offset) { _, f in bigNumber(f) }
            }
            VStack(alignment: .leading, spacing: 12) { ForEach(Array(fs.enumerated()), id: \.offset) { _, f in bigNumber(f) } }
        }
    }

    private func bigNumber(_ f: SportFigure) -> some View { SportBigNumber(f) }

    /// The week's sport: the lit share is what is done.
    private var ring: some View {
        let r = sportRing(week.weekCount)
        // the app's one dial (owner 2026-12-07, `.288.16`)
        return VKDialRing(value: r.level, max: 1, word: nil, hue: EdzesFulHue.sport,
                          state: r.level == nil ? .nodata : .normal, size: 88, endLabels: false,
                          valueText: r.display, accessibilityName: "Heti sport")
        .frame(width: 88, height: 88)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sportRingLabel(week.weekCount))
    }

    // MARK: - A napod

    @ViewBuilder private func dayStrip(_ s: SportStrip) -> some View {
        if !s.blocks.isEmpty || !s.legendOnly.isEmpty {
            SportGlassCard("A napod", trailing: s.trailing) {
                VStack(alignment: .leading, spacing: 12) {
                    if !s.blocks.isEmpty {
                        GeometryReader { g in
                            let w = g.size.width
                            let x: (Double) -> CGFloat = { h in CGFloat((min(23, max(6, h)) - 6) / 17) * w }
                            ZStack(alignment: .topLeading) {
                                Capsule().fill(VK.track).frame(height: 8).offset(y: 22)
                                ForEach(Array(s.blocks.enumerated()), id: \.offset) { _, b in
                                    block(b, from: x(b.from), to: x(b.to))
                                }
                                ForEach([6, 12, 18, 23], id: \.self) { h in
                                    Text("\(h)").font(.caption2).foregroundStyle(VK.ink3)
                                        .offset(x: x(Double(h)) - 6, y: 40).accessibilityHidden(true)
                                }
                            }
                        }
                        .frame(height: 56)
                    }
                    NKFlowRow(spacing: 16) {
                        ForEach(Array((s.blocks + s.legendOnly).enumerated()), id: \.offset) { _, b in legend(b) }
                    }
                }
            }
        }
    }

    private func block(_ b: SportStripBlock, from: CGFloat, to: CGFloat) -> some View {
        let color = b.gym ? sportGymColor : sportBlue
        return VStack(alignment: .leading, spacing: 4) {
            Text(b.time).font(.caption2.weight(.semibold)).foregroundStyle(VK.ink2).lineLimit(1).fixedSize()
            RoundedRectangle(cornerRadius: 6).fill(b.done ? color : color.opacity(0.35))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(color, lineWidth: b.done ? 0 : 1.5))
                .frame(width: max(18, to - from), height: 14)
        }
        .offset(x: from, y: 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sportStripLabel(b))
    }

    private func legend(_ b: SportStripBlock) -> some View {
        HStack(spacing: 6) {
            Circle().fill(b.gym ? sportGymColor : sportBlue).frame(width: 8, height: 8)
            Text(b.legend).font(.footnote).foregroundStyle(VK.ink2)
            if b.done { Image(systemName: "checkmark").font(.caption2.weight(.bold)).foregroundStyle(VK.ink2) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(b.legend)\(b.done ? ", kész" : "")")
    }

    // MARK: - Ezen a héten

    /// **Ezen a héten** — the week's days as a carousel with dots. Bare, not a card: a carousel is never inside a
    /// card (owner, 2026-11-28, mezo-r36n9.223).
    private func weekCarousel(_ cards: [SportDayCard]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ezen a héten").font(.title3.weight(.bold)).foregroundStyle(VK.ink).padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
            SportCarousel(cards, height: min(dayCardHeight, 300), widthFraction: big ? 0.86 : 0.44,
                          initial: cards.first(where: \.today)?.id) { dayCard($0) }
        }
    }

    private func dayCard(_ d: SportDayCard) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(d.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Spacer()
                if d.today { Text("Ma").font(.caption.weight(.semibold)).foregroundStyle(sportBlueLight) }
            }
            ForEach(Array(d.lines.enumerated()), id: \.offset) { _, l in laneRow(l) }
            if d.lines.isEmpty { Text("pihenő").font(.footnote).foregroundStyle(VK.ink3) }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { VKCardBackground(radius: 20) }
        .vkTint(sportBlue, at: .top, strength: d.today ? 0.2 : 0.08, radius: 20)
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
            .strokeBorder(d.today ? sportBlue.opacity(0.8) : .clear, lineWidth: 1.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sportCardLabel(d))
    }

    private func laneRow(_ l: SportCardLine) -> some View {
        let color = l.gym ? sportGymColor : sportBlue
        return HStack(spacing: 6) {
            Circle().fill(l.done ? color : color.opacity(0.3)).frame(width: 8, height: 8)
                .overlay(Circle().stroke(color, lineWidth: l.done ? 0 : 1))
            Text(l.text).font(.footnote).foregroundStyle(l.done ? VK.ink : VK.ink2)
                .lineLimit(big ? 3 : 1).minimumScaleFactor(0.8)
        }
    }

    // MARK: - Amire figyelek

    private func hints(_ lines: [SportHintLine]) -> some View {
        SportGlassCard("Amire figyelek") {
            VStack(alignment: .leading, spacing: 10) {
                if lines.isEmpty {
                    SportHintRow(text: "Most nincs mire figyelned: a kondi és a sport jól megfér egymás mellett ezen a héten.", ok: true)
                }
                ForEach(Array(lines.enumerated()), id: \.offset) { _, l in SportHintRow(text: l.text, ok: l.ok) }
            }
        }
    }
}
