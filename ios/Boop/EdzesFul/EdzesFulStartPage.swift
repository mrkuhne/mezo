import SwiftUI
import BoopDesign

/// One mezociklus he can start from the „Mezociklus építése / indítása" page.
struct EdzesFulStartOption: Equatable, Identifiable {
    enum Kind: Equatable { case planned, template, closed }
    var id: String
    var kind: Kind
    var title: String
    var detail: String
    var loads: [Double]
}

/// **Mezociklus építése / indítása** (spec §5.6): the one page behind the card when no mezociklus runs — build a new
/// one (the new-block flow with Boop's split candidates), or start one he already has (a planned one, a template, or
/// a closed one again). Each start goes through the Mezociklus area's own confirmation.
struct EdzesFulStartPage: View {
    let options: [EdzesFulStartOption]
    let loading: Bool
    let onBack: () -> Void
    let onBuild: () -> Void
    let onStart: (EdzesFulStartOption) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                hero
                VStack(alignment: .leading, spacing: VK.gap) {
                    buildCard
                    VKSectionTitle("Indítás abból, ami megvan")
                    if loading && options.isEmpty {
                        VKCard { Text("Betöltöm a mezociklusaidat…").font(.body).foregroundStyle(VK.ink2) }
                    } else if options.isEmpty {
                        VKCard {
                            Text("Még nincs sablonod vagy korábbi mezociklusod. Az első építés után itt indíthatod újra.")
                                .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    section("Tervezett", .planned)
                    section("Sablonok", .template)
                    section("Korábbiak, újra", .closed)
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onBack) {
                Image(systemName: "chevron.left").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Vissza")
            Text("Mezociklus építése / indítása").font(.title.weight(.bold)).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Egy mezociklus néhány hét edzésterv: hétről hétre emelkedik, a végén egy könnyebb héttel.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 24)
        .background { VKHeroPanel(tone: .terheles) }
    }

    private var buildCard: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                VKCardHead(icon: "sparkles", title: "Új építése", arrow: false)
                Text("Boop 2–3 felosztást javasol az évad edzésnapjaira és a heti idődre. Te választasz, utána még mindent átírhatsz.")
                    .font(.body).foregroundStyle(VK.ink2).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                EdzesFulBigButton(title: "Újat építek", icon: "plus", action: onBuild)
            }
        }
    }

    @ViewBuilder private func section(_ title: String, _ kind: EdzesFulStartOption.Kind) -> some View {
        let rows = options.filter { $0.kind == kind }
        if !rows.isEmpty {
            Text(title.uppercased()).font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(VK.ink3)
                .padding(.horizontal, 4).padding(.top, 4)
            ForEach(rows) { row($0) }
        }
    }

    private func row(_ o: EdzesFulStartOption) -> some View {
        VKCard {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(o.title).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    Text(o.detail).font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                    miniBars(o.loads).padding(.top, 6)
                }
                Spacer(minLength: 0)
                Button { onStart(o) } label: {
                    Text("Indítás").font(.subheadline.weight(.semibold)).foregroundStyle(.black.opacity(0.85))
                        .padding(.horizontal, 16).frame(minHeight: 40)
                        .background(Capsule().fill(LinearGradient(colors: [EdzesFulHue.gym.light, EdzesFulHue.gym.strong],
                                                                  startPoint: .top, endPoint: .bottom)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(o.title) indítása")
            }
        }
    }

    private func miniBars(_ loads: [Double]) -> some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(loads.enumerated()), id: \.offset) { _, l in
                RoundedRectangle(cornerRadius: 2).fill(EdzesFulHue.gym.strong.opacity(0.55))
                    .frame(width: 10, height: max(4, 26 * l))
            }
        }
        .frame(height: 26, alignment: .bottom)
        .accessibilityHidden(true)
    }
}
