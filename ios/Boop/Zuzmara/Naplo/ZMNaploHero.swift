import SwiftUI
import BoopCore
import BoopDesign

// Codex-átvétel (mezo-r36n9.439): the Napló's hero — the winter window with the day's four check-ins standing on a
// dashed arc over the mountains, the day's path like the sun's. A done moment shows its energy in a white disc, the
// open one a lit pen, a missed one a dashed ring that can still be caught up, a later one an empty ring. One serif
// headline, one main action. Same data and the same taps as the old focus tile it replaces.

/// The day's four check-ins on the window's arc.
struct ZMNaploHero: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let isToday: Bool
    @Binding var selected: String?
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    /// Today with no open moment: a fresh check-in (nil on other days).
    var onNew: (() -> Void)? = nil
    /// Each done moment's own weather (slot → kind): a small mark on its disc.
    var weather: [String: ZMWeatherKind] = [:]

    @Environment(\.zmWeather) private var sky
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var breathe = false

    static func isDone(_ m: DayFour.Moment) -> Bool { if case .done = m.state { true } else { false } }
    private var done: Int { moments.filter(Self.isDone).count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }

    /// Slate words on a light dusk, white ones on the night (as the Ma hero).
    private var words: Color {
        (sky ?? .calm).skyIsDark(night: scheme == .dark) ? .white : Color(red: 0.07, green: 0.16, blue: 0.24)
    }

    private var headline: String {
        let full = done == moments.count && !moments.isEmpty
        if isToday { return full ? "Teljes a napod." : open != nil ? "Hogy vagy most?" : "Hogy telik a napod?" }
        return full ? "Teljes volt a nap." : "Így telt a nap."
    }

    var body: some View {
        ZMWindow(.naplo, height: 296, veil: 0.72) {
            VStack(alignment: .leading, spacing: 0) {
                head
                Spacer(minLength: 0)
                action
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        // the arc lives on the whole window (not inside the padded content), so it spans edge to edge
        .overlay { arc }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .onAppear {
            guard !reduce else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { breathe = true }
        }
    }

    // MARK: - head

    private var head: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(headline)
                .font(.system(.title, design: .serif).weight(.medium))
                .foregroundStyle(words)
                .lineLimit(2).minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
                .accessibilityLabel("\(headline) A nap négy bejelentkezéséből \(done) kész.")
            Spacer(minLength: 4)
            Text("\(done) / 4")
                .font(.footnote.weight(.semibold)).monospacedDigit()
                .foregroundStyle(words)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(words.opacity(0.14)))
                .overlay(Capsule().strokeBorder(words.opacity(0.24), lineWidth: 1))
                .accessibilityHidden(true)
        }
    }

    // MARK: - the main action

    @ViewBuilder private var action: some View {
        if isToday, let open {
            HStack {
                Spacer(minLength: 0)
                Button { onNow(open.slot) } label: {
                    HStack(spacing: 8) {
                        ZMGlyphView(.pen, size: 16, weight: 1.9)
                        Text(open.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    }
                    .foregroundStyle(ZMNaploArcInk.deep)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(.white.opacity(0.94)))
                    .shadow(color: .black.opacity(0.22), radius: 8, y: 3)
                    .contentShape(Capsule())
                }
                .buttonStyle(ZMPressStyle())
                .accessibilityLabel("Most kitöltöm · \(open.title)")
                .accessibilityHint("Elindítja a \(zmNaploAdjective(open.title)) bejelentkezést")
                Spacer(minLength: 0)
            }
        } else if let onNew {
            HStack {
                Spacer(minLength: 0)
                Button(action: onNew) {
                    ZMGlyphView(.plus, size: 18, weight: 2).foregroundStyle(ZMNaploArcInk.deep)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(.white.opacity(0.94)))
                        .shadow(color: .black.opacity(0.22), radius: 8, y: 3)
                        .contentShape(Circle())
                }
                .buttonStyle(ZMPressStyle())
                .accessibilityLabel("Új bejelentkezés")
                .accessibilityHint("Új bejelentkezést indít; a mostani pillanat korábbi válaszait felülírhatod")
            }
        }
    }

    // MARK: - the arc

    private var arc: some View {
        GeometryReader { geo in
            let a = ZMNaploArcGeometry(size: geo.size)
            ZStack {
                a.path.stroke(.white.opacity(0.6), style: StrokeStyle(lineWidth: 1.3, lineCap: .round, dash: [2, 5]))
                // the walked part of the day: solid up to the latest done moment
                if let last = moments.lastIndex(where: Self.isDone), last > 0 {
                    a.path.trimmedPath(from: 0, to: a.t(last))
                        .stroke(.white.opacity(0.85), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                }
                ForEach(Array(moments.enumerated()), id: \.element.id) { i, m in
                    let p = a.point(i)
                    node(m).position(p)
                    Text(m.title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.5), radius: 3, y: 1)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(width: geo.size.width / 4.3)
                        .position(x: p.x, y: p.y + 36)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    @ViewBuilder private func node(_ m: DayFour.Moment) -> some View {
        switch m.state {
        case .done:
            Button { selected = selected == m.slot ? nil : m.slot } label: { doneDisc(m) }
                .buttonStyle(ZMPressStyle())
                .accessibilityLabel(a11y(m))
                .accessibilityHint(selected == m.slot ? "Elrejti a válaszaidat" : "Megmutatja a válaszaidat")
                .accessibilityAddTraits(selected == m.slot ? [.isButton, .isSelected] : .isButton)
        case .now:
            Button { onNow(m.slot) } label: { lit }
                .buttonStyle(ZMPressStyle())
                .accessibilityLabel(a11y(m))
                .accessibilityHint("Elindítja a \(zmNaploAdjective(m.title)) bejelentkezést")
        case .missed(let catchUp):
            if catchUp {
                Button { onCatchUp(m.slot) } label: { missed(catchUp: true) }
                    .buttonStyle(ZMPressStyle())
                    .accessibilityLabel("\(m.title) pótlása")
                    .accessibilityHint("Elindítja a kimaradt \(zmNaploAdjective(m.title)) bejelentkezést")
            } else {
                missed(catchUp: false).accessibilityElement().accessibilityLabel(a11y(m))
            }
        case .upcoming:
            ZStack {
                Circle().fill(.white.opacity(0.08)).frame(width: 34, height: 34)
                Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1.3).frame(width: 34, height: 34)
            }
            .frame(width: 48, height: 48)
            .accessibilityElement().accessibilityLabel(a11y(m))
        }
    }

    /// A done moment: its energy (or a check) in a white disc; the weather it had as a small badge.
    private func doneDisc(_ m: DayFour.Moment) -> some View {
        let energy: Int? = if case .done(_, let e) = m.state { e } else { nil }
        let on = selected == m.slot
        return ZStack {
            if on {
                Circle().fill(.white.opacity(0.22)).frame(width: 58, height: 58)
                Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1.4).frame(width: 52, height: 52)
            }
            Circle().fill(.white)
                .frame(width: 40, height: 40)
                .shadow(color: .black.opacity(0.28), radius: 5, y: 2)
            if let energy {
                Text("\(energy)").font(.system(size: 19, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(ZMNaploArcInk.deep)
            } else {
                ZMGlyphView(.check, size: 16, weight: 2).foregroundStyle(ZMNaploArcInk.deep)
            }
            if let kind = weather[m.slot] {
                ZMWeatherGlyph(kind, size: 11, weight: 1.4).foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(ZMNaploArcInk.deep))
                    .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1))
                    .offset(x: 16, y: -16)
            }
        }
        .frame(width: 58, height: 58)
        .contentShape(Circle())
    }

    /// The open moment: a lit disc with a pen and a slow halo (still under Reduce Motion).
    private var lit: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Color(red: 1, green: 0.94, blue: 0.80).opacity(breathe ? 0.6 : 0.34), .clear],
                                     center: .center, startRadius: 12, endRadius: 36))
                .frame(width: 72, height: 72)
            Circle().strokeBorder(.white.opacity(breathe ? 0.9 : 0.55), lineWidth: 1.3).frame(width: 52, height: 52)
            Circle().fill(LinearGradient(colors: [.white, Color(red: 1, green: 0.96, blue: 0.86)], startPoint: .top, endPoint: .bottom))
                .frame(width: 40, height: 40)
                .shadow(color: Color(red: 1, green: 0.88, blue: 0.66).opacity(0.75), radius: 8)
            ZMGlyphView(.pen, size: 16, weight: 1.9).foregroundStyle(ZMNaploArcInk.deep)
        }
        .frame(width: 58, height: 58)
        .contentShape(Circle())
    }

    /// A missed moment: a dashed ring; a plus when it can still be caught up.
    private func missed(catchUp: Bool) -> some View {
        ZStack {
            Circle().fill(.white.opacity(catchUp ? 0.14 : 0.05)).frame(width: 40, height: 40)
            Circle().strokeBorder(.white.opacity(catchUp ? 0.92 : 0.5), style: StrokeStyle(lineWidth: 1.4, dash: [3, 3]))
                .frame(width: 40, height: 40)
            if catchUp { ZMGlyphView(.plus, size: 15, weight: 2).foregroundStyle(.white) }
        }
        .frame(width: 52, height: 52)
        .contentShape(Circle())
    }

    private func a11y(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, let energy):
            "\(m.title): kész \(naploTime(time, calendar: calendar))-kor" + (energy.map { ", energia \($0)" } ?? "")
                + (weather[m.slot].map { ", \($0.word.lowercased())" } ?? "")
        case .missed(let catchUp): "\(m.title): kimaradt" + (catchUp ? ", pótolható" : "")
        case .now: "\(m.title): most kitölthető"
        case .upcoming(let when): "\(m.title): \(when.isEmpty ? "később" : when)"
        }
    }
}

