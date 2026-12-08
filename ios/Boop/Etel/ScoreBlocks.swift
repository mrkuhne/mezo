import SwiftUI
import BoopCore
import BoopDesign

// The blocks of a score, shared by the recipe's page and the logged meal's page (mezo-r36n9.227): the hero with its
// rosette, the dimension tiles, and one row of an ingredient list. They draw `DimensionEntry` rows, so a dimension the
// score does not have still gets its tile. Étel colours (decision #140).

/// The short tile name and glyph of each dimension.
enum ScoreDimensionLook {
    static func short(_ e: DimensionEntry) -> String {
        ["macro": "Makró", "micro": "Rost", "who": "Só, cukor", "fat_quality": "Zsír", "nova": "Feldolgozás",
         "plant_diversity": "Növények", "energy_density": "Sűrűség", "portion": "Adag", "context": "Napi helyzet"][e.id] ?? e.name
    }
    static func glyph(_ id: String) -> String {
        ["macro": "bowl-cream", "micro": "leaf-sage", "who": "drop-sky", "fat_quality": "honey-sun", "nova": "spark-sage",
         "plant_diversity": "leaf-sage", "energy_density": "bolt-sun", "portion": "plate-deep", "context": "clock-ink"][id] ?? "spark-sage"
    }
    /// The Kaja hand-drawn 3D picture for a dimension (asset `kaja-<name>`), used where the room wears the Kaja glass.
    static func art(_ id: String) -> String? {
        ["macro": "kaja-macro-balance", "micro": "kaja-fiber", "who": "kaja-salt", "fat_quality": "kaja-satfat",
         "nova": "kaja-unprocessed", "plant_diversity": "kaja-plants", "energy_density": "kaja-meal-snack",
         "portion": "kaja-meal-main", "context": "kaja-regularity"][id]
    }
}

/// What VoiceOver reads on a tile: the app's own name, then the points or „nincs adat".
func scoreTileLabel(_ e: DimensionEntry, isWeak: Bool, isStrong: Bool) -> String {
    "\(e.name), \(e.points.map(String.init) ?? "nincs adat")\(isWeak ? ", leggyengébb" : isStrong ? ", legerősebb" : "")"
}

/// „BOOP ÉRTÉKELÉSE": the rosette beside the verdict and how reliable it is, then the page's own `extra` lines.
struct ScoreHeroCard<Extra: View>: View {
    let entries: [DimensionEntry]
    let score: Int?
    let verdict: String
    /// 0…1; nil = the score came without an envelope, so there is nothing to say about its reliability.
    let confidence: Double?
    let trailing: String
    let rosetteLabel: String
    @ViewBuilder let extra: Extra

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
        EtelSheetCard(label: "BOOP ÉRTÉKELÉSE", trailing: trailing) {
            layout {
                Rosette(entries: entries, score: score, label: rosetteLabel).frame(width: 128, height: 128)
                VStack(alignment: .leading, spacing: 10) {
                    Text(verdict).nkFont(19, design: .serif).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    if let confidence { reliability(confidence) }
                }
            }
            extra
        }
    }

    private func reliability(_ confidence: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ScoreBar(fraction: confidence, color: .white.opacity(0.55), height: 5)
            Text("Megbízhatóság \(Int((confidence * 100).rounded()))% · \(entries.filter { $0.points != nil }.count) / \(entries.count) szempont")
                .nkFont(11.5).foregroundStyle(.etelSoft)
        }
    }
}

