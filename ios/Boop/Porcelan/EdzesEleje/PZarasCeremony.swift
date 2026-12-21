import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the closing ceremony's first step (Átépítés 19 · Edzés eleje és vége, `mezo-r36n9.421.42`).
//
// An extension of `WorkoutCeremony`: the same frozen facts (`WorkoutCeremonyFacts`), the same one pass
// (`CeremonyPass`: the clock, the single haptic, a tap finishes it, Reduce Motion paints the end at once), the same way
// to step two and out. Only the face is new: the porcelain ground in the Edzés rose, the stars and the verdict on the
// one rose card, the records on a white card with the clay medal in gold, the day's numbers pressed in.
//
// The canon moves only seats and dials (`kanon.md` §8): the stars fill one by one like a dial, the parts arrive with
// the pass; the painted sky and the sparks are left out. Gold is a record's alone (`docs/IZLES.md`): the stars are rose.
//
// Two variants for the owner's look round (`elso-valtozat.md` §3, checks 2 and 4): **B** (the first cut) shows each fact
// once — the stars without the ring that says the same, the sentence counts the sets and the records, so the numbers
// card and the record card do not count them again; **A** is today's page in the new skin (`-pzarasA YES`).

extension WorkoutCeremony {
    func pStepOne(safeTop: CGFloat) -> some View {
        let front = PZarasFront(facts: facts, planned: session.progress.total, today: PZaras.showsToday)
        return ScrollView {
            VStack(spacing: PC.gap + 4) {
                pLead(front)
                if !facts.records.isEmpty {
                    PZarasRecordCard(records: facts.records, countInHead: front.recordCountInHead)
                        .modifier(CeremonyArrival(pass: pass, from: CeremonyClock.record, length: 0.35, rise: 20, grow: 0.07))
                }
                if !front.totals.isEmpty {
                    PZarasNumbers(totals: front.totals, pass: pass)
                        .modifier(CeremonyArrival(pass: pass, from: CeremonyClock.cards, length: 0.45, fade: 0.35, rise: 18))
                }
            }
            .padding(.horizontal, PC.margin)
            .padding(.top, 14)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(!pass.settled)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PKozbenButton(title: "Részletek", trailing: "chevron.right") { go(toDetails: true) }
                .frameProbe("cer.details")
                .padding(.horizontal, PC.margin).padding(.top, 14).padding(.bottom, 8)
                .background { PElejeFootFade() }
                .modifier(CeremonyArrival(pass: pass, from: CeremonyClock.workoutTotal - 0.3, length: 0.3, rise: 24))
        }
        .overlay {
            // Up from the first frame. A tap anywhere during the pass only finishes it.
            if !pass.settled {
                Color.clear.contentShape(Rectangle()).ignoresSafeArea()
                    .onTapGesture { pass.skip() }
                    .accessibilityHidden(true)
            }
        }
        .environment(\.pcSkin, .edzes)
        .task {
            // VoiceOver can only be pointed at the page once the cover is up: a second try if the first came too early.
            for wait in [0.4, 0.8] {
                try? await Task.sleep(for: .seconds(wait))
                guard !Task.isCancelled, focus == nil else { return }
                focus = facts.result.stars == nil ? .verdict : .stars
            }
        }
    }

