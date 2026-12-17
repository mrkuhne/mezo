import SwiftUI
import BoopCore
import BoopDesign

/// One check-in question in Atlas · Zúzmara (mezo-r36n9.439, design record §2): the same inputs as
/// `CheckinQuestionScreen` (shared by the check-in and the evening close) plus the answers given so far and the scene.
/// A large winter window on top shows the weather of this run — the answers already given and the dial's live value —
/// springing over as the dial turns, so the weather assembles under the user's hand; below it the step dots, the item's
/// label, the question, the frost tick dial with the item's own figure in the middle, the two anchor words, *Kihagyom*
/// / *Tovább*. Pain asks Nem / Igen first, then the region chips and the intensity; craving shows its kind chips.
struct ZMCheckinQuestionScreen: View {
    let questions: [CheckInQuestion]
    let index: Int
    let value: Int
    /// Pain's Nem / Igen step is showing.
    let painGate: Bool
    let picked: [String]
    let canGoBack: Bool
    let canQuickExit: Bool
    let saving: Bool
    let isLast: Bool
    /// Top right when "Most csak ennyi" is not offered (the moment and the time).
    let trailingLabel: String
    var subtitle: String? = nil
    var notice: String? = nil
    var problem: String? = nil
    /// The scale answers already given in this run (`QuestionFlow.values`), item id → 1…10: the window's weather.
    var answered: [String: Int] = [:]
    /// Reggel · délben · délután: `.ma`; the evening close: `.naplo`.
    var scene: ZMScene = .ma
    let onClose: () -> Void
    let onBack: () -> Void
    let onSetValue: (Int) -> Void
    let onNext: () -> Void
    let onSkip: () -> Void
    let onPain: (Bool) -> Void
    let onToggle: (String) -> Void
    let onQuickExit: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var q: CheckInQuestion { questions[min(index, questions.count - 1)] }
    private var look: CheckinLook { CheckinPalette.look(q.key) }
    private var gateShown: Bool { q.kind == .pain && painGate }
    private var showsChips: Bool { q.kind == .craving || (q.kind == .pain && !gateShown) }

