import SwiftUI
import BoopCore
import BoopDesign

/// Captures Boop is still working on, or has finished and waits for one look (mezo-r36n9.303, approved spike
/// `spike/boop-etel-ai-naplozas`): *Boop elemzi* with a calm progress line, *Kész · jóváhagyásra vár* with *Megnézem*,
/// *Nem sikerült* with *Újra*, and a capture kept on the phone while there is no net. Nothing here is a saved meal.
struct KajaJobCards: View {
    let cards: [PendingDraft]
    let online: Bool
    let onAction: (PendingCardAction, PendingDraft) -> Void
    @State private var discarding: PendingDraft?

    var body: some View {
        VStack(spacing: VK.gap) {
            ForEach(cards) { card in
                KajaJobCard(card: card, online: online, onAction: { action in
                    if action == .discard { discarding = card } else { onAction(action, card) }
                })
            }
        }
        .confirmationDialog("Biztosan elveted? A kártya és a fotó véglegesen törlődik.",
                            isPresented: Binding(get: { discarding != nil }, set: { if !$0 { discarding = nil } }),
                            titleVisibility: .visible) {
            Button("Elvetem", role: .destructive) { if let c = discarding { onAction(.discard, c) }; discarding = nil }
            Button("Mégsem", role: .cancel) { discarding = nil }
        }
    }
}

private struct KajaJobCard: View {
    let card: PendingDraft
    let online: Bool
    let onAction: (PendingCardAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.subheadline.weight(.semibold)).foregroundStyle(VKHue.kaja.light)
                    .accessibilityHidden(true)
                Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                Spacer()
                Text(card.capturedAt, format: .dateTime.hour().minute()).font(.footnote).foregroundStyle(VK.ink3)
            }
            Text(kajaJobTitle(card)).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(kajaJobLine(card, online: online)).font(.subheadline).foregroundStyle(VK.ink3)
                .fixedSize(horizontal: false, vertical: true)
            switch card.state {
            case .waiting:
                if online { KajaJobProgress() }
            case .ready:
                HStack(spacing: 10) {
                    VKButton("Megnézem") { onAction(.edit) }
                    VKButton("Elvetem", primary: false) { onAction(.discard) }
                }
            case .failed:
                HStack(spacing: 10) {
                    VKButton("Újra") { onAction(.retry) }
                    VKButton("Elvetem", primary: false) { onAction(.discard) }
                }
            case .photoWaiting:
                VKButton("Fotó feltöltése") { onAction(.retryPhoto) }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass(radius: 22) }
        .vkTint(VKHue.kaja.strong, at: .topLeading, strength: 0.18)
        .accessibilityElement(children: .contain)
    }

    private var icon: String {
        switch card.state {
        case .waiting: online ? "sparkles" : "wifi.slash"
        case .ready: "checkmark.circle.fill"
        case .failed: "exclamationmark.triangle"
        case .photoWaiting: "photo"
        }
    }

    private var label: String {
        switch card.state {
        case .waiting: online ? "Boop elemzi" : "A telefonon van"
        case .ready: "Kész · jóváhagyásra vár"
        case .failed: "Nem sikerült"
        case .photoWaiting: "A fotó még a telefonon van"
        }
    }
}

/// The card's headline: the draft's own title once ready, else what he wrote, else what he sent.
func kajaJobTitle(_ card: PendingDraft) -> String {
    if case .ready(let d) = card.state { return draftTitle(d) }
    if let t = card.text, !t.isEmpty { return t }
    return card.hasPhoto ? "Fotó az étkezésről" : "Étkezés"
}

/// The line under the headline, per state.
func kajaJobLine(_ card: PendingDraft, online: Bool) -> String {
    switch card.state {
    case .waiting: online ? "Szólok, ha kész — addig mehetsz tovább." : "Nincs net — a telefonon van, elküldöm, amint lesz."
    case .ready(let d): kajaReadySummary(d)
    case .failed(let why): why
    case .photoWaiting: "Az étkezés elmentve, a fotó feltöltése még hátravan."
    }
}

/// „6 tétel · 512 kcal · egynél nem vagyok biztos".
func kajaReadySummary(_ d: MealDraft) -> String {
    var parts = ["\(d.items.count) tétel", "\(huInt(Int(d.total.kcal.rounded()))) kcal"]
    let unsure = d.items.filter(\.needsReview).count
    if unsure == 1 { parts.append("egynél nem vagyok biztos") } else if unsure > 1 { parts.append("\(unsure) tételnél nem vagyok biztos") }
    return parts.joined(separator: " · ")
}

/// A calm moving line while Boop works; a still line under reduced motion.
struct KajaJobProgress: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -0.4
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.08))
                Capsule().fill(LinearGradient(colors: [.white.opacity(0), .white.opacity(0.55), .white.opacity(0)],
                                              startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * 0.4)
                    .offset(x: reduceMotion ? geo.size.width * 0.3 : geo.size.width * phase)
            }
        }
        .frame(height: 4).clipShape(Capsule())
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: false)) { phase = 1.0 }
        }
        .accessibilityLabel("Boop elemzi az étkezést")
    }
}

/// The drawer that rises when an analysis is ready while he is in the app.
struct KajaReadyDrawer: View {
    let card: PendingDraft
    let onOpen: () -> Void
    let onLater: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(VKHue.kaja.light).accessibilityHidden(true)
                Text("Boop · kész").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            }
            Text("Kész a naplózás — megnézed?").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
            if case .ready(let d) = card.state {
                Text("\(etelSlotLabel(d.slot)) · \(draftTitle(d)) · \(kajaReadySummary(d)).")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                VKButton("Megnézem", action: onOpen)
                VKButton("Később", primary: false, action: onLater)
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