    /// The one rose card: the eyebrow, the stars (and in A the ring), the verdict and the sentence.
    private func pLead(_ front: PZarasFront) -> some View {
        VStack(spacing: 14) {
            Text(facts.eyebrow)
                .font(PCFont.number(15, .semibold, relativeTo: .footnote)).foregroundStyle(PEleje.hue.text)
                .multilineTextAlignment(.center)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            if let stars = facts.result.stars {
                PZarasStars(stars: stars, pass: pass, size: 64, arc: true)
                    .accessibilityElement()
                    .accessibilityLabel(starsSpoken(stars))
                    .accessibilityFocused($focus, equals: .stars)
            }
            if front.ring { PZarasRing(ratio: facts.result.ratio ?? 0, pass: pass) }
            VStack(spacing: 8) {
                Text(facts.result.verdict)
                    .font(PCFont.display(36, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                    .multilineTextAlignment(.center)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($focus, equals: .verdict)
                if let subtitle = facts.subtitle {
                    Text(subtitle)
                        .font(PCFont.body).foregroundStyle(PC.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .modifier(CeremonyArrival(pass: pass, from: CeremonyClock.verdict, length: 0.45, rise: 14, grow: 0.06))
        }
        .padding(.horizontal, 18).padding(.top, 20).padding(.bottom, 24)
        .frame(maxWidth: .infinity)
        .background { PCRaised(radius: PC.tileRadius, tint: PEleje.hue) }
    }
}

// MARK: - What step one shows

/// The two looks of step one, worked out once (pure, tested in `PZarasFrontTests`).
struct PZarasFront: Equatable {
    /// The numbers card's cells.
    let totals: [WorkoutTotal]
    /// „2 új rekord" in the record card's head.
    let recordCountInHead: Bool
    /// The fill ring under the stars.
    let ring: Bool

    /// `planned`: the planned sets (`session.progress.total`); the sentence names the sets only when there are any.
    /// `today` = variant A, today's page as it is.
    init(facts: WorkoutCeremonyFacts, planned: Int, today: Bool) {
        self.init(totals: facts.totals, subtitle: facts.subtitle, records: facts.records.count, stars: facts.result.stars,
                  planned: planned, today: today)
    }

    init(totals: [WorkoutTotal], subtitle: String?, records: Int, stars: Double?, planned: Int, today: Bool) {
        if today {
            self.totals = totals; recordCountInHead = true; ring = true
            return
        }
        // The sentence says „14 szett a 16-ból" whenever sets were planned: the „szett" cell would say it again.
        let saysSets = subtitle != nil && planned > 0
        self.totals = saysSets ? totals.filter { $0.label != "szett" } : totals
        // The sentence says „és 2 új rekord" whenever there is one.
        recordCountInHead = !(subtitle != nil && records > 0)
        // The stars and the ring are one value; without stars there is nothing to fill.
        ring = false
    }
}

enum PZaras {
    /// `-pzarasA YES`: variant A for the owner's comparison stills (DEBUG only).
    static var showsToday: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "pzarasA")
        #else
        false
        #endif
    }

    /// `-pzarasNote YES`: step two opens the note sheet by itself, for the keyboard still (DEBUG only).
    static var opensNote: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "pzarasNote")
        #else
        false
        #endif
    }
}

// MARK: - Stars

/// Five drawn stars, filled in the Edzés rose as the pass lights them (`CeremonyClock.workoutLights`); a half star is
/// filled to its middle. Static (no pass) on step two's head.
struct PZarasStars: View {
    let stars: Double
    var pass: CeremonyPass?
    var size: CGFloat = 26
    /// Today's arc: the middle star highest and biggest.
    var arc = false

    private static let scale: [CGFloat] = [0.66, 0.82, 1, 0.82, 0.66]
    private static let drop: [CGFloat] = [0.42, 0.14, 0, 0.14, 0.42]

    var body: some View {
        if let pass {
            TimelineView(.animation(paused: pass.paused)) { tl in row(t: pass.time(at: tl.date)) }
        } else {
            row(t: nil)
        }
    }

    private func row(t: Double?) -> some View {
        HStack(alignment: .top, spacing: arc ? size * 0.12 : size * 0.18) {
            ForEach(0..<5, id: \.self) { i in
                let s = arc ? size * Self.scale[i] : size
                let lit: Double = {
                    guard let t else { return 1 }
                    guard let at = CeremonyClock.workoutLights(i, stars: stars) else { return 0 }
                    return CeremonyClock.ramp(t, from: at, length: 0.28)
                }()
                PZarasStar(fill: StarFill.of(stars, at: i), lit: lit, size: s)
                    .padding(.top, arc ? size * Self.drop[i] : 0)
            }
        }
        .accessibilityHidden(true)
    }
}

/// One star: a groove when unlit, the rose gradient (whole or half) once lit; it settles in from a little smaller.
struct PZarasStar: View {
    let fill: StarFill
    let lit: Double
    let size: CGFloat

    var body: some View {
        let shape = PZarasStarShape()
        ZStack {
            shape.fill(PC.shade(0.10))
                .overlay(shape.stroke(PC.shade(0.08), lineWidth: 1))
            if fill != .outline {
                shape.fill(LinearGradient(colors: [PEleje.hue.strong.opacity(0.78), PEleje.hue.strong],
                                          startPoint: .top, endPoint: .bottom))
                    .overlay(shape.stroke(.white.opacity(0.35), lineWidth: 1))
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: fill == .half ? size / 2 : size)
                    }
                    .opacity(lit)
                    .scaleEffect(0.7 + 0.3 * lit)
                    .shadow(color: PEleje.hue.strong.opacity(0.35 * lit), radius: 8, y: 3)
            }
        }
        .frame(width: size, height: size)
    }
}

