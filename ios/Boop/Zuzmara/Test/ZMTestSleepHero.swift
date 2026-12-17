import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Alvás: the night window

/// Last night as the Test page's hero (the Codex round, mezo-r36n9.439): the Test scene at night — always night, in
/// either appearance, under the day's inner weather — with one large 24-hour ring in the middle (the arc from falling
/// asleep to waking, the length in the centre, bed and wake times under it), the Alvás score as a small mark in the
/// corner, the fourteen nights as a calm strip of bars over your usual band (last night coloured by the verdict), and
/// the round „+" to log a night. The window opens the Alvás room; the words are VoiceOver's.
struct ZMTestSleepTile: View {
    let sleep: TestState.Sleep
    let loading: Bool
    let onOpen: () -> Void
    let onLog: () -> Void

    var body: some View {
        if ZMLook.classic { ZMTestSleepWindow(sleep: sleep, loading: loading, onOpen: onOpen, onLog: onLog) }
        else { ZMTestSleepCard(sleep: sleep, loading: loading, onOpen: onOpen, onLog: onLog) }
    }
}

/// Last night as a lavender card under the figure (round 3): the same 24-hour dial, score, fourteen nights and „+" as
/// the window it replaces, without a landscape.
struct ZMTestSleepCard: View {
    let sleep: TestState.Sleep
    let loading: Bool
    let onOpen: () -> Void
    let onLog: () -> Void
    @Environment(\.dynamicTypeSize) private var type

