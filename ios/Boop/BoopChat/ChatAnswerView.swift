import SwiftUI
import BoopCore
import BoopDesign

/// One answer of Boop (mezo-r36n9.18, spike round 3): the text full width, then one row — three drawn icon pills with
/// counts (what Boop looked up, what it remembered, what it knows about him), each opening a nearly full-screen card
/// over the blurred chat (mezo-r36n9.318), and on the right the three drawn reaction faces. Under it, what the
/// question taught Boop.
struct ChatAnswerView: View {
    let message: ChatMessage
    let newest: Bool
    let stepsOpen: Bool
    let learned: TurnMemory?
    /// Boop's action cards (mezo-r36n9.407), nil when the answer has none.
    var cards: ChatActionCards?
    let onReact: (ChatReaction) -> Void
    let onHide: (ChatMemory, Bool) -> Void
    let onDecide: (TurnMemory.Item, Bool) -> Void
    let onUndo: (TurnMemory.Item) -> Void
    let onRetry: () -> Void
    /// mezo-r36n9.458 „Mélyebben”: re-answer this quick answer on the smart model for one credit (nil = not offered).
    var onDeepen: (() -> Void)? = nil
    var deepening = false
    /// The quiet 80 % line under the newest answer, once per cycle (nil = none).
    var deepNote: String? = nil
    @State private var detail: ChatDetail?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ChatRichText(text: message.text)
                .textSelection(.enabled)
            if message.state == .failed {
                Button(action: onRetry) {
                    Text("A válasz megszakadt · Újra").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                }
                .buttonStyle(.plain)
            } else if message.state == .shown {
                if message.degraded {
                    Text("Most rövidebben válaszoltam, mert ma már sokat kérdeztél.").font(.caption).foregroundStyle(VK.ink3)
                }
                cards
                row
                if let price = message.deeperPriceTenths, let onDeepen { deepenButton(price, onDeepen) }
                if let deepNote { Text(deepNote).font(.footnote).foregroundStyle(VK.ink3) }
                if stepsOpen && !message.sources.isEmpty {
                    Text("Utánanéztem: " + message.sources.map(\.title).joined(separator: ", "))
                        .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                }
                if let learned, !learned.isEmpty { TurnMemoryChips(memory: learned, onDecide: onDecide, onUndo: onUndo) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        #if DEBUG
        .task {
            guard newest else { return }
            switch UserDefaults.standard.string(forKey: "previewDetail") {
            case "chatSources": detail = .sources
            case "chatFacts": detail = .facts
            case "chatMemories": detail = .memories
            case "chatCouncil": detail = .council
            default: break
            }
        }
        #endif
        .fullScreenCover(item: $detail) { d in
            ChatDetailSheet(detail: d, message: message, onHide: onHide) { detail = nil }
                .presentationBackground(.clear)
        }
    }

    @ViewBuilder private var row: some View {
        // four icons and the three reactions do not fit one line on the smaller iPhones (decision #222)
        if typeSize.isAccessibilitySize || pillCount > 3 {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) { pills }
                HStack(spacing: 4) { reactions }
            }
        } else {
            HStack(spacing: 8) {
                pills
                Spacer(minLength: 0)
                reactions
            }
        }
    }

    /// „Mélyebben · 1” — the price is said on the button itself (the priced tap); a refusal opens the unlock sheet.
    private func deepenButton(_ price: Int, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if deepening {
                    ProgressView().controlSize(.mini).tint(VK.ink2)
                } else {
                    VKSmartGlyph(color: VK.ink, size: 13)
                }
                Text("Mélyebben · ").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    + Text(price % 10 == 0 ? "\(price / 10)" : creditText(price)).font(.subheadline.weight(.semibold))
                        .foregroundStyle(VK.ink)
                VKCreditGlyph(color: VK.ink2, size: 13)
            }
            .padding(.horizontal, 14).frame(minHeight: 44)
            .glassEffect(.regular.interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .disabled(deepening)
        .accessibilityLabel("Mélyebben, \(creditText(price)) kredit")
        .accessibilityHint("Az okos modell újra, részletesebben válaszol")
    }

    private var pillCount: Int {
        [!message.sources.isEmpty, message.showsMemories, message.showsFacts, !message.council.isEmpty].filter { $0 }.count
    }

    @ViewBuilder private var pills: some View {
        // mezo-r36n9.458 (D7): the smart model's tiny mark leads the row; a quick answer has none
        if message.smartModel {
            VKSmartGlyph(color: VK.ink2, size: 13)
                .frame(width: 22, height: 30)
                .accessibilityElement()
                .accessibilityLabel("Okos modell")
        }
        if !message.sources.isEmpty {
            pill(.sources, icon: "search", count: message.sources.count, label: "Utánanézett", unit: "forrás")
        }
        // mezo-r36n9.371: the counts show what the answer built on once the server's check is done
        if message.showsMemories {
            pill(.memories, icon: "memory", count: message.memoryCount, label: "Emlékek",
                 unit: message.isAttributed ? "emlékre építettem" : "emlék", pending: message.countsPending)
        }
        if message.showsFacts {
            pill(.facts, icon: "facts", count: message.facts.count, label: "Tudom rólad", unit: "tény",
                 pending: message.countsPending)
        }
        if !message.council.isEmpty {
            pill(.council, icon: "experts", count: message.council.count, label: "Szakértők", unit: "vélemény")
        }
    }

    @ViewBuilder private var reactions: some View {
        ForEach(ChatReaction.allCases, id: \.self) { r in
            let picked = message.reaction
            Button { onReact(r) } label: {
                Image(Self.art(r)).resizable().scaledToFit()
                    .frame(width: 30, height: 30)
                    .saturation(picked == nil || picked == r ? 1 : 0.15)
                    .opacity(picked == nil ? 0.8 : picked == r ? 1 : 0.45)
                    .scaleEffect(picked == r ? 1.22 : 1)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .animation(.spring(response: 0.3, dampingFraction: 0.6), value: picked)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Self.label(r))
            .accessibilityAddTraits(picked == r ? .isSelected : [])
        }
    }

    static func art(_ r: ChatReaction) -> String {
        switch r { case .up: "kaja-ikon-react-good"; case .neutral: "kaja-ikon-react-neutral"; case .down: "kaja-ikon-react-bad" }
    }

    static func label(_ r: ChatReaction) -> String {
        switch r { case .up: "Jó válasz"; case .neutral: "Semleges"; case .down: "Rossz válasz" }
    }

    /// mezo-r36n9.388: `pending` — the server still checks what the answer built on: a spinner stands for the count
    /// and the bubble does not open yet (its list would still change).
    private func pill(_ key: ChatDetail, icon: String, count: Int, label: String, unit: String,
                      pending: Bool = false) -> some View {
        Button { detail = key } label: {
            HStack(spacing: 5) {
                Image("kaja-ikon-" + icon).resizable().scaledToFit().frame(width: 26, height: 26)
                if pending {
                    ProgressView().controlSize(.small).tint(VK.ink2)
                } else {
                    Text("\(count)").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                }
            }
            .padding(.leading, 7).padding(.trailing, 12).frame(minHeight: 44)
            .background(Capsule().fill(VK.track))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(pending)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: pending)
        .accessibilityLabel(pending ? "\(label), számolom" : "\(label), \(count) \(unit)")
        .accessibilityHint(pending ? "" : "Megnyitja a részleteket")
    }

    static func symbol(_ domain: String) -> String {
        switch domain {
        case "sleep": "moon.fill"; case "food": "fork.knife"; case "training": "dumbbell.fill"
        case "calendar": "calendar"; case "body": "figure"; case "plan": "flag.fill"
        case "memory": "clock.arrow.circlepath"
        default: "chart.bar.fill"
        }
    }

    static func hue(_ domain: String) -> Color {
        switch domain {
        case "sleep": VK.alvas2; case "food": VKHue.kaja.strong; case "training": VK.terheles
        case "calendar": VK.regen; case "body": VK.worse; case "plan": VK.terheles2; case "memory": VK.alvas2
        default: VK.ink2
        }
    }

    static func memoryLabel(_ kind: String, _ label: String) -> String { ChatMemoryText.label(kind, label) }

    /// `2026-12-01` → „dec. 1.”
    static func day(_ iso: String) -> String {
        let p = iso.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, (1...12).contains(p[1]) else { return iso }
        let months = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]
        return "\(months[p[1] - 1]) \(p[2])."
    }
}

