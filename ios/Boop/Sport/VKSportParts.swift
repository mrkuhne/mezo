import SwiftUI
import BoopCore
import BoopDesign

// The Sport room's shared pieces in the dark Világos kit (S6 step 10b, `mezo-r36n9.288.10`): the sport's blue beside the
// gym's orange (the Edzés tab's own pairing), the card, the chips, the form rows, the stepper with whole-word labels,
// the week row (a carousel, never inside a card) and the „miért?" page. Nothing here changes what a screen says or does.

/// The gym's colour in the two-lane pictures: the Edzés tab's orange.
let sportGymColor = VK.terheles
/// The sport's colour: the Edzés tab's blue.
let sportBlue = EdzesFulHue.sport.strong
let sportBlueLight = EdzesFulHue.sport.light

/// A titled card of the Sport room: the quiet sentence-case title, an optional note at its right, the content.
struct SportGlassCard<C: View>: View {
    let label: String
    var trailing: String?
    @ViewBuilder let content: () -> C
    init(_ label: String, trailing: String? = nil, @ViewBuilder _ content: @escaping () -> C) {
        self.label = label; self.trailing = trailing; self.content = content
    }
    var body: some View {
        VKTintCard(hue: sportBlue, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    if let trailing { Text(trailing).font(.footnote.weight(.medium)).foregroundStyle(VK.ink3) }
                }
                content()
            }
        }
    }
}

/// A chip that only shows (on = picked, the sport's blue fills it) — a tap target is wrapped around it by the caller.
struct SportChipView: View {
    let text: String
    var on = false
    var body: some View {
        Text(text).font(.footnote.weight(on ? .semibold : .regular))
            .foregroundStyle(on ? VK.ground : VK.ink)
            .padding(.horizontal, 12).frame(minHeight: 30)
            .background {
                if on { Capsule().fill(sportBlueLight) }
                else { Capsule().fill(.white.opacity(0.085)).overlay(Capsule().strokeBorder(.white.opacity(0.12))) }
            }
            .fixedSize()
            .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The big numbers of a hero: rounded, in columns that wrap to two, then one, when they do not fit.
struct SportFigures: View {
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
        ForEach(Array(figures.enumerated()), id: \.offset) { _, f in SportBigNumber(f) }
    }
}

struct SportBigNumber: View {
    let figure: SportFigure
    init(_ figure: SportFigure) { self.figure = figure }
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(figure.value).font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit()
                .foregroundStyle(figure.lit ? sportBlueLight : VK.ink).lineLimit(1).minimumScaleFactor(0.7)
            Text(figure.label).font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A line of hints / notes with a glyph: ok = a check, otherwise a bolt.
struct SportHintRow: View {
    let text: String
    let ok: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : "bolt.fill").font(.subheadline)
                .foregroundStyle(ok ? VK.better : VK.terheles2).padding(.top, 2).accessibilityHidden(true)
            Text(text).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A quiet paragraph inside a card.
struct SportQuiet: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A grey block standing for what is still loading.
struct SportSkeleton: View {
    var height: CGFloat = 54
    var body: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.06)).frame(height: height)
            .accessibilityLabel("Töltöm")
    }
}

// MARK: - Sheets

/// A question of a sheet: its title (and a note at the right) over its control, all in one card.
struct SportFormCard<C: View>: View {
    let title: String
    var sub: String?
    @ViewBuilder let content: () -> C
    init(_ title: String, sub: String? = nil, @ViewBuilder _ content: @escaping () -> C) {
        self.title = title; self.sub = sub; self.content = content
    }
    var body: some View {
        VKTintCard(hue: sportBlue, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    if let sub { Text(sub).font(.subheadline.weight(.semibold)).foregroundStyle(sportBlueLight) }
                }
                content()
            }
        }
    }
}

/// The sports as chips that wrap whole words, one card.
struct SportKindCard: View {
    let title: String
    let selected: SportKind
    let pick: (SportKind) -> Void
    var body: some View {
        SportFormCard(title) {
            NKFlowRow {
                ForEach(SportKind.chips, id: \.self) { k in
                    VKChip(k.name, on: k == selected) { pick(k) }
                        .frame(minHeight: 44)
                        .accessibilityLabel(k.name)
                }
            }
        }
    }
}

