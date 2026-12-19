import SwiftUI
import BoopDesign

/// **The „+" panel in Porcelán** (Átépítés 1 · Keret, `mezo-r36n9.421.10`): `CapturePanel`'s doors and picks, unchanged
/// (`CaptureSheet.foodChips`, `.doors`, the hidden-area filter), on a floating porcelain tray that rises from the „+".
/// Each door is a raised disc with its clay icon and its name under it; the meal entrances come first, a hairline, then
/// the quick doors. The two group names became the groups' spoken names (`kanon.md` §5: heads only from three groups).
struct PCapturePanel: View {
    let onPick: (CapturePick) -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.black.opacity(0.32).ignoresSafeArea()   // keep-black: a dim over the page in both modes
                .onTapGesture(perform: onClose)
                .accessibilityLabel("Bezárom")
                .accessibilityAddTraits(.isButton)
            VStack(alignment: .leading, spacing: 16) {
                grid(CaptureSheet.foodChips.map { ($0.title, $0.pick, nil) }, name: "Étkezés")
                PCRule(inset: 0)
                grid(CaptureSheet.doors.map { ($0.title, $0.pick, $0.sub) }, name: "Gyors rögzítés")
            }
            .padding(.horizontal, 14).padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { PCRaised(radius: 30, floating: true) }
            .padding(.horizontal, PC.margin)
            .padding(.bottom, 132)   // above the bar's tray and its „+"
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape, onClose)
        }
    }

    /// Four to a row.
    private func grid(_ items: [(title: String, pick: CapturePick, sub: String?)], name: String) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: 4), spacing: 14) {
            ForEach(items, id: \.title) { item in door(item.title, item.pick, sub: item.sub) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }

    private func door(_ title: String, _ pick: CapturePick, sub: String?) -> some View {
        Button { onPick(pick) } label: {
            VStack(spacing: 7) {
                PCSymbol(Self.symbol(pick), size: 22)
                    .foregroundStyle(PC.ink2)
                    .frame(width: 54, height: 54)
                    .background { PCRaised(radius: 27) }
                Text(title).font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel(sub.map { "\(title) · \($0)" } ?? title)
    }

    /// The clay icon of a door (`PCIconSet.keys`); the drawn symbol where the set has none (text, barcode).
    static func symbol(_ pick: CapturePick) -> String {
        switch pick {
        case .quick(.journal): "book.fill"
        case .meal(.recipe, _): "text.book.closed.fill"   // the open book: the closed one is the journal
        case .cover: "heart.text.square"
        default: CaptureSheet.icon(pick)
        }
    }
}
