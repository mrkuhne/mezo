import SwiftUI
import BoopDesign

/// One saved „saját edzés" on the Egyedi edzés page.
struct EdzesFulCustomWorkout: Equatable, Identifiable {
    var id: String
    var name: String
    var detail: String
    var muscles: String
}

/// **Egyedi edzés** (owner round 2): start one of his saved own workouts now, or make a new one. Starting opens the
/// same briefing → player → ceremony as a mezociklus day.
struct EdzesFulCustomPage: View {
    let workouts: [EdzesFulCustomWorkout]
    var onBack: () -> Void = {}
    var onStart: (EdzesFulCustomWorkout) -> Void = { _ in }
    var onEdit: (EdzesFulCustomWorkout) -> Void = { _ in }
    var onNew: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                VStack(alignment: .leading, spacing: 14) {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                            .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Vissza")
                    Text("Egyedi edzés").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                    Text("A mezociklustól függetlenül, bármikor. A súlyokat és a rekordokat ugyanúgy megjegyzem.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 24)
                .background { VKHeroPanel(tone: .terheles) }
                VStack(alignment: .leading, spacing: VK.gap) {
                    VKGlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            EdzesCardHead(icon: "plus.circle.fill", title: "Új saját edzés", arrow: false)
                            Text("Adj neki nevet, válaszd ki a gyakorlatokat, és már indíthatod is.")
                                .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                            EdzesFulBigButton(title: "Összeállítom", icon: "plus", action: onNew)
                        }
                    }
                    if !workouts.isEmpty { VKSectionTitle("Saját edzéseim") }
                    ForEach(workouts) { w in
                        VKGlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(alignment: .top, spacing: 14) {
                                    EdzesFulGlyphOrb(icon: "dumbbell.fill", hue: EdzesFulHue.gym, size: 44)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(w.name).font(.headline).foregroundStyle(VK.ink)
                                        Text(w.detail).font(.footnote).foregroundStyle(VK.ink3)
                                        Text(w.muscles).font(.footnote).foregroundStyle(VK.ink2)
                                    }
                                    Spacer(minLength: 0)
                                    Button { onEdit(w) } label: {
                                        Image(systemName: "pencil").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                                            .frame(width: 36, height: 36).glassEffect(.regular.interactive(), in: .circle)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("\(w.name) szerkesztése")
                                }
                                EdzesFulBigButton(title: "Indítás", icon: "play.fill") { onStart(w) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
    }
}