    /// The run's weather: what is answered, plus the item on screen at its live dial value.
    private var weather: ZMWeather {
        var a = answered
        if !gateShown { a[q.key] = value }
        return ZMDayWeather.weather(from: a)
    }

    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            let body = max(300, geo.size.height - top)
            let tight = typeSize >= .accessibility1
            let winBody = body * (tight ? 0.20 : body < 660 ? 0.33 : 0.38)
            let dial = max(150, min(geo.size.width * 0.66, body - winBody - (tight ? 180 : 200)))
            ZStack {
                ZMGround()
                VStack(spacing: 0) {
                    window(top: top, height: winBody + top)
                        .zIndex(1)
                    ScrollView {
                        VStack(spacing: 0) {
                            header.id("h\(index)").transition(.opacity)
                            if gateShown { Color.clear.frame(height: 24) } else { answerArea(dial: showsChips ? dial * 0.74 : dial) }
                        }
                        .padding(.top, 14).padding(.bottom, 8)
                        .frame(maxWidth: .infinity)
                        .animation(ZMMotion.resolve(ZMMotion.navigation, reduce: reduce), value: index)
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                    .safeAreaInset(edge: .bottom, spacing: 0) { footer }
                }
            }
            .ignoresSafeArea(edges: .top)
        }
        .overlay(alignment: .leading) {
            // a swipe to the right from the screen's left edge = back (as everywhere on iPhone)
            Color.clear.frame(width: 24).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 20).onEnded { g in
                    if g.translation.width > 60 && canGoBack { withAnimation(.easeInOut(duration: 0.45)) { onBack() } }
                })
                .accessibilityHidden(true)
        }
        #if DEBUG
        .task { await ZMCheckinReview.drive(questions: questions, onSetValue: onSetValue, onNext: onNext) }
        #endif
    }

    // MARK: - the window

    private func window(top: CGFloat, height: CGFloat) -> some View {
        ZMCheckinWindow(scene: scene, weather: weather, height: height) {
            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                HStack {
                    weatherWord
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16).padding(.bottom, 14)
            }
            .padding(.top, top)
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Group {
                if canGoBack {
                    ZMCoinButton(.back, label: "Vissza az előző kérdésre") { withAnimation(.easeInOut(duration: 0.45)) { onBack() } }
                } else {
                    ZMCoinButton(.close, label: "Bezárom", action: onClose)
                }
            }
            .frame(width: 44, alignment: .leading)
            Spacer(minLength: 4)
            ZMCheckinSteps(count: questions.count, index: index)
                .padding(.horizontal, 9).frame(height: 22)
                .background(Capsule().fill(Color(red: 0.07, green: 0.16, blue: 0.24).opacity(0.36)))
            Spacer(minLength: 4)
            Group {
                if canQuickExit {
                    Button(action: onQuickExit) {
                        ZMCheckinGlassCapsule {
                            Text("Most csak ennyi").font(.footnote.weight(.semibold)).lineLimit(1)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(ZMPressStyle())
                    .disabled(saving)
                } else {
                    ZMCheckinGlassCapsule {
                        Text(trailingLabel).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
            }
            .frame(minWidth: 44, alignment: .trailing)
            .fixedSize(horizontal: true, vertical: false)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, 16).padding(.top, 8)
    }

    /// The weather this run has made so far, in words (the window's own caption).
    private var weatherWord: some View {
        let w = weather
        return ZMCheckinGlassCapsule {
            HStack(spacing: 7) {
                ZMWeatherGlyph(ZMDayWeather.kind(w), size: 17, weight: 1.5)
                Text(chipWords(w)).font(.footnote.weight(.semibold)).lineLimit(1)
                    .minimumScaleFactor(0.8).contentTransition(.interpolate)
            }
        }
        .animation(ZMMotion.resolve(ZMMotion.weather, reduce: reduce), value: ZMDayWeather.sky(w))
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement()
        .accessibilityLabel("\(partOfDay.map { $0 + ", " } ?? "")eddigi időjárásod: \(ZMDayWeather.word(w))")
    }

    /// The part of the day this check-in belongs to, from its own label („Délután · 16:02", „PÓTLÁS · ESTE"), never
    /// from the clock: a late or catch-up run keeps its slot's name.
    private var partOfDay: String? {
        ["Reggel", "Délben", "Délután", "Este"].first { trailingLabel.localizedCaseInsensitiveContains($0) }
    }

    /// The weather's word, led by the part of the day once the bar no longer shows it.
    private func chipWords(_ w: ZMWeather) -> String {
        guard canQuickExit, let partOfDay else { return ZMDayWeather.word(w) }
        return "\(partOfDay) · \(ZMDayWeather.word(w))"
    }

    // MARK: - the question

    private var header: some View {
        VStack(spacing: 8) {
            ZMLabel(q.label, ink: .accent)
            if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(ZM.ink2) }
            Text(q.question).font(.system(.title2, weight: .medium)).foregroundStyle(ZM.ink).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let notice {
                Text(notice).font(.subheadline).foregroundStyle(ZM.ink).multilineTextAlignment(.center)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Capsule().fill(ZM.glacierSoft))
            }
        }
        .padding(.horizontal, 28)
    }

    private func answerArea(dial: CGFloat) -> some View {
        VStack(spacing: 0) {
            if showsChips, q.kind == .pain { chips }
            ZMCheckinTickDial(value: value, label: q.label, size: dial, low: q.low, high: q.high,
                              figure: look.figure, variant: picked.last) { onSetValue($0) }
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .padding(.top, showsChips ? 6 : 10)
            HStack(alignment: .top) {
                Text(q.low).multilineTextAlignment(.leading)
                Spacer(minLength: 12)
                Text(q.high).multilineTextAlignment(.trailing)
            }
            .font(.footnote.weight(.medium)).foregroundStyle(ZM.ink2)
            .frame(width: dial * 1.04)
            .padding(.top, dial * 0.02)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityHidden(true)
            // craving: the taste chips sit under the dial (the reference's order); pain keeps them above
            if showsChips, q.kind == .craving { chips.padding(.top, 10) }
        }
    }

    private var chips: some View {
        VStack(spacing: 0) {
                ChipFlow(spacing: 8) {
                    ForEach(q.options, id: \.id) { option in
                        Button {
                            withAnimation(.spring(response: 0.3)) { onToggle(option.id) }
                        } label: {
                            ZMChip(option.label, on: picked.contains(option.id))
                                .frame(minHeight: 44).contentShape(.rect)
                        }
                        .buttonStyle(ZMPressStyle(tick: false))
                        .accessibilityAddTraits(picked.contains(option.id) ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.horizontal, 20).padding(.top, 8)
                // chips share the page with the dial: past AX1 they would push everything off
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .sensoryFeedback(.selection, trigger: picked)
                if q.kind == .pain {
                    Text("Hol fáj? Aztán: mennyire?").font(.footnote).foregroundStyle(ZM.ink3).padding(.top, 4)
                }
        }
    }

    // MARK: - the buttons

    private var footer: some View {
        VStack(spacing: 8) {
            if let problem {
                Text(problem).font(.footnote).foregroundStyle(ZM.watch).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if gateShown {
                HStack(spacing: 12) {
                    ZMCheckinButton(title: "Nem", primary: false) { onPain(false) }
                    ZMCheckinButton(title: "Igen") { withAnimation(.easeInOut(duration: 0.35)) { onPain(true) } }
                }
                ZMCheckinButton(title: "Kihagyom", primary: false, width: 160) { onSkip() }
            } else {
                HStack(spacing: 10) {
                    ZMCheckinButton(title: "Kihagyom", primary: false, width: 140) { onSkip() }
                    ZMCheckinButton(title: isLast ? "Kész" : "Tovább") { onNext() }
                }
            }
        }
        .disabled(saving)
        // the buttons share one row: past AX1 the label would be cut
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 10)
        .background(LinearGradient(stops: [.init(color: ZM.ground2.opacity(0), location: 0),
                                           .init(color: ZM.ground2.opacity(0.94), location: 0.3)],
                                   startPoint: .top, endPoint: .bottom).allowsHitTesting(false))
    }
}

#if DEBUG
/// Simulator review only: `-zmCheckinAt 3 -zmCheckinAnswers 8,5,9 -zmCheckinValue 2` answers the first three items
/// (Tovább after setting each value, then the dial of the fourth item at 2) without taps, so the window's weather can be
/// looked at in any state. `-zmCheckinAt 99` answers every item (the evening close then lands on its page).
enum ZMCheckinReview {
    @MainActor static func drive(questions: [CheckInQuestion], onSetValue: (Int) -> Void, onNext: () -> Void) async {
        let d = UserDefaults.standard
        guard d.object(forKey: "zmCheckinAt") != nil, !ran else { return }
        ran = true
        let at = min(d.integer(forKey: "zmCheckinAt"), questions.count)
        let list = (d.string(forKey: "zmCheckinAnswers") ?? "").split(separator: ",").compactMap { Int($0) }
        try? await Task.sleep(for: .milliseconds(500))
        for k in 0..<at {
            if !list.isEmpty { onSetValue(list[k % list.count]) }
            try? await Task.sleep(for: .milliseconds(160))
            onNext()
            try? await Task.sleep(for: .milliseconds(420))
        }
        if d.object(forKey: "zmCheckinValue") != nil, at < questions.count { onSetValue(d.integer(forKey: "zmCheckinValue")) }
    }
    @MainActor private static var ran = false
}
#endif