    private var ink: Color { ZMTopic.sleep.ink }
    private var waiting: Bool { loading && sleep.lastNight == nil }
    private var hasNights: Bool { !sleep.nights.compactMap({ $0 }).isEmpty }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Button(action: onOpen) {
                ZMTile(.topic(.sleep), padding: 16) {
                    let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                                                          : AnyLayout(HStackLayout(alignment: .top, spacing: 18))
                    layout {
                        let clock = sleep.clock
                        ZMSleepClock(bed: clock?.bed, wake: clock?.wake, size: 148, ink: ink) {
                            ZMGlyphView(.sleep, size: 24, weight: 1.6).foregroundStyle(ink)
                        }
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                        facts
                    }
                }
                .contentShape(.rect(cornerRadius: ZM.radius))
            }
            .buttonStyle(ZMPressStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(sleep.spoken(waiting: waiting))
            .accessibilityHint("Megnyitja az éjszaka részleteit")
            .accessibilityAddTraits(.isButton)
            ZMRoundButton(.plus, label: "Alvás rögzítése", hint: "Megnyitja az alvás rögzítését", kind: .prominent, action: onLog)
                .padding(14)
        }
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: 4) {
            if waiting {
                ZMBone(120, height: 30).zmShimmer()
                ZMBone(84, height: 11).zmShimmer()
            } else if let night = sleep.lastNight {
                Text(night).font(.system(.largeTitle, weight: .light).monospacedDigit()).foregroundStyle(ZM.ink)
                    .lineLimit(1).minimumScaleFactor(0.5)
                if let t = sleep.times {
                    Text(t).font(.footnote.weight(.medium).monospacedDigit()).foregroundStyle(ZM.ink2).lineLimit(1).minimumScaleFactor(0.7)
                }
            } else {
                Text("Nincs éjszaka").font(.system(.title3, design: .serif).italic()).foregroundStyle(ZM.ink2)
            }
            if let sc = sleep.score {
                HStack(spacing: 6) {
                    ZStack {
                        Circle().stroke(ink.opacity(0.22), lineWidth: 2.4)
                        Circle().trim(from: 0, to: Double(min(max(sc, 0), 100)) / 100)
                            .stroke(ink, style: StrokeStyle(lineWidth: 2.4, lineCap: .round)).rotationEffect(.degrees(-90))
                    }
                    .frame(width: 17, height: 17)
                    Text("\(sc)").font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(ink)
                }
                .padding(.top, 6)
            }
            Spacer(minLength: 10)
            if hasNights {
                ZMTestNightStrip(nights: sleep.nights, band: sleep.band, last: lastTint, tone: ink)
                    .frame(height: 34).frame(maxWidth: 132).padding(.trailing, 50)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Last night's bar: the topic's full ink, the watch colour when it was shorter than your usual.
    private var lastTint: Color { sleep.status?.color == VK.worse ? ZM.watch : ink }
}

/// Round 2's night window (`-zmClassic YES`).
struct ZMTestSleepWindow: View {
    let sleep: TestState.Sleep
    let loading: Bool
    let onOpen: () -> Void
    let onLog: () -> Void

    @Environment(\.zmWeather) private var weather

    private var hasNights: Bool { !sleep.nights.compactMap({ $0 }).isEmpty }
    private var waiting: Bool { loading && sleep.lastNight == nil }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ZM.radius, style: .continuous)
        ZStack(alignment: .bottomTrailing) {
            Button(action: onOpen) { face.contentShape(.rect) }
                .buttonStyle(ZMPressStyle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(sleep.spoken(waiting: waiting))
                .accessibilityHint("Megnyitja az éjszaka részleteit")
                .accessibilityAddTraits(.isButton)
            ZMRoundButton(.plus, label: "Alvás rögzítése", hint: "Megnyitja az alvás rögzítését", kind: .onSlate, action: onLog)
                .padding(14)
        }
        .frame(height: 318)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                // the window is night whatever the app's appearance: the scene drawn in its dark (night) look
                ZMWindowArt(scene: .test, weather: weather).environment(\.colorScheme, .dark)
                LinearGradient(stops: [.init(color: .clear, location: 0.55), .init(color: Color(white: 0, opacity: 0.38), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .accessibilityHidden(true)
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(.white.opacity(0.16), lineWidth: 1) }
        .shadow(color: ZM.milkShade, radius: 8, y: 3)
        // white words and slate-ink kit parts on the dark picture, in both appearances
        .environment(\.zmOnSlate, true)
        .environment(\.colorScheme, .light)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// Bedtime and wake time (fractional hours) read from the „23:10 – 06:22" line; nil when there is no night to draw.
    private var clock: (bed: Double, wake: Double)? { sleep.clock }

    private var face: some View {
        ZStack {
            ZMSleepClock(bed: clock?.bed, wake: clock?.wake, size: 226) { center }
                .padding(.bottom, 30)
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    ZMGlyphView(.sleep, size: 17, weight: 1.8).foregroundStyle(.white.opacity(0.92))
                        .shadow(color: .black.opacity(0.3), radius: 3)
                    Spacer(minLength: 0)
                    if let sc = sleep.score { scoreMark(sc) }
                }
                Spacer(minLength: 0)
                HStack(alignment: .bottom) {
                    if hasNights {
                        ZMTestNightStrip(nights: sleep.nights, band: sleep.band, last: lastTint)
                            .frame(width: 150, height: 30)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.trailing, 60)
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The length and the bed–wake times; a shimmer while the first read runs; the empty night's own face.
    @ViewBuilder private var center: some View {
        if waiting {
            VStack(spacing: 9) {
                Capsule().fill(.white.opacity(0.22)).frame(width: 104, height: 30)
                Capsule().fill(.white.opacity(0.16)).frame(width: 78, height: 10)
            }
            .zmShimmer()
        } else if let night = sleep.lastNight {
            VStack(spacing: 5) {
                Text(night).font(.system(size: 31, weight: .light).monospacedDigit())   // fixed: the ring is a picture (VoiceOver reads the length)
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                if let t = sleep.times {
                    Text(t).font(.footnote.weight(.medium).monospacedDigit()).foregroundStyle(.white.opacity(0.82))
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .frame(width: 118)
            .shadow(color: .black.opacity(0.35), radius: 6)
        } else {
            // no night for this day: the empty dial, the moon, one quiet line
            VStack(spacing: 6) {
                ZMGlyphView(.sleep, size: 26, weight: 1.5).foregroundStyle(.white.opacity(0.85))
                Text("Nincs éjszaka").font(.system(.subheadline, design: .serif).italic())
                    .foregroundStyle(.white.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(width: 130)
        }
    }

    /// The Alvás score: a small ring with the number, on a frosted chip.
    private func scoreMark(_ sc: Int) -> some View {
        HStack(spacing: 6) {
            ZStack {
                Circle().stroke(.white.opacity(0.25), lineWidth: 2.2)
                Circle().trim(from: 0, to: Double(min(max(sc, 0), 100)) / 100)
                    .stroke(.white, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 16, height: 16)
            Text("\(sc)").font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(.white)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(.white.opacity(0.14)))
        .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1))
    }

    /// Last night's bar: green within or above your usual, the watch colour when shorter; white while learning.
    private var lastTint: Color {
        guard let st = sleep.status else { return .white }
        if st.color == VK.better { return Color(red: 0.49, green: 0.78, blue: 0.70) }
        if st.color == VK.worse { return Color(red: 0.90, green: 0.66, blue: 0.51) }
        return .white
    }
}

extension TestState.Sleep {
    /// Bedtime and wake time (fractional hours) read from the „23:10 – 06:22" line; nil when there is no night to draw.
    var clock: (bed: Double, wake: Double)? {
        guard lastNight != nil, let t = times else { return nil }
        let parts = t.split(whereSeparator: { "–—-".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }
        func hours(_ s: String) -> Double? {
            let hm = s.split(separator: ":").compactMap { Double($0) }
            return hm.count == 2 ? hm[0] + hm[1] / 60 : nil
        }
        guard parts.count == 2, let bed = hours(parts[0]), let wake = hours(parts[1]) else { return nil }
        return (bed, wake)
    }

    func spoken(waiting: Bool) -> String {
        var parts = ["Alvás, tegnap éjjel"]
        if waiting { parts.append("töltöm") }
        else { parts.append(lastNight.map(zmTestSpokenSleep) ?? "nincs éjszaka") }
        if let t = times { parts.append(t.replacingOccurrences(of: "–", with: "és")) }
        if let s = status { parts.append(s.text) }
        if let sc = score { parts.append("\(sc) pont") }
        return parts.joined(separator: ". ")
    }
}

/// „7 ó 12 p" spoken as „7 óra 12 perc".
func zmTestSpokenSleep(_ s: String) -> String {
    s.replacingOccurrences(of: " ó", with: " óra").replacingOccurrences(of: " p", with: " perc")
}

/// Fourteen nights as thin white bars on the night window (oldest → last night, last night in its verdict colour),
/// your usual length as a faint band behind them; a missing night is a short dashed stub, never a zero bar.
struct ZMTestNightStrip: View {
    let nights: [Double?]
    let band: ClosedRange<Double>?
    let last: Color
    var tone: Color = .white
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var grown = false

    var body: some View {
        let hi = max((nights.compactMap { $0 } + [band?.upperBound ?? 0]).max() ?? 480, 1) * 1.08
        GeometryReader { g in
            let n = max(nights.count, 1)
            let gap: CGFloat = 3
            let w = max((g.size.width - gap * CGFloat(n - 1)) / CGFloat(n), 2)
            ZStack(alignment: .bottomLeading) {
                if let band {
                    let top = g.size.height * (1 - band.upperBound / hi)
                    let h = g.size.height * (band.upperBound - band.lowerBound) / hi
                    RoundedRectangle(cornerRadius: 3).fill(tone.opacity(0.13))
                        .frame(width: g.size.width, height: max(h, 2))
                        .position(x: g.size.width / 2, y: top + max(h, 2) / 2)
                }
                ForEach(nights.indices, id: \.self) { i in
                    let x = CGFloat(i) * (w + gap)
                    if let v = nights[i] {
                        let h = max(4, g.size.height * v / hi) * (grown ? 1 : 0.1)
                        Capsule().fill(i == nights.count - 1 ? last : tone.opacity(0.42))
                            .frame(width: w, height: h)
                            .position(x: x + w / 2, y: g.size.height - h / 2)
                    } else {
                        Capsule().strokeBorder(tone.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                            .frame(width: w, height: 6)
                            .position(x: x + w / 2, y: g.size.height - 3)
                    }
                }
            }
        }
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { grown = true } }
    }
}
