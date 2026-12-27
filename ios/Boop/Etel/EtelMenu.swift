import SwiftUI
import UIKit
import BoopCore
import BoopDesign

/// The weekly menu's hue: it lives in the Étel room now (`mezo-r36n9.196`, decision #133).
let etelMenuHue: Hue = .fuel

extension EtelTone {
    /// A planned menu meal has no time of its own: a snack is the afternoon one, unless its label says tízórai.
    static func menu(_ m: EvadMenuMeal) -> EtelTone {
        meal(m.slot, hour: m.label.lowercased().hasPrefix("tízórai") ? 10 : nil)
    }
}

/// "2 440".
func evadKcal(_ v: Int) -> String {
    let f = NumberFormatter(); f.numberStyle = .decimal; f.groupingSeparator = " "; f.groupingSize = 3
    return f.string(from: NSNumber(value: v)) ?? "\(v)"
}

// MARK: - Étel › Hét (`mezo-r36n9.196`, decision #133): the menu page and the Hét tab's menu card

/// The weekly menu as its own page — from the Étel Hét card, a wall card, or the Sunday review's page 4. The swap
/// sheet hangs on the page (boop-ios.md §9). `openRecipes` nil (inside the review) leaves the recipe row inert.
struct EtelMenuPage: View {
    var crumb: String = "Étel"
    let close: @MainActor @Sendable () -> Void
    var openRecipes: (@MainActor @Sendable () -> Void)? = nil
    var picture: (EvadMenuMeal) -> UIImage? = { _ in nil }
    var look = EtelLook.room
    @Environment(EvadStore.self) private var store: EvadStore?
    @State private var swapMeal: EvadMenuMeal?

    var body: some View {
        PHetiMenuPage(close: close, openRecipes: openRecipes, picture: picture)   // mezo-r36n9.421.64
    }

}

/// The Hét tab's menu hero (spike `27`): next week's state, the first dinners, and the way into the menu page.
/// Hidden without a season (no menu exists then).
struct EtelMenuCard: View {
    let menu: EvadMenuStore
    let open: @MainActor @Sendable () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if let w = menu.week {
                Button(action: open) {
                    VStack(alignment: .leading, spacing: 14) {
                        let head = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout())
                        head {
                            Text(((menu.showsNextWeek ? "Jövő heti menü" : "E heti menü") + " · " + evadWeekRange(w.weekStart)).uppercased())
                                .nkFont(11.5, .medium, design: .monospaced).tracking(1.2).foregroundStyle(.etelSoft)
                                .fixedSize(horizontal: false, vertical: true)
                            if typeSize < .xxLarge { Spacer(minLength: 6) }
                            if let tag = etelMenuTag(w.status) {
                                Text(tag).nkFont(12, .semibold).foregroundStyle(VK.onHue)
                                    .padding(.horizontal, 10).frame(minHeight: 24).background(Capsule().fill(etelMenuHue.glow))
                            }
                        }
                        Text(etelMenuHeadline(w)).nkFont(19, design: .serif).foregroundStyle(VK.fg)
                            .fixedSize(horizontal: false, vertical: true)
                        let rows = etelMenuPreviewRows(w)
                        if !rows.isEmpty {
                            VStack(spacing: 10) {
                                ForEach(rows, id: \.day) { r in
                                    HStack(spacing: 12) {
                                        Text(r.day).nkFont(12, .semibold, design: .monospaced).foregroundStyle(.etelSoft)
                                            .frame(minWidth: 30, alignment: .leading)
                                        EtelDish(art: etelFoodArt(r.meal, slot: "dinner"), tone: .dinner, size: 34)
                                        Text(r.meal).nkFont(15).foregroundStyle(VK.fg).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                                            .multilineTextAlignment(.leading)
                                        Spacer(minLength: 4)
                                    }
                                }
                            }
                        }
                        HStack(spacing: 6) {
                            Text("Megnyitom a menüt").nkFont(14, .medium).foregroundStyle(VK.fg.opacity(0.85))
                            Image(systemName: "chevron.right").nkFont(12, .semibold).foregroundStyle(.etelSoft)
                        }
                    }
                    .padding(18).frame(maxWidth: .infinity, alignment: .leading).nkGlass()
                    .etelTone(.hero)
                    .contentShape(RoundedRectangle(cornerRadius: 26))
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja a heti menüt")
            }
        }
    }
}

/// „Menübe jöhet" under a recipe (Receptek row and the recipe sheet, decision #137): the season's menu-set switch in
/// today's tick look, or why his rules keep the recipe out. Nothing without a season.
struct EtelMenuToggleRow: View {
    let recipe: Recipe
    var leading: CGFloat = 0
    /// The recipe sheet shows the store's problem („Ehhez internet kell.") under the row; the Receptek list shows it once.
    var showsProblem = false
    @Environment(EvadStore.self) private var evad: EvadStore?

    private var seasonId: String? { evad?.overview?.season.id }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            row
            if showsProblem, let p = evad?.menu.actionProblem {
                Text(p).nkFont(12).foregroundStyle(.etelSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, leading).padding(.bottom, 10)
            }
        }
    }

    @ViewBuilder private var row: some View {
        let t = etelMenuToggle(recipe, options: evad?.menu.recipeOptions, hasSeason: seasonId != nil, allowed: evad?.menu.allowedIds)
        switch t {
        case .hidden: EmptyView()
        case .blocked(let reason):
            Text("Nem jöhet menübe: \(reason)").nkFont(12).foregroundStyle(.etelSoft)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, leading).padding(.bottom, 10)
        case .on, .off:
            let on = t == .on
            Button {
                guard let seasonId else { return }
                let key = etelMenuKey(recipe)
                Task { await evad?.menu.setAllowed(key, on: !on, seasonId: seasonId) }
            } label: {
                HStack(spacing: 10) {
                    EvadTick(on: on)
                    Text("Menübe jöhet").nkFont(13.5, .medium).foregroundStyle(VK.fg.opacity(on ? 0.95 : 0.7))
                    Spacer(minLength: 0)
                }
                .padding(.leading, leading).padding(.bottom, 10).frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(recipe.name): menübe jöhet")
            .accessibilityValue(on ? "be" : "ki")
            .accessibilityAddTraits(.isToggle)
        }
    }
}
