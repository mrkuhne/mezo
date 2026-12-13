import SwiftUI
import BoopDesign

/// **The „+" in the mist**: the same picks as `CaptureSheet` (meal entrances first, then the quick doors), on one
/// sheet of frosted glass rising from the „+". The meal entrances are white discs — the porcelain of this moment,
/// what you most often do here; the doors are quiet glass discs. No head, no text line (owner 2026-12-07).
struct ParaCapturePanel: View {
    let onPick: (CapturePick) -> Void
    let onClose: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.black.opacity(0.42).ignoresSafeArea()
                .onTapGesture(perform: onClose)
                .accessibilityLabel("Bezárom")
                .accessibilityAddTraits(.isButton)
            panel
                .padding(.horizontal, PR.margin)
                .padding(.bottom, 86)   // above the bar and its „+"
                .scaleEffect(shown || reduce ? 1 : 0.9, anchor: .bottomTrailing)
                .opacity(shown ? 1 : 0)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape, onClose)
        }
        .onAppear { withAnimation(reduce ? PRMotion.still : PRMotion.component) { shown = true } }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: typeSize.isAccessibilitySize ? 3 : 4)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 16) {
            label("Étkezés")
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(Array(CaptureSheet.foodChips.enumerated()), id: \.element.title) { i, c in
                    disc(c.title, c.pick, porcelain: true).prArrive(i)
                }
            }
            Rectangle().fill(PR.faint).frame(height: 1)
            label("Gyors rögzítés")
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(Array(CaptureSheet.doors.enumerated()), id: \.element.title) { i, d in
                    disc(d.title, d.pick, porcelain: false, spoken: "\(d.title) · \(d.sub)").prArrive(i + 3)
                }
            }
        }
        .padding(PR.pad)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PRSurface(.glass, shape: PRTileShape(radius: PR.radius)).shadow(color: .black.opacity(0.35), radius: 30, y: 12) }
        .environment(\.prTone, .ma)
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.prLabel).foregroundStyle(PR.ink2).accessibilityAddTraits(.isHeader)
    }

    private func disc(_ title: String, _ pick: CapturePick, porcelain: Bool, spoken: String? = nil) -> some View {
        Button { onPick(pick) } label: {
            VStack(spacing: 7) {
                Image(systemName: CaptureSheet.icon(pick)).font(.system(size: 19, weight: .regular))
                    .foregroundStyle(porcelain ? PR.onPorcelain : PR.ink)
                    .frame(width: 54, height: 54)
                    .background {
                        if porcelain { Circle().fill(.white).shadow(color: .black.opacity(0.18), radius: 8, y: 4) }
                        else { Circle().fill(.white.opacity(0.12)).overlay(Circle().strokeBorder(.white.opacity(0.22), lineWidth: 1)) }
                    }
                Text(title).font(.prCaption).foregroundStyle(PR.ink)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: PR.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(PRPressStyle(scale: 0.92))
        .accessibilityLabel(spoken ?? title)
    }
}
