import SwiftUI
import BoopCore
import BoopDesign

/// **The bell's sheet in Porcelán** (Átépítés 1 · Keret, `mezo-r36n9.421.10`): `CsengoSheet`'s model and actions,
/// unchanged — what waits on him, each with one button to its place and „Később" (until tomorrow), „Mind olvasott",
/// and „Korábban" with the handled ones of the last two weeks. The to-dos are blocks of one tray (a shelf, never a
/// stack of cards); the first one's button is the sheet's one primary action, as on the old sheet. Each to-do's mark
/// wears the hue of the page it opens (Étel honey, Napló blue, Test violet). An empty bell shows the resting scene.
struct PCsengoSheet: View {
    let model: CsengoModel
    let onGo: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCSheetPage(summary, scene: model.cards.isEmpty ? "piheno" : nil, onClose: { dismiss() }) {
            if model.cards.contains(where: \.new) {
                HStack {
                    Spacer()
                    PCSecondaryButton("Mind olvasott", symbol: "checkmark") { model.markAllSeen() }
                }
            }
            if model.cards.isEmpty {
                PCWell(padding: PC.tilePadding) {
                    Text("Ha elkészül a heti menü, lezárhatod a hetet, vagy mérés jön, itt szólok.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityLabel("Nincs teendőd. Ha elkészül a heti menü, lezárhatod a hetet, vagy mérés jön, itt szólok.")
            } else {
                PCTray {
                    ForEach(Array(model.cards.enumerated()), id: \.element.id) { i, n in
                        if i > 0 { PCRule(inset: 16) }
                        todo(n, first: i == 0)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
            if !model.earlier.isEmpty {
                PCGroupHead("Korábban").padding(.top, 6)
                PCTray {
                    ForEach(Array(model.earlier.enumerated()), id: \.element.id) { i, n in
                        if i > 0 { PCRule(inset: 66) }
                        Button { onGo(n.screen) } label: {
                            PCShelfRow(symbol: n.icon, hue: Self.hue(n.kind), title: n.title, line: "\(n.area) · \(n.when)", opens: true)
                        }
                        .buttonStyle(PCPress(tick: false))
                        .accessibilityHint("Megnyitja: \(n.area)")
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : PCMotion.component, value: model.cards)
    }

    private var summary: String {
        switch model.count {
        case 0: "Most semmi nem vár rád"
        case 1: "Egy dolog vár rád"
        default: "\(model.count) dolog vár rád"
        }
    }

    /// The page a to-do opens, as its hue (`kanon.md` §2.4: another area's data wears its own hue, on its mark).
    static func hue(_ kind: CsengoKind) -> PCHue {
        switch kind {
        case .menu, .lista: .food
        case .heted, .este: .sky
        case .meres: .lavender
        }
    }

    private func todo(_ n: CsengoCard, first: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            let head = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                                                    : AnyLayout(HStackLayout(spacing: 10))
            head {
                HStack(spacing: 10) {
                    PCGlyphSeat(n.icon, hue: Self.hue(n.kind), size: 34)
                    Text(n.area).font(PCFont.label).foregroundStyle(PC.ink2)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 6) }
                HStack(spacing: 8) {
                    if n.new { Circle().fill(PC.worse).frame(width: 8, height: 8).accessibilityHidden(true) }
                    Text(n.when).font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(n.title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Text(n.body).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 10) { buttons(n, first: first) }
                } else {
                    HStack(spacing: 10) { buttons(n, first: first) }
                }
            }
            .padding(.top, 2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(n.new ? "Új. " : "")\(n.area): \(n.title)")
    }

    @ViewBuilder private func buttons(_ n: CsengoCard, first: Bool) -> some View {
        let go = { model.handle(n.id); onGo(n.screen) }
        if first { PCPrimaryButton(n.action, compact: true, action: go) } else { PCSecondaryButton(n.action, action: go) }
        Button("Később") { model.later(n.id) }
            .font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink2)
            .padding(.horizontal, 14).frame(minHeight: 44)
            .contentShape(Rectangle())
            .buttonStyle(PCPress(tick: false))
            .accessibilityHint("Holnapig félreteszi")
    }
}
