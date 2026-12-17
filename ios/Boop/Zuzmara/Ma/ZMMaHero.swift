import SwiftUI
import BoopCore
import BoopDesign

// Codex-átvétel 1 (mezo-r36n9.439): the Ma pieces taken from the reference mockup — the date capsule of the header,
// the food bowl in its arc gauge and the Napló tile's row of check-in circles. Same data as before; only the look.

/// „Dec. 16. · Ma" + a down chevron: the header's day chip. It opens what the calendar button opened.
struct ZMMaDatePill: View {
    let ymd: String
    let action: () -> Void

    private var date: String {
        let short = ZMDay.short(ymd)
        return short.prefix(1).uppercased() + short.dropFirst()
    }

    /// „Dec. 17. · Ma"; another day already shows the „Ma" button beside it, so there the date stands alone.
    private var full: String {
        guard ymd == ZMDay.today() else { return date }
        return "\(date) · \(ZMDay.dateLine(ymd).components(separatedBy: ", ").first ?? "")"
    }

    private func line(_ text: String) -> some View {
        Text(text).font(.subheadline.weight(.medium)).foregroundStyle(ZM.ink2).lineLimit(1)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                // a narrow row (large text, or a second button in the header) keeps the date whole and drops the „Ma"
                ViewThatFits(in: .horizontal) {
                    line(full)
                    line(date)
                    line(date).minimumScaleFactor(0.5)
                }
                ZMGlyphView(.chevron, size: 12, weight: 1.8).foregroundStyle(ZM.ink2).rotationEffect(.degrees(90))
            }
            .padding(.horizontal, 6)
            .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityLabel("Naptár")
        .accessibilityValue(ZMDay.dateLine(ymd))
        .accessibilityHint("Másik nap választása")
    }
}

// MARK: - the hero's frame: the light figure (round 3)

/// Ma's hero: the light figure at the right, lit where the three scores live — the head for Alvás, the heart for
/// Regeneráció, the shoulders for Terhelés — each as bright as its score; no score, no light. `-zmClassic YES` shows
/// the mountains it replaced.
struct ZMMaHeroFrame<Content: View>: View {
    let rings: [ScoreRing]
    @ViewBuilder let content: Content

    var body: some View {
        if ZMLook.classic {
            ZMWindow(.ma, height: 344, veil: 0.80) { content }
        } else {
            ZMFigureWindow(.ma, height: 372, pose: ZMFigurePose(unit: 66, x: 0.74, top: 26), lights: ZMMaHeroLights.build(rings), words: true) {
                content.padding(16).foregroundStyle(.white)
            }
        }
    }
}

enum ZMMaHeroLights {
    /// The heart's own light: the blue of every health value.
    static let heart = Color(red: 0.78, green: 0.91, blue: 1)

    static func build(_ rings: [ScoreRing]) -> [ZMFigureLight] {
        rings.compactMap { r in
            guard let p = r.percent else { return nil }
            let s = Double(p) / 100
            return switch r.kind {
            case .alvas: ZMFigureLight("alvas", at: [.head], strength: s, color: ZMTopic.sleep.glow, size: 1.1)
            case .regeneracio: ZMFigureLight("regeneracio", at: [.heart], strength: s, color: heart, size: 1.1)
            case .terheles: ZMFigureLight("terheles", at: [.shoulderLeft, .shoulderRight], strength: s, color: ZMTopic.move.glow, size: 0.9)
            }
        }
    }
}

// MARK: - the food bowl in its gauge

private func zmWarm(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255, green: g / 255, blue: b / 255) }

