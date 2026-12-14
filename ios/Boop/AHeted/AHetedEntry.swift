import SwiftUI
import BoopCore
import BoopDesign

/// The reviewed week's learning: the live card, else the latest estimate when it is that week (the card may have been
/// dismissed on Ma before „A heted” opened).
@MainActor func ahHetiCard(_ store: AHetedStore, _ td: TestadatokStore?) -> TDWeeklyCard? {
    if let c = td?.card, c.weekStart == store.reviewed { return c }
    guard let x = td?.explanation, x.weekStart == store.reviewed else { return nil }
    return TDWeeklyCard(weekStart: x.weekStart, weekEnd: tdAddDays(x.weekStart, 6) ?? x.weekStart, status: x.status, confidence: x.confidence,
                        appliedBaseKcal: x.appliedBaseKcal, posteriorSdKcal: x.posteriorSdKcal, stepKcal: x.stepKcal,
                        usableDays: x.usableDays, weighInDays: x.weighInDays, excludedDays: x.excludedDays)
}

/// Whether the reviewed week has a Heti tanulás step: that week's estimate exists, or he already reviewed it.
@MainActor func ahHasHeti(_ store: AHetedStore, _ td: TestadatokStore?) -> Bool {
    store.hetiReviewed || td?.card?.weekStart == store.reviewed || td?.explanation?.weekStart == store.reviewed
}

/// „3 minta · 5 dolog rólad · kb. 2 perc” — what waits, in words.
@MainActor func ahWaitingLine(_ week: AHetedWeek) -> String {
    var parts: [String] = []
    if !week.patterns.isEmpty { parts.append("\(week.patterns.count) minta") }
    if !week.candidates.isEmpty { parts.append("\(week.candidates.count) dolog rólad") }
    let minutes = max(1, Int((Double(week.asks.count) * 15 / 60).rounded(.up)))
    parts.append("kb. \(minutes) perc")
    return parts.joined(separator: " · ")
}

// MARK: - The Monday scene on Ma (in the Heti tanulás slot until „Kész a hetem”)

struct AHetedMaScene: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    var body: some View {
        let week = store.current ?? AHetedWeek(monday: store.reviewed)
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    RZMedal("book.pages", size: 34, style: .cocoa)
                    Text("A HETED").rzLabel(RZ.copperText, tracking: 2)
                    Text(store.range).font(.caption.weight(.semibold)).foregroundStyle(RZ.ink)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Capsule().fill(Color.vk(.white.opacity(0.12), light: .white.opacity(0.8))))
                    Spacer(minLength: 0)
                }
                Text(week.memoir?.title ?? "Átnézzük a hetedet").font(RZType.hero).foregroundStyle(RZ.ink)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 16) {
                    if steps > 0 {
                        RZGaugeMedal(value: Double(done) / Double(max(steps, 1)), text: "\(done)/\(steps)", hue: VK.alvas, size: 76)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        // a glyph and a number say „N kérdés” / „két perc”; the longer line is VoiceOver's
                        (week.asks.isEmpty ? Label("2 perc", systemImage: "timer") : Label("\(week.asks.count)", systemImage: "questionmark.bubble"))
                            .font(RZType.rowTitle).monospacedDigit().foregroundStyle(RZ.ink)
                            .accessibilityLabel(week.asks.isEmpty ? "Elolvasod két perc alatt" : "\(week.asks.count) gyors kérdés vár. \(ahWaitingLine(week))")
                        if store.streak > 0 { AHetedStreakChip(weeks: store.streak) }
                    }
                }
                // the whole scene is the button: this is its copper pill
                HStack(spacing: 8) {
                    Text(done > 0 ? "Folytatom" : "Kezdjük").font(RZType.display(16, .semibold, relativeTo: .subheadline))
                    Image(systemName: "arrow.right").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(RZ.onMetal).frame(maxWidth: .infinity, minHeight: 50)
                .background(RZ.metal, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.28), lineWidth: 0.8))
            }
            .rzPane(padding: 20, radius: RZ.Radius.hero, tint: VK.alvas.opacity(0.07))
            .contentShape(Rectangle())
        }
        .buttonStyle(RZPress(scale: 0.985))
        .accessibilityHint("Megnyitja a heted")
        .task { if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }
    }
}

// MARK: - The Napló row (every day)

struct AHetedNaploRow: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    var body: some View {
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        Button(action: onOpen) {
            HStack(spacing: 14) {
                ahIcon("kaja-ikon-journal", 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text("A heted · " + store.range).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Text(store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen"))
                        .font(.footnote).foregroundStyle(VK.ink2).lineLimit(2)
                }
                Spacer(minLength: 8)
                if steps > 0 {
                    VKDialRing(value: Double(store.isDone ? steps : done), max: Double(steps), word: nil, hue: .alvas, size: 44,
                               endLabels: false, valueText: store.isDone ? "kész" : "\(done)/\(steps)", accessibilityName: "A heted")
                }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
            }
            .padding(14).background { VKGlass() }.vkTint(VK.alvas, strength: 0.2)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja a heted")
    }
}
