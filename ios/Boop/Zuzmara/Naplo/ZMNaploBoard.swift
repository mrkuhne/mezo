import SwiftUI
import BoopCore
import BoopDesign

// Codex-átvétel (mezo-r36n9.439): the tiles under the Napló hero, after the reference mockup — the water level with
// its tick scale, the open book that opens the journal, the slim Energia tile with the day's curve, and the day's
// timeline as a bare row of small time cards. Same data and the same actions as the blocks they replace.

/// „1,25" — litres with at most two decimals, Hungarian comma.
func zmNaploLitres(_ ml: Int) -> String {
    let l = Double(ml) / 1000
    var s = String(format: "%.2f", l)
    while s.hasSuffix("0") { s.removeLast() }
    if s.hasSuffix(".") { s.removeLast() }
    return s.replacingOccurrences(of: ".", with: ",")
}

// MARK: - water: a level that fills the tile

/// A gentle wave across the tile at `level` (0 = bottom, 1 = top), `phase` drifting it sideways.
struct ZMNaploWave: Shape {
    var level: CGFloat
    var phase: CGFloat
    var amplitude: CGFloat = 5

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(level, phase) }
        set { level = newValue.first; phase = newValue.second }
    }

    func path(in r: CGRect) -> Path {
        var p = Path()
        let y0 = r.maxY - r.height * level
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: y0))
        let step: CGFloat = 6
        var x = r.minX
        while x <= r.maxX + step {
            let y = y0 + amplitude * sin((x / r.width) * .pi * 2 * 1.3 + phase)
            p.addLine(to: CGPoint(x: x, y: y))
            x += step
        }
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct ZMNaploWaterLevel: View {
    let ml: Int?
    let target: Int?
    let unavailable: Bool
    /// „+2 dl" (nil while the day has not been read).
    let onAdd: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var drift = false

    private var fraction: Double {
        guard let ml, let target, target > 0 else { return 0 }
        return min(Double(ml) / Double(target), 1)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            water
            scale
            VStack(alignment: .leading, spacing: 6) {
                ZMGlyphView(.water, size: 15, weight: 1.6).foregroundStyle(ZM.glacier)
                if let ml {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(zmNaploLitres(ml)).font(.system(size: 34, weight: .light)).monospacedDigit()
                            .foregroundStyle(ZM.ink).contentTransition(.numericText())
                        if let target, target > 0 {
                            Text("/ \(zmNaploLitres(target)) l").font(.footnote.weight(.medium)).foregroundStyle(ZM.ink2)
                        } else {
                            Text("l").font(.footnote.weight(.medium)).foregroundStyle(ZM.ink2)
                        }
                    }
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .animation(ZMMotion.numeric, value: ml)
                } else {
                    Text("–").font(.system(size: 34, weight: .light)).foregroundStyle(ZM.ink3)
                    if unavailable { ZMGlyphView(.wave, size: 14).foregroundStyle(ZM.ink3) }
                }
            }
            .padding(.leading, 16).padding(.top, 14).padding(.trailing, 12)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(a11y)
            if let onAdd {
                VStack {
                    Spacer(minLength: 0)
                    HStack {
                        Spacer(minLength: 0)
                        ZMRoundButton(.plus, label: "Két deci víz hozzáadása", kind: .prominent, action: onAdd)
                            .shadow(color: ZM.milkShade, radius: 4, y: 1)
                    }
                }
                .padding(10)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 158, maxHeight: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background { ZMSurface(.milk) }
        .clipShape(RoundedRectangle(cornerRadius: ZM.radius, style: .continuous))
        .sensoryFeedback(.success, trigger: ml) { old, new in (old ?? 0) > 0 && (new ?? 0) > (old ?? 0) }
        .onAppear {
            guard !reduce else { return }
            withAnimation(.linear(duration: 7).repeatForever(autoreverses: false)) { drift = true }
        }
    }

    /// Three soft layers of the same wave, the front one the deepest.
    private var water: some View {
        let level = ml == nil ? 0 : max(CGFloat(fraction) * 0.78, (ml ?? 0) > 0 ? 0.07 : 0.03)
        let phase: CGFloat = drift ? .pi * 2 : 0
        return ZStack {
            ZMNaploWave(level: level + 0.03, phase: phase + 1.6, amplitude: 4).fill(ZM.glacier.opacity(0.16))
            ZMNaploWave(level: level + 0.015, phase: -phase + 0.6, amplitude: 5).fill(ZM.glacier.opacity(0.24))
            ZMNaploWave(level: level, phase: phase, amplitude: 4)
                .fill(LinearGradient(colors: [ZM.glacier.opacity(0.55), ZM.glacier.opacity(0.75)], startPoint: .top, endPoint: .bottom))
        }
        .animation(ZMMotion.resolve(.spring(response: 0.6, dampingFraction: 0.8), reduce: reduce), value: level)
        .accessibilityHidden(true)
    }

    /// The tick scale along the left edge (a long tick every fifth).
    private var scale: some View {
        GeometryReader { geo in
            let top = geo.size.height * 0.24, bottom = geo.size.height - 10
            Path { p in
                for i in 0...10 {
                    let y = bottom - (bottom - top) * CGFloat(i) / 10
                    p.move(to: CGPoint(x: 0, y: y))
                    p.addLine(to: CGPoint(x: i % 5 == 0 ? 13 : 7, y: y))
                }
            }
            .stroke(ZM.ink2.opacity(0.45), lineWidth: 1.2)
        }
        .padding(.top, 34)
        .accessibilityHidden(true)
    }

    private var a11y: String {
        guard let ml else { return "Víz: " + (unavailable ? "most nem elérhető" : "nincs adat") }
        return "Víz: \(naploWater(ml))" + ((target ?? 0) > 0 ? ", a cél \(naploWater(target ?? 0))" : "")
    }
}

