import AVFoundation
import SwiftUI
import BoopCore
import BoopDesign

// The shared parts of the Porcelán recipe list and the ways a recipe comes in (row 14b, `mezo-r36n9.421.61`), composed
// from the kit and the meal capture's own parts. The logic is today's: `RecipeImportModel`, `CookedCaptureModel`,
// `WorkshopModel`, `EtelStore`.

/// The lines the old and the new screens share still say the assistant's old name; here he reads Atlas.
func pRecipeText(_ s: String) -> String { s.replacingOccurrences(of: "Boop", with: "Atlas") }

/// An ingredient as a name: a page writes „gomba", his list shows „Gomba".
func pRecipeName(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

/// Whether the camera can be opened now. A camera he refused is not missing: he gets told how to allow it.
enum PRecipeCamera: Equatable {
    case ready, refused, missing

    static var now: PRecipeCamera {
        #if DEBUG
        // `-pRecipeCamera refused|ready`: the simulator has no camera to refuse
        switch UserDefaults.standard.string(forKey: "pRecipeCamera") {
        case "refused": return .refused
        case "ready": return .ready
        default: break
        }
        #endif
        return state(available: PhotoCapture.cameraAvailable, status: AVCaptureDevice.authorizationStatus(for: .video))
    }

    static func state(available: Bool, status: AVAuthorizationStatus) -> PRecipeCamera {
        guard available else { return .missing }
        return status == .denied || status == .restricted ? .refused : .ready
    }
}

/// The camera is refused: what still works, and the way to allow it.
struct PRecipeCameraNote: View {
    @Environment(\.openURL) private var openURL
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PEONote(text: "A kamera nincs engedélyezve. Válassz egy képet, vagy engedélyezd a Beállításokban.", symbol: "camera")
            PCSecondaryButton("Beállítások megnyitása", symbol: "gearshape.fill") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        }
    }
}

/// A word about a row, in a soft capsule that may wrap (an ingredient's state never gets cut).
struct PRecipePill: View {
    let text: String
    var tone: EtelPill.Tone = .plain
    var body: some View {
        HStack(spacing: 4) {
            if tone == .hue { Image(systemName: "checkmark").font(.system(.caption2).weight(.bold)).accessibilityHidden(true) }
            Text(text).font(.system(.caption, design: .rounded).weight(.semibold)).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ground)
        }
    }
    private var ink: Color {
        switch tone {
        case .warn: PCHue.food.text
        case .hue: PCHue.recovery.text
        case .stop: PCHue.load.text
        case .plain, .outline, .muted: PC.ink2
        }
    }
    private var ground: Color {
        switch tone {
        case .warn: PCHue.food.soft
        case .hue: PCHue.recovery.soft
        case .stop: PCHue.load.soft
        case .plain, .outline, .muted: PC.well
        }
    }
}

/// A typeable amount between a minus and a plus. What he types counts at every keystroke, so a save with the keyboard
/// still up never loses it.
struct PRecipeAmount: View {
    let value: Double
    let unit: String
    let step: Double
    let label: String
    var range: ClosedRange<Double> = 0...100_000
    let onChange: (Double) -> Void
    @State private var text = ""
    /// What stood here when he tapped in: an emptied field means this, never the last digit he deleted.
    @State private var before = 0.0
    @FocusState private var typing: Bool

    /// The number in the field: a small amount keeps two decimals („0,25").
    static func show(_ v: Double) -> String {
        let hundredths = (v * 100).rounded()
        if hundredths.truncatingRemainder(dividingBy: 10) == 0 { return huNumber(hundredths / 100) }
        return String(format: "%.2f", v).replacingOccurrences(of: ".", with: ",")
    }

    /// What a half-typed text means now: its number; `before` when it is empty or no number; nil (no change) out of range.
    static func typed(_ text: String, before: Double, in range: ClosedRange<Double>) -> Double? {
        guard let v = parse(text) else { return before }
        return range.contains(v) ? v : nil
    }

    static func step(_ unit: String) -> Double { ["g", "ml"].contains(unit.lowercased()) ? 10 : 0.5 }

