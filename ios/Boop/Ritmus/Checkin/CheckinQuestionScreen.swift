import SwiftUI
import BoopCore
import BoopDesign

/// One check-in question, full screen (mezo-r36n9.340 spec §5.7, the approved spike) — shared by the check-in and the
/// evening close: a moving gradient ground in the item's hues, the label and the question, the item's drawn figure, a
/// big dial (drag or tap), *Tovább* / *Kihagyom*, the back arrow (or a swipe from the left edge), "Most csak ennyi".
/// Pain asks Nem / Igen first; Igen opens the region chips and the intensity dial; craving shows its kind chips.
struct CheckinQuestionScreen: View {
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

    var body: some View { question }

    private var q: CheckInQuestion { questions[min(index, questions.count - 1)] }
    private var look: CheckinLook { CheckinPalette.look(q.key) }
    private var gateShown: Bool { q.kind == .pain && painGate }
    private var showsChips: Bool { q.kind == .craving || (q.kind == .pain && !gateShown) }

    private var question: some View {
        GeometryReader { geo in
            // a short screen at the largest type (iPhone SE; with the character from the xx-large size, else AX sizes): the figure steps aside and the dial shrinks, so
            // the question, the dial and the buttons all stay on the page (it does not scroll)
            let tight = typeSize >= (PorcelanLook.on ? .xxLarge : .accessibility1) && geo.size.height < 760
            let dial = tight ? min(geo.size.width * 0.5, geo.size.height * 0.3) : min(geo.size.width * 0.62, 290)
            ZStack {
                CheckinMeshGround(look: look)
                    .animation(.easeInOut(duration: 0.6), value: index)
                VStack(spacing: 0) {
                    topBar
                    header
                        .dynamicTypeSize(...(tight ? DynamicTypeSize.accessibility1 : .accessibility5))
                        .id(index).transition(.opacity)
                    if !tight {
                        PCCheckinFigure(PCCheckinScene.scene(q.key, value: gateShown ? 1 : value), height: min(210, geo.size.height * 0.24)) {
                            CheckinFigure(kind: look.figure, value: gateShown ? 1 : value, hue: look.strong, variant: picked.last)
                        }
                            .padding(.top, 8)
                            .id("fig\(index)").transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                    Spacer(minLength: 0)
                    if gateShown { gate } else { answerArea(dial: showsChips ? dial * 0.72 : dial) }
                    if let problem = problem {
                        Text(problem).font(.footnote).foregroundStyle(.white).multilineTextAlignment(.center)
                            .padding(.horizontal, 24).padding(.bottom, 6)
                    }
                }
                .animation(.easeInOut(duration: 0.45), value: index)
                .animation(.easeInOut(duration: 0.35), value: painGate)
            }
        }
        .environment(\.colorScheme, .dark)
        .overlay(alignment: .leading) {
            // a swipe to the right from the screen's left edge = back (as everywhere on iPhone)
            Color.clear.frame(width: 24).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 20).onEnded { g in
                    if g.translation.width > 60 { withAnimation(.easeInOut(duration: 0.45)) { onBack() } }
                })
                .accessibilityHidden(true)
        }
    }

    private var topBar: some View {
        HStack {
            Group {
                if canGoBack {
                    VKCloseButton(symbol: "chevron.left", label: "Vissza az előző kérdésre") {
                        withAnimation(.easeInOut(duration: 0.45)) { onBack() }
                    }
                } else {
                    VKCloseButton(symbol: "chevron.down", label: "Bezárom", action: onClose)
                }
            }
            .frame(width: 60, alignment: .leading)
            Spacer(minLength: 4)
            HStack(spacing: 5) {
                ForEach(questions.indices, id: \.self) { k in
                    Capsule().fill(k <= index ? Color.white : Color.white.opacity(0.35))
                        .frame(width: k == index ? 16 : 5, height: 5)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: index)
            .accessibilityElement()
            .accessibilityLabel("\(index + 1). kérdés a \(questions.count)-ból")
            Spacer(minLength: 4)
            Group {
                if canQuickExit {
                    Button(action: onQuickExit) {
                        Text("Most csak ennyi").font(.footnote.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                            .padding(.horizontal, 12).frame(minHeight: 36).glassEffect(.regular.interactive(), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .disabled(saving)
                } else {
                    Text(trailingLabel).font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
            }
            .frame(minWidth: 60, alignment: .trailing)
            .fixedSize(horizontal: true, vertical: false)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, 16).padding(.top, 8)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text(q.label.uppercased()).font(.subheadline.weight(.semibold)).tracking(1.2).foregroundStyle(.white.opacity(0.8))
            if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.white.opacity(0.8)) }
            Text(q.question).font(.title.weight(.bold)).foregroundStyle(.white).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let notice {
                Text(notice).font(.subheadline).foregroundStyle(.white).multilineTextAlignment(.center)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Capsule().fill(.white.opacity(0.14)))
            }
        }
        .padding(.horizontal, 28).padding(.top, 16)
    }

    /// Pain first asks whether anything hurts.
    private var gate: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                VKButton("Nem", primary: false) { onPain(false) }
                VKButton("Igen") { withAnimation(.easeInOut(duration: 0.35)) { onPain(true) } }
            }
            .padding(.horizontal, 28)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            Spacer(minLength: 8)
            VKButton("Kihagyom", primary: false) { onSkip() }.frame(width: 160).padding(.bottom, 12)
        }
        .disabled(saving)
    }

    private func answerArea(dial: CGFloat) -> some View {
        VStack(spacing: 0) {
            if showsChips {
                ChipFlow(spacing: 8) {
                    ForEach(q.options, id: \.id) { option in
                        VKChip(option.label, on: picked.contains(option.id)) {
                            withAnimation(.spring(response: 0.3)) { onToggle(option.id) }
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 6)
                // chips share a fixed page with the dial and the buttons: past AX1 they would push the buttons off
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .sensoryFeedback(.selection, trigger: picked)
                if q.kind == .pain {
                    Text("Hol fáj? Aztán: mennyire?").font(.footnote).foregroundStyle(.white.opacity(0.75))
                }
            }
            CheckinDial(value: value, label: q.label, hue: look.hue, size: dial, low: q.low, high: q.high) { onSetValue($0) }
            HStack { Text(q.low); Spacer(); Text(q.high) }
                .font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.8))
                .padding(.horizontal, 40).padding(.top, -6)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityHidden(true)
            Spacer(minLength: 8)
            HStack(spacing: 10) {
                VKButton("Kihagyom", primary: false) { onSkip() }.frame(width: 140)
                VKButton(isLast ? "Kész" : "Tovább") { onNext() }
            }
            .disabled(saving)
            // the two buttons share one row on a full-screen page: past AX1 the label would be cut
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, 20).padding(.bottom, 12)
        }
    }
}
