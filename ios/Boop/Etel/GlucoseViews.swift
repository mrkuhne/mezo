import SwiftUI
import BoopCore
import BoopDesign

// The blood-sugar response on the logged meal's page (mezo-r36n9.227, decision #147): the card with the band's word and
// its curve, and the drawer that explains it. The rule and its texts are in `BoopCore/Etel/GlucoseResponse.swift`; the
// drawer's other texts are the web app's, word for word. A band only: never a number or a value axis. "Magas" is lilac,
// not an error.

private extension GlucoseLevel {
    var color: Color {
        switch self { case .low: EtelPalette.main; case .mid: EtelPalette.honey; case .high: Color(red: 0.73, green: 0.65, blue: 0.96) }
    }
}

/// The expected shape over three hours (the web's own 240 × 110 paths). The only axis is time.
struct GlucoseCurve: View {
    let level: GlucoseLevel

    static let axis = ["evés", "+1 ó", "+2 ó", "+3 ó"]
    static func spoken(_ level: GlucoseLevel) -> String { "A várható vércukor-válasz alakja három órán át: \(level.shape)" }

    private static let size = CGSize(width: 240, height: 110)
    private static let baseline: CGFloat = 78

    private var peak: CGPoint {
        switch level { case .low: .init(x: 128, y: 60); case .mid: .init(x: 116, y: 40); case .high: .init(x: 90, y: 12) }
    }

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { g in
                ZStack {
                    line(g.size, closed: true)
                        .fill(LinearGradient(colors: [level.color.opacity(0.55), level.color.opacity(0.06)], startPoint: .top, endPoint: .bottom))
                    Path { p in
                        p.move(to: point(0, Self.baseline, in: g.size))
                        p.addLine(to: point(Self.size.width, Self.baseline, in: g.size))
                    }
                    .stroke(.white.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    line(g.size, closed: false).stroke(level.color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    Circle().fill(.white).frame(width: 9, height: 9).position(point(peak.x, peak.y, in: g.size))
                }
            }
            HStack {
                ForEach(Array(Self.axis.enumerated()), id: \.offset) { k, label in
                    if k > 0 { Spacer() }
                    Text(label)
                }
            }
                .nkFont(10.5).foregroundStyle(.white.opacity(0.45)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(level))
    }

    private func point(_ x: CGFloat, _ y: CGFloat, in size: CGSize) -> CGPoint {
        CGPoint(x: x / Self.size.width * size.width, y: y / Self.size.height * size.height)
    }

    private func line(_ size: CGSize, closed: Bool) -> Path {
        func q(_ x: CGFloat, _ y: CGFloat) -> CGPoint { point(x, y, in: size) }
        return Path { p in
            p.move(to: q(8, Self.baseline))
            switch level {
            case .low:
                p.addCurve(to: q(128, 60), control1: q(56, 76), control2: q(92, 62))
                p.addCurve(to: q(232, 78), control1: q(166, 60), control2: q(200, 72))
            case .mid:
                p.addCurve(to: q(116, 40), control1: q(50, 76), control2: q(76, 42))
                p.addCurve(to: q(232, 78), control1: q(158, 40), control2: q(190, 68))
            case .high:
                p.addCurve(to: q(90, 12), control1: q(46, 76), control2: q(62, 14))
                p.addCurve(to: q(142, 82), control1: q(112, 11), control2: q(122, 52))
                p.addCurve(to: q(232, 84), control1: q(160, 106), control2: q(208, 90))
            }
            if closed {
                p.addLine(to: q(232, Self.baseline))
                p.addLine(to: q(8, Self.baseline))
                p.closeSubpath()
            }
        }
    }
}

/// „VÉRCUKOR-VÁLASZ": the band's word and its curve. The whole card is one button.
struct GlucoseCard: View {
    let response: GlucoseResponse
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            EtelSheetCard(label: "VÉRCUKOR-VÁLASZ") {
                HStack {
                    Text(response.level.word).nkFont(22, design: .serif).foregroundStyle(response.level.color)
                    Spacer()
                    Image(systemName: "chevron.right").nkFont(13, .semibold).foregroundStyle(.white.opacity(0.4))
                }
                GlucoseCurve(level: response.level).frame(height: 104)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Vércukor-válasz: \(response.level.word)")
        .accessibilityHint("Megnyitja a részletes magyarázatot")
        .accessibilityAction { open() }
    }
}

/// The result line under the computed swaps: the band the two reach together.
func glucoseResultLine(_ improve: GlucoseImprove, from level: GlucoseLevel) -> String {
    improve.result == level ? "A kettővel együtt laposabb lesz a domb, de még a \(level.word) sávban marad."
                            : "A kettővel együtt: \(improve.result.word) vércukor-válasz."
}

/// Every sentence the drawer shows, in order: the view only lays them out, so the web drawer's copy rules are testable.
struct GlucoseDrawerText {
    struct Next { let steps: [GlucoseTip], closing: String }

