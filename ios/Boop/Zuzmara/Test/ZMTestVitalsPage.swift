import SwiftUI
import BoopCore
import BoopDesign

/// The Egészségfigyelő page in Atlas · Zúzmara (the Codex round, mezo-r36n9.439), pushed from the Test page's compact
/// watch tile. It holds what the old window showed and the tile folds away — the verdict's sentence, the off values
/// — and every body value of the page as selector tiles over one slate chart: the picked value large, its line over
/// your usual band. Same state as the Test page (`testState`); nothing new is read.
struct ZMTestVitalsPage: View {
    let state: TestState
    /// The value to open at (a point tapped on the figure).
    var first: String? = nil
    let onConnect: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @State private var picked: String?

    /// Every value that was ever measured in its window, in the page's group order.
    private var metrics: [TestState.Metric] { state.groups.flatMap(\.metrics).filter(\.measured) }
    private var selected: TestState.Metric? {
        metrics.first { $0.id == (picked ?? first) } ?? metrics.first { m in state.hero.off.contains { m.title.hasPrefix($0) } } ?? metrics.first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZM.gap) {
                Text("Egészségfigyelő").font(.system(.title, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 62)
                summary.zmReveal(0)
                if let m = selected {
                    chart(m).zmReveal(1)
                    grid.zmReveal(2)
                } else if !state.hero.loading {
                    ZMEmptyTile(glyph: .heart, title: "Még nincs mérés",
                                text: state.groups.first?.empty ?? "Az órád éjszakai mérései itt jelennek meg.", action: nil)
                }
            }
            .padding(.horizontal, ZM.margin)
            .padding(.bottom, ZM.bottomClearance + 24)
        }
        .scrollIndicators(.hidden)
        .background { ZMGround() }
        .overlay(alignment: .top) {
            HStack { ZMCoinButton(.back, label: "Vissza") { dismiss() }; Spacer() }
                .padding(.horizontal, ZM.margin).padding(.top, 6)
        }
        .toolbar(.hidden, for: .navigationBar)
        .background(RoomSwipeBack().frame(width: 0, height: 0).accessibilityHidden(true))
        .vkScheme()
    }

    // MARK: - the verdict

    /// The tick badge, the headline and Atlas's sentence (the one place the sentence is written out).
    private var summary: some View {
        let h = state.hero
        return ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 14) {
                    if let d = h.dial {
                        let n = Double(max(d.checked, 1))
                        ZMTickBadge("\(d.normal)/\(d.checked)", lit: Double(d.normal) / n, off: Double(d.checked - d.normal) / n, size: 72)
                            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    } else {
                        ZMTickBadge("–", lit: 0, size: 72)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        if h.loading {
                            ZMBone(180, height: 16); ZMBone(140, height: 11)
                        } else {
                            Text(h.headline).font(.system(.headline, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(h.sentence).font(.subheadline).foregroundStyle(ZM.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .zmShimmerIf(h.loading)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(h.loading ? "Egészségfigyelő, töltöm" : h.headline + ". " + h.sentence
                                    + (h.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? ""))
                if h.connect {
                    ZMButton("Kapcsold össze", kind: .primary, action: onConnect)
                        .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
                }
            }
        }
    }

    // MARK: - the slate chart

    private func chart(_ m: TestState.Metric) -> some View {
        ZMTile(.slate, padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    ZMTestMetricGlyph(id: m.id).zmInk(.accent)
                    Text(m.title.uppercased(with: Locale(identifier: "hu_HU"))).font(.zmLabel).tracking(1.4)
                        .zmInk(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    if let s = m.status, m.value != nil { Circle().fill(zmTestStatusDot(s)).frame(width: 9, height: 9) }
                }
                ZMNumeral(m.value ?? "–", unit: m.value == nil ? nil : m.unit, size: 46)
                if m.series.compactMap({ $0 }).count >= 2 {
                    ZMAreaSpark(m.series, band: m.band).frame(height: 120)
                        .id(m.id)
                }
                if let s = m.status {
                    HStack(spacing: 7) {
                        Circle().fill(zmTestStatusDot(s)).frame(width: 7, height: 7)
                        Text(s.text).font(.footnote.weight(.medium)).zmInk(.secondary)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }

    // MARK: - the selector tiles

    private var grid: some View {
        let cols = type.isAccessibilitySize ? [GridItem(.flexible())] : [GridItem(.flexible(), spacing: ZM.gap), GridItem(.flexible())]
        return LazyVGrid(columns: cols, spacing: ZM.gap) {
            ForEach(metrics) { m in
                let on = m.id == selected?.id
                Button { withAnimation(ZMMotion.component) { picked = m.id } } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            ZMTestMetricGlyph(id: m.id).foregroundStyle(ZM.glacier)
                            Spacer(minLength: 0)
                            if let s = m.status, m.value != nil { Circle().fill(zmTestStatusDot(s)).frame(width: 8, height: 8) }
                        }
                        Text(m.title).font(.footnote).foregroundStyle(ZM.ink2).lineLimit(2).minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        ZMNumeral(m.value ?? "–", unit: m.value == nil ? nil : m.unit, size: 22)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous)
                            .fill(on ? ZM.glacierSoft : ZM.milk)
                            .overlay(RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous)
                                .strokeBorder(on ? ZM.glacier : ZM.milkEdge, lineWidth: on ? 1.5 : 1))
                            .shadow(color: ZM.milkShade, radius: 6, y: 2)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(ZMPressStyle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(m.accessibility)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                .accessibilityHint("Megmutatja a grafikonon")
            }
        }
    }
}

private extension View {
    @ViewBuilder func zmShimmerIf(_ on: Bool) -> some View { if on { zmShimmer() } else { self } }
}