/// A five-pointed star with softly rounded points.
struct PZarasStarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.04)
        let outer = min(rect.width, rect.height) / 2, inner = outer * 0.48
        var pts: [CGPoint] = []
        for k in 0..<10 {
            let r = k.isMultiple(of: 2) ? outer : inner
            let a = -Double.pi / 2 + Double(k) * .pi / 5
            pts.append(CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r))
        }
        var p = Path()
        // Rounded corners: each corner is cut with a short quad curve through the point.
        for k in 0..<10 {
            let prev = pts[(k + 9) % 10], cur = pts[k], next = pts[(k + 1) % 10]
            let t: CGFloat = k.isMultiple(of: 2) ? 0.16 : 0.1
            let a = CGPoint(x: cur.x + (prev.x - cur.x) * t, y: cur.y + (prev.y - cur.y) * t)
            let b = CGPoint(x: cur.x + (next.x - cur.x) * t, y: cur.y + (next.y - cur.y) * t)
            if k == 0 { p.move(to: a) } else { p.addLine(to: a) }
            p.addQuadCurve(to: b, control: cur)
        }
        p.closeSubpath()
        return p
    }
}

/// Variant A only: the day's fill as a ring under the stars, filling with the pass.
struct PZarasRing: View {
    let ratio: Double
    let pass: CeremonyPass
    var body: some View {
        TimelineView(.animation(paused: pass.paused)) { tl in
            let rise = CeremonyClock.ease(pass.time(at: tl.date) / CeremonyClock.starsEnd)
            ZStack {
                Circle().stroke(PC.shade(0.12), lineWidth: 14)
                Circle().trim(from: 0, to: max(0.001, ratio * rise))
                    .stroke(LinearGradient(colors: [PEleje.hue.strong.opacity(0.75), PEleje.hue.strong],
                                           startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 120, height: 120)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Records and numbers

/// What is his from now on: a white card, the clay medal and the values in gold (gold is a record's alone).
struct PZarasRecordCard: View {
    let records: [WorkoutRecord]
    var countInHead = true
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                PCGlyphSeat("medal.fill", hue: .food, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ez a tiéd mostantól").font(countInHead ? PCFont.label : PCFont.tile)
                        .foregroundStyle(countInHead ? PEleje.goldText : PC.ink)
                    if countInHead {
                        Text("\(records.count) új rekord").font(PCFont.display(22, .semibold, relativeTo: .title2))
                            .foregroundStyle(PC.ink)
                    }
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(records.enumerated()), id: \.offset) { i, record in
                    if i > 0 { PCRule(inset: 0) }
                    row(record)
                }
            }
            .padding(.horizontal, 14)
            .background { PCPressed(radius: PC.wellRadius) }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PCRaised(radius: PC.tileRadius) }
    }

    private func row(_ record: WorkoutRecord) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(record.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                if let label = record.label {
                    Text(label).font(PCFont.footnote).foregroundStyle(PEleje.goldText)
                }
                if type.isAccessibilitySize { value(record) }
                if let before = record.before {
                    Text("előtte \(before)").font(.caption.weight(.medium)).foregroundStyle(PC.ink3)
                }
            }
            Spacer(minLength: 0)
            if !type.isAccessibilitySize { value(record) }
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func value(_ record: WorkoutRecord) -> some View {
        Text(record.value).font(PCFont.number(18, .semibold, relativeTo: .callout)).foregroundStyle(PEleje.goldText)
    }
}

/// The day's numbers, pressed in (they only show), counting up with the pass; the final number is spoken.
struct PZarasNumbers: View {
    let totals: [WorkoutTotal]
    let pass: CeremonyPass
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 14)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(Array(totals.enumerated()), id: \.offset) { i, total in
                if i > 0, !type.isAccessibilitySize {
                    Rectangle().fill(PC.hairline).frame(width: 1, height: 40)
                }
                VStack(spacing: 3) {
                    TimelineView(.animation(paused: pass.paused)) { timeline in
                        let p = CeremonyClock.ramp(pass.time(at: timeline.date), from: CeremonyClock.cards, length: 0.6)
                        Text(ceremonyNumber(Int((Double(total.value) * p).rounded())))
                            .font(PCFont.number(30, .semibold, relativeTo: .title)).monospacedDigit()
                            .foregroundStyle(PEleje.hue.text)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    Text(total.label).font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(total.value) \(total.label)")
            }
        }
        .padding(.vertical, 18).padding(.horizontal, 8)
        .background { PCPressed(radius: PC.tileRadius) }
    }
}
