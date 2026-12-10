import SwiftUI
import BoopCore
import BoopDesign

// „A heted” (mezo-r36n9.320) — the shared pieces of the Monday scene, the page and the reward screen, moved from the
// approved spike (`spike/boop-a-heted`, round 6).

func ahIcon(_ name: String, _ size: CGFloat) -> some View {
    Image(name).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
}

extension AHetedAsk {
    var hue: Color { switch kind { case .pattern: VK.alvas2; case .fact: VK.regen2; case .lifeEvent: VK.terheles2 } }
    var icon: String { switch kind { case .pattern: "kaja-ikon-trend"; case .fact: "kaja-ikon-memory"; case .lifeEvent: "kaja-ikon-journal" } }
}

extension AHetedNumber {
    var icon: String {
        switch id {
        case "workouts": "kaja-ikon-load"
        case "sleep": "kaja-ikon-sleep"
        case "best": "kaja-ikon-react-good"
        case "hardest": "kaja-ikon-react-bad"
        default: "kaja-ikon-checkin"
        }
    }
    var hue: Color {
        switch id {
        case "workouts": VK.terheles
        case "sleep": VK.alvas
        case "best": VK.better
        case "hardest": VK.worse
        default: VK.regen
        }
    }
}

struct AHetedStreakChip: View {
    let weeks: Int
    var body: some View {
        HStack(spacing: 6) {
            ahIcon("kaja-ikon-target", 22)
            Text("\(weeks). hét sorban").font(.footnote.weight(.bold)).foregroundStyle(VK.ink)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(.black.opacity(0.25)))
        .overlay(Capsule().strokeBorder(VK.terheles2.opacity(0.5)))
        .accessibilityElement(children: .combine)
    }
}
/// A carousel whose position the page can drive (to step to the next card after an answer), dots under it.
struct AHetedDeck<Item: Identifiable, Page: View>: View {
    let items: [Item]
    @Binding var current: Item.ID?
    var widthFraction: CGFloat = 0.88
    var height: CGFloat? = nil
    @ViewBuilder let page: (Item) -> Page
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tallest: CGFloat = 0
    var body: some View {
        if typeSize.isAccessibilitySize {
            // the largest text sizes: the cards stack, each as tall as its text (no horizontal paging)
            VStack(spacing: 12) { ForEach(items) { item in page(item) } }
        } else {
            paged
        }
    }

    private var paged: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(items) { item in
                        page(item).frame(height: height ?? (tallest > 0 ? tallest : nil))
                            // every card as tall as the longest text needs: nothing is cut, the row stays even
                            .background(alignment: .top) {
                                page(item).fixedSize(horizontal: false, vertical: true).hidden()
                                    .background(GeometryReader { g in Color.clear.preference(key: AHetedTallest.self, value: g.size.height) })
                                    .accessibilityHidden(true).allowsHitTesting(false)
                            }
                            .containerRelativeFrame(.horizontal) { w, _ in (w - 32) * widthFraction }
                            .id(item.id)
                    }
                }
                .scrollTargetLayout().padding(.horizontal, 16)
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $current, anchor: .leading)
            .scrollIndicators(.hidden)
            .padding(.horizontal, -16)
            HStack(spacing: 6) {
                ForEach(items) { it in
                    Capsule().fill(it.id == current ? VK.ink : VK.ink3.opacity(0.6)).frame(width: it.id == current ? 18 : 6, height: 6)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: current)
            .accessibilityHidden(true)
        }
        .onAppear { if current == nil { current = items.first?.id } }
        .onPreferenceChange(AHetedTallest.self) { h in if abs(h - tallest) > 0.5 { tallest = h } }
    }
}

private struct AHetedTallest: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// A scene's head: eyebrow, title, optional trailing.
struct AHetedSceneHead: View {
    let eyebrow: String
    let title: String
    let color: Color
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                VKEyebrow(eyebrow, color)
                Text(title).font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2) }
        }
    }
}

// MARK: - Stamps, sparks, belief

