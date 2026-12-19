import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 2 · Beszélgetés · váz (`mezo-r36n9.421.15`)
//
// The chat's frame in Atlas · Porcelán: the head, the empty page, his own bubble, Atlas looking things up, the offline
// and „learning paused" lines. `BoopTabView` keeps every state and action; with the door open it draws these parts in
// place of the old ones. The chat has no main page, so it wears no area hue (`kanon.md` §9, #274): the shared ground,
// white raised things, the action colour only. Atlas's answers (row 3a) live in `PChatAnswer.swift` / `PChatCards.swift`.

/// Whether the chat shows its Porcelán frame: the new look is on and the frame's door is open.
enum PChatDoor {
    /// Opened with row 3a („Beszélgetés · válaszok", `mezo-r36n9.421.19`, owner „Mehet"): frame and answers together.
    static let opened = true
    /// DEBUG / stills: `-pcChat YES` (kept for older still scripts; the door is open anyway).
    private static let preview = UserDefaults.standard.bool(forKey: "pcChat")
    static var open: Bool { isOpen(look: PorcelanLook.on) }
    /// The new look must be on; then the door is open once row 3 lands, or for a still.
    static func isOpen(look: Bool, opened: Bool = opened, preview: Bool = preview) -> Bool { look && (opened || preview) }
}

/// The chat's head: back, the thread list, the conversation's name with the pearl, a new conversation.
struct PChatTopBar: View {
    let title: String
    let thinking: Bool
    var onBack: (() -> Void)?
    let onThreads: () -> Void
    let onNew: () -> Void
    let newDisabled: Bool

    var body: some View {
        HStack(spacing: 8) {
            if let onBack { PCRoundButton("chevron.left", label: "Vissza", action: onBack) }
            PCRoundButton("line.3.horizontal", label: "Beszélgetések", action: onThreads)
            Spacer(minLength: 4)
            HStack(spacing: 9) {
                PChatPearl(size: 28, thinking: thinking)
                // the thinking line hangs under the name, so the name never jumps when an answer starts
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink).lineLimit(1)
                    .overlay(alignment: .bottomLeading) {
                        if thinking {
                            Text("Atlas gondolkodik…").font(.system(.caption, design: .rounded).weight(.medium))
                                .foregroundStyle(PC.ink3).lineLimit(1).fixedSize()
                                .offset(y: 16)
                        }
                    }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(thinking ? "\(title), Atlas gondolkodik" : "\(title), \(ChatStore2Title.todayLong)")
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            PCRoundButton("square.and.pencil", label: "Új beszélgetés", action: onNew)
                .disabled(newDisabled).opacity(newDisabled ? 0.4 : 1)
            if onBack != nil { Color.clear.frame(width: 44, height: 44).accessibilityHidden(true) }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 14)
        // the conversation fades out under the head instead of running into its buttons
        .background {
            LinearGradient(stops: [.init(color: PC.ground, location: 0), .init(color: PC.ground, location: 0.7),
                                   .init(color: PC.ground.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
    }
}

/// Atlas's pearl; while Atlas thinks it breathes (still under Reduce Motion).
struct PChatPearl: View {
    let size: CGFloat
    var thinking = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breath = false

    var body: some View {
        PCAtlasMark(size: size)
            .scaleEffect(breath ? 1.1 : 1)
            .onChange(of: thinking, initial: true) { _, now in
                guard !reduceMotion else { breath = false; return }
                if now {
                    withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { breath = true }
                } else {
                    withAnimation(.easeOut(duration: 0.2)) { breath = false }
                }
            }
    }
}

/// The empty conversation: the talking scene, a greeting and the ready questions as raised rows (each asks at once).
struct PChatEmpty: View {
    let greeting: String
    let drafting: Bool
    let questions: [String]
    let busy: Bool
    let onAsk: (String) -> Void
    /// The chat's visible height: on a short phone (SE, mini) the figure shrinks, so the page, which
    /// scrolls to its bottom, still shows the figure's head under the head bar.
    @State private var room: CGFloat = 900

    static func figureHeight(room: CGFloat) -> CGFloat { room < 760 ? 100 : 200 }

    var body: some View {
        let figure = Self.figureHeight(room: room)
        VStack(spacing: 10) {
            PCCheckinFigure("beszelget", height: figure) { PCAtlasMark(size: figure < 200 ? 72 : 96).padding(.bottom, 8) }
                .padding(.top, figure < 200 ? 8 : 30)
            Text(greeting).font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            Text(drafting ? "Új beszélgetés. Miről beszéljünk?" : "Ismerem a napjaidat. Miről beszéljünk?")
                .font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
            if !questions.isEmpty {
                PCTray {
                    ForEach(Array(questions.enumerated()), id: \.element) { i, q in
                        if i > 0 { PCRule() }
                        Button { onAsk(q) } label: {
                            HStack(spacing: 12) {
                                Text(q).font(PCFont.bodyStrong).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                Image(systemName: "arrow.up").font(.footnote.weight(.bold)).foregroundStyle(PC.actionText)
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, 18).frame(minHeight: 52).contentShape(Rectangle())
                        }
                        .buttonStyle(PCPress(tick: false))
                        .disabled(busy)
                        .accessibilityHint("Megkérdezi Atlastól")
                    }
                }
                .padding(.top, 22)
            }
        }
        .frame(maxWidth: .infinity)
        .background(alignment: .top) {
            Color.clear.containerRelativeFrame(.vertical)
                .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { room = $0 }
                .accessibilityHidden(true)
        }
    }
}

/// His own question: read, never tapped, so it is pressed into the table, on the right.
struct PChatMine: View {
    let text: String

    var body: some View {
        HStack {
            Spacer(minLength: 50)
            Text(text).font(.body).foregroundStyle(PC.ink)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background { PCPressed(radius: 22) }
                .textSelection(.enabled)
        }
    }
}

/// A question that did not go: what happened, then „Újra" and „Elvetem" (only „Elvetem" when the AI fuse said no).
struct PChatFailed: View {
    let note: String?
    let onRetry: () -> Void
    let onDrop: () -> Void

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            Text(note ?? "Nem sikerült elküldeni").font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink2)
                .multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                if note == nil {
                    PCSecondaryButton("Újra", symbol: "arrow.clockwise", action: onRetry)
                        .accessibilityLabel("Nem sikerült elküldeni, újra")
                }
                PCSecondaryButton("Elvetem", action: onDrop)
                    .accessibilityLabel("Elvetem ezt a kérdést")
            }
        }
    }
}

