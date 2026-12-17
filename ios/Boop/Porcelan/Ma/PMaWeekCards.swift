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

    /// What the card says aloud: everything that is no longer written on it.
    private var spoken: String {
        var parts = ["Heti tanulás, \(tdWeekRange(card.weekStart))", tdCardHeadline(card),
                     "\(tdKcal(card.appliedBaseKcal - card.stepKcal)) kilokalóriáról \(tdKcal(card.appliedBaseKcal)) kilokalóriára",
                     "\(card.usableDays) jó nap a hétből"]
        if let line = tdSuspiciousLine(card) { parts.append(line) }
        return parts.joined(separator: ". ")
    }

    /// What to do, the change and the week's good days (owner, 2026-12-17: the card has to say what it wants). The base moving has no good or bad side,
    /// so up is warm and down is cool, the look's own temperatures.
    var body: some View {
        let up = card.stepKcal > 0
        PCTile(padding: 14) {
            HStack(spacing: 12) {
                Button(action: onOpen) {
                    HStack(spacing: 14) {
                        PCObject("pc-ico-flame", fallback: "flame.fill", hue: .food, size: 48, plinth: false)
                        VStack(alignment: .leading, spacing: 7) {
                            Text("Nézd át a múlt heted").font(PCFont.tile).foregroundStyle(PC.ink)
                                .lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 6) {
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text(tdSigned(card.stepKcal)).font(PCFont.number(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                                    Text("kcal").font(.system(.footnote, design: .rounded).weight(.medium)).foregroundStyle(PC.ink2)
                                }
                                .lineLimit(1).minimumScaleFactor(0.7)
                                if card.stepKcal != 0 {
                                    Image(systemName: up ? "arrow.up.right" : "arrow.down.right").font(.subheadline.weight(.bold))
                                        .foregroundStyle(up ? PC.load : PC.recovery)
                                }
                            }
                            HStack(spacing: 4) {
                                ForEach(0..<7, id: \.self) { i in
                                    Capsule().fill(i < card.usableDays ? PC.recovery : PC.ink3.opacity(0.2)).frame(width: 14, height: 6)
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
                .accessibilityHint("Megnyitja a heti tanulást")
                .accessibilityAddTraits(.isButton)
                PCRoundButton("checkmark", label: "Rendben, elrejtem", size: 48, action: onDismiss)
            }
        }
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
            PCTile(tint: .sky) {
                HStack(spacing: 14) {
                    PCObject("pc-obj-naplo", fallback: "book.closed", hue: .sky, size: 76, plinth: false)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(done > 0 ? "Folytasd a múlt heted" : "Nézd át a múlt heted").font(PCFont.display(20, .semibold, relativeTo: .title3))
                            .foregroundStyle(PC.ink).lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 12) {
                            if !week.asks.isEmpty { mark("questionmark.bubble.fill", "\(week.asks.count)", PCHue.sky.text) }
                            if store.streak > 0 { mark("flame.fill", "\(store.streak)", PC.load) }
                        }
                    }
                    Spacer(minLength: 0)
                    ZStack {
                        if steps > 0 { PCDial(value: Double(done), max: Double(steps), hue: .sky, size: 64, valueText: "", accessibilityName: "A heted") }
                        Image(systemName: done > 0 ? "arrow.right" : "play.fill").font(.subheadline.weight(.bold)).foregroundStyle(PC.onAction)
                            .frame(width: 42, height: 42).background(Circle().fill(PC.action))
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

    private func mark(_ symbol: String, _ value: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(color)
            Text(value).font(PCFont.number(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)
        }
    }
}
