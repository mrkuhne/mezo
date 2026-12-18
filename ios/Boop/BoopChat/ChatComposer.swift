import SwiftUI
import BoopCore
import BoopDesign

/// The answer modes as he reads them.
extension ChatMode {
    var title: String {
        switch self { case .adaptive: "Magától vált"; case .thinking: "Alapos"; case .fast: "Gyors" }
    }
    var line: String {
        switch self {
        case .adaptive: "A kérdéshez igazodik"
        case .thinking: "Tovább gondolkodik, többnek néz utána"
        case .fast: "Rövid, azonnali válasz"
        }
    }
    var symbol: String {
        switch self { case .adaptive: "wand.and.stars"; case .thinking: "brain"; case .fast: "bolt.fill" }
    }
}

/// The composer (spike round 3): the newest answer's suggested questions stacked right above it, then the glass field
/// with „+” (meal capture), the answer mode, the mic and send.
struct ChatComposer: View {
    @Binding var input: String
    @Binding var modeOpen: Bool
    let mode: ChatMode
    let followUps: [String]
    /// false while he scrolls back through older lines (mezo-r36n9.335): the suggestions fade out of his way.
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
                        Text(q).font(.footnote.weight(.medium)).foregroundStyle(VK.ink).multilineTextAlignment(.trailing)
                        Image(systemName: "arrow.up").font(.caption2.weight(.bold)).foregroundStyle(VK.ink2)
                    }
                    .padding(.horizontal, 14).frame(minHeight: 44)
                    .glassEffect(.regular, in: .capsule)
                }
                .buttonStyle(.plain)
                .disabled(busy)
                .opacity(followUpsShown ? 1 : 0)
                .offset(y: followUpsShown || reduceMotion ? 0 : 12)
                .allowsHitTesting(followUpsShown)
                .accessibilityHidden(!followUpsShown)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            field
        }
        .padding(.horizontal, 12)
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let file { ChatFileCard(file: file, onRemove: onRemoveFile).padding(.top, 12) }
            if !photos.isEmpty { ChatPhotoStrip(photos: photos, onRemove: onRemovePhoto) }
            TextField("", text: $input, prompt: Text(prompt).foregroundStyle(VK.fg.opacity(0.45)), axis: .vertical)
                .lineLimit(1...5)
                .font(.body).foregroundStyle(VK.ink)
                .focused(typing)
                .submitLabel(.send)
                .onSubmit(onSend)
            HStack(spacing: 10) {
                Button(action: onPlus) {
                    Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink)
                        .frame(width: 44, height: 44).background(Circle().fill(VK.track).padding(4))
                }
                .buttonStyle(.plain).accessibilityLabel("Küldés: fotó, galéria vagy étel")
                Button { withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { modeOpen.toggle() } } label: {
                    HStack(spacing: 6) {
                        PCSymbol(mode.symbol).font(.footnote.weight(.semibold))
                        Text(mode.title).font(.footnote.weight(.semibold)).lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(VK.ink3)
                    }
                    .foregroundStyle(VK.ink).padding(.horizontal, 12).frame(minHeight: 36).background(Capsule().fill(VK.track))
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("Válaszmód: \(mode.title)")
                Spacer()
                if (input.trimmingCharacters(in: .whitespaces).isEmpty && photos.isEmpty && file == nil) || recording {
                    Button(action: onMic) {
                        PCSymbol(recording ? "stop.fill" : "mic.fill").font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(recording ? VK.ground : VK.ink2)
                            .frame(width: 36, height: 36)
                            .background { if recording { Circle().fill(VK.fg) } }
                            .frame(width: 44, height: 44).contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .opacity(micAvailable || recording ? 1 : 0.35)
                    .disabled(transcribing || !micUsable)
                    .accessibilityLabel(recording ? "Felvétel leállítása" : "Mondd el")
                } else {
                    Button(action: onSend) {
                        Image(systemName: "arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(VK.ground)
                            .frame(width: 36, height: 36).background(Circle().fill(VK.fg))
                            .frame(width: 44, height: 44).contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(busy).opacity(busy ? 0.4 : 1)
                    .accessibilityLabel("Küldés")
                }
            }
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }

    private var prompt: String {
        let base = recording ? "Hallgatlak…" : transcribing ? "Leírom…" : file != nil ? "Kérdezz a fájlról…" : photos.isEmpty ? (PorcelanLook.on ? "Kérdezz Atlastól…" : "Kérdezd Boopot…") : "Kérdezz a képről…"
        // mezo-r36n9.458: on Free a question costs credit, said before the tap
        guard !recording, !transcribing, let price = credit?.overview?.doorPrice("QUICK_ANSWER") else { return base }
        return "\(base.dropLast()) · \(creditText(price)) kredit"
    }
}

/// The mode menu over the composer.
struct ChatModeMenu: View {
    let mode: ChatMode
    let onPick: (ChatMode) -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.black.opacity(0.001).ignoresSafeArea().onTapGesture(perform: onClose).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(ChatMode.allCases, id: \.self) { m in
                    Button { onPick(m) } label: {
                        HStack(spacing: 12) {
                            PCSymbol(m == mode ? "checkmark" : m.symbol).font(.subheadline.weight(.semibold))
                                .foregroundStyle(m == mode ? VK.terheles : VK.ink2).frame(width: 22)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.title).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                                Text(m.line).font(.caption).foregroundStyle(VK.ink2)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(m == mode ? .isSelected : [])
                }
            }
            .frame(width: 290)
            .glassEffect(.regular, in: .rect(cornerRadius: 24))
            .padding(.leading, 28).padding(.bottom, 84)
        }
    }
}
