import SwiftUI
import BoopCore
import BoopDesign

// The Sport page's own pieces in Porcelán (row 23, `mezo-r36n9.421.21`). The page wears the Edzés page's rose (its main
// page, `kanon.md` §3); inside the drawings the two layers keep the Edzés page's pair (A5): the gym rose, the sport
// blue, so a lane, a bar or a dot means the same on both pages.

enum PSport {
    /// The gym's layer in a drawing (the Edzés page's `PEdzes.gym`).
    static let gym = PCHue.load
    /// The sport's layer in a drawing (the Edzés page's `PEdzes.sport`).
    static let sport = PCHue.sky
    static func layer(gym: Bool) -> PCHue { gym ? Self.gym : Self.sport }
}

/// The four inner pages, one raised tray, the open one pressed in, in the page's rose (the Étel search's kinds).
struct PSportTabs: View {
    @Binding var selected: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let all = PSportText.tabs
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 4) {
                    HStack(spacing: 4) { ForEach(all.prefix(2), id: \.self) { button($0) } }
                    HStack(spacing: 4) { ForEach(all.dropFirst(2), id: \.self) { button($0) } }
                }
            } else {
                HStack(spacing: 4) { ForEach(all, id: \.self) { button($0) } }
            }
        }
        .padding(5)
        .background { PCRaised(radius: 25) }
        .sensoryFeedback(.selection, trigger: selected)
    }

    private func button(_ t: String) -> some View {
        let on = selected == t
        return Button { selected = t } label: {
            Text(t).font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(on ? PCHue.load.text : PC.ink2).lineLimit(1).minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background { if on { PCPressed(radius: 20, tint: .load) } }
                .contentShape(Capsule())
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

/// The big numbers of a card: value over its label, in columns that wrap to two, then one.
struct PSportFigures: View {
    let figures: [SportFigure]
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 22) { items }
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                      alignment: .leading, spacing: 12) { items }
            VStack(alignment: .leading, spacing: 12) { items }
        }
    }

    private var items: some View {
        ForEach(Array(figures.enumerated()), id: \.offset) { _, f in
            VStack(alignment: .leading, spacing: 2) {
                Text(f.value).font(PCFont.number(26, .semibold, relativeTo: .title2))
                    .foregroundStyle(f.lit ? PCHue.load.text : PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                Text(f.label).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// „Nincs net": the last week seen, its age, and that logging still works.
struct PSportOffline: View {
    let text: String
    var age: String?
    var body: some View {
        PCWell(padding: 14) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "wifi.slash").font(.subheadline.weight(.semibold)).foregroundStyle(PC.ink3)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    if let age { Text(vkSentence(age)).font(PCFont.footnote).foregroundStyle(PC.ink3) }
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The first read on its way: quiet bones, never a made-up number.
struct PSportLoading: View {
    var body: some View {
        VStack(spacing: PC.gap) {
            PCWell(padding: 18, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 10) { PCBone(width: 180, height: 26); PCBone(height: 120, radius: 14) }
            }
            PCWell(padding: 18, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 10) { PCBone(width: 120, height: 14); PCBone(height: 40, radius: 12) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a sportodat")
    }
}

/// A read that failed: Atlas says it, and one door tries again.
struct PSportProblem: View {
    var title = "Nem érem el a sportodat"
    var text = "A szerver most nem válaszolt. A rögzítés így is megy, elteszem és később elküldöm."
    let retry: () -> Void
    var body: some View {
        PCAtlasNote(title: title, text: text, door: "Újra", onOpen: retry)
    }
}

/// A quiet line in a group's well (nothing yet, the server is away).
struct PSportQuiet: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A small group head inside a group (from the third group on a page the heads stay small, `kanon.md` §5.5).
struct PSportSubhead<Trailing: View>: View {
    let title: String
    var count: Int?
    @ViewBuilder var trailing: Trailing
    var body: some View {
        HStack(spacing: 8) {
            Text(title).font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                .accessibilityLabel(count.map { "\(title), \($0)" } ?? title)
            if let count {
                Text("\(count)").font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink3)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 4)
    }
}

// MARK: - Amire figyelek

/// What Atlas watches this week: one well, a small good / bad mark per line, and on the Test page a round „miért?"
/// that opens the hint's reasoning.
struct PSportHints: View {
    let lines: [SportHintLine]
    var why: ((SportWhy) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Amire figyelek")
            PCWell(padding: 0, radius: PC.tileRadius) {
                VStack(spacing: 0) {
                    if lines.isEmpty {
                        row("Most nincs mire figyelned: a kondi és a sport jól megfér egymás mellett ezen a héten.", ok: true, why: nil)
                    }
                    ForEach(Array(lines.enumerated()), id: \.offset) { i, l in
                        if i > 0 { PCRule(inset: 46) }
                        row(l.text, ok: l.ok, why: why == nil ? nil : l.source.flatMap(sportWhy))
                    }
                }
            }
        }
    }

    private func row(_ text: String, ok: Bool, why w: SportWhy?) -> some View {
        HStack(alignment: .top, spacing: 12) {
            PCSymbol(ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill").font(.body.weight(.semibold))
                .foregroundStyle(ok ? PC.better : PC.worse).padding(.top, 1).accessibilityHidden(true)
            Text(text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel((ok ? "Rendben: " : "Figyelj: ") + text)
            Spacer(minLength: 0)
            if let w, let why {
                PCRoundButton("questionmark", label: "Miért? \(w.title)", size: 38) { why(w) }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
    }
}

// MARK: - The week row

/// The week's days side by side, today first in view, the next one peeking; page dots under it. Bare, never in a card
/// (`kanon.md` §2.5). The days only show, so each is pressed in.
struct PSportWeekRow: View {
    let cards: [SportDayCard]
    @State private var current: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 118

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: PC.gap) { ForEach(cards) { day($0) } }.pcNarrow()   // the row of small wells, stacked
        } else {
            VStack(spacing: 12) {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: PC.gap) {
                        ForEach(cards) { c in
                            day(c).containerRelativeFrame(.horizontal) { w, _ in w * 0.44 }.frame(height: min(height, 260)).id(c.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, PC.margin, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $current, anchor: .leading)
                .scrollIndicators(.hidden)
                .padding(.horizontal, -PC.margin)
                if cards.count > 1 {
                    PCDots(count: cards.count, index: cards.firstIndex { $0.id == current } ?? 0)
                }
            }
            .onAppear { if current == nil { current = cards.first(where: \.today)?.id ?? cards.first?.id } }
        }
    }

    private func day(_ d: SportDayCard) -> some View {
        PCWell(padding: 12, radius: 20) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(d.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Spacer(minLength: 4)
                    if d.today { Text("Ma").font(PCFont.label).foregroundStyle(PCHue.load.text) }
                }
                ForEach(Array(d.lines.enumerated()), id: \.offset) { _, l in
                    HStack(spacing: 6) {
                        PSportDot(gym: l.gym, done: l.done)
                        Text(l.text).font(PCFont.footnote).foregroundStyle(l.done ? PC.ink : PC.ink2)
                            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1).minimumScaleFactor(0.8)
                    }
                }
                if d.lines.isEmpty { Text("pihenő").font(PCFont.footnote).foregroundStyle(PC.ink3) }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .overlay {
            if d.today {
                RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(PCHue.load.strong.opacity(0.7), lineWidth: 1.5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PSportText.daySpoken(d))
    }
}

/// A layer's mark: filled = done, a ring = planned.
struct PSportDot: View {
    let gym: Bool
    let done: Bool
    var size: CGFloat = 8
    var body: some View {
        let c = PSport.layer(gym: gym).strong
        Circle().fill(done ? c : c.opacity(0.25)).frame(width: size, height: size)
            .overlay(Circle().stroke(c, lineWidth: done ? 0 : 1))
            .accessibilityHidden(true)
    }
}

// MARK: - A napod (the day from 6 to 23)

/// The day's gym and sport as blocks on one line from 6 to 23, with their times and a key under it.
struct PSportDayLine: View {
    let strip: SportStrip

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("A napod", line: strip.trailing.isEmpty ? nil : strip.trailing)
            PCWell(padding: 16, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 12) {
                    if !strip.blocks.isEmpty {
                        GeometryReader { g in
                            let w = g.size.width
                            let x: (Double) -> CGFloat = { h in CGFloat((min(23, max(6, h)) - 6) / 17) * w }
                            ZStack(alignment: .topLeading) {
                                Capsule().fill(PC.ink3.opacity(0.16)).frame(height: 8).offset(y: 22)
                                ForEach(Array(strip.blocks.enumerated()), id: \.offset) { _, b in
                                    block(b, from: x(b.from), to: x(b.to))
                                }
                                ForEach([6, 12, 18, 23], id: \.self) { h in
                                    Text("\(h)").font(.caption2).foregroundStyle(PC.ink3)
                                        .offset(x: x(Double(h)) - 6, y: 40).accessibilityHidden(true)
                                }
                            }
                        }
                        .frame(height: 56)
                    }
                    NKFlowRow(spacing: 16) {
                        ForEach(Array((strip.blocks + strip.legendOnly).enumerated()), id: \.offset) { _, b in
                            HStack(spacing: 6) {
                                PSportDot(gym: b.gym, done: true)
                                Text(b.legend).font(PCFont.footnote).foregroundStyle(PC.ink2)
                                if b.done { Image(systemName: "checkmark").font(.caption2.weight(.bold)).foregroundStyle(PC.ink2) }
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(b.legend)\(b.done ? ", kész" : "")")
                        }
                    }
                }
            }
        }
    }

    private func block(_ b: SportStripBlock, from: CGFloat, to: CGFloat) -> some View {
        let c = PSport.layer(gym: b.gym).strong
        return VStack(alignment: .leading, spacing: 4) {
            Text(b.time).font(.caption2.weight(.semibold)).foregroundStyle(PC.ink2).lineLimit(1).fixedSize()
            RoundedRectangle(cornerRadius: 6).fill(b.done ? c : c.opacity(0.3))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(c, lineWidth: b.done ? 0 : 1.5))
                .frame(width: max(18, to - from), height: 14)
        }
        .offset(x: from, y: 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sportStripLabel(b))
    }
}
