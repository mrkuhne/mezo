import SwiftUI
import BoopCore
import BoopDesign

/// The global „+" in Atlas · Zúzmara (mezo-r36n9.439): the same doors as `CaptureSheet` (same lists, same hidden-area
/// filter, same picks handled by `ShellView.handle`) on a milk frost panel rising from the bar's „+".
struct ZMCapturePanel: View {
    let onPick: (CapturePick) -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.black.opacity(0.32).ignoresSafeArea()
                .onTapGesture(perform: onClose)
                .accessibilityLabel("Bezárom")
                .accessibilityAddTraits(.isButton)
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    ZMLabel("Étkezés")
                    Spacer()
                    Button(action: onClose) { ZMGlyphView(.close, size: 16).foregroundStyle(ZM.ink2).frame(width: 44, height: 44) }
                        .buttonStyle(.plain).accessibilityLabel("Bezárom")
                }
                grid(CaptureSheet.foodChips.map { ($0.title, nil as String?, $0.pick) })
                Rectangle().fill(ZM.hairline).frame(height: 1)
                ZMLabel("Gyors rögzítés")
                grid(CaptureSheet.doors.map { ($0.title, $0.sub as String?, $0.pick) })
            }
            .padding(18)
            .background { ZMSurface(.milk, radius: 30) }
            .padding(.horizontal, ZM.margin)
            .padding(.bottom, 92)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape, onClose)
        }
    }

    private func grid(_ items: [(title: String, sub: String?, pick: CapturePick)]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: 4), spacing: 14) {
            ForEach(items, id: \.title) { item in
                Button { onPick(item.pick) } label: {
                    VStack(spacing: 7) {
                        ZStack {
                            Circle().fill(ZM.sunk)
                            Circle().strokeBorder(ZM.hairline)
                            ZMGlyphView(Self.glyph(item.pick), size: 22).foregroundStyle(ZM.glacier)
                        }
                        .frame(width: 52, height: 52)
                        Text(item.title).font(.caption.weight(.semibold)).foregroundStyle(ZM.ink)
                            .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ZMPressStyle())
                .accessibilityLabel(item.sub.map { "\(item.title) · \($0)" } ?? item.title)
            }
        }
    }

    static func glyph(_ pick: CapturePick) -> ZMGlyph {
        switch pick {
        case .meal(let e, _):
            switch e {
            case .photo: .camera
            case .text: .pen
            case .barcode: .barcode
            case .recipe: .book
            case .pantry: .etel
            case .drink: .glass
            default: .etel
            }
        case .quick(let q):
            switch q {
            case .water: .water
            case .supplements: .pill
            case .sport: .run
            case .weight: .weight
            case .sleep: .sleep
            case .journal: .naplo
            }
        case .area: .edzes
        case .cover: .spark
        case .penzExpense: .wallet
        case .reminder: .bell
        }
    }
}
