import SwiftUI
import BoopCore
import BoopDesign

/// The second step of the workout close (spec §4.2, mezo-r36n9.240.7): recap, kcal, muscles, note, ways out. A section
/// with nothing to say is left out.
struct WorkoutCeremonyDetails: View {
    let facts: WorkoutCeremonyFacts
    /// From the server, and it may come while the page is open; until then there is no kcal, never a guess.
    let energy: WorkoutEnergy?
    /// The note's moment is the close: none in review.
    let notes: ClosingNotes?
    let review: Bool
    let safeTop: CGFloat
    let onNote: () -> Void, onBack: () -> Void, onDone: () -> Void

    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var recapFocused: Bool
    private let hue = Hue.mozgas

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                recap
                if let energy { kcalCard(energy).transition(.opacity) }
                if !facts.muscleRows.isEmpty { muscleCard }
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
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 22)
            .frame(maxWidth: .infinity)
            .nkTopBounceLock()
        }
        .scrollIndicators(.hidden)
        .modifier(VKWStatusVeil(safeTop: safeTop))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VKWFooter {
                VStack(spacing: 2) {
                    VKWButton(title: review ? "Vissza" : "Vissza a mai napra", action: onDone)
                        .frameProbe("cer.done")
                    if !type.isAccessibilitySize { backButton }
                }
            }
        }
        .task {
            // Once, after the step has changed: VoiceOver can't be pointed at a page that is still arriving.
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { recapFocused = true }
        }
    }

    private var backButton: some View {
        Button(action: onBack) {
            Text("Vissza az értékeléshez").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private var recap: some View {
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
        .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 26)
        .background { VKHeroPanel(tone: .terheles) }
        .padding(.horizontal, -20).padding(.top, -18)
        .padding(.bottom, 6)
    }

    /// It says plainly whose number it is: the estimate, or the watch's own once its workout has synced.
    private func kcalCard(_ energy: WorkoutEnergy) -> some View {
        let watch = energy.source == .watch
        let number = ceremonyNumber(energy.kcal)
        let unit = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
        return HStack(spacing: 18) {
            if !type.isAccessibilitySize {
                edzesIcon(burnedEnergySymbol, hue: VK.terheles, size: 38.4).frame(width: 64, height: 64)
            }
            VStack(alignment: .leading, spacing: 2) {
                unit {
                    Text(watch ? number : "kb. \(number)")
                        .font(.system(.largeTitle, design: .rounded).weight(.semibold)).foregroundStyle(VK.terheles2).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.5)
                    Text("kcal").font(.body).foregroundStyle(VK.ink).fixedSize()
                }
                Text(watch ? "az órád mérte" : "becslés · az órád pontosítja")
                    .font(.footnote).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .background { KajaGlass() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(watch ? "\(energy.kcal) kilokalória, az órád mérte"
                                  : "Körülbelül \(energy.kcal) kilokalória, becslés")
    }

    private var muscleCard: some View {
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
        .background { KajaGlass() }
    }

    private func noteRow(_ saved: String) -> some View {
        Button(action: onNote) {
            HStack(spacing: 12) {
                VKWGlyph("book-sage", .white.opacity(0.85), size: 18)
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
            .background { KajaGlass() }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Hogy ment?, " + (saved.isEmpty ? "Írd ide, ha van mit." : saved))
        .frameProbe("cer.note")
    }
}
