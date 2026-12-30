import SwiftUI
import UIKit
import BoopCore
import BoopDesign

/// The captures still in the owner's hands (decision 9), above the day: waiting for the net with their values, failed
/// with *Újra*, and — the point of it all — drafts Boop computed later, as a card that asks for one tap. Nothing here
/// is a saved meal until he taps *Mentem*.
struct PendingMealCards: View {
    let store: EtelStore
    let onSave: (PendingDraft) -> Void
    let onEdit: (PendingDraft) -> Void
    let onRetry: (PendingDraft) -> Void
    let onDiscard: (PendingDraft) -> Void
    let onRetryPhoto: (PendingDraft) -> Void
    @State private var discarding: PendingDraft?

    var body: some View {
        ForEach(store.pending) { card in
            VStack(alignment: .leading, spacing: 0) {
                if let image = store.pendingPhotos[card.id] { NKCardPhoto(Image(uiImage: image), hue: .fuel, height: 120) }
                VStack(alignment: .leading, spacing: 12) {
                    header(card)
                    if let title = headline(card) { Text(title).nkFont(18, design: .serif).foregroundStyle(VK.fg).fixedSize(horizontal: false, vertical: true) }
                    if case .ready(let d) = card.state {
                        let t = d.total
                        HStack(spacing: 10) {
                            VKMacroChip(macro: .kcal, amount: t.kcal, iconSize: 14, capsule: false)
                            VKMacroChip(macro: .protein, amount: t.p, iconSize: 14, capsule: false)
                            VKMacroChip(macro: .carbs, amount: t.c, iconSize: 14, capsule: false)
                            VKMacroChip(macro: .fat, amount: t.f, iconSize: 14, capsule: false)
                        }
                        if let notice = draftNotice(d) { Text(notice).nkFont(13).foregroundStyle(.etelSoft).fixedSize(horizontal: false, vertical: true) }
                    }
                    if case .failed(let why) = card.state {
                        Text(why).nkFont(13).foregroundStyle(.etelSoft).fixedSize(horizontal: false, vertical: true)
                    }
                    Text(pendingCardLine(card)).nkFont(14).lineSpacing(2).foregroundStyle(VK.fg.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                    if case .waiting = card.state { OfflineChip() }
                    actions(card)
                }
                .padding(18)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .nkGlass(22)
            .accessibilityElement(children: .contain)
        }
        .confirmationDialog("Biztosan elveted? A kártya és a fotó véglegesen törlődik.",
                            isPresented: Binding(get: { discarding != nil }, set: { if !$0 { discarding = nil } }), titleVisibility: .visible) {
            PCSystemButton("Elvetem", role: .destructive) { if let c = discarding { onDiscard(c) }; discarding = nil }
            PCSystemButton("Mégsem", role: .cancel) { discarding = nil }
        }
    }

    private func header(_ card: PendingDraft) -> some View {
        let f = DateFormatter(); f.dateFormat = "MMM d. HH:mm"; f.locale = Locale(identifier: "hu_HU")
        let label: String = switch card.state { case .waiting: "A TELEFONON VAN"; case .failed: "NEM SIKERÜLT ELKÜLDENI"; case .ready: "JÓVÁHAGYÁSRA VÁR"; case .photoWaiting: "A FOTÓ MÉG A TELEFONON VAN" }
        return HStack(spacing: 8) {
            Text("\(label) · \(f.string(from: card.capturedAt))").nkFont(11, design: .monospaced).foregroundStyle(.etelSoft)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    private func headline(_ card: PendingDraft) -> String? {
        switch card.state {
        case .ready(let d): draftTitle(d)
        case .waiting, .failed, .photoWaiting:
            if let t = card.text, !t.isEmpty { t } else { card.hasPhoto ? "Fotó az étkezésről" : "Étkezés" }
        }
    }

    @ViewBuilder private func actions(_ card: PendingDraft) -> some View {
        HStack(spacing: 8) {
            switch card.state {
            case .ready:
                // A card too old for the server cannot be saved by one tap: it opens for a look (dated today).
                if card.isTooOld(now: BoopClock.now(), calendar: .current) {
                    pill("Átnézem", primary: true) { onEdit(card) }
                } else {
                    pill("Mentem", primary: true) { onSave(card) }
                    pill("Átnézem", primary: false) { onEdit(card) }
                }
                pill("Elvetem", primary: false) { discarding = card }
            case .failed:
                // "Újra" would be a dead button for a capture older than a week; looking it over always works.
                if card.isTooOld(now: BoopClock.now(), calendar: .current) {
                    pill("Átnézem", primary: true) { onEdit(card) }
                } else {
                    pill("Újra", primary: true) { onRetry(card) }
                    pill("Átnézem", primary: false) { onEdit(card) }
                }
                pill("Elvetem", primary: false) { discarding = card }
            case .waiting:
                pill("Elvetem", primary: false) { discarding = card }
            case .photoWaiting:
                pill("Újra", primary: true) { onRetryPhoto(card) }
                pill("Elvetem", primary: false) { discarding = card }
            }
            Spacer(minLength: 0)
        }
    }

    private func pill(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).nkFont(14, primary ? .semibold : .regular).lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(primary ? NK.ground : VK.fg.opacity(0.85))
                .padding(.horizontal, 16).frame(minHeight: 38)
                .background(Capsule().fill(primary ? VK.fg.opacity(0.95) : VK.fg.opacity(0.1)))
        }
        .buttonStyle(PCPlain())
    }
}