/// The verdict as a stamp on the card, with an undo.
struct AHetedStamp: View {
    let verdict: AHetedVerdict
    let kind: AHetedAsk.Kind
    var canUndo = true
    let undo: () -> Void
    var body: some View {
        let (text, color, icon): (String, Color, String) = switch verdict {
        case .yes: (kind == .pattern ? "Igaz — beépítem" : "Megjegyeztem", VK.better, "checkmark")
        case .watch: ("Figyeljük tovább", VK.terheles2, "eye")
        case .no: (kind == .pattern ? "Nem rólad szól" : "Elfelejtettem", VK.worse, "xmark")
        case .refined: ("Pontosítva megjegyeztem", VK.better, "pencil")
        }
        HStack(spacing: 10) {
            Image(systemName: icon).font(.subheadline.weight(.heavy)).foregroundStyle(VK.ground)
                .frame(width: 30, height: 30).background(Circle().fill(color))
            Text(text).font(.headline).foregroundStyle(VK.ink)
            Spacer(minLength: 8)
            if canUndo {
                Button("Visszavonom", action: undo).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2).frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 12).frame(minHeight: 50)
        .background(Capsule().fill(color.opacity(0.18)))
        .overlay(Capsule().strokeBorder(color.opacity(0.6), lineWidth: 1.5))
    }
}

/// A short burst of sparks when a card is answered „yes".
struct AHetedSparkle: View {
    let hue: Color
    @State private var go = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        if !reduceMotion {
            ZStack {
                ForEach(0..<14, id: \.self) { i in
                    let a = Double(i) / 14 * 2 * .pi
                    Circle().fill(i.isMultiple(of: 3) ? VK.terheles2 : (i.isMultiple(of: 2) ? hue : VK.regen2))
                        .frame(width: i.isMultiple(of: 2) ? 7 : 5)
                        .offset(x: go ? cos(a) * 120 : 0, y: go ? sin(a) * 90 : 0)
                        .opacity(go ? 0 : 1)
                }
            }
            .onAppear { withAnimation(.easeOut(duration: 0.9)) { go = true } }
        }
    }
}

/// A small ring: how often the pattern held.
struct AHetedBelief: View {
    let hits: Int, misses: Int
    let hue: Color
    var body: some View {
        let share = Double(hits) / Double(max(1, hits + misses))
        ZStack {
            Circle().stroke(VK.fg.opacity(0.12), lineWidth: 5)
            Circle().trim(from: 0, to: share).stroke(hue, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
            Text("\(hits)/\(hits + misses)").font(.caption2.weight(.bold)).foregroundStyle(VK.ink)
        }
        .accessibilityLabel("\(hits + misses) alkalomból \(hits)-szer igaz")
    }
}

// MARK: - The floating dock

/// Pinned at the bottom of the page the whole way down: the living flame ring that fills one step per answer, the
/// steps left with a „+1" that floats up, and „Kész" — lit up once everything is answered.
struct AHetedDock: View {
    let done: Int
    let total: Int
    var locked = false
    var onLocked: () -> Void = {}
    let onDone: () -> Void
    @State private var bump = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var all: Bool { done >= total }

    var body: some View {
        HStack(spacing: 14) {
            AHetedFlameRing(done: done, total: total)
                .frame(width: 70, height: 70)
                .overlay(alignment: .topTrailing) { AHetedPlusOne(trigger: bump).offset(x: 6, y: -6) }
            VStack(alignment: .leading, spacing: 2) {
                Text("A heted").font(.subheadline).foregroundStyle(VK.ink2)
                Text(all ? "Minden kész" : "Még \(total - done) lépés").font(.headline.weight(.bold)).foregroundStyle(VK.ink)
                    .contentTransition(.numericText(value: Double(done)))
            }
            Spacer(minLength: 6)
            Button(action: locked ? onLocked : onDone) {
                HStack(spacing: 6) {
                    Image(systemName: locked ? "lock.fill" : "checkmark").font(.subheadline.weight(.bold))
                    Text(locked ? "Heti tanulás" : (all ? "Kész a hetem" : "Kész")).font(.subheadline.weight(.bold))
                }
                .foregroundStyle(all ? VK.ground : VK.ink)
                .padding(.horizontal, 16).frame(minHeight: 48)
                .background(Capsule().fill(all ? AnyShapeStyle(LinearGradient(colors: [VK.regen2, VK.alvas2], startPoint: .leading, endPoint: .trailing))
                                               : AnyShapeStyle(VK.fg.opacity(0.1))))
                .shadow(color: all ? VK.regen2.opacity(0.5) : .clear, radius: 12)
                .fixedSize()
            }
            .buttonStyle(.plain)
            .accessibilityHint(locked ? "A hét zárása előtt nézd át a heti tanulást. Odagörget." : "Lezárja a hetet. Amire nem válaszoltál, jövő héten visszajön.")
        }
        .padding(.leading, 12).padding(.trailing, 10).padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(VK.fg.opacity(0.12)))
        }
        .shadow(color: .black.opacity(0.3), radius: 20, y: 8)
        .padding(.horizontal, 16).padding(.bottom, 8)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .animation(reduceMotion ? nil : .smooth, value: all)
        .onChange(of: done) { old, new in if new > old { bump += 1 } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(total) kérdésből \(done) megválaszolva")
    }
}

