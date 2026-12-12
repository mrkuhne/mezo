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
    @State private var glow = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if VKLook.current.grafit { grafit } else { classic }
    }

    @ViewBuilder private var classic: some View {
        let week = store.current ?? AHetedWeek(monday: store.reviewed)
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        // the layout exploration (mezo-r36n9.415): the same scene on the canvas, or as a compact tile
        let form = MaLayout.form(.tanulas)
        let compact = form == .module
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: compact ? 12 : 16) {
                if MaLayout.isFinal {
                    // the final composition: the eyebrow never shortens a chip (the largest text sizes)
                    ATChipRow { ATChip("A heted"); ATChip(store.range, strong: false) }
                } else {
                HStack(spacing: 8) {
                    if form == .open {
                        ATCanvasHead(title: "A heted", detail: store.range, chevron: true)
                    } else if VKLook.current.atlas {
                        ATChip("A heted")
                        ATChip(store.range, strong: false)
                    } else {
                    VKEyebrow("A heted", VK.alvas2)
                    Text(store.range).font(.caption.weight(.bold)).foregroundStyle(VK.ink)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(.black.opacity(0.25)))
                    }
                    Spacer()
                }
                }
                Text(week.memoir?.title ?? "Átnézzük a hetedet")
                    .font(VKLook.current.atlas ? ATType.display(compact ? 23 : 28, VKLook.current.rich ? .bold : .demi, relativeTo: .title) : .system(size: 30, weight: .bold))
                    .foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, 70)
                HStack(spacing: 16) {
                    if steps > 0 {
                        VKDialRing(value: Double(done), max: Double(steps), word: nil, hue: .alvas, size: compact ? 60 : 72, endLabels: false,
                                   valueText: "\(done)/\(steps)", accessibilityName: "A heted")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(week.asks.isEmpty ? "Elolvasod két perc alatt" : "\(week.asks.count) gyors kérdés vár")
                            .font(.headline).foregroundStyle(VK.ink)
                        if !week.asks.isEmpty {
                            Text(ahWaitingLine(week)).font(.subheadline).foregroundStyle(VK.ink2)
                        }
                        if store.streak > 0 { AHetedStreakChip(weeks: store.streak) }
                    }
                }
                HStack(spacing: 8) {
                    Text(done > 0 ? "Folytatom" : "Kezdjük").font(.headline)
                    Image(systemName: "arrow.right").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(VKLook.current.atlas ? AT.onAction : VK.ground)
                .frame(maxWidth: .infinity, minHeight: compact ? 46 : 50)
                .background(Capsule().fill(VKLook.current.atlas ? AT.action : VK.fg))
            }
            .padding(form == .open ? 6 : compact ? 16 : 20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(AHetedGround(glow: glow, form: form))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja a heted")
        .onAppear { if !reduceMotion { withAnimation(.easeInOut(duration: 2.4).repeatForever()) { glow = true } } }
        .task { if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }
    }
}

/// The Monday scene's ground by look: the shipped painted card, or a Living Atlas card (mezo-r36n9.415): quiet
/// porcelain with a wash of blue, so Boop's message above it stays the page's one deep card.
private struct AHetedGround: ViewModifier {
    let glow: Bool
    var form: MaForm = .card
    func body(content: Content) -> some View {
        if form == .open {
            // on the canvas: the plate and its pool of ocean stand behind the words, with no edge around them
            content.background {
                ZStack {
                    // a pool of ocean with no edge, and the drawing in it
                    RadialGradient(colors: [ATTone.ocean.body.opacity(0.55), ATTone.ocean.body.opacity(0)], center: UnitPoint(x: 0.84, y: 0.22), startRadius: 0, endRadius: 190)
                    MaPlate.aHetedOpen
                }
                // the block is still a zoom source, so it is clipped to its own bounds: the pool fades out before every
                // side of them, and nothing of it reads as a card's edge
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.14),
                                             .init(color: .black, location: 0.72), .init(color: .clear, location: 0.98)],
                                     startPoint: .top, endPoint: .bottom))
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.86),
                                             .init(color: .clear, location: 1)],
                                     startPoint: .leading, endPoint: .trailing))
            }
        } else if form == .module {
            content.atCard(MaTone.aHeted, corners: ATLean.leading.corners) { MaPlate.aHeted }
        } else if VKLook.current.atlas {
            content.atCard(VKLook.current.rich ? MaTone.aHeted : .tinted(AT.blue)) {
                if VKLook.current.rich { MaPlate.aHeted } else {
                MaAtlasArt(icon: .journal, ink: "trace", tint: AT.blue, size: 128)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).offset(x: 12, y: -2)
                }
            }
        } else {
            content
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
    }
}