/// A bowl of food drawn in shapes (the reference's bowl): a milk-white body, a rim, a heap of greens, a tomato, an egg.
struct ZMFoodBowl: View {
    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                // the heap
                Circle().fill(zmWarm(120, 168, 112)).frame(width: s * 0.30, height: s * 0.30).offset(x: -s * 0.16, y: -s * 0.20)
                Ellipse().fill(zmWarm(86, 140, 96)).frame(width: s * 0.30, height: s * 0.16)
                    .rotationEffect(.degrees(-28)).offset(x: s * 0.04, y: -s * 0.27)
                Circle().fill(zmWarm(226, 112, 84)).frame(width: s * 0.17, height: s * 0.17).offset(x: s * 0.20, y: -s * 0.17)
                Ellipse().fill(zmWarm(246, 232, 200)).frame(width: s * 0.22, height: s * 0.13).offset(x: -s * 0.02, y: -s * 0.14)
                Circle().fill(zmWarm(240, 184, 80)).frame(width: s * 0.07, height: s * 0.07).offset(x: -s * 0.02, y: -s * 0.14)
                // the rim and the body
                Ellipse().fill(zmWarm(214, 228, 240)).frame(width: s * 0.78, height: s * 0.15).offset(y: -s * 0.07)
                BowlBody().fill(LinearGradient(colors: [.white, zmWarm(205, 222, 238)], startPoint: .top, endPoint: .bottom))
                    .overlay { BowlBody().stroke(ZM.glacier.opacity(0.7), lineWidth: 1.4) }
                    .frame(width: s * 0.78, height: s * 0.36).offset(y: s * 0.10)
                Ellipse().stroke(ZM.glacier.opacity(0.7), lineWidth: 1.4).frame(width: s * 0.78, height: s * 0.15).offset(y: -s * 0.07)
            }
            .frame(width: s, height: s)
            .position(x: geo.size.width / 2, y: geo.size.height / 2 + s * 0.08)
        }
        .accessibilityHidden(true)
    }

    private struct BowlBody: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addCurve(to: CGPoint(x: r.midX, y: r.maxY), control1: CGPoint(x: r.maxX, y: r.maxY * 0.7),
                       control2: CGPoint(x: r.maxX * 0.8, y: r.maxY))
            p.addCurve(to: CGPoint(x: r.minX, y: r.minY), control1: CGPoint(x: r.maxX * 0.2, y: r.maxY),
                       control2: CGPoint(x: r.minX, y: r.maxY * 0.7))
            p.closeSubpath()
            return p
        }
    }
}

/// An open arc (270°, gap at the bottom) filled to `fraction`, the bowl in its middle. Over the budget the arc turns
/// the page's „watch" colour (no alarm word: the colour and the number say it).
struct ZMBowlGauge: View {
    let fraction: Double
    var size: CGFloat = 108
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    private var over: Bool { fraction > 1.0 }
    private var arcEnd: Double { min(max(fraction, 0), 1) * 0.75 }

    var body: some View {
        ZStack {
            ZStack {
                Circle().trim(from: 0, to: 0.75).stroke(ZM.frost, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                Circle().trim(from: 0, to: shown ? arcEnd : 0)
                    .stroke(over ? ZM.watch : ZMTopic.food.ink, style: StrokeStyle(lineWidth: 6, lineCap: .round))
            }
            .rotationEffect(.degrees(135))
            ZMFoodBowl().padding(size * 0.07)
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(reduce ? nil : ZMMotion.chart) { shown = true } }
    }
}

// MARK: - Napló tile: today's check-ins as a row of small circles

struct ZMMaNaploTile: View {
    let day: String
    let onOpen: () -> Void
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.openPick) private var openPick

    private var moments: [DayFour.Moment] {
        guard let ritmus else { return [] }
        let ledger = ritmus.ledger.ledger(for: day)
        return DayFour.build(date: day, today: ritmus.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                             now: BoopClock.now(), calendar: ritmus.calendar)
    }

    private func isDone(_ m: DayFour.Moment) -> Bool { if case .done = m.state { true } else { false } }

    var body: some View {
        let ms = moments
        if ms.isEmpty {
            EmptyView()
        } else {
            let done = ms.filter(isDone).count
            let open = ms.first { $0.state == .now }
            ZMTapTile(.topic(.mood), padding: 14,
                      label: "Napló: a nap négy bejelentkezéséből \(done) kész" + (open.map { ". A \(zmNaploAdjective($0.title)) bejelentkezés most nyitva" } ?? ""),
                      hint: open == nil ? "Megnyitja a Napló oldalt" : "Elindítja a \(zmNaploAdjective(open!.title)) bejelentkezést") {
                if let open, day == ritmus?.today {
                    openPick(.cover(open.slot == "20:00" ? .este : .checkin))
                } else { onOpen() }
            } content: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        ZMGlyphView(.naplo, size: 16).foregroundStyle(ZMTopic.mood.ink)
                        Spacer(minLength: 4)
                        Text("\(done) / 4").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(ZM.ink2)
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    HStack(spacing: 5) {
                        ForEach(ms) { m in dot(m) }
                    }
                }
            }
        }
    }

    @ViewBuilder private func dot(_ m: DayFour.Moment) -> some View {
        ZStack {
            switch m.state {
            case .done:
                Circle().fill(ZM.glacierSoft)
                ZMGlyphView(.check, size: 11, weight: 2).foregroundStyle(ZMTopic.mood.ink)
            case .now:
                Circle().fill(ZMTopic.mood.ink)
                ZMGlyphView(.pen, size: 11, weight: 1.8).foregroundStyle(.white)
            case .missed:
                Circle().strokeBorder(ZM.frost, style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
            case .upcoming:
                Circle().strokeBorder(ZM.frost, lineWidth: 1.2)
            }
        }
        .frame(maxWidth: 30).aspectRatio(1, contentMode: .fit)
    }
}
