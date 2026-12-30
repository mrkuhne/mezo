import SwiftUI
import BoopCore
import BoopDesign

/// The conversation list (spike round 3): search, the days' own conversations, his separate threads, the web era, and
/// Boop's settings at the bottom. A thread renames or deletes with a long press.
struct ChatDrawer: View {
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
    /// mezo-r36n9.315: words + meaning from the server; offline falls back to the title filter below.
    /// Built on the first typed letter, not on every parent render (mezo-r36n9.361).
    @State private var finder: ChatSearchModel?
    private let searchFn: @Sendable (String) async throws -> ChatSearchResult

    init(threads: [ChatThread], openId: String?, search: @escaping @Sendable (String) async throws -> ChatSearchResult,
         onOpen: @escaping (ChatThread) -> Void, onOpenHit: @escaping (ChatSearchHit) -> Void, onNew: @escaping () -> Void,
         onRename: @escaping (ChatThread, String) -> Void, onDelete: @escaping (ChatThread, Bool) -> Void,
         onSettings: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.threads = threads; self.openId = openId; self.onOpen = onOpen; self.onOpenHit = onOpenHit; self.onNew = onNew
        self.onRename = onRename; self.onDelete = onDelete; self.onSettings = onSettings; self.onClose = onClose
        self.searchFn = search
    }

    /// The server's results replace the groups (not while offline).
    private var showsResults: Bool { ChatSearchModel.isActive(search) && finder?.phase != .offline }
    @State private var renaming: ChatThread?
    @State private var newTitle = ""
    @State private var deleting: ChatThread?

    private var shown: [ChatThread] { Self.filtered(threads, search) }

    /// The list under a typed search: the titles that contain it (also the offline fallback). Shared with the
    /// Porcelán list (`PChatDrawer`).
    static func filtered(_ threads: [ChatThread], _ search: String) -> [ChatThread] {
        let q = search.trimmingCharacters(in: .whitespaces)
        return q.isEmpty ? threads : threads.filter { $0.title.localizedCaseInsensitiveContains(q) }
    }

    /// The list's groups in order, each with its threads: the days' own, his separate ones, the web era.
    static func groups(_ shown: [ChatThread]) -> [(title: String, threads: [ChatThread])] {
        [("Napok", shown.filter { $0.daily && !$0.web }),
         ("Külön beszélgetések", shown.filter { !$0.daily && !$0.web }),
         ("Korábban, a webes appban", shown.filter(\.web))]
    }

    var body: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.35).ignoresSafeArea().pcTap(perform: onClose)
                .accessibilityLabel("Lista bezárása").accessibilityAddTraits(.isButton)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(VK.ink3)
                        TextField("", text: $search, prompt: Text("Keresés").foregroundStyle(VK.ink3))
                            .foregroundStyle(VK.ink)
                            .autocorrectionDisabled()
                        if finder?.phase == .searching {
                            ProgressView().controlSize(.small).tint(VK.ink3).accessibilityLabel("Keresés folyamatban")
                        }
                    }
                    .font(.body).padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(VK.track))
                    Button(action: onNew) {
                        Image(systemName: "square.and.pencil").font(.system(size: 16, weight: .semibold)).foregroundStyle(VK.ink)
                            .frame(width: 44, height: 44).background(Circle().fill(VK.track))
                    }
                    .buttonStyle(PCPlain()).accessibilityLabel("Új beszélgetés")
                }
                ScrollView {
                    if showsResults {
                        if let finder { ChatSearchResults(model: finder, title: title(of:), onOpen: onOpenHit) }
                    } else {
                    VStack(alignment: .leading, spacing: 14) {
                        if finder?.phase == .offline && ChatSearchModel.isActive(search) {
                            Text("Net nélkül csak a címekben keresek").font(.footnote).foregroundStyle(VK.ink3)
                        }
                        ForEach(Self.groups(shown), id: \.title) { g in group(g.title, g.threads) }
                        if shown.isEmpty {
                            Text(search.isEmpty ? "Még nincs beszélgetésed." : "Nincs ilyen beszélgetés.")
                                .font(.footnote).foregroundStyle(VK.ink3)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .scrollIndicators(.hidden)
                .onChange(of: search) { _, now in
                    if finder == nil { finder = ChatSearchModel(search: searchFn) }
                    finder?.update(now)
                }
                #if DEBUG
                .onAppear {   // `-previewSearch <text>` opens the drawer already searching
                    if let q = UserDefaults.standard.string(forKey: "previewSearch"), search.isEmpty { search = q }
                }
                #endif
                Button(action: onSettings) {
                    HStack(spacing: 12) {
                        VKBoopFace(size: 26)
                        Text("Boop beállításai").font(.body.weight(.medium)).foregroundStyle(VK.ink)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPlain())
            }
            .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 18)
            .frame(width: 320).frame(maxHeight: .infinity, alignment: .top)
            .background(VK.ground.ignoresSafeArea())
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
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3).padding(.top, 6)
                    .accessibilityAddTraits(.isHeader)
                ForEach(list) { t in row(t) }
            }
        }
    }

    private func row(_ t: ChatThread) -> some View {
        Button { onOpen(t) } label: {
            HStack(spacing: 12) {
                Circle().fill(t.id == openId ? VK.terheles : VK.track).frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(ChatStore2Title.shown(t)).font(.body.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(2)
                    Text(Self.when(t.lastAt)).font(.footnote).foregroundStyle(VK.ink3)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 48).contentShape(Rectangle())
        }
        .buttonStyle(PCPlain())
        .accessibilityAddTraits(t.id == openId ? .isSelected : [])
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

    static func when(_ date: Date) -> String {
        guard date > .distantPast else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu")
        f.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "MMM d."
        return f.string(from: date)
    }
}