// MARK: - the open book

/// An open notebook with a ribbon and a pen (the reference's book), drawn in shapes on a 180 × 90 grid.
struct ZMNaploBook: View {
    private static func hex(_ v: UInt32) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
    private static let cover = Gradient(colors: [hex(0x85ABC4), hex(0x446985), hex(0x1B3C58), hex(0x153047)])
    private static let page = Gradient(colors: [hex(0xF5FBFF), hex(0xBDD6E9), hex(0x5C85A7), hex(0x315878)])

    var body: some View {
        Canvas { ctx, size in
            let k = min(size.width / 180, size.height / 90)
            ctx.translateBy(x: (size.width - 180 * k) / 2, y: (size.height - 90 * k) / 2)
            ctx.scaleBy(x: k, y: k)
            func grad(_ g: Gradient) -> GraphicsContext.Shading {
                .linearGradient(g, startPoint: CGPoint(x: 20, y: 5), endPoint: CGPoint(x: 70, y: 80))
            }
            func path(_ build: (inout Path) -> Void) -> Path { var p = Path(); build(&p); return p }
            ctx.fill(Path(ellipseIn: CGRect(x: 33, y: 77, width: 118, height: 6)), with: .color(Self.hex(0x163550).opacity(0.14)))

            var book = ctx
            book.translateBy(x: 90, y: 44); book.rotate(by: .degrees(-6)); book.translateBy(x: -90, y: -44)
            book.fill(path { p in
                p.move(to: .init(x: 22, y: 18)); p.addQuadCurve(to: .init(x: 87, y: 20), control: .init(x: 54, y: 7))
                p.addQuadCurve(to: .init(x: 151, y: 16), control: .init(x: 113, y: 7)); p.addLine(to: .init(x: 156, y: 70))
                p.addQuadCurve(to: .init(x: 89, y: 78), control: .init(x: 121, y: 63))
                p.addQuadCurve(to: .init(x: 17, y: 70), control: .init(x: 51, y: 65)); p.closeSubpath()
            }, with: grad(Self.cover))
            book.fill(path { p in
                p.move(to: .init(x: 26, y: 13)); p.addQuadCurve(to: .init(x: 87, y: 16), control: .init(x: 58, y: 3))
                p.addQuadCurve(to: .init(x: 147, y: 12), control: .init(x: 119, y: 4)); p.addLine(to: .init(x: 152, y: 65))
                p.addQuadCurve(to: .init(x: 89, y: 74), control: .init(x: 121, y: 59))
                p.addQuadCurve(to: .init(x: 22, y: 65), control: .init(x: 54, y: 60)); p.closeSubpath()
            }, with: grad(Self.page))
            book.fill(path { p in
                p.move(to: .init(x: 28, y: 10)); p.addQuadCurve(to: .init(x: 87, y: 15), control: .init(x: 58, y: 1))
                p.addLine(to: .init(x: 89, y: 70)); p.addQuadCurve(to: .init(x: 24, y: 61), control: .init(x: 59, y: 56)); p.closeSubpath()
            }, with: .color(Self.hex(0xF3F9FF)))
            book.fill(path { p in
                p.move(to: .init(x: 87, y: 15)); p.addQuadCurve(to: .init(x: 145, y: 9), control: .init(x: 119, y: 2))
                p.addLine(to: .init(x: 149, y: 61)); p.addQuadCurve(to: .init(x: 89, y: 70), control: .init(x: 117, y: 55)); p.closeSubpath()
            }, with: .color(Self.hex(0xD5E8F5)))
            for i in 0..<6 {
                let y = CGFloat(19 + i * 6)
                book.stroke(path { p in
                    p.move(to: .init(x: 35, y: y)); p.addQuadCurve(to: .init(x: 77, y: y + 5), control: .init(x: 56, y: y - 3))
                    p.move(to: .init(x: 98, y: y + 5)); p.addQuadCurve(to: .init(x: 137, y: y), control: .init(x: 115, y: y - 1))
                }, with: .color(Self.hex(0x90ADC1)), lineWidth: 1)
            }
            book.fill(path { p in
                p.move(to: .init(x: 99, y: 12)); p.addLine(to: .init(x: 99, y: 57)); p.addLine(to: .init(x: 104, y: 49))
                p.addLine(to: .init(x: 109, y: 54)); p.addLine(to: .init(x: 109, y: 10)); p.closeSubpath()
            }, with: .color(Self.hex(0xC47F58)))

            var pen = ctx
            pen.translateBy(x: 121, y: 51); pen.rotate(by: .degrees(36)); pen.translateBy(x: -121, y: -51)
            pen.fill(Path(roundedRect: CGRect(x: 118, y: 1, width: 9, height: 62), cornerRadius: 4), with: grad(Self.cover))
            pen.fill(path { p in
                p.move(to: .init(x: 119, y: 62)); p.addLine(to: .init(x: 123, y: 76)); p.addLine(to: .init(x: 127, y: 62)); p.closeSubpath()
            }, with: .color(Self.hex(0xDEB285)))
            pen.stroke(path { p in p.move(to: .init(x: 119, y: 16)); p.addLine(to: .init(x: 126, y: 16)) },
                       with: .color(Self.hex(0xE8C89C)), lineWidth: 2)
        }
        .accessibilityHidden(true)
    }
}