/// A label with a value and − / + on its right, with whole-word VoiceOver labels for the two buttons.
struct SportStepperCard: View {
    let label: String
    let value: String
    let less: String, more: String
    let down: () -> Void, up: () -> Void
    var sub: String?
    var body: some View {
        VKTintCard(hue: sportBlue, padding: 14) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let sub { Text(sub).font(.footnote).foregroundStyle(sportBlueLight) }
                }
                Spacer(minLength: 8)
                button("minus", less, down)
                Text(value).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
                    .foregroundStyle(VK.ink).frame(minWidth: 40).lineLimit(1).minimumScaleFactor(0.6)
                button("plus", more, up)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
        .accessibilityAdjustableAction { d in
            switch d {
            case .increment: up()
            case .decrement: down()
            default: break
            }
        }
    }
    private func button(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 15, weight: .bold)).foregroundStyle(VK.ink)
                .frame(width: 44, height: 44).background(Circle().fill(.white.opacity(0.10)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// A one-line text field in a card (place, note).
struct SportTextCard: View {
    let title: String
    let prompt: String
    @Binding var text: String
    var multiline = false
    var body: some View {
        SportFormCard(title) {
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(VK.ink3), axis: multiline ? .vertical : .horizontal)
                .font(.body).foregroundStyle(VK.ink).padding(12)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.07)))
                .accessibilityLabel(title)
        }
    }
}

/// A failed write, said on the sheet (what he entered stays).
struct SportProblemLine: View {
    let text: String
    var body: some View {
        Text(text).font(.footnote).foregroundStyle(VK.worse).fixedSize(horizontal: false, vertical: true)
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VK.worse.opacity(0.12)))
            .accessibilityAddTraits(.isStaticText)
    }
}

/// „Ez változik": a card with what a slot or event changes in the week.
struct SportEffectCard: View {
    let text: String
    var clash: String?
    var body: some View {
        VKTintCard(hue: sportBlue, padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Ez változik").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                Text(text).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                if let clash { Text(clash).font(.subheadline).foregroundStyle(VK.terheles2).fixedSize(horizontal: false, vertical: true) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A quiet destructive line under a sheet's button.
struct SportDestructiveLine: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.body.weight(.semibold)).foregroundStyle(VK.worse).frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - The week row

/// Cards side by side with the next one peeking, and dots in the sport's blue. Bare — a carousel is never inside a card.
struct SportCarousel<Item: Identifiable, Card: View>: View {
    let items: [Item]
    let height: CGFloat
    let widthFraction: CGFloat
    let initial: Item.ID?
    let card: (Item) -> Card
    @State private var current: Item.ID?

    init(_ items: [Item], height: CGFloat, widthFraction: CGFloat, initial: Item.ID? = nil,
         @ViewBuilder card: @escaping (Item) -> Card) {
        self.items = items; self.height = height; self.widthFraction = widthFraction; self.initial = initial; self.card = card
    }

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 12) {
                        ForEach(items) { item in
                            card(item).frame(width: max(120, geo.size.width * widthFraction)).id(item.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $current, anchor: .leading)
                .scrollIndicators(.hidden)
            }
            .frame(height: height)
            if items.count > 1 {
                HStack(spacing: 6) {
                    ForEach(items) { item in
                        Circle().fill(item.id == current ? sportBlueLight : .white.opacity(0.22)).frame(width: 6, height: 6)
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .onAppear { if current == nil { current = initial ?? items.first?.id } }
    }
}

// MARK: - „Miért?"

/// The „miért?" page of one hint in the new look: a short lit head, what Boop sees, who sees what in it, the closing.
struct SportWhyPage: View {
    let why: SportWhy
    var body: some View {
        VKSheetFrame(tone: .terheles, eyebrow: "Miért javaslom?", title: why.title) {
            Text(why.sub).font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
            if !why.facts.isEmpty {
                VKTintCard(hue: sportBlue, padding: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Amit látok").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .top, spacing: 18) { facts }
                            VStack(alignment: .leading, spacing: 12) { facts }
                        }
                    }
                }
            }
            if !why.experts.isEmpty {
                VKTintCard(hue: sportBlue, padding: 16) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Ki mit lát benne").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        ForEach(Array(why.experts.enumerated()), id: \.offset) { _, e in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(e.label).font(.footnote.weight(.semibold)).foregroundStyle(VK.terheles2)
                                Text(e.text).font(.subheadline).italic(e.doubt)
                                    .foregroundStyle(e.doubt ? VK.ink2 : VK.ink).fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            Text(why.closing).font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
        }
    }

    private var facts: some View {
        ForEach(Array(why.facts.enumerated()), id: \.offset) { _, f in
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(f.value).font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
                    Text(f.unit).font(.footnote).foregroundStyle(VK.ink3)
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                Text(f.label).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }
}
