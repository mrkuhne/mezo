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
    parts.append("kb. \(ahMinutes(week)) perc")
    return parts.joined(separator: " · ")
}

/// About how long the open questions take: 15 seconds each, at least a minute.
func ahMinutes(_ week: AHetedWeek) -> Int { max(1, Int((Double(week.asks.count) * 15 / 60).rounded(.up))) }

// MARK: - The Monday scene on Ma (in the Heti tanulás slot until „Kész a hetem”)

struct AHetedMaScene: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @State private var glow = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let week = store.current ?? AHetedWeek(monday: store.reviewed)
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    VKEyebrow("A heted", VK.alvas2)
                    if !GLLook.on {
                        Text(store.range).font(.caption.weight(.bold)).foregroundStyle(VK.ink)
                            .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(.black.opacity(0.25)))
                    }
                    Spacer()
                }
                Text(week.memoir?.title ?? "Átnézzük a hetedet").font(.system(size: 30, weight: .bold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, 70)
                HStack(spacing: 16) {
                    if steps > 0 {
                        VKDialRing(value: Double(done), max: Double(steps), word: nil, hue: .alvas, size: 72, endLabels: false,
                                   valueText: "\(done)/\(steps)", accessibilityName: "A heted")
                    }
                    if GLLook.on {
                        // What waits, as counted icons; the play disc is what a tap does.
                        VStack(alignment: .leading, spacing: 6) {
                            if !week.asks.isEmpty { GLIconValue("questionmark.bubble.fill", "\(week.asks.count)", label: "Gyors kérdés") }
                            if !week.patterns.isEmpty { GLIconValue("sparkles", "\(week.patterns.count)", label: "Minta") }
                            if !week.candidates.isEmpty { GLIconValue("person.fill", "\(week.candidates.count)", label: "Dolog rólad") }
                            GLIconValue("clock", week.asks.isEmpty ? "2" : "\(ahMinutes(week))", unit: "perc", label: "Kb. idő")
                            if store.streak > 0 { AHetedStreakChip(weeks: store.streak) }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "play.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(GL.onFill)
                            .frame(width: 56, height: 56)
                            .background(Circle().fill(LinearGradient(colors: [GL.fillA, GL.fillB], startPoint: .topLeading, endPoint: .bottomTrailing)))
                            .shadow(color: GL.fillA.opacity(0.35), radius: 10, y: 4)
                            .accessibilityHidden(true)
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(week.asks.isEmpty ? "Elolvasod két perc alatt" : "\(week.asks.count) gyors kérdés vár")
                                .font(.headline).foregroundStyle(VK.ink)
                            if !week.asks.isEmpty {
                                Text(ahWaitingLine(week)).font(.subheadline).foregroundStyle(VK.ink2)
                            }
                            if store.streak > 0 { AHetedStreakChip(weeks: store.streak) }
                        }
                    }
                }
                if !GLLook.on {
                    HStack(spacing: 8) {
                        Text(done > 0 ? "Folytatom" : "Kezdjük").font(.headline)
                        Image(systemName: "arrow.right").font(.subheadline.weight(.bold))
                    }
                    .foregroundStyle(VK.ground).frame(maxWidth: .infinity, minHeight: 50).background(Capsule().fill(VK.fg))
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack(alignment: .topTrailing) {
                    LinearGradient(colors: [VK.alvas.opacity(0.6), VK.terheles.opacity(0.22), VK.ground.opacity(0.9)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading)
                    ahIcon("kaja-ikon-journal", 128).rotationEffect(.degrees(glow ? -4 : -10))
                        .shadow(color: VK.alvas.opacity(0.6), radius: 30).offset(x: 26, y: 18)
                }
                .background(VK.ground)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityValue(GLLook.on ? "\(store.range), \(week.asks.isEmpty ? "Elolvasod két perc alatt" : ahWaitingLine(week))" : "")
        .accessibilityHint(GLLook.on ? (done > 0 ? "Folytatod a heted" : "Elkezded a heted") : "Megnyitja a heted")
        .onAppear { if !reduceMotion { withAnimation(.easeInOut(duration: 2.4).repeatForever()) { glow = true } } }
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