/// The deep slate the words inside the arc's white discs take (fixed: the discs are white in both appearances).
enum ZMNaploArcInk {
    static let deep = Color(red: 0.11, green: 0.22, blue: 0.33)
}

/// Where the arc runs in a window of a given size: a symmetric quadratic curve from the left shore over the peaks to
/// the right shore, the four moments at fixed x positions on it.
struct ZMNaploArcGeometry {
    let width: CGFloat
    let start: CGPoint
    let control: CGPoint
    let end: CGPoint
    static let xs: [CGFloat] = [0.12, 0.37, 0.63, 0.88]

    init(size: CGSize) {
        let w = size.width, h = size.height
        width = w
        start = CGPoint(x: w * 0.02, y: h * 0.70)
        control = CGPoint(x: w * 0.5, y: h * 0.12)
        end = CGPoint(x: w * 0.98, y: h * 0.70)
    }

    var path: Path {
        var p = Path()
        p.move(to: start)
        p.addQuadCurve(to: end, control: control)
        return p
    }

    /// The curve parameter of moment `i` (x is linear in t on a symmetric quadratic curve); also its trim fraction,
    /// close enough on a shallow arc.
    func t(_ i: Int) -> CGFloat { (width * Self.xs[i] - start.x) / (end.x - start.x) }

    func point(_ i: Int) -> CGPoint {
        let t = t(i), u = 1 - t
        return CGPoint(x: u * u * start.x + 2 * u * t * control.x + t * t * end.x,
                       y: u * u * start.y + 2 * u * t * control.y + t * t * end.y)
    }
}
