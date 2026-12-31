import SwiftUI
import BoopCore
import BoopDesign

/// **The conversation list in Porcelán** (`mezo-r36n9.421.15`): `ChatDrawer`'s content and actions — search (words and
/// meaning from the server, titles only offline), a new conversation, the days' own conversations, his separate ones,
/// the web era, rename and delete on a long press, Atlas's settings at the foot. Drawn as a floating porcelain panel,
/// rounded like the cards and almost the screen's width, sliding in from the left over a dim: the search sits in a well, the lists are shelves on trays, the open one is pressed in.
struct PChatDrawer: View {
    let threads: [ChatThread]
    let openId: String?
    let onOpen: (ChatThread) -> Void
    let onOpenHit: (ChatSearchHit) -> Void
    let onNew: () -> Void
    let onRename: (ChatThread, String) -> Void
    let onDelete: (ChatThread, Bool) -> Void
    let onSettings: () -> Void
    let onClose: () -> Void
    @State private var search = ""
    /// Built on the first typed letter, not on every parent render (mezo-r36n9.361).
    @State private var finder: ChatSearchModel?
    @State private var renaming: ChatThread?
    @State private var newTitle = ""
    @State private var deleting: ChatThread?
    private let searchFn: @Sendable (String) async throws -> ChatSearchResult

    init(threads: [ChatThread], openId: String?, search: @escaping @Sendable (String) async throws -> ChatSearchResult,
         onOpen: @escaping (ChatThread) -> Void, onOpenHit: @escaping (ChatSearchHit) -> Void, onNew: @escaping () -> Void,
         onRename: @escaping (ChatThread, String) -> Void, onDelete: @escaping (ChatThread, Bool) -> Void,
         onSettings: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.threads = threads; self.openId = openId; self.onOpen = onOpen; self.onOpenHit = onOpenHit; self.onNew = onNew
        self.onRename = onRename; self.onDelete = onDelete; self.onSettings = onSettings; self.onClose = onClose
        self.searchFn = search
    }

    private var showsResults: Bool { ChatSearchModel.isActive(search) && finder?.phase != .offline }
    private var shown: [ChatThread] { ChatDrawer.filtered(threads, search) }

    var body: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.32).ignoresSafeArea().pcTap(perform: onClose)
                .accessibilityLabel("Lista bezárása").accessibilityAddTraits(.isButton)
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").font(.subheadline.weight(.semibold)).foregroundStyle(PC.ink3)
                            .accessibilityHidden(true)
                        TextField("", text: $search, prompt: Text("Keresés").foregroundStyle(PC.ink3))
                            .foregroundStyle(PC.ink)
                            .autocorrectionDisabled()
                        if finder?.phase == .searching {
                            ProgressView().controlSize(.small).tint(PC.ink3).accessibilityLabel("Keresés folyamatban")
                        }
                    }
                    .font(.body).padding(.horizontal, 14).frame(minHeight: 46)
                    .background { PCPressed(radius: 23) }
                    PCRoundButton("square.and.pencil", label: "Új beszélgetés", action: onNew)
                }
                ScrollView {
                    if showsResults {
                        if let finder { PChatSearchResults(model: finder, title: title(of:), onOpen: onOpenHit) }
                    } else {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            if finder?.phase == .offline && ChatSearchModel.isActive(search) {
                                Text("Net nélkül csak a címekben keresek").font(PCFont.footnote).foregroundStyle(PC.ink3)
                            }
                            ForEach(ChatDrawer.groups(shown), id: \.title) { g in group(g.title, g.threads) }
                            if shown.isEmpty {
                                Text(search.isEmpty ? "Még nincs beszélgetésed." : "Nincs ilyen beszélgetés.")
                                    .font(PCFont.footnote).foregroundStyle(PC.ink3)
                            }
                        }
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .scrollIndicators(.hidden)
                .onChange(of: search) { _, now in
                    if finder == nil { finder = ChatSearchModel(search: searchFn) }
                    finder?.update(now)
                }
                #if DEBUG
                .onAppear {   // `-previewSearch <text>` opens the list already searching
                    if let q = UserDefaults.standard.string(forKey: "previewSearch"), search.isEmpty { search = q }
                }
                #endif
                Button(action: onSettings) {
                    HStack(spacing: 12) {
                        PCAtlasMark(size: 30)
                        Text("Atlas beállításai").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 14).frame(minHeight: 56)
                    .background { PCRaised(radius: PC.tileRadius) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
            }
            .padding(.horizontal, 14).padding(.top, 16).padding(.bottom, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // a floating porcelain panel, rounded like the cards, almost the whole width (owner, 2026-12-19)
            .background {
                let shape = RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)
                PCGround(lean: .pale).clipShape(shape)
                    .overlay(shape.strokeBorder(PC.rim, lineWidth: 1))
                    .shadow(color: PC.shade(0.22), radius: 26, x: 6, y: 10)
            }
            .padding(.leading, 10).padding(.trailing, 44).padding(.top, 6).padding(.bottom, 8)
            // the panel is almost the whole width, so a swipe to the left closes it too
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { v in
                if v.translation.width < -70, abs(v.translation.height) < abs(v.translation.width) { PCHaptics.play(.choice); onClose() }
            })
            .accessibilityAction(.escape, onClose)
        }
        .alert("Átnevezés", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Cím", text: $newTitle)
            PCSystemButton("Mentés") { if let t = renaming { onRename(t, newTitle) }; renaming = nil }
            PCSystemButton("Mégse", role: .cancel) { renaming = nil }
        }
        .confirmationDialog("Felejtsem el azt is, amit ebből tanultam?",
                            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible) {
            PCSystemButton("Törlés, és felejtsd el", role: .destructive) { if let t = deleting { onDelete(t, true) }; deleting = nil }
            PCSystemButton("Csak a beszélgetést törlöm", role: .destructive) { if let t = deleting { onDelete(t, false) }; deleting = nil }
            PCSystemButton("Mégse", role: .cancel) { deleting = nil }
        }
    }

    @ViewBuilder private func group(_ title: String, _ list: [ChatThread]) -> some View {
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(PCFont.label).foregroundStyle(PC.ink3).textCase(.uppercase).tracking(0.8)
                    .padding(.leading, 6)
                    .accessibilityAddTraits(.isHeader)
                PCTray {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, t in
                        if i > 0 { PCRule() }
                        row(t)
                    }
                }
            }
        }
    }

    private func row(_ t: ChatThread) -> some View {
        let open = t.id == openId
        return Button { onOpen(t) } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ChatStore2Title.shown(t)).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(2)
                        .multilineTextAlignment(.leading)
                    let when = ChatDrawer.when(t.lastAt)
                    if !when.isEmpty { Text(when).font(PCFont.footnote).foregroundStyle(PC.ink3) }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .frame(minHeight: 52)
            .background { if open { PCPressed(radius: 18).padding(.horizontal, 6) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityAddTraits(open ? .isSelected : [])
        .contextMenu {
            if !t.daily {
                PCSystemButton("Átnevezés") { newTitle = t.title; renaming = t }
                PCSystemButton("Törlés", role: .destructive) { deleting = t }
            }
        }
    }

    /// The name a hit's conversation has in the list (a day's own one is called by its day).
    private func title(of hit: ChatSearchHit) -> String {
        if let t = threads.first(where: { $0.id == hit.conversationId }) { return ChatStore2Title.shown(t) }
        return hit.conversationTitle?.isEmpty == false ? hit.conversationTitle! : "Beszélgetés"
    }
}

