import SwiftUI
import BoopCore
import BoopDesign

/// **A room that has nothing to show yet** (not connected, syncing, learning, offline, loading, a failed brief), in
/// Atlas · Porcelán. It began as the Edzés tab's wait page (`mezo-r36n9.438`); since the Zárás (Z2,
/// `mezo-r36n9.421.76`) every room the old container still hosts wears it: Edzés, Alvás, Sport. One-row header (back
/// where the room has one, the settings), the still dial with the state's word, the words, the one action, then the
/// Health row and the calendar note.
struct PRoomWaiting<Extra: View>: View {
    let tab: PCTab
    let copy: NapCopy
    let progress: Double?
    let offline: Bool
    let onHome: (() -> Void)?
    let onAction: () -> Void
    let extra: Extra
    @Environment(\.openAccount) private var openAccount

    init(tab: PCTab, copy: NapCopy, progress: Double?, offline: Bool, onHome: (() -> Void)?, onAction: @escaping () -> Void,
         @ViewBuilder extra: () -> Extra) {
        self.tab = tab; self.copy = copy; self.progress = progress; self.offline = offline; self.onHome = onHome
        self.onAction = onAction; self.extra = extra()
    }

    /// The state whose mark is the tick: nothing is missing, only the morning.
    static func done(_ copy: NapCopy) -> Bool { copy.orb == "✓" }

    var body: some View {
        PCPage(tab: tab, lean: .pale) {
            HStack(spacing: 8) {
                if let onHome { PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onHome) }
                PCWordmark()
                Spacer(minLength: 8)
                PCRoundButton("gearshape.fill", label: "Beállítások", size: 40, action: openAccount)
            }
            .frame(height: 48)
        } content: {
            VStack(spacing: 14) {
                // „✓" (everything is there) is a full ring with the tick; a state without a number is told by the words
                PCDial(value: Self.done(copy) ? 100 : progress.map { $0 * 100 }, max: 100, hue: .neutral, size: 150,
                       valueText: copy.orb == "–" || copy.orb.isEmpty ? nil : copy.orb, unit: copy.orbCaption,
                       accessibilityName: copy.orbCaption ?? "Állapot")
                    .opacity(offline ? 0.6 : 1)
                    .accessibilityHidden(progress == nil)
                Text(vkSentence(copy.caps)).pcLabel(PC.ink2)
                Text(copy.title).font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(copy.sentence).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let action = copy.action {
                    PCPrimaryButton(action, compact: true, action: onAction).padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(PC.tilePadding + 4)
            .pcCard(padding: PC.tilePadding + 4) { PCRaised(floating: true) }
            extra
        }
    }
}

/// The Health row under a waiting room, in Porcelán: connected, it reports what arrived and refreshes on a tap; not
/// connected, it opens the connect flow. The same facts and the same two actions as `ConnectCard`'s old face.
struct PConnectRow: View {
    let link: HealthLink
    let onConnect: () -> Void

    var body: some View {
        Button { if link.connected { Task { await link.syncNow() } } else { onConnect() } } label: {
            PCTile(padding: 0) {
                HStack(spacing: 12) {
                    PCGlyphSeat("heart.fill", hue: .load, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Self.title(connected: link.connected)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        // one line per fact: a problem is said in words and in the warning ink
                        ForEach(ConnectCard.tags(link), id: \.self) { tag in
                            Text(tag.text).font(PCFont.footnote).foregroundStyle(tag.warn ? PC.worseText : PC.ink3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 8)
                    if !link.connected {
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(link.connected ? "Most frissítem" : "")
    }

    static func title(connected: Bool) -> String {
        connected ? "Beérkezett adatok" : "Kössük össze az Egészséget és a naptárat"
    }
}

/// A quiet note under a waiting room (the empty calendar): a reading, so it is pressed in.
struct PRoomNote: View {
    let symbol: String
    let title: String
    let line: String
    var body: some View {
        PCWell(padding: 0) { PCShelfRow(symbol: symbol, title: title, line: line) }
            .accessibilityElement(children: .combine)
    }
}
