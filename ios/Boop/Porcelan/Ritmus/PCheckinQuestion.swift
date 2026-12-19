import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Porcelán — one check-in question, full screen (Átépítés 9 · Bejelentkezés, `mezo-r36n9.421.22`). The same
/// inputs and callbacks as the old `CheckinQuestionScreen` (which the evening close keeps), new face: the Ma page's
/// porcelain ground, a top row (close or back · the steps · „Most csak ennyi" or the moment), the item's name and the
/// question, the character acting the answer out, the answer (`PCheckinAnswer`), and *Kihagyom* / *Tovább*. Pain asks
/// Nem / Igen first; Igen opens the regions and the intensity; craving shows its kinds. A swipe from the left edge goes
/// back, as everywhere on iPhone.
struct PCheckinQuestion: View {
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
    let onClose: () -> Void
    let onBack: () -> Void
    let onSetValue: (Int) -> Void
    let onNext: () -> Void
    let onSkip: () -> Void
    let onPain: (Bool) -> Void
    let onToggle: (String) -> Void
    let onQuickExit: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var q: CheckInQuestion { questions[min(index, questions.count - 1)] }
    private var gateShown: Bool { q.kind == .pain && painGate }
    private var showsChips: Bool { q.kind == .craving || (q.kind == .pain && !gateShown) }
    private var step: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.35) }

    var body: some View {
        GeometryReader { geo in
            // a short screen at a large type size: the figure steps aside and the answer shrinks, so the question, the
            // answer and the buttons all stay on the page (it does not scroll)
            let tight = typeSize >= .xxLarge && geo.size.height < 760
            // the smallest iPhones (about 650 pt tall): the figure and the dial give way so Kihagyom / Tovább stay on screen;
            // under the pain regions (three rows of chips) the figure steps aside
            let short = geo.size.height < 700
            let figureShown = !tight && !typeSize.isAccessibilitySize && !(short && showsChips && q.options.count > 6)
            let dial = tight ? min(geo.size.width * 0.46, geo.size.height * 0.27)
                             : min(geo.size.width * 0.62, short ? geo.size.height * 0.30 : 280)
            VStack(spacing: 0) {
                topBar
                header
                    .dynamicTypeSize(...(tight ? DynamicTypeSize.accessibility1 : .accessibility5))
                    .id(index).transition(.opacity)
                if figureShown {
                    PCCheckinFigure(PCCheckinScene.scene(q.key, value: gateShown ? 1 : value), height: min(230, geo.size.height * (short ? 0.20 : 0.25))) {
                        CheckinFigure(kind: CheckinPalette.look(q.key).figure, value: gateShown ? 1 : value, hue: PC.recovery, variant: picked.last)
                            .frame(height: min(170, geo.size.height * (short ? 0.16 : 0.19)))
                    }
                    .padding(.top, 6)
                    .id("fig\(index)").transition(.opacity)
                }
                Spacer(minLength: 0)
                if gateShown {
                    gate
                    Spacer(minLength: 10)
                    PCSecondaryButton("Kihagyom") { onSkip() }.disabled(saving).padding(.bottom, 14)
                } else {
                    answerArea(dial: showsChips ? dial * 0.74 : dial)
                    Spacer(minLength: 10)
                    buttons
                }
                if let problem {
                    Text(problem).font(PCFont.footnote).foregroundStyle(PC.worseText).multilineTextAlignment(.center)
                        .padding(.horizontal, 24).padding(.bottom, 6)
                }
            }
            .animation(step, value: index)
            .animation(step, value: painGate)
        }
        .background { PCGround(lean: .cool) }
        .overlay(alignment: .leading) {
            // a swipe to the right from the screen's left edge = back
            Color.clear.frame(width: 24).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 20).onEnded { g in
                    if g.translation.width > 60 { withAnimation(step) { onBack() } }
                })
                .accessibilityHidden(true)
        }
    }

    // MARK: - The top row

    private var topBar: some View {
        HStack(spacing: 8) {
            Group {
                if canGoBack {
                    PCRoundButton("chevron.left", label: "Vissza az előző kérdésre", size: 40) { withAnimation(step) { onBack() } }
                } else {
                    PCRoundButton("chevron.down", label: "Bezárom", size: 40, action: onClose)
                }
            }
            // as wide as the right side keeps the steps centred; next to „Most csak ennyi" it gives the room back
            // (the smallest iPhone would cut the button)
            .frame(width: canQuickExit ? 40 : 96, alignment: .leading)
            Spacer(minLength: 4)
            PCheckinSteps(count: questions.count, index: index)
            Spacer(minLength: 4)
            Group {
                if canQuickExit {
                    Button(action: onQuickExit) {
                        Text("Most csak ennyi").font(.system(.footnote, design: .rounded).weight(.semibold))
                            .foregroundStyle(PC.actionText).lineLimit(1)
                            .padding(.horizontal, 12).frame(minHeight: 36)
                            .background { PCRaised(radius: 18) }
                            .contentShape(Capsule())
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(PCPress())
                    .disabled(saving)
                } else {
                    Text(trailingLabel).font(.system(.footnote, design: .rounded).weight(.medium)).foregroundStyle(PC.ink2)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
            }
            .frame(minWidth: 96, alignment: .trailing)
            .fixedSize(horizontal: true, vertical: false)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, PC.margin - 4).padding(.top, 8)
    }

    // MARK: - The question

    private var header: some View {
        VStack(spacing: 8) {
            Text(q.label.uppercased()).font(PCFont.label).tracking(1.6).foregroundStyle(PCHue.recovery.text)
            if let subtitle { Text(subtitle).font(PCFont.body).foregroundStyle(PC.ink2) }
            Text(q.question).font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let notice {
                Text(notice).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background { PCPressed(radius: 18) }
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 28).padding(.top, 14)
    }

    // MARK: - Pain: does anything hurt?

    private var gate: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                gateTile("Nem") { onPain(false) }
                gateTile("Igen") { withAnimation(step) { onPain(true) } }
            }
            .padding(.horizontal, PC.margin)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .disabled(saving)
    }

    private func gateTile(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                .frame(maxWidth: .infinity).frame(minHeight: 96)
                .background { PCRaised() }
                .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        .buttonStyle(PCPress())
    }

    // MARK: - The answer

    private func answerArea(dial: CGFloat) -> some View {
        VStack(spacing: 0) {
            if showsChips {
                ChipFlow(spacing: 8) {
                    ForEach(q.options, id: \.id) { option in
                        PCChip(option.label, selected: picked.contains(option.id)) {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.3)) { onToggle(option.id) }
                        }
                    }
                }
                .padding(.horizontal, PC.margin).padding(.bottom, 6)
                .sensoryFeedback(.selection, trigger: picked)
                // chips share a fixed page with the answer and the buttons: past AX1 they would push the buttons off
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                if q.kind == .pain {
                    Text("Hol fáj? Aztán: mennyire?").font(PCFont.footnote).foregroundStyle(PC.ink2).padding(.bottom, 8)
                }
            }
            PCheckinAnswer(value: value, label: q.label, low: q.low, high: q.high, size: dial) { onSetValue($0) }
        }
    }

    private var buttons: some View {
            HStack(spacing: 10) {
                PCSecondaryButton("Kihagyom") { onSkip() }
                PCPrimaryButton(isLast ? "Kész" : "Tovább") { onNext() }
            }
            .disabled(saving)
            // the two buttons share one row on a full-screen page: past AX1 the label would be cut
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, PC.margin).padding(.bottom, 12)
    }
}
