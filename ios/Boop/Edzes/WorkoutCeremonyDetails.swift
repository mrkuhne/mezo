import SwiftUI
import BoopCore
import BoopDesign

/// The second step of the workout close (spec §4.2, mezo-r36n9.240.7): recap, kcal, muscles, note, ways out. A section
/// with nothing to say is left out.
struct WorkoutCeremonyDetails: View {
    let facts: WorkoutCeremonyFacts
    /// The frozen session and its close: the gym block is built from them at once (Aznapi mozgás S2).
    let session: WorkoutSession
    let closedAt: Date
    /// From the server, and it may come while the page is open; until then there is no kcal, never a guess.
    let energy: WorkoutEnergy?
    /// The note's moment is the close: none in review.
    let notes: ClosingNotes?
    let review: Bool
    let safeTop: CGFloat
    /// The new look shows the whole closing on this one page, so the ceremony's pass runs here (`PZarasPage`).
    var pass: CeremonyPass? = nil
    var onSkip: () -> Void = {}
    let onNote: () -> Void, onBack: () -> Void, onDone: () -> Void

    @Environment(\.dynamicTypeSize) var type
    @Environment(\.pcFigureSex) var figureSex
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @AccessibilityFocusState var recapFocused: Bool
    @Environment(\.trainClient) var train
    @Environment(\.serverCache) var cache
    /// The day's movement read: once it holds this session's block, the block swaps in with comparison and effort.
    @State var movement: NapiMozgasStore?

    var day: DayMovement? {
        #if DEBUG
        if let sample = PZaras.sampleDay(session, closedAt: closedAt) { return sample }
        #endif
        if case .loaded(let d, _) = movement?.state { return d }
        return nil
    }

    var localID: String { "gym:\(session.ref.uuidString)" }

    var block: MovementBlock {
        Self.pick(local: .gym(session: session, energy: energy, closedAt: closedAt), day: day,
                  sessionStart: session.startedAt)
    }
    let hue = Hue.mozgas

    var body: some View {
        Group { if PorcelanLook.on { porcelainFace } else { classicFace } }
        // The day read re-runs when the server's kcal arrives (the finish has landed), and once more a little later.
        .task(id: energy) {
            if movement == nil {
                movement = NapiMozgasStore(date: EdzesFulBuild.ymd(closedAt), train: train, cache: cache)
            }
            await movement?.load()
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { await movement?.load() }
        }
        .task {
            // Once, after the step has changed: VoiceOver can't be pointed at a page that is still arriving.
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { recapFocused = true }
            // In the new look this is the cover's first page: the first try can come before the cover is up.
            guard PorcelanLook.on else { return }
            try? await Task.sleep(for: .seconds(0.8))
            if !Task.isCancelled, !recapFocused { recapFocused = true }
        }
    }

    var classicFace: some View {
        ScrollView {
            VStack(spacing: 14) {
                recap
                // The heart line waits for the server's block: the local one has no heart data to speak of yet.
                NapiMozgasGymBlock(block: block, startsOpen: true, heartNote: day != nil && block.id != localID,
                                   starsRow: false)
                if let day, Self.showsSummary(day) {
                    NapiMozgasSummaryCard(day: day, short: true).transition(.opacity)
                } else if !facts.muscleRows.isEmpty { muscleCard }
                if !review, let notes { noteRow(notes.saved) }
                if type.isAccessibilitySize { backButton }
                if facts.result.stars != nil {
                    Text("A csillagok a tervezett szettekből, ismétlésekből és súlyból számolnak.")
                        .font(.caption).foregroundStyle(VK.ink2)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 18).padding(.top, 4)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.6), value: energy)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: day)
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 22)
            .frame(maxWidth: .infinity)
            .nkTopBounceLock()
        }
        .scrollIndicators(.hidden)
        .modifier(VKWStatusVeil(safeTop: safeTop))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VKWFooter {
                VStack(spacing: 2) {
                    VKButton(review ? "Vissza" : "Vissza a mai napra", action: onDone)
                        .frameProbe("cer.done")
                    if !type.isAccessibilitySize { backButton }
                }
            }
        }
    }

    /// This session's block from the day answer — a gym block starting within two minutes of the session — or the
    /// local one. The close's own stars stay when the server has none yet.
    static func pick(local: MovementBlock, day: DayMovement?, sessionStart: Date) -> MovementBlock {
        guard let server = day?.blocks.first(where: {
            $0.kind == .gym && abs(($0.startAt ?? .distantPast).timeIntervalSince(sessionStart)) <= 120
        }) else { return local }
        var out = server
        if out.stars == nil { out.stars = local.stars; out.verdict = local.verdict }
        if out.volumeKg == nil { out.volumeKg = local.volumeKg }
        return out
    }

    /// The short day summary replaces the muscle card only once the day answer exists, so nothing is lost offline.
    static func showsSummary(_ day: DayMovement?) -> Bool { !(day?.blocks.isEmpty ?? true) }

    var backButton: some View {
        Button(action: onBack) {
            Text("Vissza az értékeléshez").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(VKPressStyle())
    }

    var recap: some View {
        VStack(spacing: 10) {
            if let stars = facts.result.stars { StarRow(stars: stars, size: 30) }
            Text(facts.result.verdict).font(.title.weight(.bold)).foregroundStyle(VK.ink)
                .multilineTextAlignment(.center)
            Text(facts.eyebrow).font(.footnote).foregroundStyle(VK.ink)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($recapFocused)
        // The recap sits on the lit head panel, full width; the cards start under its rounded edge.
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 14)
        .safeAreaInset(edge: .bottom, spacing: 0) { PCHeadFigure("kesz", height: 170, maxWidth: 200) }
        .padding(.bottom, PCFigure.shows("kesz", sex: figureSex, typeSize: type) ? 0 : 12)
        .background { VKHeroPanel(tone: .terheles) }
        .padding(.horizontal, -20).padding(.top, -18)
        .padding(.bottom, 6)
    }

    var muscleCard: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 18))
                                              : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Capsule().fill(VK.terheles).frame(width: 3, height: 13)
                Text("Amit ma megdolgoztattál").font(.subheadline.weight(.semibold))
                    .foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            layout {
                NKBodyMap(facts.heat, hue: hue).frame(maxHeight: 176)
                VStack(spacing: 11) {
                    ForEach(facts.muscleRows, id: \.name) { row in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(row.name.capitalizedFirst).font(.footnote).foregroundStyle(VK.ink)
                                VKWLevelBar(level: row.level)
                            }
                            Text("\(row.sets)").font(.subheadline.weight(.medium))
                                .foregroundStyle(VK.ink).fixedSize()
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(row.name), \(row.sets) szett")
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .background { VKGlass() }
    }

    func noteRow(_ saved: String) -> some View {
        Button(action: onNote) {
            HStack(spacing: 12) {
                VKWGlyph("book-sage", VK.fg.opacity(0.85), size: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hogy ment?").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                    Text(saved.isEmpty ? "Írd ide, ha van mit." : saved)
                        .font(.footnote).foregroundStyle(VK.ink2)
                        .lineLimit(3).multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(VK.ink2)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .background { VKGlass() }
            .contentShape(Rectangle())
        }
        .buttonStyle(VKPressStyle())
        .accessibilityLabel("Hogy ment?, " + (saved.isEmpty ? "Írd ide, ha van mit." : saved))
        .frameProbe("cer.note")
    }
}
