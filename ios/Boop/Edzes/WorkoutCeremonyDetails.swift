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
                        .nkFont(12).foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 18).padding(.top, 4)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.6), value: energy)
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 22)
            .frame(maxWidth: .infinity)
            .background(alignment: .top) {
                ZStack {
                    CeremonyLand(hue: hue).equatable()
                    LinearGradient(stops: [.init(color: Color(hex: 0x0D1136).opacity(0.72), location: 0),
                                           .init(color: Color(hex: 0x1E1B48).opacity(0.45), location: 0.5),
                                           .init(color: NK.ground, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .frame(height: 300)
                .padding(.top, -safeTop)
                .accessibilityHidden(true)
            }
            .nkTopBounceLock()
        }
        .scrollIndicators(.hidden)
        .modifier(CeremonyStatusVeil(safeTop: safeTop))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CeremonyFooter {
                VStack(spacing: 2) {
                    CeremonyButton(title: review ? "Vissza" : "Vissza a mai napra", hue: hue, action: onDone)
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
            Text("Vissza az értékeléshez").nkFont(15, .medium).foregroundStyle(.white.opacity(0.82))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private var recap: some View {
        VStack(spacing: 10) {
            if let stars = facts.result.stars { StarRow(stars: stars, size: 30) }
            Text(facts.result.verdict).nkFont(30, design: .serif).foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text(facts.eyebrow).nkFont(13).foregroundStyle(.white.opacity(0.82))
                .multilineTextAlignment(.center)
        }
        .shadow(color: .black.opacity(0.5), radius: 6)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($recapFocused)
        .padding(.bottom, 8)
    }

    /// It says plainly whose number it is: the estimate, or the watch's own once its workout has synced.
    private func kcalCard(_ energy: WorkoutEnergy) -> some View {
        let watch = energy.source == .watch
        let number = ceremonyNumber(energy.kcal)
        let unit = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
        return HStack(spacing: 18) {
            if !type.isAccessibilitySize {
                ZStack {
                    StillOrb(palette: hue.orb, size: 76, level: 0.7)
                        .background { Circle().fill(hue.glow.opacity(0.4)).blur(radius: 18).frame(width: 90, height: 90) }
                    NKGlyph("flame-peach", .white, size: 28).shadow(color: .black.opacity(0.45), radius: 5)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                unit {
                    Text(watch ? number : "kb. \(number)")
                        .nkFont(40, .medium).foregroundStyle(hue.glow).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.5)
                    Text("kcal").nkFont(17).foregroundStyle(.white.opacity(0.8)).fixedSize()
                }
                Text(watch ? "az órád mérte" : "becslés · az órád pontosítja")
                    .nkFont(13).foregroundStyle(.white.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .modifier(CeremonyCard())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(watch ? "\(energy.kcal) kilokalória, az órád mérte"
                                  : "Körülbelül \(energy.kcal) kilokalória, becslés")
    }

    private var muscleCard: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 18))
                                              : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Capsule().fill(hue.glow).frame(width: 3, height: 13)
                Text("AMIT MA MEGDOLGOZTATTÁL").nkFont(10, .medium, design: .monospaced).tracking(1.6)
                    .foregroundStyle(.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            layout {
                NKBodyMap(facts.heat, hue: hue).frame(maxHeight: 176)
                VStack(spacing: 11) {
                    ForEach(facts.muscleRows, id: \.name) { row in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(row.name.capitalizedFirst).nkFont(13).foregroundStyle(.white.opacity(0.9))
                                NKLevelBar(level: row.level, hue: hue)
                            }
                            Text("\(row.sets)").nkFont(15, .medium, design: .monospaced)
                                .foregroundStyle(.white.opacity(0.8)).fixedSize()
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(row.name), \(row.sets) szett")
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .modifier(CeremonyCard())
    }

    private func noteRow(_ saved: String) -> some View {
        Button(action: onNote) {
            HStack(spacing: 12) {
                NKGlyph("book-sage", .white.opacity(0.85), size: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hogy ment?").nkFont(15, .medium).foregroundStyle(.white)
                    Text(saved.isEmpty ? "Írd ide, ha van mit." : saved)
                        .nkFont(13).foregroundStyle(.white.opacity(0.72))
                        .lineLimit(3).multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.5))
                    .accessibilityHidden(true)
            }
            .padding(16)
            .modifier(CeremonyCard())
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Hogy ment?, " + (saved.isEmpty ? "Írd ide, ha van mit." : saved))
        .frameProbe("cer.note")
    }
}
