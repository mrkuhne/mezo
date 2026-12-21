import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the Edzés room's subpages and the sheets the running player opens (Átépítés 17 · Edzés aloldalai,
// `mezo-r36n9.421.43`). Same room as the Edzés page and the player (row 18, #296): the rose hue (`PKozben.hue`), the
// record's gold only for a real record, white raised trays, one tinted lead card a screen. Every face here is an
// extension of the old type (or a struct the old type hands its own state to): one model, one store, one write each.

enum PAloldal {
    static let hue = PKozben.hue
}

extension View {
    /// The look's own sheet frame when the switch is on, today's otherwise. The callers that wrap one of these sheets in
    /// `vkSheetStyle` use this instead, so the outer frame and the face inside never disagree.
    @ViewBuilder func edzesSheetStyle(_ detents: Set<PresentationDetent> = [.medium, .large]) -> some View {
        if PorcelanLook.on { pcSheetStyle(detents).environment(\.pcSkin, .edzes) } else { vkSheetStyle(detents) }
    }
}

/// The thing a sheet is about (the exercise's name), the quiet rose line under the title, as on the player's sheets.
struct PAloldalOwner: View {
    let text: String
    var body: some View {
        Text(text).font(PCFont.bodyStrong).foregroundStyle(PAloldal.hue.text)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, -10)
    }
}

/// One quiet sentence and a short raised „Újra" beside it: the canon's retry row (load failed, save failed).
struct PAloldalRetry: View {
    let text: String
    var label = "Újra"
    let action: () -> Void
    var body: some View {
        PCWell {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { line; Spacer(minLength: 4); button }
                VStack(alignment: .leading, spacing: 8) { line; button }
            }
        }
    }
    private var line: some View {
        Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
    }
    private var button: some View {
        Button(action: action) {
            Text(label).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink)
                .padding(.horizontal, 16).frame(minHeight: 40)
                .background { PCRaised(radius: 20) }
                .frame(minHeight: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
    }
}

/// A short raised capsule with a word, for the few actions that need their word (a video's „Megnyitás kint").
struct PAloldalPill: View {
    let title: String
    var symbol: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { PCSymbol(symbol).font(.footnote.weight(.semibold)).accessibilityHidden(true) }
                Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .lineLimit(1...2).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(PC.ink)
            .padding(.horizontal, 16).padding(.vertical, 6).frame(minHeight: 40)
            .background { PCRaised(radius: 20) }
            .frame(minHeight: 44)
            .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
    }
}