/// What the list shows while he searches: the messages that contain the words, then the ones about the same thing.
/// A tap opens the conversation at that message.
struct PChatSearchResults: View {
    let model: ChatSearchModel
    let title: (ChatSearchHit) -> String
    let onOpen: (ChatSearchHit) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 8) {
            if model.phase == .done && model.words.isEmpty && model.similar.isEmpty {
                Text("Nincs találat erre: „\(model.shownQuery)”").font(PCFont.footnote).foregroundStyle(PC.ink3).padding(.top, 6)
            }
            if !model.words.isEmpty { section("Találatok", model.words) }
            if !model.similar.isEmpty { section("Hasonló téma", model.similar).padding(.top, model.words.isEmpty ? 0 : 10) }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func section(_ head: String, _ hits: [ChatSearchHit]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(head).font(PCFont.label).foregroundStyle(PC.ink3).textCase(.uppercase).tracking(0.8).padding(.leading, 6)
                .accessibilityAddTraits(.isHeader)
            PCTray {
                ForEach(Array(hits.enumerated()), id: \.element.id) { i, hit in
                    if i > 0 { PCRule() }
                    row(hit)
                }
            }
        }
    }

    private func row(_ hit: ChatSearchHit) -> some View {
        let name = title(hit)
        let when = ChatDrawer.when(hit.at)
        return Button { onOpen(hit) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(Self.styled(hit)).font(PCFont.body).foregroundStyle(PC.ink2)
                    .lineLimit(typeSize.isAccessibilitySize ? 8 : 3).multilineTextAlignment(.leading)
                Text(when.isEmpty ? name : "\(name) · \(when)").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            }
            .padding(.vertical, 10).padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel(when.isEmpty ? "Találat: \(hit.snippet). \(name)" : "Találat: \(hit.snippet). \(name), \(when)")
    }

    /// The snippet with every match bold and in full ink.
    static func styled(_ hit: ChatSearchHit) -> AttributedString {
        var text = AttributedString(hit.snippet)
        for range in hit.highlightRanges {
            guard let lower = AttributedString.Index(range.lowerBound, within: text),
                  let upper = AttributedString.Index(range.upperBound, within: text) else { continue }
            text[lower..<upper].inlinePresentationIntent = .stronglyEmphasized
            text[lower..<upper].foregroundColor = PC.ink
        }
        return text
    }
}
