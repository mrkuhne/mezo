import SwiftUI
import BoopCore
import BoopDesign

/// „Tényezők" in Atlas · Zúzmara (mezo-r36n9.439, after the Codex mockup): every quality factor of the day as a small
/// tile — its drawn object, its points in a chip, its name — tinted green when it lifted the score and in the watch
/// colour when it pulled it down; a factor without data today stays listed, quiet. A filter (Összes · Pozitív ·
/// Levonás · Nincs adat) narrows the grid. Each tile opens the factor's page; the day's value line is read by
/// VoiceOver (the factor page shows it).
struct ZMEtelFactorGrid: View {
    /// Every factor in list order (`KVFactor.all`).
    let factors: [KVFactor]
    let onTap: (KVFactor) -> Void
    @State private var filter = 0
    @Environment(\.dynamicTypeSize) private var type

    private var shown: [KVFactor] {
        switch filter {
        case 1: factors.filter { $0.hasData && $0.points > 0 }
        case 2: factors.filter { $0.hasData && $0.points < 0 }
        case 3: factors.filter { !$0.hasData }
        default: factors
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: ZM.gap) {
            ZMSectionHead("Tényezők")
            ZMSegment(["Összes", "Pozitív", "Levonás", "Nincs adat"], selection: $filter)
                .accessibilityLabel("Szűrés")
            if shown.isEmpty {
                Text(filter == 2 ? "Ma semmi nem vont le." : filter == 3 ? "Minden tényezőhöz van adat." : "Ma még nincs ilyen tényező.")
                    .font(.subheadline).foregroundStyle(ZM.ink2).padding(.vertical, 8)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: ZM.gap, alignment: .top),
                                         count: type.isAccessibilitySize ? 1 : 2),
                          spacing: ZM.gap) {
                    ForEach(shown) { f in
                        Button { onTap(f) } label: { ZMEtelFactorTile(factor: f) }
                            .buttonStyle(ZMPressStyle())
                            .accessibilityHint("Megnyitja a tényező oldalát")
                    }
                }
            }
        }
        .animation(ZMMotion.component, value: filter)
    }
}

struct ZMEtelFactorTile: View {
    let factor: KVFactor
    @Environment(\.colorScheme) private var scheme

    /// Toward the goal green, away from it the watch colour, neutral without data or at zero.
    private var tone: Color? {
        guard factor.hasData else { return nil }
        let v = factor.points.rounded()
        return v > 0 ? ZM.good : (v < 0 ? ZM.watch : nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                ZMFoodView(Self.art(factor.key), size: 46, shadow: false)
                    .opacity(factor.hasData ? 1 : 0.45)
                    .saturation(factor.hasData ? 1 : 0.2)
                Spacer(minLength: 4)
                Text(points).font(.footnote.weight(.bold)).monospacedDigit()
                    .foregroundStyle(tone ?? ZM.ink3)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(Capsule().fill((tone ?? ZM.ink3).opacity(scheme == .dark ? 0.22 : 0.14)))
            }
            Spacer(minLength: 0)
            Text(factor.name).font(.subheadline.weight(.semibold)).foregroundStyle(factor.hasData ? ZM.ink : ZM.ink2)
                .multilineTextAlignment(.leading).lineLimit(3).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 98, alignment: .topLeading)
        .background {
            ZStack {
                ZMSurface(.milk, radius: ZM.radiusSmall)
                if let tone {
                    RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous)
                        .fill(LinearGradient(colors: [tone.opacity(0.16), tone.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous).strokeBorder(tone.opacity(0.22), lineWidth: 1)
                }
            }
        }
        .contentShape(.rect(cornerRadius: ZM.radiusSmall))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(factor.name), \(spoken)" + (factor.isLimit ? ", határ" : "") + ". \(factor.note)")
        .accessibilityAddTraits(.isButton)
    }

    private var points: String {
        guard factor.hasData else { return "–" }
        let v = factor.points.rounded()
        return v > 0 ? "+\(Int(v))" : (v < 0 ? "−\(Int(abs(v)))" : "0")
    }
    private var spoken: String {
        guard factor.hasData else { return "nincs adat" }
        let v = Int(factor.points.rounded())
        return v > 0 ? "plusz \(v) pont" : (v < 0 ? "mínusz \(abs(v)) pont" : "0 pont")
    }

    /// Each factor its drawn object.
    static func art(_ key: String) -> ZMFood {
        switch key {
        case "fiber": .leaf
        case "plants": .salad
        case "legumes": .nuts
        case "unprocessed": .apple
        case "protein": .drumstick
        case "protein-spread": .egg
        case "post-workout": .drink
        case "macro-balance": .bowl
        case "water": .water
        case "regularity": .clock
        case "veg-fruit": .carrot
        case "wholegrain": .oats
        case "omega3": .fish
        case "micros": .blueberries
        case "sugar": .sugar
        case "salt": .salt
        case "satfat": .cheese
        case "upf": .box
        case "glucose-spike": .peak
        case "late-eating": .moon
        case "alcohol": .wine
        case "sensitivity": .pill
        case "processed-meat": .sausage
        case "fried": .fries
        default: .bowl
        }
    }
}
