import SwiftUI
import BoopCore
import BoopDesign

/// „Melyik napot csinálod ma?" (mezo-r36n9.163, owner 2026-11-25): the week's open training days, the missed ones
/// first. A pick turns the Ma card into that day; „Indítás" then starts it with the usual briefing and player.
struct OtherDaySheet: View {
    let choices: [OtherDayChoice]
    let hue: Hue
    let onPick: (UUID) -> Void
    @Environment(\.dismiss) var dismissSheet

    var body: some View {
        // Átépítés 17: the Porcelán face (`Porcelan/EdzesAloldalak/PEdzesSettings.swift`).
        if PorcelanLook.on { porcelainFace } else { classicFace }
    }

    private var classicFace: some View {
        VKSheetFrame(tone: .terheles, eyebrow: "Másik nap", title: "Melyik napot csinálod ma?", scene: "naptar") {
            VKGlassCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(choices.enumerated()), id: \.element.id) { i, c in
                        if i > 0 { Rectangle().fill(VK.hairline).frame(height: 1) }
                        Button { onPick(c.id) } label: { row(c) }
                            .buttonStyle(.plain)
                            .frameProbe("other.\(c.title)")
                    }
                }
            }
            Text("A választott nap terve indul, a mai nap a héten nyitva marad — később ugyanitt megcsinálhatod.")
                .font(.footnote).foregroundStyle(VK.ink3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
        }
    }

    private func row(_ c: OtherDayChoice) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(vkSentence(c.weekday)) · \(c.when == .missed ? "kimaradt" : "később")")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(c.when == .missed ? VK.terheles2 : VK.ink3)
                Text(c.title).font(.headline).foregroundStyle(VK.ink).lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if !c.muscle.isEmpty {
                    Text(c.muscle).font(.subheadline).foregroundStyle(VK.ink2).lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                .foregroundStyle(VK.ink3).accessibilityHidden(true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Ma ezt a napot csinálod")
    }
}
