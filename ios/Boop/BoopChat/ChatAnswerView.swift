import SwiftUI
import BoopCore
import BoopDesign

/// One answer of Boop (mezo-r36n9.18, spike round 3): the text full width, then one row — three drawn icon pills with
/// counts (what Boop looked up, what it remembered, what it knows about him), each opening a bubble, and on the right
/// the three drawn reaction faces. Under it, what the question taught Boop.
struct ChatAnswerView: View {
    let message: ChatMessage
    let newest: Bool
    let stepsOpen: Bool
    let learned: TurnMemory?
    let onReact: (ChatReaction) -> Void
    let onHide: (ChatMemory, Bool) -> Void
    let onDecide: (TurnMemory.Item, Bool) -> Void
    let onUndo: (TurnMemory.Item) -> Void
    let onRetry: () -> Void
    @State private var bubble: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(message.text).font(.body).lineSpacing(4).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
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
                row
                if let learned, !learned.isEmpty { TurnMemoryChips(memory: learned, onDecide: onDecide, onUndo: onUndo) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { if newest && stepsOpen && !message.sources.isEmpty { bubble = "src" } }
    }

    @ViewBuilder private var row: some View {
        if typeSize.isAccessibilitySize {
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

    @ViewBuilder private var pills: some View {
        if !message.sources.isEmpty {
            pill("src", icon: "search", hue: VK.terheles, count: message.sources.count, label: "Utánanézett",
                 unit: "forrás") { sources }
        }
        if !message.visibleMemories.isEmpty || message.memories.contains(where: \.hidden) {
            pill("mem", icon: "memory", hue: VK.alvas2, count: message.visibleMemories.count, label: "Emlékek",
                 unit: "emlék") { memories }
        }
        if !message.facts.isEmpty {
            pill("fact", icon: "facts", hue: VK.regen, count: message.facts.count, label: "Tudom rólad",
                 unit: "tény") { facts }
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

    private func pill<Content: View>(_ key: String, icon: String, hue: Color, count: Int, label: String, unit: String,
                                     @ViewBuilder content: @escaping () -> Content) -> some View {
        Button { bubble = bubble == key ? nil : key } label: {
            HStack(spacing: 5) {
                Image("kaja-ikon-" + icon).resizable().scaledToFit().frame(width: 26, height: 26)
                Text("\(count)").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            }
            .padding(.leading, 7).padding(.trailing, 12).frame(minHeight: 44)
            .background(Capsule().fill(bubble == key ? hue.opacity(0.22) : VK.track))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label), \(count) \(unit), \(bubble == key ? "kinyitva" : "összecsukva")")
        .popover(isPresented: Binding(get: { bubble == key }, set: { if !$0, bubble == key { bubble = nil } }),
                 arrowEdge: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    content()
                }
                .padding(16).frame(maxWidth: 320, alignment: .leading)
            }
            .frame(maxWidth: 320, maxHeight: 420)
            .fixedSize(horizontal: false, vertical: true)
            .presentationCompactAdaptation(.popover)
        }
    }

    @ViewBuilder private var sources: some View {
        ForEach(Array(message.sources.enumerated()), id: \.offset) { _, s in
            HStack(alignment: .top, spacing: 10) {
                VKGlyphDisc(icon: Self.symbol(s.domain), hue: Self.hue(s.domain), size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    if !s.why.isEmpty { Text(s.why).font(.caption).foregroundStyle(VK.ink3) }
                    Text(s.failed ? "Most nem sikerült elérni" : s.got).font(.footnote).foregroundStyle(VK.ink2)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private var memories: some View {
        ForEach(message.memories) { m in
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(Self.memoryLabel(m.kind, m.label)).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Spacer()
                    if let day = m.occurredOn { Text(Self.day(day)).font(.caption).foregroundStyle(VK.ink3) }
                }
                if !m.hidden {
                    Text(m.gist).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Text(m.hidden ? "Elrejtve" : "\(m.match)% egyezés").font(.caption2.weight(.medium)).foregroundStyle(VK.ink3)
                    Spacer()
                    if m.canHide {
                        Button { onHide(m, m.hidden) } label: {
                            Text(m.hidden ? "Visszahozom" : "Nem ide illik").font(.caption.weight(.medium)).foregroundStyle(VK.ink2)
                                .padding(.horizontal, 10).frame(minHeight: 30).background(Capsule().fill(VK.track))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(12).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VK.track))
        }
    }

    @ViewBuilder private var facts: some View {
        ForEach(message.facts, id: \.self) { f in
            HStack(alignment: .top, spacing: 8) {
                Circle().fill(VK.regen).frame(width: 5, height: 5).padding(.top, 7)
                Text(f).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    static func symbol(_ domain: String) -> String {
        switch domain {
        case "sleep": "moon.fill"; case "food": "fork.knife"; case "training": "dumbbell.fill"
        case "calendar": "calendar"; case "body": "figure"; case "plan": "flag.fill"
        default: "chart.bar.fill"
        }
    }

    static func hue(_ domain: String) -> Color {
        switch domain {
        case "sleep": VK.alvas2; case "food": VKHue.kaja.strong; case "training": VK.terheles
        case "calendar": VK.regen; case "body": VK.worse; case "plan": VK.terheles2
        default: VK.ink2
        }
    }

    static func memoryLabel(_ kind: String, _ label: String) -> String {
        switch kind {
        case "daily_summary": "Napi összefoglaló"; case "journal_entry": "Naplóbejegyzés"
        case "conversation_summary", "chat_turn": "Korábbi beszélgetés"; case "insight": "Felismerés"
        default: label.prefix(1).uppercased() + label.dropFirst()
        }
    }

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
                chip("Megjegyezném", item.text) {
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

    private func chip<Actions: View>(_ title: String, _ text: String, @ViewBuilder actions: () -> Actions) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
            Text(text).font(.footnote).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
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