/// The week's progress as a living ring: the arc's colours keep drifting round, a flame rides its tip and flickers,
/// and the glow grows with every answer — at full the whole ring burns. Reduce Motion: still colours, still flame.
struct AHetedFlameRing: View {
    let done: Int
    let total: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var fraction: Double { total == 0 ? 1 : min(1, Double(done) / Double(total)) }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate
            let f = fraction
            GeometryReader { g in
                let side = min(g.size.width, g.size.height)
                let line: CGFloat = 8
                let r = (side - line) / 2 - 4
                let base = (t * 0.08).truncatingRemainder(dividingBy: 1)
                let colors = (0..<5).map { Color(hue: (base + Double($0) * 0.16).truncatingRemainder(dividingBy: 1), saturation: 0.72, brightness: 1) }
                let tipAngle = Angle.degrees(-90 + 360 * f)
                ZStack {
                    Circle().stroke(VK.fg.opacity(0.1), lineWidth: line).frame(width: r * 2, height: r * 2)
                    Circle().trim(from: 0, to: max(0.0001, f))
                        .stroke(AngularGradient(colors: colors + [colors[0]], center: .center, angle: .degrees(-90)),
                                style: StrokeStyle(lineWidth: line, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: r * 2, height: r * 2)
                        .shadow(color: colors[2].opacity(0.25 + 0.55 * f), radius: 3 + 9 * f)
                    if done > 0 || total == 0 {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 15 + 7 * f, weight: .bold))
                            .foregroundStyle(LinearGradient(colors: [Color(hue: 0.15, saturation: 0.6, brightness: 1),
                                                                     Color(hue: 0.07, saturation: 0.9, brightness: 1),
                                                                     Color(hue: 0.0, saturation: 0.85, brightness: 0.95)],
                                                            startPoint: .top, endPoint: .bottom))
                            .scaleEffect(1 + 0.09 * sin(t * 9) + 0.04 * sin(t * 23), anchor: .bottom)
                            .rotationEffect(.degrees(6 * sin(t * 7)), anchor: .bottom)
                            .shadow(color: .orange.opacity(0.5 + 0.4 * f), radius: 4 + 8 * f)
                            .offset(x: r * cos(tipAngle.radians), y: r * sin(tipAngle.radians) - 4)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text("\(done)").font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(VK.ink)
                            .contentTransition(.numericText(value: Double(done)))
                        Text("/\(total)").font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
                    }
                    .minimumScaleFactor(0.6).lineLimit(1).frame(width: r * 1.5)
                }
                .frame(width: g.size.width, height: g.size.height)
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.25), value: done)
        .accessibilityHidden(true)
    }
}

struct AHetedPlusOne: View {
    let trigger: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Text("+1").font(.caption.weight(.heavy)).foregroundStyle(VK.regen2)
            .offset(y: shown ? -22 : 0).opacity(shown ? 0 : (trigger == 0 ? 0 : 1))
            .onChange(of: trigger) {
                guard !reduceMotion else { return }
                shown = false
                withAnimation(.easeOut(duration: 0.8)) { shown = true }
            }
            .accessibilityHidden(true)
    }
}

/// Falling confetti for the reward screen (static dots under Reduce Motion).
struct AHetedConfetti: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let colors: [Color] = [VK.alvas2, VK.regen2, VK.terheles2, VK.protein, VK.fat]
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                let t = reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)
                for i in 0..<60 {
                    let seed = Double(i) * 12.9898
                    let x = (sin(seed) * 0.5 + 0.5) * size.width + sin(t * 1.3 + seed) * 18
                    let speed = 40 + (cos(seed) * 0.5 + 0.5) * 70
                    let y = (t * speed + (sin(seed * 3) * 0.5 + 0.5) * size.height).truncatingRemainder(dividingBy: size.height + 40) - 20
                    let w = 6 + (sin(seed * 7) * 0.5 + 0.5) * 6
                    var r = Path(roundedRect: CGRect(x: -w / 2, y: -3, width: w, height: 6), cornerRadius: 2)
                    r = r.applying(CGAffineTransform(rotationAngle: t * 2 + seed)).applying(CGAffineTransform(translationX: x, y: y))
                    ctx.fill(r, with: .color(colors[i % colors.count].opacity(0.85)))
                }
            }
        }
    }
}