/// „MIBŐL ÁLL ÖSSZE": one tile per dimension, four in a row (two at the accessibility text sizes). Every tile opens its
/// drawer, one without data too.
struct ScoreTilesCard: View {
    let entries: [DimensionEntry]
    let weakest: String?
    let strongest: String?
    let onOpen: (DimensionEntry) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.nkRoomLook) private var look

    var body: some View {
        let perRow = typeSize.isAccessibilitySize ? 2 : 4
        let rows = stride(from: 0, to: entries.count, by: perRow).map { Array(entries[$0..<min($0 + perRow, entries.count)]) }
        EtelSheetCard(label: "MIBŐL ÁLL ÖSSZE") {
            VStack(spacing: 10) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(row) { tile($0, isWeak: $0.id == weakest, isStrong: $0.id == strongest) }
                        ForEach(0..<(perRow - row.count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity) }
                    }
                }
            }
            Text("Koppints egy szempontra, és részletesen elmondom, miért annyi.").nkFont(12).foregroundStyle(.etelSoft)
        }
    }

    private func tile(_ e: DimensionEntry, isWeak: Bool, isStrong: Bool) -> some View {
        let c = EtelPalette.dimension(e.id)
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button { onOpen(e) } label: {
            VStack(spacing: 6) {
                if look.card?.shine == true, let art = ScoreDimensionLook.art(e.id), UIImage(named: art) != nil {
                    Image(art).resizable().scaledToFit().frame(width: 38, height: 38).accessibilityHidden(true)
                } else {
                    ZStack {
                        Circle().fill(c.opacity(0.18)).frame(width: 34, height: 34)
                        NKGlyph(ScoreDimensionLook.glyph(e.id), c, size: 17)
                    }
                }
                Text(e.points.map(String.init) ?? "—").font(.custom(Lagy.outfitFamily, size: 19).weight(.medium)).foregroundStyle(.white)
                ScoreBar(fraction: Double(e.points ?? 0) / 100, color: c, height: 4).padding(.horizontal, 6)
                Text(ScoreDimensionLook.short(e)).nkFont(10).foregroundStyle(.etelSoft).lineLimit(2)
                    .multilineTextAlignment(.center).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 10).frame(maxWidth: .infinity)
            .background(shape.fill(.white.opacity(0.04)))
            .overlay(alignment: .topTrailing) {
                if isWeak { Circle().fill(EtelPalette.amber).frame(width: 8, height: 8).padding(7) }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(scoreTileLabel(e, isWeak: isWeak, isStrong: isStrong))
        .accessibilityHint("Megnyitja a részleteket")
    }
}

/// One line of an ingredient list: the name, its amount, and an optional quiet line under the amount.
struct EtelIngredientRow: View {
    let name: String
    let amount: String
    var detail: String? = nil
    /// The amount goes under the name (the meal page at the accessibility text sizes); the recipe page keeps one line.
    var stacked: Bool = false

    var body: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                             : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(Hue.fuel.glow.opacity(0.7)).frame(width: 5, height: 5).offset(y: -3)
            layout {
                Text(name).nkFont(15).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                if !stacked { Spacer(minLength: 6) }
                VStack(alignment: stacked ? .leading : .trailing, spacing: 1) {
                    Text(amount).font(.custom(Lagy.outfitFamily, size: 15).weight(.medium)).foregroundStyle(.white.opacity(0.85))
                        .monospacedDigit()
                    if let detail { Text(detail).nkFont(11.5).foregroundStyle(.etelSoft) }
                }
            }
            if stacked { Spacer(minLength: 0) }
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }
}

/// A thin rounded bar filled to `fraction`.
struct ScoreBar: View {
    let fraction: Double
    let color: Color
    var height: CGFloat = 6
    var body: some View {
        Capsule().fill(.white.opacity(0.1)).frame(height: height)
            .overlay(alignment: .leading) {
                GeometryReader { g in Capsule().fill(color).frame(width: g.size.width * min(1, max(0, fraction))) }
            }
    }
}

/// One petal per dimension: length = its points, each in its dimension's colour, one without points a faint stub; the
/// score in the centre („—" when there is none). `label` is the whole VoiceOver text.
struct Rosette: View {
    let entries: [DimensionEntry]
    let score: Int?
    let label: String
    var body: some View {
        GeometryReader { g in
            let c = CGPoint(x: g.size.width / 2, y: g.size.height / 2)
            let r = min(g.size.width, g.size.height) / 2
            ZStack {
                Circle().stroke(.white.opacity(0.08), lineWidth: 1).frame(width: r * 2, height: r * 2)
                ForEach(Array(entries.enumerated()), id: \.offset) { i, d in
                    let angle = Angle.degrees(Double(i) / Double(max(entries.count, 1)) * 360 - 90)
                    let len = r * (0.3 + 0.7 * Double(d.points ?? 0) / 100)
                    let col = EtelPalette.dimension(d.id)
                    Petal()
                        .fill(d.points == nil ? AnyShapeStyle(Color.white.opacity(0.08))
                              : AnyShapeStyle(LinearGradient(colors: [col.opacity(0.35), col], startPoint: .bottom, endPoint: .top)))
                        .frame(width: r * 0.42, height: len)
                        .offset(y: -len / 2)
                        .rotationEffect(angle + .degrees(90))
                        .position(c)
                }
                Circle().fill(NK.ground).frame(width: r * 0.7, height: r * 0.7)
                // the disc is a fixed 128 pt drawing: the number stays inside it (VoiceOver reads it from the label)
                Text(score.map(String.init) ?? "—").font(.custom(Lagy.outfitFamily, size: 30, relativeTo: .title).weight(.light)).foregroundStyle(.white)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
        }
        .accessibilityElement().accessibilityLabel(label)
    }
}

private struct Petal: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.minY), control: CGPoint(x: rect.minX - rect.width * 0.1, y: rect.minY + rect.height * 0.25))
        p.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.maxY), control: CGPoint(x: rect.maxX + rect.width * 0.1, y: rect.minY + rect.height * 0.25))
        return p
    }
}
