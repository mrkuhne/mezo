import AVFoundation
import SwiftUI
import BoopCore
import BoopDesign

// Round 2 of the Ma page (owner, 2026-12-13: „nekem 1-1ben olyasmi kéne" — the reference picture one to one): the
// reference's own instruments, each a crystal block on the room's photo, each carrying real data of the day.
//   weather tile  → the day's form: the big number, the three scores as the "hours" under it
//   clock         → the time of day
//   month         → the shared day picker (the week strip is not on Ma)
//   icon column   → the four other pages, as the reference's sage app icons
//   chart + ring  → the last nights' sleep (Health) and last night's sleep score
//   checklist     → today's habits, ticked here
//   player        → Atlas's morning message, read aloud on the phone
// Nothing here computes a number of its own: every value comes from the stores the baseline Ma page already reads.

// MARK: - The day's form (the reference's weather tile)

struct ATTodayTile: View {
    let rings: [ScoreRing]
    let waiting: Bool
    let enabled: Bool
    let onScore: (ScoreKind) -> Void

    var body: some View {
        let main = rings.first { $0.kind == .regeneracio } ?? rings.first
        VStack(alignment: .leading, spacing: 0) {
            Button { if let main { onScore(main.kind) } } label: {
                HStack(alignment: .center, spacing: 8) {
                    ATSunCloud(size: 58, percent: waiting ? nil : main?.percent)
                    Spacer(minLength: 2)
                    Text(waiting ? "–" : (main?.dialText ?? "–"))
                        .font(.atNumber(48)).foregroundStyle(AT.ink).monospacedDigit()
                        .contentTransition(.numericText())
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(ATPressStyle(scale: 0.97))
            .disabled(!enabled || main == nil)
            .accessibilityLabel(main.map { waiting ? "\($0.kind.title), töltöm" : $0.accessibility } ?? "Mai forma")
            Spacer(minLength: 8)
            HStack(spacing: 0) {
                ForEach(rings) { ring in
                    Button { onScore(ring.kind) } label: {
                        VStack(spacing: 4) {
                            ATMiniArc(fraction: ring.percent.map { min(Double($0), 100) / 100 }, hue: Self.hue(ring.kind))
                                .frame(width: 24, height: 24)
                                .overlay { Image(systemName: Self.glyph(ring.kind)).font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(Self.hue(ring.kind)) }
                            Text(waiting ? " " : (ring.dialText ?? "–"))
                                .font(.system(size: 12, weight: .medium)).foregroundStyle(AT.ink).monospacedDigit()
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(ATPressStyle(scale: 0.94))
                    .disabled(!enabled)
                    .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
                    .vkZoomSource(ShellPage.score(ring.kind))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .atSlab(radius: 24)
    }

    /// The score told by a glyph instead of its name (the text stays for VoiceOver).
    static func glyph(_ kind: ScoreKind) -> String {
        switch kind {
        case .terheles: "flame.fill"
        case .regeneracio: "leaf.fill"
        case .alvas: "moon.fill"
        }
    }

    static func hue(_ kind: ScoreKind) -> Color {
        switch kind {
        case .terheles: ATHue.terheles.color
        case .regeneracio: ATHue.regeneracio.color
        case .alvas: ATHue.alvas.color
        }
    }
}

/// A small open ring for the "hours" row.
struct ATMiniArc: View {
    let fraction: Double?
    let hue: Color
    var body: some View {
        ZStack {
            Circle().stroke(AT.track, lineWidth: 3)
            Circle().trim(from: 0, to: fraction ?? 0)
                .stroke(hue, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
        }
        .accessibilityHidden(true)
    }
}

/// The reference's weather picture (generated 3D art, round 3): the value's band told as weather — sun when the form
/// is high, sun behind a cloud in the middle, a cloud when it is low, the moon while there is no value yet.
struct ATSunCloud: View {
    var size: CGFloat = 48
    var percent: Int? = nil
    var body: some View {
        Image(name).resizable().scaledToFit()
            .frame(width: size, height: size)
            .shadow(color: AT.shade.opacity(0.18), radius: 4, y: 3)
            .accessibilityHidden(true)
    }
    private var name: String {
        guard let percent else { return "at-icon-moon" }
        return percent >= 70 ? "at-icon-sun" : percent >= 45 ? "at-icon-suncloud" : "at-icon-cloud"
    }
}

// MARK: - The clock

struct ATClockTile: View {
    var body: some View {
        TimelineView(.everyMinute) { ctx in
            ATClockFace(date: ctx.date)
                .padding(14)
                .accessibilityElement()
                .accessibilityLabel("Óra, \(ctx.date.formatted(date: .omitted, time: .shortened))")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .atSlab(radius: 24)
    }
}

struct ATClockFace: View {
    let date: Date
    var body: some View {
        Canvas { c, sz in
            let r = min(sz.width, sz.height) / 2
            let o = CGPoint(x: sz.width / 2, y: sz.height / 2)
            func point(_ angle: Double, _ len: CGFloat) -> CGPoint {
                CGPoint(x: o.x + CGFloat(sin(angle)) * len, y: o.y - CGFloat(cos(angle)) * len)
            }
            for i in 0..<12 {
                let a = Double(i) / 12 * 2 * .pi
                var p = Path(); p.move(to: point(a, r * (i % 3 == 0 ? 0.72 : 0.80))); p.addLine(to: point(a, r * 0.94))
                c.stroke(p, with: .color(AT.ink2.opacity(0.75)), style: StrokeStyle(lineWidth: i % 3 == 0 ? 2 : 1.3, lineCap: .round))
            }
            let cal = Calendar.current
            let h = Double(cal.component(.hour, from: date) % 12), m = Double(cal.component(.minute, from: date))
            var hour = Path(); hour.move(to: o); hour.addLine(to: point((h + m / 60) / 12 * 2 * .pi, r * 0.48))
            c.stroke(hour, with: .color(AT.ink), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
            var minute = Path(); minute.move(to: o); minute.addLine(to: point(m / 60 * 2 * .pi, r * 0.70))
            c.stroke(minute, with: .color(AT.goldDeep), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            c.fill(Path(ellipseIn: CGRect(x: o.x - 3.5, y: o.y - 3.5, width: 7, height: 7)), with: .color(AT.gold))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - The month (the shared day picker on Ma)

struct ATMonthTile: View {
    @Environment(AtriumChrome.self) private var chrome
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var month = Date()

    private static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.locale = Locale(identifier: "hu_HU"); c.firstWeekday = 2; return c
    }()
    private static let letters = ["H", "K", "Sz", "Cs", "P", "Sz", "V"]

    var body: some View {
        let cal = Self.cal
        let start = cal.date(from: cal.dateComponents([.year, .month], from: month)) ?? month
        let count = cal.range(of: .day, in: .month, for: start)?.count ?? 30
        let lead = (cal.component(.weekday, from: start) - cal.firstWeekday + 7) % 7
        let today = cal.startOfDay(for: Date())
        let thisMonth = cal.date(from: cal.dateComponents([.year, .month], from: today)) ?? today
        let chosen = cal.startOfDay(for: chrome.day)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 0) {
                monthButton("chevron.left", label: "Előző hónap") { shift(-1) }
                Spacer(minLength: 0)
                Text(Self.title(start)).font(.subheadline.weight(.semibold)).foregroundStyle(AT.ink)
                    .contentTransition(.opacity)
                Spacer(minLength: 0)
                monthButton("chevron.right", label: "Következő hónap") { shift(1) }
                    .disabled(start >= thisMonth)
                    .opacity(start >= thisMonth ? 0.3 : 1)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 3) {
                ForEach(0..<7, id: \.self) { i in
                    Text(Self.letters[i]).font(.system(size: 10, weight: .semibold)).foregroundStyle(AT.ink3)
                        .frame(height: 16).accessibilityHidden(true)
                }
                ForEach(0..<lead, id: \.self) { _ in Color.clear.frame(height: 28) }
                ForEach(1...count, id: \.self) { d in
                    let date = cal.date(byAdding: .day, value: d - 1, to: start) ?? start
                    dayCell(d, date: date, today: today, chosen: chosen)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .atSlab(radius: 24)
        .onAppear { month = chrome.day }
        .onChange(of: chrome.day) { _, d in withAnimation(ATMotion.component) { month = d } }
        .sensoryFeedback(.selection, trigger: chrome.day)
    }

    private func dayCell(_ d: Int, date: Date, today: Date, chosen: Date) -> some View {
        let isChosen = date == chosen
        let isToday = date == today
        let future = date > today
        return Button {
            withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : ATMotion.nav) { chrome.pick(date) }
        } label: {
            Text("\(d)").font(.system(size: 13, weight: isChosen ? .semibold : .regular)).monospacedDigit()
                .foregroundStyle(isChosen ? AT.onSage : (future ? AT.ink3.opacity(0.5) : AT.ink))
                .frame(width: 28, height: 28)
                .background {
                    if isChosen {
                        Circle().fill(AT.sage).shadow(color: AT.shade.opacity(0.2), radius: 3, y: 1.5)
                    } else if isToday {
                        Circle().strokeBorder(AT.sage, lineWidth: 1.2)
                    }
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle(scale: 0.9, tick: false))
        .disabled(future)
        .accessibilityLabel(Self.spoken(date, today: isToday))
        .accessibilityAddTraits(isChosen ? [.isSelected] : [])
    }

    private func monthButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(AT.ink2)
                .frame(width: 32, height: 32).contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle())
        .accessibilityLabel(label)
    }

    private func shift(_ by: Int) {
        withAnimation(ATMotion.component) { month = Self.cal.date(byAdding: .month, value: by, to: month) ?? month }
    }

    private static func title(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "y. MMMM"; return f.string(from: d)
    }
    private static func spoken(_ d: Date, today: Bool) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMMM d., EEEE"
        return f.string(from: d) + (today ? ", ma" : "")
    }
}

// MARK: - Quick doors (the reference's app icons)

/// Round 3/b (owner: „egymás alatt az a négy nem mond sokat a naptár mellett” — the page icons repeated the bottom
/// bar): four doors that do something today — check-in, the week's learning, log food, habits — as the reference's
/// alternating sage / ivory icon tiles. Each word stays the button's VoiceOver label.
struct ATQuickTile: View {
    let onCheckin: () -> Void
    let onWeek: () -> Void
    let onFood: () -> Void
    let onHabits: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            door("face.smiling", sage: true, label: "Check-in", hint: "Megnyitja a mai check-int", action: onCheckin)
            door("chart.line.uptrend.xyaxis", sage: false, label: "Heti tanulás", hint: "Megnyitja a heti tanulást", action: onWeek)
            door("fork.knife", sage: true, label: "Étel rögzítése", hint: "Megnyitja az étel rögzítését", action: onFood)
            door("checklist", sage: false, label: "Szokások", hint: "Megnyitja a szokásokat", action: onHabits)
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .atSlab(radius: 24)
    }

    private func door(_ symbol: String, sage: Bool, label: String, hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ATIconTile(symbol: symbol, sage: sage, size: 50)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle(scale: 0.92))
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }
}

// MARK: - Sleep: the curve, the bars and the ring (the reference's chart tile)

struct ATSleepTile: View {
    let nights: [NightMinutes]
    let ring: ScoreRing?
    let waiting: Bool
    let onTap: () -> Void

    var body: some View {
        let recent = Array(nights.suffix(14))
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                ATGlyphLabel("moon.zzz.fill")
                ATAreaCurve(values: recent.map { Double($0.minutes) })
                    .frame(height: 44)
                HStack(alignment: .bottom, spacing: 10) {
                    ATBars(values: recent.suffix(7).map { Double($0.minutes) })
                        .frame(height: 40)
                    ZStack {
                        Circle().stroke(AT.track, lineWidth: 6)
                        Circle().trim(from: 0, to: ring?.percent.map { min(Double($0), 100) / 100 } ?? 0)
                            .stroke(AT.sage, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
                        Text(waiting ? " " : (ring?.percent.map { "\($0)%" } ?? "–"))
                            .font(.system(size: 14, weight: .medium)).foregroundStyle(AT.ink).monospacedDigit()
                    }
                    .frame(width: 62, height: 62)
                }
                if recent.isEmpty {
                    Text("Még nincs alvásadat").font(.caption2).foregroundStyle(AT.ink3)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle(scale: 0.97))
        .atSlab(radius: 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(recent, ring))
        .accessibilityHint("Megnyitja az alvás részleteit")
    }

    private static func spoken(_ n: [NightMinutes], _ ring: ScoreRing?) -> String {
        var s = ring.map { $0.accessibility } ?? "Alvás"
        if let last = n.last { s += ", múlt éjjel \(last.minutes / 60) óra \(last.minutes % 60) perc" }
        return s
    }
}

/// The reference's soft sage area curve.
struct ATAreaCurve: View {
    let values: [Double]
    var body: some View {
        Canvas { c, sz in
            guard values.count >= 2, let lo = values.min(), let hi = values.max() else {
                var p = Path(); p.move(to: CGPoint(x: 0, y: sz.height * 0.6)); p.addLine(to: CGPoint(x: sz.width, y: sz.height * 0.6))
                c.stroke(p, with: .color(AT.track), style: StrokeStyle(lineWidth: 1.5, dash: [3, 4]))
                return
            }
            let span = max(hi - lo, 1)
            let pts = values.enumerated().map { i, v in
                CGPoint(x: sz.width * CGFloat(i) / CGFloat(values.count - 1),
                        y: sz.height * (0.9 - 0.75 * CGFloat((v - lo) / span)))
            }
            var line = Path(); line.move(to: pts[0])
            for i in 1..<pts.count {
                let a = pts[i - 1], b = pts[i], mid = (a.x + b.x) / 2
                line.addCurve(to: b, control1: CGPoint(x: mid, y: a.y), control2: CGPoint(x: mid, y: b.y))
            }
            var area = line; area.addLine(to: CGPoint(x: sz.width, y: sz.height)); area.addLine(to: CGPoint(x: 0, y: sz.height)); area.closeSubpath()
            c.fill(area, with: .linearGradient(Gradient(colors: [AT.sage.opacity(0.55), AT.sage.opacity(0.08)]),
                                               startPoint: .zero, endPoint: CGPoint(x: 0, y: sz.height)))
            c.stroke(line, with: .color(AT.sage), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

/// The reference's rising sage bars.
struct ATBars: View {
    let values: [Double]
    var body: some View {
        GeometryReader { g in
            let hi = max(values.max() ?? 1, 1)
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(Array(values.enumerated()), id: \.offset) { _, v in
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(AT.sage.opacity(0.85))
                        .frame(height: max(4, g.size.height * CGFloat(v / hi)))
                }
                if values.isEmpty {
                    ForEach(0..<7, id: \.self) { _ in RoundedRectangle(cornerRadius: 2.5).fill(AT.track).frame(height: 6) }
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Today's habits (the reference's checklist)

struct ATHabitTile: View {
    let store: HabitStore?
    let onOpen: () -> Void

    private var habits: [SzHabit] { (store?.snapshot?.rows?.habits ?? []).sorted { $0.position < $1.position } }

    var body: some View {
        let list = habits
        VStack(alignment: .leading, spacing: 11) {
            Button(action: onOpen) {
                HStack(spacing: 4) {
                    ATGlyphLabel("checklist")
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(AT.ink3)
                }
                .frame(minHeight: 24)
                .contentShape(Rectangle())
            }
            .buttonStyle(ATPressStyle())
            .accessibilityLabel("Szokások megnyitása")
            if list.isEmpty {
                ForEach(0..<3, id: \.self) { i in
                    HStack(spacing: 10) {
                        Circle().strokeBorder(AT.sage.opacity(0.5), lineWidth: 1.4).frame(width: 22, height: 22)
                        Capsule().fill(AT.track).frame(width: [70, 54, 62][i], height: 6)
                    }
                    .accessibilityHidden(true)
                }
                Text("Még nincs mai szokás").font(.caption2).foregroundStyle(AT.ink3)
            } else {
                ForEach(list.prefix(3)) { h in row(h) }
                if list.count > 3 {
                    Text("+\(list.count - 3)").font(.caption2).foregroundStyle(AT.ink3)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .atSlab(radius: 24)
    }

    private func row(_ h: SzHabit) -> some View {
        let done = h.status == .done
        return Button {
            guard h.status == .pending, let store else { return }
            Task { await store.tick(h.key) }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(done ? AT.sage : .clear)
                    Circle().strokeBorder(done ? AT.sage : AT.sage.opacity(0.6), lineWidth: 1.4)
                    if done {
                        Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(AT.onSage)
                    }
                }
                .frame(width: 22, height: 22)
                Text(h.title).font(.footnote).foregroundStyle(done ? AT.ink2 : AT.ink).lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle(scale: 0.96))
        .sensoryFeedback(.success, trigger: done)
        .accessibilityLabel("\(h.title), \(done ? "kész" : h.status == .missed ? "kimaradt" : "még nincs kész")")
        .accessibilityHint(h.status == .pending ? "Koppints a kipipáláshoz" : "")
    }
}

// MARK: - Atlas's message as a player

/// Reads a text aloud on the phone (Hungarian system voice) and reports how far it is.
@MainActor @Observable
final class ATSpeaker: NSObject, AVSpeechSynthesizerDelegate {
    private(set) var speaking = false
    private(set) var progress: Double = 0
    @ObservationIgnored private let synth = AVSpeechSynthesizer()
    @ObservationIgnored private var length = 1

    override init() {
        super.init()
        synth.delegate = self
    }

    func toggle(_ text: String) {
        if synth.isSpeaking {
            if synth.isPaused { synth.continueSpeaking(); speaking = true } else { synth.pauseSpeaking(at: .word); speaking = false }
            return
        }
        start(text)
    }

    func start(_ text: String) {
        synth.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "hu-HU")
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.96
        length = max(1, (text as NSString).length)
        progress = 0
        speaking = true
        synth.speak(u)
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
        speaking = false
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange,
                                       utterance: AVSpeechUtterance) {
        let end = characterRange.location + characterRange.length
        Task { @MainActor in self.progress = min(1, Double(end) / Double(self.length)) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.speaking = false; self.progress = 1 }
    }
}

struct ATBriefPlayer: View {
    let head: String
    let text: String
    let time: String
    let alive: Bool
    let onChat: () -> Void
    let review: DayReview?
    let onReview: (DayReview) -> Void
    @State private var speaker = ATSpeaker()

    @State private var showText = false
    private var spoken: String { [head, text].filter { !$0.isEmpty }.joined(separator: ". ") }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image("at-thumb-lake").resizable().scaledToFill()
                    .frame(width: 66, height: 66)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.7), lineWidth: 1) }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        ATOrb(size: 20, alive: alive)
                        Text(time).font(.caption).foregroundStyle(AT.ink3)
                    }
                    .accessibilityElement(children: .combine)
                    Text(head.isEmpty ? "Atlas üzenete" : head).font(.atVoice(.title3)).foregroundStyle(AT.ink)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
            }
            VStack(spacing: 6) {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(AT.track).frame(height: 4)
                        Capsule().fill(AT.sage).frame(width: max(4, g.size.width * speaker.progress), height: 4)
                        Circle().fill(.white).frame(width: 12, height: 12)
                            .shadow(color: AT.shade.opacity(0.25), radius: 2, y: 1)
                            .offset(x: max(0, g.size.width * speaker.progress - 6))
                    }
                    .frame(maxHeight: .infinity)
                }
                .frame(height: 14)
                .accessibilityHidden(true)
                HStack {
                    Spacer()
                    control("backward.end.fill", size: 16, label: "Újra az elejéről") { speaker.start(spoken) }
                    Spacer()
                    Button { speaker.toggle(spoken) } label: {
                        Image(systemName: speaker.speaking ? "pause.fill" : "play.fill")
                            .font(.system(size: 20, weight: .semibold)).foregroundStyle(AT.ink)
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 52, height: 52)
                            .background { Color.clear.atSlab(Circle(), lift: 0.4) }
                            .contentShape(Circle())
                    }
                    .buttonStyle(ATPressStyle(scale: 0.92))
                    .accessibilityLabel(speaker.speaking ? "Szünet" : "Atlas üzenetének meghallgatása")
                    Spacer()
                    control("forward.end.fill", size: 16, label: review == nil ? "Beszéljük meg" : "Atlas a tegnapodról") {
                        if let review { onReview(review) } else { onChat() }
                    }
                    Spacer()
                }
            }
            if showText {
                Text(text.isEmpty ? "Még gyűjtöm a mai képet." : text)
                    .font(.subheadline).foregroundStyle(AT.ink2).lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
            // the actions as icons (round 3 text diet): read, talk it over, yesterday's review — names stay for VoiceOver
            HStack(spacing: 12) {
                ATIconButton(showText ? "text.alignleft" : "text.alignleft", label: showText ? "Szöveg elrejtése" : "Teljes szöveg",
                             on: showText) { withAnimation(.snappy) { showText.toggle() } }
                if let review {
                    ATIconButton("clock.arrow.circlepath", label: "Atlas a tegnapodról") { onReview(review) }
                        .accessibilityHint(review.preview)
                }
                Spacer(minLength: 0)
                ATIconButton("bubble.left.and.text.bubble.right.fill", label: "Beszéljük meg", on: true, action: onChat)
            }
        }
        .padding(16)
        .atSlab(radius: 26)
        .onDisappear { speaker.stop() }
    }

    private func control(_ symbol: String, size: CGFloat, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size, weight: .semibold)).foregroundStyle(AT.ink2)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle(scale: 0.9))
        .accessibilityLabel(label)
    }
}

/// A section named by a glyph instead of a word (round 3 text diet); the name is given to VoiceOver by the control.
struct ATGlyphLabel: View {
    let symbol: String
    init(_ symbol: String) { self.symbol = symbol }
    var body: some View {
        Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(AT.sageDeep)
            .frame(width: 28, height: 28)
            .background(AT.sageSoft.opacity(0.85), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A round glass icon button in place of a worded one (✓ for save, a bubble for "talk it over"): 44 pt target,
/// the word kept as its VoiceOver label. `on` paints it sage, as the primary action.
struct ATIconButton: View {
    let symbol: String
    let label: String
    var on = false
    var size: CGFloat = 44
    let action: () -> Void
    init(_ symbol: String, label: String, on: Bool = false, size: CGFloat = 44, action: @escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.on = on; self.size = size; self.action = action
    }
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(on ? .white : AT.ink2)
                .frame(width: size, height: size)
                .background {
                    if on {
                        Circle().fill(LinearGradient(colors: [AT.sage, AT.sageDeep], startPoint: .top, endPoint: .bottom))
                            .overlay(Circle().fill(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)],
                                                                  startPoint: .top, endPoint: .center)).padding(2))
                            .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1))
                            .shadow(color: AT.sageDeep.opacity(0.35), radius: 6, y: 3)
                    } else {
                        Color.clear.atSlab(Circle(), lift: 0.3)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(ATPressStyle(scale: 0.9))
        .accessibilityLabel(label)
    }
}
