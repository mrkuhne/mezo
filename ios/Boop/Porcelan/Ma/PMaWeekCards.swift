import SwiftUI
import BoopCore
import BoopDesign

// The two weekly cards of Ma in the Porcelán face — the same data, the same two doors and the same dismiss as the
// shipping `MaTanulasScene` / `AHetedMaScene`, on a porcelain tile instead of the purple gradient.

/// „Heti tanulás": the week's learned energy step (the shipping card's content, one for one).
struct PMaTanulasCard: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCTile {
            VStack(alignment: .leading, spacing: 16) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 8) {
                            PCGlyphSeat("lightbulb", hue: .food, size: 30)
                            PCStatusPill(tdWeekRange(card.weekStart), hue: .food)
                            Spacer(minLength: 0)
                        }
                        HStack(alignment: .center, spacing: 12) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(tdSigned(card.stepKcal)).font(PCFont.number(46, .semibold, relativeTo: .largeTitle))
                                    .foregroundStyle(PC.ink)
                                Text("kcal").font(.system(.title3, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3)
                            }
                            .lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 0)
                            if !typeSize.isAccessibilitySize {
                                PCObject("pc-obj-etel", fallback: "fork.knife", hue: .food, size: 64, plinth: false)
                            }
                        }
                        HStack(spacing: 10) {
                            Text(tdKcal(card.appliedBaseKcal - card.stepKcal)).strikethrough().foregroundStyle(PC.ink3)
                            Image(systemName: "arrow.right").foregroundStyle(PC.actionText).accessibilityHidden(true)
                            Text("\(tdKcal(card.appliedBaseKcal)) kcal").foregroundStyle(PC.ink)
                            Spacer(minLength: 0)
                            if let line = tdSuspiciousLine(card) {
                                // the question „Hiányos volt?” as a chip: the day only, the sentence is spoken
                                HStack(spacing: 6) {
                                    Image(systemName: "questionmark").font(.caption.weight(.bold)).foregroundStyle(PC.warmDeep)
                                    Text(line.components(separatedBy: " ").first ?? "").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                                }
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(Capsule().fill(PC.warmSoft))
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(line)
                            }
                        }
                        .font(PCFont.number(17, .semibold, relativeTo: .headline))
                        week
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Heti tanulás, \(tdWeekRange(card.weekStart)). \(tdCardHeadline(card)). \(tdKcal(card.appliedBaseKcal)) kilokalória")
                .accessibilityHint("Megnyitja a heti tanulást")
                HStack(spacing: 12) {
                    Spacer(minLength: 0)
                    PCRoundButton("checkmark", label: "Rendben, elrejtem", size: 48, action: onDismiss)
                    PCRoundButton("arrow.right", label: "Megnézem", filled: true, size: 48, action: onOpen)
                }
            }
        }
    }

    /// The usable days of the week as seven pressed-in beads, the good ones raised in green.
    private var week: some View {
        PCWell(padding: 12) {
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    Circle().fill(i < card.usableDays ? PC.better : PC.ink3.opacity(0.18)).frame(width: 12, height: 12)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(card.usableDays) jó nap a hétből, hétfőtől vasárnapig")
    }
}

/// „A heted": the weekly review entry (the shipping card's content, one for one).
struct PMaHetedCard: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    var body: some View {
        let week = store.current ?? AHetedWeek(monday: store.reviewed)
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        Button(action: onOpen) {
            PCTile {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        PCStatusPill(store.range, hue: .sleep)
                        Spacer(minLength: 0)
                        PCObject("pc-obj-naplo", fallback: "book.closed", hue: .sleep, size: 56, plinth: false)
                    }
                    Text(week.memoir?.title ?? "Átnézzük a hetedet").font(PCFont.display(26, .semibold, relativeTo: .title))
                        .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 16) {
                        if steps > 0 {
                            PCDial(value: Double(done), max: Double(steps), hue: .sleep, size: 72,
                                   valueText: "\(done)/\(steps)", accessibilityName: "A heted")
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: week.asks.isEmpty ? "clock" : "questionmark.bubble").foregroundStyle(PC.ink3)
                                    .accessibilityHidden(true)
                                Text(week.asks.isEmpty ? "2 perc" : "\(week.asks.count)")
                                    .font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                            }
                            if store.streak > 0 {
                                HStack(spacing: 6) {
                                    Image(systemName: "flame.fill").foregroundStyle(PC.load).accessibilityHidden(true)
                                    Text("\(store.streak)").font(PCFont.number(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)
                                }
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: done > 0 ? "arrow.right" : "play.fill").font(.headline.weight(.bold)).foregroundStyle(PC.onAction)
                            .frame(width: 48, height: 48).background(Circle().fill(PC.action)).accessibilityHidden(true)
                    }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(["A heted, \(store.range)", week.memoir?.title ?? "Átnézzük a hetedet",
                             week.asks.isEmpty ? "Elolvasod két perc alatt" : "\(week.asks.count) gyors kérdés vár",
                             week.asks.isEmpty ? nil : ahWaitingLine(week),
                             steps > 0 ? "\(done) a \(steps) lépésből kész" : nil,
                             store.streak > 0 ? "\(store.streak). hét sorban" : nil,
                             done > 0 ? "Folytatom" : "Kezdjük"].compactMap { $0 }.joined(separator: ". "))
        .accessibilityHint("Megnyitja a heted")
        .accessibilityAddTraits(.isButton)
        .task { if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }
    }
}
