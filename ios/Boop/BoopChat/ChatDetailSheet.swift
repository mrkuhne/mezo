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

    /// Which groups are open (mezo-r36n9.360). Everything starts closed unless the whole sheet is short.
    @State private var open: Set<String> = []
    /// A long group read on its own page inside the card (owner 2026-12-10: a full training plan or recipe).
    @State private var page: ChatDetailPage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
                .onTapGesture(perform: onClose)
                .accessibilityHidden(true)
            if let page {
                ChatDetailPageView(page: page, group: group) { go(nil) }
                    .background { VKGlass(radius: 32) }
                    .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 12)
                    .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
            } else {
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(intro).font(.subheadline).foregroundStyle(VK.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                        if detail == .facts { topicBar }
                        if groupIds.count > 1 { allToggle }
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
            .transition(reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))
            }
        }
        .onAppear {
            // a short sheet (one group, or five lines at most) opens whole: nothing to fold away
            if groupIds.count == 1 || lineCount <= 5 { open = Set(groupIds) }
        }
    }

    // MARK: - Groups

    private var factGroups: [ChatDetailGroup] { ChatDetailGroups.facts(message) }
    private var councilGroups: [ChatDetailGroup] { ChatDetailGroups.council(message) }

    private var groupIds: [String] {
        switch detail {
        case .sources: message.sources.indices.map { "src-\($0)" }
        case .memories: []
        case .facts: factGroups.map(\.id)
        case .council: councilGroups.map(\.id)
        }
    }

    private var lineCount: Int {
        switch detail {
        case .sources: message.sources.reduce(0) { $0 + ChatText.sections($1.got).reduce(0) { $0 + $1.items.count } }
        case .memories: 0
        case .facts: message.facts.count
        case .council: message.council.count
        }
    }

    private func toggle(_ id: String) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.28)) {
            if open.contains(id) { open.remove(id) } else { open.insert(id) }
        }
    }

    private var allToggle: some View {
        let allOpen = Set(groupIds).isSubset(of: open)
        return HStack {
            Spacer()
            Button {
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.28)) { open = allOpen ? [] : Set(groupIds) }
            } label: {
                Text(allOpen ? "Mind összecsukom" : "Mind kinyitom").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                    .padding(.horizontal, 12).frame(minHeight: 36)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, -6)
    }

    /// One collapsible card: a tappable head (drawn icon, title, a line under it, the count, a chevron) and, open,
    /// its content under a hairline.
    private func fold<Content: View>(_ id: String, icon: String, hue: Color, title: String, subtitle: String?,
                                     count: Int?, unit: String, @ViewBuilder content: () -> Content) -> some View {
        let isOpen = open.contains(id)
        return VStack(alignment: .leading, spacing: 0) {
            Button { toggle(id) } label: {
                HStack(alignment: .center, spacing: 12) {
                    VKGlyphDisc(icon: icon, hue: hue, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.headline).foregroundStyle(VK.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if let subtitle, !subtitle.isEmpty {
                            Text(subtitle).font(.footnote).foregroundStyle(VK.ink3)
                                .lineLimit(isOpen ? nil : 2)
                        }
                    }
                    Spacer(minLength: 8)
                    if let count {
                        Text("\(count)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink2)
                    }
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .frame(minHeight: 60)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(count.map { "\(title), \($0) \(unit)" } ?? title)
            .accessibilityValue(isOpen ? "kinyitva" : "összecsukva")
            .accessibilityHint(isOpen ? "Összecsukja" : "Kinyitja")
            .accessibilityAddTraits(.isButton)
            if isOpen {
                Rectangle().fill(VK.hairline).frame(height: 1).padding(.horizontal, 14)
                content()
                    .padding(.horizontal, 14).padding(.bottom, 6)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(VK.track))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func go(_ p: ChatDetailPage?) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.32)) { page = p }
    }

    /// A group's content: short → whole; long → its first lines and a button to its own page.
    @ViewBuilder private func content(_ p: ChatDetailPage) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(ChatDetailGroups.preview(p.sections).enumerated()), id: \.offset) { _, section in
                group(section)
            }
            if ChatDetailGroups.isLong(p.sections) {
                Button { go(p) } label: {
                    HStack(spacing: 6) {
                        Text("Mind a \(ChatDetailGroups.lineCount(p.sections)) sor").font(.subheadline.weight(.semibold))
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                    }
                    .foregroundStyle(VK.ink)
                    .padding(.horizontal, 16).frame(minHeight: 44)
                    .background(Capsule().fill(VK.track))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Külön oldalon mutatja az egészet")
                .padding(.bottom, 6)
            }
        }
        .padding(.top, 10)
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
        ForEach(Array(message.sources.enumerated()), id: \.offset) { i, s in
            fold("src-\(i)", icon: ChatAnswerView.symbol(s.domain), hue: ChatAnswerView.hue(s.domain), title: s.title,
                 subtitle: s.why, count: nil, unit: "") {
                if s.failed {
                    Text("Most nem sikerült elérni").font(.subheadline).foregroundStyle(VK.ink2).padding(.vertical, 10)
                } else {
                    content(ChatDetailPage(id: "src-\(i)", icon: ChatAnswerView.symbol(s.domain), hue: ChatAnswerView.hue(s.domain),
                                           title: s.title, subtitle: s.why, sections: ChatText.sections(s.got)))
                }
            }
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
        ForEach(factGroups) { g in
            fold(g.id, icon: Self.topicIcon(g.id), hue: Self.topicHue(g.id), title: g.title, subtitle: nil,
                 count: g.items.count, unit: "tény") {
                content(ChatDetailPage(id: g.id, icon: Self.topicIcon(g.id), hue: Self.topicHue(g.id), title: g.title,
                                       subtitle: "\(g.items.count) tény", sections: [ChatTextSection(title: nil, items: g.items)]))
            }
        }
    }

    /// The shape of what Boop knows: one thin bar split by topic, in the groups' colours and order.
    private var topicBar: some View {
        let groups = factGroups
        let total = max(1, groups.reduce(0) { $0 + $1.items.count })
        return GeometryReader { geo in
            HStack(spacing: 3) {
                ForEach(groups) { g in
                    Capsule().fill(Self.topicHue(g.id))
                        .frame(width: max(6, (geo.size.width - CGFloat(groups.count - 1) * 3) * CGFloat(g.items.count) / CGFloat(total)))
                }
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    static func topicIcon(_ key: String) -> String {
        switch key {
        case "health": "heart.fill"; case "train": "dumbbell.fill"; case "fuel": "fork.knife"; case "life": "leaf.fill"
        default: "sparkles"
        }
    }

    static func topicHue(_ key: String) -> Color {
        switch key {
        case "health": VK.worse; case "train": VK.terheles; case "fuel": VKHue.kaja.strong; case "life": VK.regen
        default: VK.alvas2
        }
    }

    // MARK: - Council (decision #222)

    private var council: some View {
        ForEach(councilGroups) { g in
            fold(g.id, icon: "bubble.left.fill", hue: VK.terheles2, title: g.title, subtitle: nil,
                 count: g.items.count, unit: "vélemény") {
                content(ChatDetailPage(id: g.id, icon: "bubble.left.fill", hue: VK.terheles2, title: g.title,
                                       subtitle: "\(g.items.count) vélemény", sections: [ChatTextSection(title: nil, items: g.items)]))
            }
        }
    }
}

/// What a long group's own page shows: its head and every section.
struct ChatDetailPage: Equatable {
    let id: String
    let icon: String
    let hue: Color
    let title: String
    let subtitle: String
    let sections: [ChatTextSection]
}

/// A long group on its own page inside the detail card: *Vissza* returns to the groups. Each titled section (a day
/// of a plan, a recipe's ingredients) is its own card; untitled lines share one.
struct ChatDetailPageView<Group: View>: View {
    let page: ChatDetailPage
    let group: (ChatTextSection) -> Group
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: onBack) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left").font(.subheadline.weight(.semibold))
                        Text("Vissza").font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(VK.ink)
                    .padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(VK.track))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Vissza a csoportokhoz")
                Spacer()
            }
            .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        VKGlyphDisc(icon: page.icon, hue: page.hue, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(page.title).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                            if !page.subtitle.isEmpty {
                                Text(page.subtitle).font(.footnote).foregroundStyle(VK.ink3)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 4)
                    ForEach(Array(page.sections.enumerated()), id: \.offset) { _, section in
                        group(section)
                            .padding(.horizontal, 14).padding(.vertical, 12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(VK.track))
                    }
                }
                .padding(.horizontal, 18).padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}
