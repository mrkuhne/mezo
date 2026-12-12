import SwiftUI
import BoopCore
import BoopDesign

/// „Miből jött össze" (`mezo-r36n9.288.21`): every signal's points, read as a sum from 70 to the score. A missing signal
/// is a pale row that says what is missing.
struct RegeneracioSumCard: View {
    let breakdown: Brief.Regeneracio
    let score: Int?
    let hue: VKHue
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The drawn icon of a row; a signal this app does not know yet gets the score's own.
    static func art(_ key: String) -> String {
        switch key {
        case "alvas": "ikon-sleep-time"
        case "pulzus": "ikon-heart-rate"
        case "terheles": "ikon-load"
        case "checkin": "ikon-checkin"
        case "kimelo": "ikon-bed"
        default: "ikon-recovery"
        }
    }

    static func pointsText(_ points: Int?) -> String {
        guard let points else { return "–" }
        return points > 0 ? "+\(points)" : points < 0 ? "−\(-points)" : "0"
    }

    var body: some View {
        VKCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                VKGlossCardHead(symbol: "sum", art: "ikon-recovery", hue: hue.light, title: "Miből jött össze",
                                trailing: "\(breakdown.possibleSignals) adatból \(breakdown.usedSignals)", arrow: false)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                ForEach(breakdown.contributors) { c in
                    Rectangle().fill(VK.hairline).frame(height: 1)
                    row(c)
                }
                if let score {
                    Rectangle().fill(VK.hairline).frame(height: 1)
                    HStack(alignment: .firstTextBaseline) {
                        Text("70-ről indul, ez egy átlagos jó nap").font(.footnote).foregroundStyle(VK.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Text("= \(score)").font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit()
                            .foregroundStyle(VK.ink).fixedSize()
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("70-ről indul, ez egy átlagos jó nap. Összesen \(score).")
                }
            }
        }
        .vkTint(hue.strong, at: .topLeading, strength: 0.20)
    }

    private func row(_ c: Brief.Regeneracio.Contributor) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        let points = c.points ?? 0
        return layout {
            VKGlossIcon(symbol: "circle", hue: hue.light, size: 18, art: Self.art(c.key)).frame(width: 34, height: 34)
                .opacity(c.points == nil ? 0.45 : 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(c.label).font(.body.weight(.semibold)).foregroundStyle(c.points == nil ? VK.ink2 : VK.ink)
                Text(c.detail).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if !stacked { Spacer(minLength: 8) }
            Text(Self.pointsText(c.points))
                .font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit().fixedSize()
                .foregroundStyle(c.points == nil ? VK.ink3 : points > 0 ? VK.better : points < 0 ? VK.worse : VK.ink2)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(c.spoken)
    }
}

/// Several signals off at once: one calm sentence from the server, never a medical claim.
struct RegeneracioWarningCard: View {
    let text: String
    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 8) {
                VKGlossCardHead(symbol: "exclamationmark.circle.fill", art: "ikon-ecg", hue: VK.worse, title: "Több jel egyszerre", arrow: false)
                Text(text).font(.body).foregroundStyle(VK.ink.opacity(0.88)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .vkTint(VK.worse, at: .topLeading, strength: 0.18)
        .accessibilityElement(children: .combine)
    }
}