    static func parse(_ s: String) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "\u{a0}", with: "").replacingOccurrences(of: " ", with: "")
        guard let v = Double(t), v.isFinite, v >= 0 else { return nil }
        return v
    }

    var body: some View {
        HStack(spacing: 6) {
            PCRoundButton("minus", label: "\(label): kevesebb", size: 40) { set(value - step) }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                TextField("", text: $text).keyboardType(.decimalPad).focused($typing).multilineTextAlignment(.trailing)
                    .font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink).tint(PC.action)
                    .frame(minWidth: 34, maxWidth: 84).fixedSize(horizontal: true, vertical: false)
                    .accessibilityLabel(label).accessibilityValue("\(Self.show(value)) \(unit)")
                Text(unit).font(PCFont.body).foregroundStyle(PC.ink2).lineLimit(1).accessibilityHidden(true)
            }
            .padding(.horizontal, 12).frame(minWidth: 84, minHeight: 44)
            .background { PCPressed(radius: 16) }
            .contentShape(Rectangle()).pcTap { typing = true }
            PCRoundButton("plus", label: "\(label): több", size: 40) { set(value + step) }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .onAppear { text = Self.show(value) }
        .onChange(of: value) { _, v in if !typing { text = Self.show(v) } }
        .onChange(of: text) { _, t in
            // the shown text is rounded: only what he changed counts
            guard typing, t != Self.show(value), let v = Self.typed(t, before: before, in: range), v != value else { return }
            onChange(v)
        }
        .onChange(of: typing) { _, now in if now { before = value } else { text = Self.show(value) } }
    }

    private func set(_ v: Double) {
        typing = false
        onChange(min(range.upperBound, max(range.lowerBound, v)))
    }
}

/// Atlas reading a recipe: the picture he gave or Atlas's mark, and what is happening now. Still when motion is reduced.
struct PRecipeWorking: View {
    let title: String
    let image: UIImage?
    let steps: [String]
    var closable = false
    var onClose: () -> Void = {}
    @State private var step = 0
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    Text(title).font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    if closable { PCRoundButton("xmark", label: "Bezárom", size: 40, action: onClose) }
                }
                VStack(spacing: 22) {
                    if let image {
                        Color.clear.frame(height: 300).frame(maxWidth: .infinity)
                            .overlay { Image(uiImage: image).resizable().scaledToFill() }
                            .clipShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
                            .overlay(alignment: .bottom) { pill.padding(.bottom, 16) }
                    } else {
                        PCAtlasMark(size: 96).scaleEffect(pulse ? 1.06 : 0.96).padding(.top, 40)
                        pill
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(steps[min(step, steps.count - 1)])
            }
            .padding(.horizontal, PC.margin).padding(.top, 22).padding(.bottom, 28)
        }
        .background { PCGround(lean: .pale) }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
        }
        .task {
            while !Task.isCancelled, step < steps.count - 1 {
                try? await Task.sleep(for: .milliseconds(1400))
                if Task.isCancelled { return }
                if reduceMotion { step += 1 } else { withAnimation(.easeInOut(duration: 0.25)) { step += 1 } }
            }
        }
    }

    private var pill: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small).tint(PC.ink2)
            Text(steps[min(step, steps.count - 1)]).font(PCFont.bodyStrong).foregroundStyle(PC.ink).contentTransition(.opacity)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 18).padding(.vertical, 8).frame(minHeight: 44)
        .background { PCRaised(radius: 22, floating: true) }
    }
}

/// Nothing readable, or the reading failed: what happened, what helps, and the way back. What he gave is kept.
struct PRecipeStopped: View {
    let title: String
    let text: String
    var kept: [String] = []
    let action: String
    let onAction: () -> Void
    let onClose: () -> Void

    var body: some View {
        PCSheetPage(title, onClose: onClose) {
            Text(pRecipeText(text)).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            if !kept.isEmpty {
                NKFlowRow(spacing: 6, rowSpacing: 6) { ForEach(kept, id: \.self) { PRecipePill(text: $0, tone: .hue) } }
            }
        } foot: {
            PCStepFoot(action, action: onAction)
        }
    }
}

/// The question before a reviewed draft is thrown away (a swipe down never throws it away silently).
struct PRecipeLeaveGuard: ViewModifier {
    @Binding var asking: Bool
    let onLeave: () -> Void
    func body(content: Content) -> some View {
        content.confirmationDialog("Még nem mentetted el a receptet", isPresented: $asking, titleVisibility: .visible) {
            PCSystemButton("Kilépek mentés nélkül", role: .destructive, action: onLeave)
            PCSystemButton("Maradok", role: .cancel) {}
        }
    }
}

/// One photo he added, read from its data once, not on every key he types.
struct PRecipeThumb: View {
    let data: Data
    @State private var image: UIImage?

    var body: some View {
        Color.clear.frame(width: 96, height: 96)
            .overlay { if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .task(id: data) { image = UIImage(data: data) }
    }
}

extension View {
    /// Room above the foot: with the keyboard up the field he types in stands whole over it, not cut in half.
    func pRecipeTypingRoom() -> some View { contentMargins(.bottom, 20, for: .scrollContent) }
}