    let eyebrow = "VÉRCUKOR-VÁLASZ · VÁRHATÓ HATÁS"
    let title: String, headline: String
    let facts: [String]
    /// Only when the sugar is an estimate.
    let estimate: String?
    let feel: [GlucoseTip]
    let meaning = "Minél laposabb a domb, annál egyenletesebb az energiád; a magas, hegyes csúcs gyors visszaesést és korai éhséget hoz."
    let now: GlucoseTip
    /// The numbered steps and the line under them.
    let next: Next?
    let disclaimer = "Becslés az étkezés összetételéből, nem mérés és nem orvosi előrejelzés. Sávot mutatunk, számot nem: egy vegyes tányér pontos vércukor-csúcsát senki nem tudja kiszámolni."

    /// `coachTips`: nil = Boop has not written any (the computed swaps stand in); empty = nothing to smooth.
    init(_ r: GlucoseResponse, coachTips: [GlucoseTip]?) {
        title = r.level.word.prefix(1).uppercased() + r.level.word.dropFirst()
        headline = r.level.headline
        facts = r.facts.map { "\($0.label) \($0.value)" }
        estimate = r.sugarEstimated
            ? "A cukor mennyiségét nem tudjuk: a szénhidrát 30%-át vettük finomítottnak. Ez becslés, nem mért adat; a sáv ezért is sáv, nem szám."
            : nil
        feel = [GlucoseTip(title: "Energia", body: r.expect.energy), GlucoseTip(title: "Alapszint", body: r.expect.back),
                GlucoseTip(title: "Éhség", body: r.expect.hunger)]
        now = r.tip
        func numbered(_ tips: [GlucoseTip]) -> [GlucoseTip] {
            tips.enumerated().map { GlucoseTip(title: "\($0.offset + 1). \($0.element.title)", body: $0.element.body) }
        }
        next = glucoseNext(r, coachTips: coachTips).map {
            switch $0 {
            case .coach(let tips): Next(steps: numbered(tips), closing: "Javaslat a tányérod tételeiből.")
            case .computed(let improve): Next(steps: numbered(improve.steps), closing: glucoseResultLine(improve, from: r.level))
            }
        }
    }

    #if DEBUG
    /// Everything at once, for the copy rules.
    var all: [String] {
        let tips = feel + [now] + (next?.steps ?? [])
        return [eyebrow, title, headline] + facts + [estimate, meaning, next?.closing, disclaimer].compactMap { $0 }
            + tips.flatMap { [$0.title, $0.body] }
    }
    #endif
}

/// The explanation, in its own drawer over the blurred page.
struct GlucoseDetail: View {
    let response: GlucoseResponse
    /// nil = Boop has not written any (the computed swaps stand in); empty = nothing to smooth.
    let coachTips: [GlucoseTip]?
    let close: () -> Void

    private var level: GlucoseLevel { response.level }

    var body: some View {
        let text = GlucoseDrawerText(response, coachTips: coachTips)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    NKMono(text.eyebrow, wraps: true)
                    Text(text.title).nkFont(32, design: .serif).foregroundStyle(level.color)
                    Text(text.headline).nkFont(16, .medium).foregroundStyle(.white.opacity(0.9))
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                GlucoseCurve(level: level).frame(height: 160)
                NKFlowRow(spacing: 6, rowSpacing: 6) {
                    ForEach(text.facts, id: \.self) { EtelPill(text: $0) }
                }
                if let estimate = text.estimate { small(estimate) }
                section("MIT ÉRZEL MAJD") {
                    ForEach(Array(zip(["bolt-sun", "clock-ink", "plate-deep"], text.feel)), id: \.0) { row($0, $1.title, $1.body) }
                    small(text.meaning)
                }
                section("MOST") { row("leaf-sage", text.now.title, text.now.body) }
                if let next = text.next {
                    section("LEGKÖZELEBB ÍGY LESZ LAPOSABB") {
                        ForEach(Array(next.steps.enumerated()), id: \.offset) { row("spark-cream", $1.title, $1.body) }
                        small(next.closing)
                    }
                }
                small(text.disclaimer)
                Button(action: close) {
                    Text("Kész").nkFont(15, .semibold).foregroundStyle(NK.ground)
                        .frame(maxWidth: .infinity, minHeight: 48).background(Capsule().fill(.white.opacity(0.95)))
                }
                .buttonStyle(.plain)
            }
            .padding(22).padding(.top, 8).padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .background(LinearGradient(colors: [level.color.opacity(0.2), .clear], startPoint: .top, endPoint: .center).ignoresSafeArea())
        // One height only: a drag-down closes it, it never just steps down.
        .presentationDetents([.fraction(0.85)])
        .presentationBackground(NK.ground)
        .presentationCornerRadius(34)
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    private func section(_ label: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            NKMono(label, wraps: true).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func small(_ text: String) -> some View {
        Text(text).nkFont(12.5).lineSpacing(2).foregroundStyle(.white.opacity(0.5)).fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ glyph: String, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().fill(level.color.opacity(0.16)).frame(width: 30, height: 30)
                NKGlyph(glyph, level.color, size: 15)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).nkFont(14.5, .medium).foregroundStyle(.white.opacity(0.95))
                Text(body).nkFont(14).lineSpacing(2).foregroundStyle(.white.opacity(0.75))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
