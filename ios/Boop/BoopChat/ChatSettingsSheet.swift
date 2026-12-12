import SwiftUI
import BoopCore
import BoopDesign

extension ChatPreferences.Personality {
    var title: String {
        switch self {
        case .default: "Atlas saját hangja"; case .supportive: "Támogató"; case .factual: "Tárgyszerű"
        case .data: "Adatmániás"; case .strict: "Szigorú edző"
        }
    }
    var line: String {
        switch self {
        case .default: "Kedves, de egyenes"; case .supportive: "Biztat, a jót is észreveszi"
        case .factual: "Röviden, kertelés nélkül"; case .data: "Számokkal és összefüggésekkel"
        case .strict: "Számon kér, nem enged el"
        }
    }
}

/// Boop's settings for the chat (spike round 3): personality, how answers show, what Boop sees.
struct ChatSettingsSheet: View {
    let preferences: ChatPreferences
    let onSave: (ChatPreferences) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 8) {
                    VKBoopFace(size: 72).padding(.top, 10)
                    Text("Atlas").font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                    Text("A társad, aki ismeri a napjaidat.").font(.subheadline).foregroundStyle(VK.ink2)
                }
                .frame(maxWidth: .infinity)
                section("Amit tudok rólad")
                TudasEntryRow()
                section("Személyiség")
                VStack(spacing: 0) {
                    ForEach(ChatPreferences.Personality.allCases, id: \.self) { p in
                        Button { var n = preferences; n.personality = p; onSave(n) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.title).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                                    Text(p.line).font(.footnote).foregroundStyle(VK.ink2)
                                }
                                Spacer()
                                if p == preferences.personality {
                                    Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(VK.terheles)
                                }
                            }
                            .padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(p == preferences.personality ? .isSelected : [])
                    }
                }
                .background { VKCardBackground(radius: 20) }
                section("A válaszok")
                VStack(spacing: 0) {
                    toggle("Lépések kinyitva", "Alapból látszik, minek nézett utána", \.stepsOpen)
                    toggle("Javasolt folytatások", "Rövid kérdések a válasz után", \.followUps)
                }
                .background { VKCardBackground(radius: 20) }
                section("Amit Atlas lát")
                VStack(spacing: 0) {
                    info("calendar", VK.regen, "Naptár", "Az iPhone naptáraiból, csak olvasva")
                    info("heart.fill", VK.worse, "Apple Health", "Alvás, pulzus, lépések, edzések")
                }
                .background { VKCardBackground(radius: 20) }
            }
            .padding(20)
        }
        .background(VK.ground.ignoresSafeArea())
    }

    private func section(_ title: String) -> some View {
        Text(title).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3).padding(.top, 6).accessibilityAddTraits(.isHeader)
    }

    private func toggle(_ title: String, _ sub: String, _ key: WritableKeyPath<ChatPreferences, Bool>) -> some View {
        Toggle(isOn: Binding(get: { preferences[keyPath: key] }, set: { var n = preferences; n[keyPath: key] = $0; onSave(n) })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                Text(sub).font(.footnote).foregroundStyle(VK.ink2)
            }
        }
        .tint(VK.regen).padding(.horizontal, 16).padding(.vertical, 12)
    }

    private func info(_ icon: String, _ hue: Color, _ title: String, _ sub: String) -> some View {
        HStack(spacing: 12) {
            VKGlyphDisc(icon: icon, hue: hue, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                Text(sub).font(.footnote).foregroundStyle(VK.ink2)
            }
            Spacer()
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}