// MARK: - The Napló row (every day)

struct AHetedNaploRow: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    var body: some View {
        if VKLook.current.grafit { grafit } else { classic }
    }

    /// Graphite: open on the canvas — the head, the week and what it holds, the steps as a line of stations.
    @ViewBuilder private var grafit: some View {
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.isDone ? steps : store.done(hasHeti: ahHasHeti(store, testadatok))
        let line = store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen")
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text("A heted").font(.grTitle(23)).foregroundStyle(GR.ink)
                    Spacer(minLength: 8)
                    GRRowChevron()
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        if steps > 0 { Text(store.isDone ? "kész" : "\(done)/\(steps) lépés kész").font(.subheadline.weight(.medium)).foregroundStyle(GR.forest) }
                        Spacer(minLength: 8)
                        Text(store.range).font(.subheadline).foregroundStyle(GR.ink2)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        if steps > 0 { Text(store.isDone ? "kész" : "\(done)/\(steps) lépés kész").font(.subheadline.weight(.medium)).foregroundStyle(GR.forest) }
                        Text(store.range).font(.subheadline).foregroundStyle(GR.ink2)
                    }
                }
                if steps > 0 { GRDotLine(count: steps, filled: done, tone: .forest, check: true, dot: 18).padding(.vertical, 4) }
                Text(line).font(.subheadline).foregroundStyle(GR.ink).lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(GRPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A heted, \(store.range). \(line)." + (steps > 0 ? " \(done) kész a \(steps) lépésből." : ""))
        .accessibilityHint("Megnyitja a heted")
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private var classic: some View {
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

extension AHetedMaScene {
    /// Graphite (mezo-r36n9.419): the weekly review's entry open on the canvas — the head with the week and the
    /// count, the steps as a line of stations, the invitation and „Kezdjük", the ginkgo sprig beside them.
    @ViewBuilder fileprivate var grafit: some View {
        let week = store.current ?? AHetedWeek(monday: store.reviewed)
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        let title = week.memoir?.title ?? "Átnézzük a hetedet"
        let line = week.asks.isEmpty ? "Elolvasod két perc alatt" : "\(week.asks.count) gyors kérdés vár"
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("A heted").font(.grTitle(23)).foregroundStyle(GR.ink)
                    Spacer(minLength: 8)
                    if steps > 0 { Text("\(done)/\(steps)").font(ATType.display(17, .demi, relativeTo: .subheadline)).foregroundStyle(GR.ink) }
                }
                Text(store.range).font(.subheadline).foregroundStyle(GR.ink2)
                if steps > 0 { GRDotLine(count: steps, filled: done, tone: .forest).padding(.trailing, 132) }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(ATType.display(19, .demi, relativeTo: .headline)).foregroundStyle(GR.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(line).font(.subheadline).foregroundStyle(GR.ink)
                    if !week.asks.isEmpty { Text(ahWaitingLine(week)).font(.subheadline).foregroundStyle(GR.ink2) }
                    if store.streak > 0 { AHetedStreakChip(weeks: store.streak).padding(.top, 2) }
                }
                .padding(.trailing, 132)
                GRCapsuleLabel(done > 0 ? "Folytatom" : "Kezdjük", kind: .action, arrow: "arrow.right").padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .trailing) {
                GRArt("ginkgo-sprig", alignment: .trailing).frame(width: 168, height: 190).offset(x: 26, y: 8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(GRPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A heted, \(store.range). \(title). \(line)." + (steps > 0 ? " \(done) kész a \(steps) lépésből." : ""))
        .accessibilityHint("Megnyitja a heted áttekintését")
        .accessibilityAddTraits(.isButton)
        .task { if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }
    }
}
