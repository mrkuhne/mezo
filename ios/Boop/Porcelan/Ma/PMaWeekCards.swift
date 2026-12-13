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
                            Text("HETI TANULÁS").font(PCFont.label).tracking(1.4).foregroundStyle(PC.ink3)
                            PCStatusPill(tdWeekRange(card.weekStart), hue: .food)
                            Spacer(minLength: 0)
                        }
                        HStack(alignment: .center, spacing: 12) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Text(tdSigned(card.stepKcal)).font(PCFont.number(46, .semibold, relativeTo: .largeTitle))
                                        .foregroundStyle(PC.ink)
                                    Text("kcal").font(.system(.title3, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3)
                                }
                                .lineLimit(1).minimumScaleFactor(0.7)
                                Text(tdCardHeadline(card)).font(PCFont.tile).foregroundStyle(PC.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                            if !typeSize.isAccessibilitySize {
                                PCObject("pc-obj-etel", fallback: "fork.knife", hue: .food, size: 78, plinth: false)
                            }
                        }
                        HStack(spacing: 10) {
                            Text(tdKcal(card.appliedBaseKcal - card.stepKcal)).strikethrough().foregroundStyle(PC.ink3)
                            Image(systemName: "arrow.right").foregroundStyle(PC.actionText).accessibilityHidden(true)
                            Text("\(tdKcal(card.appliedBaseKcal)) kcal").foregroundStyle(PC.ink)
                        }
                        .font(PCFont.number(17, .semibold, relativeTo: .headline))
                        week
                        if let line = tdSuspiciousLine(card) {
                            PCWell(padding: 12) {
                                HStack(alignment: .top, spacing: 10) {
                                    PCGlyphSeat("questionmark", hue: .food, size: 28)
                                    Text(line).font(PCFont.body).foregroundStyle(PC.ink2)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja a heti tanulást")
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { buttons }
                    VStack(spacing: 10) { buttons }
                }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        PCPrimaryButton("Megnézem", symbol: "arrow.right", action: onOpen)
        PCSecondaryButton("Rendben", action: onDismiss).accessibilityHint("Elrejti a kártyát")
    }

    /// The usable days of the week as seven pressed-in beads, the good ones raised in green.
    private var week: some View {
        PCWell(padding: 12) {
            HStack(spacing: 6) {
                ForEach(Array(["H", "K", "Sz", "Cs", "P", "Sz", "V"].enumerated()), id: \.offset) { i, d in
                    VStack(spacing: 6) {
                        Circle().fill(i < card.usableDays ? PC.better : PC.ink3.opacity(0.18)).frame(width: 12, height: 12)
                        Text(d).font(.caption2.weight(.semibold)).foregroundStyle(PC.ink3)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(card.usableDays) jó nap a hétből")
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
                        Text("A HETED").font(PCFont.label).tracking(1.4).foregroundStyle(PC.ink3)
                        PCStatusPill(store.range, hue: .sleep)
                        Spacer(minLength: 0)
                    }
                    HStack(alignment: .center, spacing: 12) {
                        Text(week.memoir?.title ?? "Átnézzük a hetedet").font(PCFont.display(26, .semibold, relativeTo: .title))
                            .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        PCObject("pc-obj-naplo", fallback: "book.closed", hue: .sleep, size: 72, plinth: false)
                    }
                    HStack(spacing: 16) {
                        if steps > 0 {
                            PCDial(value: Double(done), max: Double(steps), hue: .sleep, size: 72,
                                   valueText: "\(done)/\(steps)", accessibilityName: "A heted")
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text(week.asks.isEmpty ? "Elolvasod két perc alatt" : "\(week.asks.count) gyors kérdés vár")
                                .font(PCFont.tile).foregroundStyle(PC.ink)
                            if !week.asks.isEmpty {
                                Text(ahWaitingLine(week)).font(PCFont.body).foregroundStyle(PC.ink2)
                            }
                            if store.streak > 0 { PCStatusPill("\(store.streak). hét sorban", hue: .load) }
                        }
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 8) {
                        Text(done > 0 ? "Folytatom" : "Kezdjük").font(PCFont.bodyStrong)
                        Image(systemName: "arrow.right").font(.subheadline.weight(.bold))
                    }
                    .foregroundStyle(PC.onAction).frame(maxWidth: .infinity, minHeight: 50)
                    .background(Capsule().fill(PC.action))
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityHint("Megnyitja a heted")
        .task { if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }
    }
}
