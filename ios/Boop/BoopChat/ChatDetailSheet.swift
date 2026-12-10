import SwiftUI
import BoopCore
import BoopDesign

/// Which of an answer's icons was opened (the fourth, „Szakértők”, decision #222).
enum ChatDetail: String, Identifiable {
    case sources, memories, facts, council
    var id: String { rawValue }
}

/// What lies behind one icon of an answer (owner 2026-12-09, mezo-r36n9.318): a nearly full-screen card over the
/// blurred chat instead of the small bubble — a training plan or 17 facts need room and structure. Tap the blur or
/// *Kész* to close.
struct ChatDetailSheet: View {
    let detail: ChatDetail
    let message: ChatMessage
    let onHide: (ChatMemory, Bool) -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
                .onTapGesture(perform: onClose)
                .accessibilityHidden(true)
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(intro).font(.subheadline).foregroundStyle(VK.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                        switch detail {
                        case .sources: sources
                        case .memories: memories
                        case .facts: facts
                        case .council: council
                        }
                    }
                    .padding(.horizontal, 18).padding(.bottom, 24).padding(.top, 4)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background { VKGlass(radius: 32) }
            .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 12)
        }
    }

    // MARK: - Head

    private var header: some View {
        HStack(spacing: 12) {
            Image("kaja-ikon-" + icon).resizable().scaledToFit().frame(width: 40, height: 40).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                Text(countLine).font(.footnote).foregroundStyle(VK.ink3)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button(action: onClose) {
                Text("Kész").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 16).frame(minHeight: 44).background(Capsule().fill(VK.track))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Bezárja ezt a lapot")
        }
        .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 12)
    }

    private var icon: String {
        switch detail { case .sources: "search"; case .memories: "memory"; case .facts: "facts"; case .council: "experts" }
    }

    private var title: String {
        switch detail { case .sources: "Utánanézett"; case .memories: "Emlékek"; case .facts: "Tudom rólad"; case .council: "Szakértők" }
    }

    private var countLine: String {
        switch detail {
        case .sources: "\(message.sources.count) forrás"
        case .memories: "\(message.visibleMemories.count) emlék"
        case .facts: "\(message.facts.count) tény"
        case .council: "\(message.council.count) vélemény"
        }
    }

    private var intro: String {
        switch detail {
        case .sources: "Ezeknek néztem utána, mielőtt válaszoltam."
        case .memories: "Ezek jutottak eszembe a kérdésedről. Ami nem ide illik, azt elrejtheted."
        case .facts: "Ezt tudom rólad, és ezt vettem figyelembe a válasznál."
        case .council: "A szakértőim ezt gondolják rólad. Ezt is figyelembe vettem a válasznál."
        }
    }

    // MARK: - Sources

    @ViewBuilder private var sources: some View {
        ForEach(Array(message.sources.enumerated()), id: \.offset) { _, s in
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    VKGlyphDisc(icon: ChatAnswerView.symbol(s.domain), hue: ChatAnswerView.hue(s.domain), size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.title).font(.headline).foregroundStyle(VK.ink)
                        if !s.why.isEmpty { Text(s.why).font(.footnote).foregroundStyle(VK.ink3) }
                    }
                }
                .accessibilityElement(children: .combine)
                if s.failed {
                    Text("Most nem sikerült elérni").font(.subheadline).foregroundStyle(VK.ink2)
                } else {
                    ForEach(Array(ChatText.sections(s.got).enumerated()), id: \.offset) { _, section in
                        group(section)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(VK.track))
        }
    }

    private func group(_ section: ChatTextSection) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let t = section.title {
                Text(t.prefix(1).uppercased() + t.dropFirst()).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    .padding(.bottom, 6).accessibilityAddTraits(.isHeader)
            }
            ForEach(Array(section.items.enumerated()), id: \.offset) { i, item in
                if i > 0 { Rectangle().fill(VK.hairline).frame(height: 1) }
                Text(item).font(.body).foregroundStyle(VK.ink)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Memories

    @ViewBuilder private var memories: some View {
        ForEach(message.memories) { m in
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(ChatAnswerView.memoryLabel(m.kind, m.label)).font(.headline).foregroundStyle(VK.ink)
                    Spacer()
                    if let day = m.occurredOn {
                        Text(ChatAnswerView.day(day)).font(.footnote.weight(.medium)).foregroundStyle(VK.ink3)
                    }
                }
                if !m.hidden {
                    ChatRichText(text: m.gist)
                }
                HStack {
                    Text(m.hidden ? "Elrejtve" : "\(m.match)% egyezés").font(.caption.weight(.medium)).foregroundStyle(VK.ink3)
                    Spacer()
                    if m.canHide {
                        Button { onHide(m, m.hidden) } label: {
                            Text(m.hidden ? "Visszahozom" : "Nem ide illik").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                                .padding(.horizontal, 12).frame(minHeight: 36).background(Capsule().fill(VK.track))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(VK.track))
        }
    }

    // MARK: - Facts

    private var facts: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(message.facts.enumerated()), id: \.offset) { i, f in
                if i > 0 { Rectangle().fill(VK.hairline).frame(height: 1).padding(.leading, 34) }
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(i + 1)").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(VK.regen)
                        .frame(width: 22, alignment: .trailing)
                    Text(f).font(.body).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 11)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(VK.track))
    }

    // MARK: - Council (decision #222)

    private var council: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(message.council.enumerated()), id: \.offset) { i, line in
                if i > 0 { Rectangle().fill(VK.hairline).frame(height: 1) }
                VStack(alignment: .leading, spacing: 4) {
                    Text(line.expert).font(.subheadline.weight(.semibold)).foregroundStyle(VK.terheles2)
                    Text(line.verdict).font(.body).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(VK.track))
    }
}
