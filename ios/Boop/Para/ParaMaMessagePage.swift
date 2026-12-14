import SwiftUI
import BoopCore
import BoopDesign

// **Atlas's message on Ma** — the Ma page shows only a small glass row (icon and the word "Atlas"); the whole message
// (title, text, the way into the conversation, yesterday's note) lives on its own page behind it.

/// The small row on Ma: a message icon and "Atlas". Tapping it opens the message page.
struct ParaMaMessageRow: View {
    let title: String
    let onOpen: () -> Void

    var body: some View {
        PRTile(.glass, padding: 14, openLabel: "Atlas üzenete: \(title)", onOpen: onOpen) {
            HStack(spacing: 12) {
                Image(systemName: "text.bubble").font(.system(size: 20, weight: .light)).foregroundStyle(PR.ink)
                Text("Atlas").font(.prHeadline).foregroundStyle(PR.ink)
                Spacer(minLength: 0)
            }
            .frame(minHeight: PR.touch - 14)
            .padding(.trailing, 46)
            .accessibilityHidden(true)
        }
    }
}

/// The page behind it: the whole message exactly as it was on Ma.
struct ParaMaMessagePage: View {
    let title: String
    let text: String
    let time: String?
    var today = true
    var yesterday: String?
    let onYesterday: () -> Void
    let onChat: () -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            PRGround().ignoresSafeArea()
            ScrollView {
                ParaMaMessage(title: title, text: text, time: time, today: today, yesterday: yesterday,
                              onYesterday: onYesterday, lines: 400, onOpen: onChat)
                    .padding(.horizontal, 16).padding(.top, 64).padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            PRRoundButton("xmark", label: "Bezárás", action: onClose).padding(.top, 12).padding(.trailing, 16)
        }
    }
}
