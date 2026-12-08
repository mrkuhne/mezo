import SwiftUI
import BoopCore
import BoopDesign

/// Sport → Napló (`mezo-r36n9.205`, spec §5.4): the last four weeks in one hero (sessions, average effort, shoulder,
/// the effort line of the last sessions) and every logged session as a card — a tap opens its correction. A log still
/// waiting on the phone (no net yet) shows as „a telefonon vár" and cannot be corrected until it reaches the server.
struct SportNaplo: View {
    let sessions: [SportSessionRecord]
    let pending: [SportSessionPayload]
    let today: String
    let offline: Bool
    let ageText: String?
    let edit: (SportSessionRecord) -> Void
    let log: () -> Void

    /// Outbox logs the server's list does not have yet.
    private var waiting: [SportSessionPayload] {
        pending.filter { p in !sessions.contains { $0.date == p.date && $0.time == p.time && $0.kind == SportKind(wire: p.sport) } }
    }

    var body: some View {
        if offline {
            VStack(alignment: .leading, spacing: 8) {
                VKOfflineChip("Nincs net — a legutóbb látott naplót mutatom. Javítani és törölni kapcsolattal tudsz.")
                if let ageText { Text(vkSentence(ageText)).font(.footnote).foregroundStyle(VK.ink3).padding(.horizontal, 4) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
        if sessions.isEmpty && waiting.isEmpty {
            empty
        } else {
            if !sessions.isEmpty { hero(sportJournalHero(sessions, today: today)) }
            ForEach(Array(waiting.enumerated()), id: \.offset) { _, p in waitingCard(p) }
            ForEach(sessions) { s in
                let c = sportJournalCard(s)
                Button { edit(s) } label: { card(c) }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(c.accessibility)
                    .accessibilityHint("Javítás vagy törlés")
                    .accessibilityAddTraits(.isButton)
            }
        }
    }

    // MARK: - Hero

    private func hero(_ h: SportJournalHero) -> some View {
        VKTintCard(hue: sportBlue, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Az elmúlt 4 hét").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                SportFigures(figures: h.figures)
                if h.rpeLine.count >= 2 {
                    SportSpark(values: h.rpeLine)
                        .frame(height: 54)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(h.lineLabel ?? "A megterhelés íve")
                }
                if let s = h.sentence {
                    Text(s).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - Cards

    private func card(_ c: SportJournalCard) -> some View {
        VKTintCard(hue: sportBlue, padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vkSentence(c.eyebrow)).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                        Text(c.title).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    }
                    Spacer()
                    if let load = c.load {
                        VStack(alignment: .trailing, spacing: 0) {
                            Text("\(load)").font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit()
                                .foregroundStyle(sportBlueLight).lineLimit(1).minimumScaleFactor(0.6)
                            Text("terhelés").font(.caption).foregroundStyle(VK.ink3)
                        }
                    }
                }
                if !c.chips.isEmpty {
                    NKFlowRow { ForEach(c.chips, id: \.self) { SportChipView(text: $0) } }
                }
                if let k = c.kcalLine { Text(k).font(.footnote).foregroundStyle(VK.ink2) }
                if let n = c.note {
                    Text(n).font(.subheadline).italic().foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .contentShape(Rectangle())
    }

    private func waitingCard(_ p: SportSessionPayload) -> some View {
        let kind = SportKind(wire: p.sport)
        let eyebrow = ([sportMonthDay(p.date), p.time].compactMap { $0 }).joined(separator: " · ")
        return VKTintCard(hue: sportBlue, padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(vkSentence(eyebrow)).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                Text(kind.name).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                HStack(spacing: 6) {
                    Image(systemName: "clock").font(.footnote).foregroundStyle(VK.ink3).accessibilityHidden(true)
                    Text("A telefonon vár — ha lesz net, elküldöm, utána javíthatod.").font(.footnote)
                        .foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .opacity(0.85)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.name), \(eyebrow.lowercased()), a telefonon vár, még nem ment el")
    }

    private var empty: some View {
        VKCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                VKGlyphDisc(icon: "sportscourt.fill", hue: sportBlue, size: 44)
                Text("Még nincs rögzített sportod").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Egy edzés vagy meccs után rögzítsd — itt látod majd az alkalmaidat, a megterhelést és azt, hogy bírta a vállad.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                VKButton("Sport rögzítése", action: log)
            }
        }
    }
}

/// The effort line: 1…10 mapped over the height, oldest left.
private struct SportSpark: View {
    let values: [Double]
    var body: some View {
        GeometryReader { g in
            let lo = max(1, (values.min() ?? 1) - 1), hi = min(10, (values.max() ?? 10) + 1)
            let span = max(1, hi - lo)
            let pt: (Int, Double) -> CGPoint = { i, v in
                CGPoint(x: g.size.width * CGFloat(i) / CGFloat(max(1, values.count - 1)),
                        y: g.size.height * (1 - CGFloat((v - lo) / span)))
            }
            ZStack {
                Path { p in
                    for (i, v) in values.enumerated() { i == 0 ? p.move(to: pt(i, v)) : p.addLine(to: pt(i, v)) }
                }
                .stroke(sportBlueLight, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .shadow(color: sportBlue.opacity(0.6), radius: 6)
                if let last = values.last {
                    Circle().fill(sportBlueLight).frame(width: 7, height: 7).position(pt(values.count - 1, last))
                }
            }
        }
    }
}
