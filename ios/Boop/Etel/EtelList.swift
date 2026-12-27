import SwiftUI
import BoopCore
import BoopDesign

/// The round check-off mark: an empty ring, or a filled one with a drawn tick (no system symbols).
struct EvadTick: View {
    let on: Bool
    var body: some View {
        ZStack {
            Circle().stroke(VK.fg.opacity(on ? 0 : 0.4), lineWidth: 1.5)
            if on {
                Circle().fill(etelMenuHue.glow)
                Path { p in
                    p.move(to: CGPoint(x: 6.5, y: 11.5)); p.addLine(to: CGPoint(x: 9.8, y: 14.8))
                    p.addLine(to: CGPoint(x: 15.8, y: 7.8))
                }
                .stroke(NK.ground, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: 22, height: 22)
    }
}

// MARK: - Étel › Hét (`mezo-r36n9.196`): the list page and the Hét tab's list card

/// The shopping list as its own page; past lists and staples open over it (page-level covers).
struct EtelListPage: View {
    var crumb = "Étel › Hét"
    let close: @MainActor @Sendable () -> Void
    let openMenu: @MainActor @Sendable () -> Void
    @Environment(EvadStore.self) private var store: EvadStore?
    @State private var sub: EtelListSub?

    enum EtelListSub: String, Identifiable { case past, staples; var id: String { rawValue } }

    var body: some View {
        PBevasarlasPage(close: close, openMenu: openMenu)   // mezo-r36n9.421.64
    }

}

/// The Hét tab's list card (spike `27`): how much is in the basket, the shelves, what is left.
struct EtelListCard: View {
    let menu: EvadMenuStore
    let open: @MainActor @Sendable () -> Void

    var body: some View {
        Group {
            if let l = menu.list {
                let live = l.items.filter { !$0.removed }
                let done = live.filter(\.checked).count
                Button(action: open) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Capsule().fill(etelMenuHue.glow).frame(width: 3, height: 13)
                            NKGlyph("check-ink", etelMenuHue.glow.opacity(0.95), size: 15)
                            NKMono("BEVÁSÁRLÓLISTA")
                            Spacer(minLength: 8)
                            Text("\(done) / \(live.count)").nkFont(12).foregroundStyle(.etelSoft)
                            Image(systemName: "chevron.right").nkFont(12, .semibold).foregroundStyle(.etelSoft)
                        }
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(VK.fg.opacity(0.1))
                                Capsule().fill(etelMenuHue.glow).frame(width: g.size.width * Double(done) / Double(max(1, live.count)))
                            }
                        }
                        .frame(height: 8)
                        NKFlowRow {
                            ForEach(evadShelfGroups(l), id: \.key) { g in
                                Text("\(g.title) \(g.items.filter { !$0.checked && !$0.removed }.count)").nkFont(12.5)
                                    .foregroundStyle(VK.fg.opacity(0.8))
                                    .padding(.horizontal, 10).frame(minHeight: 28)
                                    .background(Capsule().fill(VK.fg.opacity(0.08)))
                            }
                        }
                        EvadText(live.count - done > 0 ? "\(live.count - done) tétel van még hátra" : "Minden a kosárban.",
                                 size: 12.5, opacity: 0.55)
                    }
                    .padding(18).frame(maxWidth: .infinity, alignment: .leading).nkGlass()
                    .etelTone(.drink)
                    .contentShape(RoundedRectangle(cornerRadius: 26))
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Bevásárlólista, \(done) a \(live.count)-ből a kosárban")
                .accessibilityAddTraits(.isButton)
            }
        }
    }
}
