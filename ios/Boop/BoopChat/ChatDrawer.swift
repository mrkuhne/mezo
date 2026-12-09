import SwiftUI
import BoopCore
import BoopDesign

/// The conversation list (spike round 3): search, the days' own conversations, his separate threads, the web era, and
/// Boop's settings at the bottom. A thread renames or deletes with a long press.
struct ChatDrawer: View {
    let threads: [ChatThread]
    let openId: String?
    let onOpen: (ChatThread) -> Void
    let onNew: () -> Void
    let onRename: (ChatThread, String) -> Void
    let onDelete: (ChatThread, Bool) -> Void
    let onSettings: () -> Void
    let onClose: () -> Void
    @State private var search = ""
    @State private var renaming: ChatThread?
    @State private var newTitle = ""
    @State private var deleting: ChatThread?

    private var shown: [ChatThread] {
        let q = search.trimmingCharacters(in: .whitespaces)
        return q.isEmpty ? threads : threads.filter { $0.title.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.35).ignoresSafeArea().onTapGesture(perform: onClose)
                .accessibilityLabel("Lista bezárása").accessibilityAddTraits(.isButton)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(VK.ink3)
                        TextField("", text: $search, prompt: Text("Keresés").foregroundStyle(VK.ink3))
                            .foregroundStyle(VK.ink)
                    }
                    .font(.body).padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(VK.track))
                    Button(action: onNew) {
                        Image(systemName: "square.and.pencil").font(.system(size: 16, weight: .semibold)).foregroundStyle(VK.ink)
                            .frame(width: 44, height: 44).background(Circle().fill(VK.track))
                    }
                    .buttonStyle(.plain).accessibilityLabel("Új beszélgetés")
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        group("Napok", shown.filter { $0.daily && !$0.web })
                        group("Külön beszélgetések", shown.filter { !$0.daily && !$0.web })
                        group("Korábban, a webes appban", shown.filter(\.web))
                        if shown.isEmpty {
                            Text(search.isEmpty ? "Még nincs beszélgetésed." : "Nincs ilyen beszélgetés.")
                                .font(.footnote).foregroundStyle(VK.ink3)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden)
                Button(action: onSettings) {
                    HStack(spacing: 12) {
                        VKBoopFace(size: 26)
                        Text("Boop beállításai").font(.body.weight(.medium)).foregroundStyle(VK.ink)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 18)
            .frame(width: 320).frame(maxHeight: .infinity, alignment: .top)
            .background(VK.ground.ignoresSafeArea())
        }
        .alert("Átnevezés", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Cím", text: $newTitle)
            Button("Mentés") { if let t = renaming { onRename(t, newTitle) }; renaming = nil }
            Button("Mégse", role: .cancel) { renaming = nil }
        }
        .confirmationDialog("Felejtsem el azt is, amit ebből tanultam?",
                            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible) {
            Button("Törlés, és felejtsd el", role: .destructive) { if let t = deleting { onDelete(t, true) }; deleting = nil }
            Button("Csak a beszélgetést törlöm", role: .destructive) { if let t = deleting { onDelete(t, false) }; deleting = nil }
            Button("Mégse", role: .cancel) { deleting = nil }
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
        .buttonStyle(.plain)
        .accessibilityAddTraits(t.id == openId ? .isSelected : [])
        .contextMenu {
            if !t.daily {
                Button("Átnevezés") { newTitle = t.title; renaming = t }
                Button("Törlés", role: .destructive) { deleting = t }
            }
        }
    }

    static func when(_ date: Date) -> String {
        guard date > .distantPast else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu")
        f.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "MMM d."
        return f.string(from: date)
    }
}