/// The journal tile: the open book and Atlas's invitation; a tap opens the journal writing.
struct ZMNaploBookTile: View {
    let lines: Int
    let isToday: Bool
    let action: () -> Void

    var body: some View {
        ZMTapTile(.topic(.mood), padding: 14,
                  label: "Napló írása. " + (lines == 0 ? (isToday ? "Ma még nincs napló-sor." : "Erre a napra nincs napló-sor.")
                                                         : "\(lines) sor ezen a napon."),
                  hint: "Megnyitja a napló írását; ott választod a napot is", action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    ZMGlyphView(.pen, size: 15, weight: 1.6).foregroundStyle(ZMTopic.mood.ink)
                    Spacer(minLength: 0)
                    if lines > 0 {
                        Text("\(lines)").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(ZM.ink2)
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background(Capsule().fill(ZM.glacierSoft))
                    }
                }
                ZMNaploBook().frame(height: 66).frame(maxWidth: .infinity)
                Spacer(minLength: 0)
                Text(isToday ? "Pár gondolat" : "Hozzáírás")
                    .font(.system(.title3, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                    .lineLimit(2).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

// MARK: - Energia: the day's curve and its average

/// The day's four answers of one question as a small curve: dots where answered, a dashed thread across the gaps,
/// hollow rings where the answer is missing.
struct ZMNaploCurve: View {
    let values: [Int?]
    var ink: Color = ZM.onSlate

    var body: some View {
        Canvas { ctx, size in
            let pad: CGFloat = 8
            let xs = (0..<4).map { pad + (size.width - 2 * pad) * CGFloat($0) / 3 }
            func y(_ v: Int) -> CGFloat { pad + (size.height - 2 * pad) * (1 - CGFloat(v) / 10) }
            let base = size.height - pad
            // the gentle baseline
            var floor = Path(); floor.move(to: .init(x: xs[0], y: base)); floor.addLine(to: .init(x: xs[3], y: base))
            ctx.stroke(floor, with: .color(ink.opacity(0.18)), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
            let known = values.enumerated().compactMap { i, v in v.map { CGPoint(x: xs[i], y: y($0)) } }
            if known.count > 1 {
                var line = Path(); line.addLines(known)
                ctx.stroke(line, with: .color(ink.opacity(0.9)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            for i in 0..<4 {
                if let v = values.indices.contains(i) ? values[i] : nil {
                    let p = CGPoint(x: xs[i], y: y(v))
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)), with: .color(ink))
                } else {
                    ctx.stroke(Path(ellipseIn: CGRect(x: xs[i] - 3.5, y: base - 3.5, width: 7, height: 7)),
                               with: .color(ink.opacity(0.45)), lineWidth: 1.2)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The slim slate Energia tile: the day's average (with the week's colour mark) and its curve. A tap opens every
/// average (the full switchable tile).
struct ZMNaploEnergy: View {
    let items: [NaploDayAverage]
    let isToday: Bool
    let open: Bool
    let onToggle: () -> Void

    private var item: NaploDayAverage? { items.first { $0.id == "energy" } ?? items.first }

    var body: some View {
        if let a = item {
            ZMTapTile(ZMLook.classic ? .slate : .topic(.energy), padding: 14, label: label(a), hint: open ? "Elrejti az átlagokat" : "Megmutatja a nap minden átlagát",
                      action: onToggle) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            ZMGlyphView(.pulse, size: 14, weight: 1.6).zmInk(.accent)
                            ZMLabel(a.title, ink: .secondary)
                            if let v = a.versusWeek {
                                Circle().fill(v.good ? ZM.good : ZM.watch).frame(width: 7, height: 7)
                            }
                        }
                        ZMNumeral(a.day.map(naploOneDecimal) ?? "–", unit: "/ 10", size: 36)
                    }
                    .layoutPriority(1)
                    ZMNaploCurve(values: a.moments, ink: ZMLook.classic ? ZM.onSlate : ZMTopic.energy.ink).frame(maxWidth: .infinity).frame(height: 58)
                }
            }
            .accessibilityAddTraits(open ? .isSelected : [])
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        } else if isToday {
            empty
        }
    }

    /// No answer yet today: a quiet strip — four hollow rings on a dashed thread and two words.
    private var empty: some View {
        ZMTile(.milk, padding: 14) {
            HStack(spacing: 14) {
                ZMNaploCurve(values: [nil, nil, nil, nil], ink: ZMTopic.energy.ink).frame(width: 96, height: 30)
                Text("Még nincs átlag").font(.system(.subheadline, design: .serif).italic()).foregroundStyle(ZM.ink2)
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A napod átlaga: még nincs átlag")
    }

    private func label(_ a: NaploDayAverage) -> String {
        let moments = ["Reggel", "Délben", "Délután", "Este"]
        var parts = ["\(a.title): napi átlag \(a.day.map(naploOneDecimal) ?? "nincs")"]
        if let v = a.versusWeek { parts.append(v.text) }
        for (i, m) in moments.enumerated() {
            let v = a.moments.indices.contains(i) ? a.moments[i] : nil
            parts.append("\(m) \(v.map(String.init) ?? "nincs")")
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - the day's timeline: a bare row of small time cards

struct ZMNaploTimelineItem: Identifiable, Equatable {
    enum Kind: Equatable { case checkIn(slot: String), line(String), close }
    let id: String
    let at: Date
    let kind: Kind
    let glyph: ZMGlyph
    let title: String
    let pending: Bool
}

enum ZMNaploTimeline {
    /// The day's entries in time order: check-ins, journal lines, the evening close.
    static func items(_ ledger: DayLedger, pending: (LedgerCheckIn) -> Bool) -> [ZMNaploTimelineItem] {
        var out: [ZMNaploTimelineItem] = []
        for c in ledger.checkIns {
            let name = CheckinDone.slotName(c.slot)
            out.append(.init(id: "c-\(c.id)", at: c.capturedAt, kind: .checkIn(slot: c.slot), glyph: .naplo,
                             title: name + (c.values["energy"].map { " · \($0)" } ?? ""), pending: pending(c)))
        }
        for j in ledger.journal {
            let text = (j.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            out.append(.init(id: "j-\(j.id)", at: j.capturedAt, kind: .line(text), glyph: .pen, title: text, pending: j.pending))
        }
        if let close = ledger.close {
            out.append(.init(id: "close", at: close.capturedAt, kind: .close, glyph: .sleep, title: "Esti zárás", pending: close.pending))
        }
        return out.sorted { $0.at < $1.at }
    }
}

struct ZMNaploTimelineRow: View {
    let items: [ZMNaploTimelineItem]
    let calendar: Calendar
    @Binding var openSlot: String?
    @Binding var openLine: String?

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(items) { card($0) }
            }
            .padding(.horizontal, ZM.margin)
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -ZM.margin)
    }

    private func isOpen(_ item: ZMNaploTimelineItem) -> Bool {
        switch item.kind {
        case .checkIn(let slot): openSlot == slot
        case .line: openLine == item.id
        case .close: false
        }
    }

    @ViewBuilder private func card(_ item: ZMNaploTimelineItem) -> some View {
        let time = naploTime(item.at, calendar: calendar)
        let body = VStack(spacing: 7) {
            Text(time).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(ZM.ink2)
            ZMGlyphView(item.glyph, size: 16, weight: 1.6).foregroundStyle(ZMTopic.mood.ink)
            Text(item.title).font(.footnote.weight(.semibold)).foregroundStyle(ZM.ink)
                .multilineTextAlignment(.center).lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if item.pending { ZMGlyphView(.wave, size: 12).foregroundStyle(ZM.ink3) }
        }
        .padding(.horizontal, 10).padding(.vertical, 12)
        .frame(width: 112)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .frame(minHeight: 104, alignment: .top)
        .background { ZMSurface(.milk, radius: ZM.radiusSmall) }
        .overlay {
            if isOpen(item) {
                RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous).strokeBorder(ZMTopic.mood.ink, lineWidth: 1.4)
            }
        }
        let a11y = "\(time), \(item.title)" + (item.pending ? ", még nincs elküldve" : "")
        switch item.kind {
        case .checkIn(let slot):
            Button { openSlot = openSlot == slot ? nil : slot } label: { body }
                .buttonStyle(ZMPressStyle())
                .accessibilityElement(children: .ignore).accessibilityLabel(a11y)
                .accessibilityHint(openSlot == slot ? "Elrejti a válaszaidat" : "Megmutatja a válaszaidat")
                .accessibilityAddTraits(.isButton)
        case .line:
            Button { openLine = openLine == item.id ? nil : item.id } label: { body }
                .buttonStyle(ZMPressStyle())
                .accessibilityElement(children: .ignore).accessibilityLabel(a11y)
                .accessibilityHint(openLine == item.id ? "Elrejti a teljes sort" : "Megmutatja a teljes sort")
                .accessibilityAddTraits(.isButton)
        case .close:
            body.accessibilityElement(children: .ignore).accessibilityLabel(a11y)
        }
    }
}

/// One journal line in full, under the timeline row.
struct ZMNaploLineDetail: View {
    let time: String
    let text: String
    let pending: Bool
    let onClose: () -> Void

    var body: some View {
        ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    ZMGlyphView(.pen, size: 14).foregroundStyle(ZM.glacier)
                    Text(time).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(ZM.ink3)
                    if pending { ZMChip("még a telefonon", dot: ZM.watch) }
                    Spacer(minLength: 4)
                    Button(action: onClose) {
                        ZMGlyphView(.close, size: 13, weight: 1.8).foregroundStyle(ZM.ink3)
                            .frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Bezárom a sort")
                }
                .padding(.vertical, -10)
                Text(text).font(.system(.body, design: .serif)).foregroundStyle(ZM.ink).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
