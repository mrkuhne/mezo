import SwiftUI
import BoopCore
import BoopDesign

/// **The chat's input bar in Porcelán** (`mezo-r36n9.421.15`): `ChatComposer`'s parts and wiring, drawn as the bottom
/// bar's „Kérdezz Atlastól" row grown into a field — the newest answer's suggested questions as raised pills above it,
/// then one floating porcelain tray with the attached file and photos, the text, and under it „+", the answer mode,
/// the microphone or send (the one filled button).
struct PChatComposer: View {
    @Binding var input: String
    @Binding var modeOpen: Bool
    let mode: ChatMode
    let followUps: [String]
    var followUpsShown = true
    let busy: Bool
    let recording: Bool
    let transcribing: Bool
    let micAvailable: Bool
    let micUsable: Bool
    var typing: FocusState<Bool>.Binding
    let onSend: () -> Void
    let onAsk: (String) -> Void
    let onMic: () -> Void
    let onPlus: () -> Void
    var photos: [UIImage] = []
    var onRemovePhoto: (Int) -> Void = { _ in }
    var file: ChatFileShown? = nil
    var onRemoveFile: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CreditStore.self) private var credit: CreditStore?

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            ForEach(followUps, id: \.self) { q in
                Button { onAsk(q) } label: {
                    HStack(spacing: 8) {
                        Text(q).font(PCFont.bodyStrong).foregroundStyle(PC.ink).multilineTextAlignment(.trailing)
                        Image(systemName: "arrow.up").font(.caption.weight(.bold)).foregroundStyle(PC.actionText)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 44)
                    .background { PCRaised(radius: 22, floating: true) }
                    .contentShape(Capsule())
                }
                .buttonStyle(PCPress())
                .disabled(busy)
                .opacity(followUpsShown ? 1 : 0)
                .offset(y: followUpsShown || reduceMotion ? 0 : 12)
                .allowsHitTesting(followUpsShown)
                .accessibilityHidden(!followUpsShown)
                .accessibilityHint("Megkérdezi Atlastól")
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            field
        }
        .padding(.horizontal, 12)
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let file { PChatFileCard(file: file, onRemove: onRemoveFile).padding(.top, 4) }
            if !photos.isEmpty { PChatPhotoStrip(photos: photos, onRemove: onRemovePhoto) }
            HStack(spacing: 10) {
                PCAtlasMark(size: 22).padding(.top, 1)
                TextField("", text: $input, prompt: Text(prompt).foregroundStyle(PC.ink3), axis: .vertical)
                    .lineLimit(1...5)
                    .font(.body).foregroundStyle(PC.ink)
                    .focused(typing)
                    .submitLabel(.send)
                    .onSubmit(onSend)
            }
            .padding(.horizontal, 6)
            HStack(spacing: 8) {
                PCRoundButton("plus", label: "Küldés: fotó, galéria, fájl vagy étel", size: 40, action: onPlus)
                Button { withAnimation(reduceMotion ? nil : PCMotion.component) { modeOpen.toggle() } } label: {
                    HStack(spacing: 6) {
                        PCSymbol(mode.symbol).font(.footnote.weight(.semibold))
                        Text(mode.title).font(.system(.footnote, design: .rounded).weight(.semibold)).lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(PC.ink3)
                    }
                    .foregroundStyle(PC.ink).padding(.horizontal, 12).frame(minHeight: 36)
                    .background { PCRaised(radius: 18) }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("Válaszmód: \(mode.title)")
                Spacer()
                if (input.trimmingCharacters(in: .whitespaces).isEmpty && photos.isEmpty && file == nil) || recording {
                    Button(action: onMic) {
                        Image(systemName: recording ? "stop.fill" : "mic.fill").font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(recording ? PC.onAction : PC.ink2)
                            .frame(width: 40, height: 40)
                            .background {
                                if recording { Circle().fill(PC.action) } else { PCRaised(radius: 20) }
                            }
                            .frame(width: 44, height: 44).contentShape(Circle())
                    }
                    .buttonStyle(PCPress(recording ? .primary : .tap))
                    .opacity(micAvailable || recording ? 1 : 0.35)
                    .disabled(transcribing || !micUsable)
                    .accessibilityLabel(recording ? "Felvétel leállítása" : "Mondd el")
                } else {
                    PCRoundButton("arrow.up", label: "Küldés", filled: true, size: 40, weight: .bold, action: onSend)
                        .disabled(busy).opacity(busy ? 0.4 : 1)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)   // the controls keep their shape; the field grows
        }
        .padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 8)
        .background { PCRaised(radius: 28, floating: true) }
    }

    private var prompt: String {
        let base = recording ? "Hallgatlak…" : transcribing ? "Leírom…" : file != nil ? "Kérdezz a fájlról…"
            : photos.isEmpty ? "Kérdezz Atlastól…" : "Kérdezz a képről…"
        // mezo-r36n9.458: on Free a question costs credit, said before the tap
        guard !recording, !transcribing, let price = credit?.overview?.doorPrice("QUICK_ANSWER") else { return base }
        return "\(base.dropLast()) · \(creditText(price)) kredit"
    }
}

/// The answer mode as a small floating tray over the input bar: the chosen mode pressed in with a tick.
struct PChatModeMenu: View {
    let mode: ChatMode
    let onPick: (ChatMode) -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.black.opacity(0.001).ignoresSafeArea().pcTap(perform: onClose).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(ChatMode.allCases, id: \.self) { m in
                    let chosen = m == mode
                    Button { onPick(m) } label: {
                        HStack(spacing: 12) {
                            PCGlyphSeat(m.symbol, hue: chosen ? .action : .neutral, size: 36, disc: true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                                Text(m.line).font(PCFont.footnote).foregroundStyle(PC.ink3)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 4)
                            if chosen {
                                Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(PC.actionText)
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .environment(\.pcSeatLift, !chosen)
                        .background { if chosen { PCPressed(radius: 18) } }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PCPress())
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
            .padding(8)
            .frame(width: 300)
            .background { PCRaised(radius: 26, floating: true) }
            .padding(.leading, 24).padding(.bottom, 84)
        }
    }
}
