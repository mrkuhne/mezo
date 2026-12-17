import SwiftUI
import BoopCore
import BoopDesign

// The two small cards on top of Edzés in Atlas · Zúzmara (mezo-r36n9.439): the day's training (`ZMEdzesToday`) and the
// day's sport (`ZMSportDayCard`), each a name, one small drawn graphic and round buttons. Drawn in the glyph family's
// stroke style: round caps, one thin weight.

// MARK: - the quiet round button on the slate card

/// The slate card's second act (Másik nap, Aznapi mozgás, Mégis a mai): the play button's family — the same ink, a
/// glass of it instead of the solid disc — in light and dark alike (the kit's quiet one read grey on slate).
struct ZMSlateRoundButton: View {
    let glyph: ZMGlyph
    let label: String
    var hint: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZMGlyphView(glyph, size: 20, weight: 1.9).foregroundStyle(ZM.onSlate)
                .frame(width: 44, height: 44)
                .background(Circle().fill(ZM.onSlate.opacity(0.22)))
                .overlay(Circle().strokeBorder(ZM.onSlate.opacity(0.75), lineWidth: 1.5))
                .contentShape(Circle())
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityLabel(label)
        .accessibilityHint(hint ?? "")
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

// MARK: - the sport card

/// Today's sport as a card of the same size as the training card: its name, its drawing, one round check that logs it
/// (a done one shows the check filled and dimmed). Everything else it knows is in the VoiceOver label.
struct ZMSportDayCard: View {
    let row: EdzesFulSport.Row
    let actions: EdzesFulActions

    var body: some View {
        ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(row.name).font(.system(.title3, design: .serif, weight: .semibold)).foregroundStyle(ZM.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: 12) {
                    if row.done {
                        ZMRoundButton(.check, label: "Megvolt", hint: "Ez a sport már rögzítve van", kind: .prominent) {}
                            .disabled(true).opacity(0.45)
                    } else {
                        ZMRoundButton(.check, label: "Megvolt, rögzítem", hint: "Megnyitja a sport rögzítését",
                                      kind: .prominent, action: actions.logSport)
                    }
                    Spacer(minLength: 8)
                    ZMObjectArt(ZMObject(sport: row.kind)).frame(maxWidth: 140, maxHeight: 70)
                        .layoutPriority(-1)
                }
            }
        }
        .frame(minHeight: 150)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mai sport. \(row.name), \(row.when), \(row.done ? "megvolt" : "még nem volt meg")\(row.detail.map { ". \($0)" } ?? "")")
    }
}

// MARK: - the deck

/// The day's training card and the day's sport card as two equal cards in one paging row, with page dots under it
/// (outside any card, only with two). The cards share the taller one's height; the second peeks in from the right so the
/// swipe is visible. With one of them missing the other stands alone, without dots; with neither there is nothing.
struct ZMEdzesDeck<A: View, B: View>: View {
    let today: A
    let showToday: Bool
    let sport: B
    let showSport: Bool
    @State private var position: Int?
    @State private var heights: [Int: CGFloat] = [:]
    @Environment(\.dynamicTypeSize) private var type

    private var index: Int { position ?? 0 }
    private var tall: CGFloat { heights.values.max() ?? 0 }

    var body: some View {
        if showToday && showSport {
            VStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: ZM.gap) {
                        page(0) { today }
                        page(1) { sport }
                    }
                    .scrollTargetLayout()
                }
                .scrollClipDisabled()
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $position)
                HStack(spacing: 7) {
                    ForEach(0..<2, id: \.self) { i in
                        Circle().fill(i == index ? ZM.glacier : ZM.frost).frame(width: i == index ? 7 : 6, height: i == index ? 7 : 6)
                    }
                }
                .animation(ZMMotion.tap, value: index)
                .frame(minHeight: 24)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(index + 1). kártya a 2 közül: \(index == 0 ? "a mai edzés" : "a mai sport")")
            }
        } else if showToday {
            today
        } else if showSport {
            sport
        }
    }

    private func page<V: View>(_ i: Int, @ViewBuilder _ content: () -> V) -> some View {
        content()
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[i] = $1 }
            .frame(minHeight: tall, alignment: .top)
            .containerRelativeFrame(.horizontal) { w, _ in w * (type.isAccessibilitySize ? 0.94 : 0.88) }
            .id(i)
    }
}