/// Atlas looking things up before the first word: the pearl and what it reads.
struct PChatLookingUp: View {
    let names: [String]

    var body: some View {
        HStack(spacing: 10) {
            PChatPearl(size: 22, thinking: true)
            Text(names.isEmpty ? "Atlas gondolkodik…" : "Utánanéz: " + names.map { $0.lowercased() }.joined(separator: ", ") + "…")
                .font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

/// „Nincs net · a kérdésed elküldöm, amint lesz": one quiet line in a well.
struct PChatOfflineLine: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            PCSymbol("wifi.slash").font(.footnote.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
            Text(text).font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink2).lineLimit(2)
        }
        .padding(.horizontal, 14).frame(minHeight: 36)
        .background { PCPressed(radius: 18) }
        .accessibilityElement(children: .combine)
    }
}

/// „Szünetel a tanulás · eddig: …" with one tap to learn again (the same store as `TudasPauseStrip`).
struct PChatPauseStrip: View {
    @Environment(LearningPauseStore.self) private var pause: LearningPauseStore?

    var body: some View {
        if let pause, pause.isPaused {
            HStack(spacing: 10) {
                PCSymbol("pause.fill").font(.caption.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                Text("Szünetel a tanulás · \(pause.label)").font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink)
                    .lineLimit(2).minimumScaleFactor(0.85)
                Spacer(minLength: 4)
                // the one thing to do here is raised; the strip around it only tells
                PCSecondaryButton("Újra tanulhatsz") { Task { await pause.resume() } }
                    .disabled(pause.busy)
            }
            .padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 6)
            .background { PCPressed(radius: 22) }
            .accessibilityElement(children: .contain)
        }
    }
}