/// What one question taught Boop: „Megjegyeztem” (*Visszavonom*), „Megjegyezném” (*Igen* / *Ne*), „Elfelejtettem”.
struct TurnMemoryChips: View {
    let memory: TurnMemory
    let onDecide: (TurnMemory.Item, Bool) -> Void
    let onUndo: (TurnMemory.Item) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(memory.proposed) { item in
                chip("Megjegyezném", item.text, note: item.replaces.map(replacesLine)) {
                    pill("Igen", strong: true) { onDecide(item, true) }
                    pill("Ne", strong: false) { onDecide(item, false) }
                }
            }
            ForEach(memory.learned) { item in
                chip("Megjegyeztem", item.text) {
                    if item.personId != nil || item.factId != nil { pill("Visszavonom", strong: false) { onUndo(item) } }
                }
            }
            ForEach(memory.forgotten) { item in
                chip("Elfelejtettem", item.text) { EmptyView() }
            }
        }
    }

    private func chip<Actions: View>(_ title: String, _ text: String, note: String? = nil,
                                     @ViewBuilder actions: () -> Actions) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
            Text(text).font(.footnote).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            // Atlas 1.2 / mezo-r36n9.485.20: what accepting would replace — read before the Igen / Ne
            if let note { Text(note).font(.caption).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true) }
            HStack(spacing: 8) { actions() }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(VK.terheles2.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
        .accessibilityElement(children: .contain)
    }

    private func pill(_ title: String, strong: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(strong ? VK.ground : VK.ink)
                .padding(.horizontal, 16).frame(minHeight: 36)
                .background(Capsule().fill(strong ? VK.fg : VK.track))
        }
        .buttonStyle(.plain)
    }
}
