import SwiftUI
import BoopCore
import BoopDesign

/// **Atlas's chat settings in Porcelán** (`mezo-r36n9.421.15`): `ChatSettingsSheet`'s rows, unchanged in what they do —
/// „Mit tud rólam Atlas" (the old Tudás screen, until its own run), the personality, how answers show, what Atlas sees.
/// No main page, so no area hue (`kanon.md` §9): white trays on the shared ground, the action colour for the chosen.
struct PChatSettingsSheet: View {
    let preferences: ChatPreferences
    let onSave: (ChatPreferences) -> Void
    @Environment(TudasStore.self) private var tudas: TudasStore?
    @Environment(\.dismiss) private var dismiss
    @State private var tudasOpen = false

    var body: some View {
        PCSheetPage("Atlas", scene: "beszelget", onClose: { dismiss() }) {
            if tudas != nil {
                PCTray {
                    Button { tudasOpen = true } label: {
                        PCShelfRow(symbol: "brain", title: "Mit tud rólam Atlas", line: "Amit megjegyeztem rólad, és hol használom",
                                   opens: true)
                    }
                    .buttonStyle(PCPress(tick: false))
                }
            }
            group("Személyiség") {
                PCTray {
                    ForEach(Array(ChatPreferences.Personality.allCases.enumerated()), id: \.element) { i, p in
                        if i > 0 { PCRule() }
                        personality(p)
                    }
                }
            }
            group("A válaszok") {
                PCTray {
                    PCSwitchRow("Lépések kinyitva", line: "Alapból látszik, minek nézett utána", isOn: binding(\.stepsOpen))
                    PCRule()
                    PCSwitchRow("Javasolt folytatások", line: "Rövid kérdések a válasz után", isOn: binding(\.followUps))
                }
            }
            group("Amit Atlas lát") {
                PCWell(padding: 0) {
                    VStack(spacing: 0) {
                        info("calendar", .recovery, "Naptár", "Az iPhone naptáraiból, csak olvasva")
                        PCRule()
                        info("heart.fill", .load, "Apple Health", "Alvás, pulzus, lépések, edzések")
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .fullScreenCover(isPresented: $tudasOpen) { TudasScreen() }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func personality(_ p: ChatPreferences.Personality) -> some View {
        let chosen = p == preferences.personality
        return Button { var n = preferences; n.personality = p; onSave(n) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.porcelainTitle).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text(p.line).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if chosen {
                    Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(PC.onAction)
                        .frame(width: 26, height: 26).background(Circle().fill(PC.action))
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .frame(minHeight: 56)
            .background { if chosen { PCPressed(radius: 18).padding(.horizontal, 6) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func binding(_ key: WritableKeyPath<ChatPreferences, Bool>) -> Binding<Bool> {
        Binding(get: { preferences[keyPath: key] }, set: { var n = preferences; n[keyPath: key] = $0; onSave(n) })
    }

    /// Read, never tapped: a row in the well with the source's own hue on its mark.
    private func info(_ symbol: String, _ hue: PCHue, _ title: String, _ line: String) -> some View {
        PCShelfRow(symbol: symbol, hue: hue, title: title, line: line)
            .accessibilityElement(children: .combine)
    }
}

extension ChatPreferences.Personality {
    /// The new look's name for the default voice (the old screen keeps „Boop saját hangja").
    var porcelainTitle: String { self == .default ? "Atlas saját hangja" : title }
}
