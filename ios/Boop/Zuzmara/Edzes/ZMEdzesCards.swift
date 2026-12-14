import SwiftUI
import BoopCore
import BoopDesign

// The two small cards on top of Edzés in Atlas · Zúzmara (mezo-r36n9.439): the day's training (`ZMEdzesToday`) and the
// day's sport (`ZMSportDayCard`), each a name, one small drawn graphic and round buttons. Drawn in the glyph family's
// stroke style: round caps, one thin weight.

// MARK: - drawings

/// A barbell, side on: the bar, two plates a side and the collars. Decorative.
struct ZMBarbellArt: View {
    var body: some View {
        ZMBarbellShape().stroke(style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            .accessibilityHidden(true)
    }
}

private struct ZMBarbellShape: Shape {
    func path(in r: CGRect) -> Path {
        let s = min(r.width / 64, r.height / 40)
        let o = CGPoint(x: r.midX - 32 * s, y: r.midY - 20 * s)
        func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: CGFloat) -> Path {
            Path(roundedRect: CGRect(x: o.x + x * s, y: o.y + y * s, width: w * s, height: h * s), cornerRadius: c * s)
        }
        var p = Path()
        p.move(to: CGPoint(x: o.x + 2 * s, y: o.y + 20 * s)); p.addLine(to: CGPoint(x: o.x + 62 * s, y: o.y + 20 * s))
        p.addPath(rr(13, 4, 6, 32, 2.5)); p.addPath(rr(50, 4, 6, 32, 2.5))     // the big plates
        p.addPath(rr(20.5, 10, 4.5, 20, 2)); p.addPath(rr(44, 10, 4.5, 20, 2)) // the small ones
        p.addPath(rr(6, 13, 5, 14, 2)); p.addPath(rr(58, 13, 5, 14, 2))       // the outer plates
        return p
    }
}

/// One small drawing per sport kind (wire value, any case); an unknown kind gets a stopwatch with a pulse.
struct ZMSportArt: View {
    let kind: String?
    var body: some View {
        ZMSportShape(kind: SportKind(wire: kind))
            .stroke(style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            .accessibilityHidden(true)
    }
}

private struct ZMSportShape: Shape {
    let kind: SportKind
    func path(in r: CGRect) -> Path {
        let s = min(r.width, r.height) / 40
        let o = CGPoint(x: r.midX - 20 * s, y: r.midY - 20 * s)
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: o.x + x * s, y: o.y + y * s) }
        func circle(_ x: CGFloat, _ y: CGFloat, _ rad: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: o.x + (x - rad) * s, y: o.y + (y - rad) * s, width: 2 * rad * s, height: 2 * rad * s))
        }
        var p = Path()
        switch kind {
        case .running:
            // a trainer, side on, with its laces and sole
            p.move(to: pt(6, 29)); p.addLine(to: pt(7, 13)); p.addLine(to: pt(16, 11)); p.addLine(to: pt(20, 17))
            p.addQuadCurve(to: pt(32, 22), control: pt(26, 19)); p.addQuadCurve(to: pt(36, 29), control: pt(36, 23)); p.closeSubpath()
            p.move(to: pt(3, 33)); p.addLine(to: pt(38, 33))
            p.move(to: pt(21, 20)); p.addLine(to: pt(23.5, 16.5)); p.move(to: pt(25, 22)); p.addLine(to: pt(27.5, 18.5))
        case .volleyball, .football, .basketball, .tennis:
            p.addPath(circle(20, 20, 15))
            p.move(to: pt(5.5, 17)); p.addQuadCurve(to: pt(34.5, 17), control: pt(20, 26))
            p.move(to: pt(14, 5.8)); p.addQuadCurve(to: pt(20, 22), control: pt(21, 11))
            p.move(to: pt(26, 5.8)); p.addQuadCurve(to: pt(20, 22), control: pt(19, 11))
        case .bike:
            p.addPath(circle(9, 27, 6.5)); p.addPath(circle(31, 27, 6.5))
            p.move(to: pt(9, 27)); p.addLine(to: pt(16, 15)); p.addLine(to: pt(26, 15)); p.addLine(to: pt(31, 27))
            p.move(to: pt(16, 15)); p.addLine(to: pt(20, 27)); p.addLine(to: pt(26, 15))
            p.move(to: pt(14, 12.5)); p.addLine(to: pt(19, 12.5)); p.move(to: pt(26, 15)); p.addLine(to: pt(25, 10)); p.addLine(to: pt(29, 10))
        case .swim:
            for (i, y) in [14.0, 22.0, 30.0].enumerated() {
                let dx: CGFloat = i == 1 ? 0 : 0
                p.move(to: pt(4 + dx, y))
                p.addQuadCurve(to: pt(13, y), control: pt(8.5, y - 5)); p.addQuadCurve(to: pt(22, y), control: pt(17.5, y + 5))
                p.addQuadCurve(to: pt(31, y), control: pt(26.5, y - 5)); p.addQuadCurve(to: pt(36, y - 2), control: pt(33.5, y + 3))
            }
        case .hike:
            p.move(to: pt(2, 32)); p.addLine(to: pt(14, 10)); p.addLine(to: pt(22, 24)); p.addLine(to: pt(27, 16)); p.addLine(to: pt(38, 32)); p.closeSubpath()
            p.move(to: pt(10.5, 16)); p.addLine(to: pt(14, 19.5)); p.addLine(to: pt(17.5, 16))
        default:
            // a stopwatch with a pulse across it
            p.addPath(circle(20, 22, 14))
            p.move(to: pt(16, 4)); p.addLine(to: pt(24, 4)); p.move(to: pt(20, 4)); p.addLine(to: pt(20, 8))
            p.move(to: pt(11, 22)); p.addLine(to: pt(16, 22)); p.addLine(to: pt(18.5, 16)); p.addLine(to: pt(22, 28))
            p.addLine(to: pt(24.5, 22)); p.addLine(to: pt(29, 22))
        }
        return p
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
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 10) {
                    Text(row.name).font(.system(.title3, design: .serif, weight: .semibold)).foregroundStyle(ZM.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityHidden(true)
                    Spacer(minLength: 4)
                    ZMSportArt(kind: row.kind).foregroundStyle(ZM.glacier).frame(width: 44, height: 44)
                }
                Spacer(minLength: 12)
                HStack(spacing: 12) {
                    if row.done {
                        ZMRoundButton(.check, label: "Megvolt", hint: "Ez a sport már rögzítve van", kind: .prominent) {}
                            .disabled(true).opacity(0.45)
                    } else {
                        ZMRoundButton(.check, label: "Megvolt, rögzítem", hint: "Megnyitja a sport rögzítését",
                                      kind: .prominent, action: actions.logSport)
                    }
                    Spacer(minLength: 0)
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
