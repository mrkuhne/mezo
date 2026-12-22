import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// The shared parts of the Porcelán meal and recipe pages (row 14, `mezo-r36n9.421.45`), composed from the kit and the
// Étel page's own parts (`PEtelScoreSeal`, `PEtelMacroValue`). The pages wear the Étel page's honey; they have no
// character: the food photo is the picture (`kanon.md` §6).

/// A page pushed over the Étel page with doors in its head: back on the left, its round buttons on the right. The
/// page's name is the lead's title, never repeated in the head.
struct PEOPage<Trailing: View, Content: View>: View {
    /// The page opens with a photo behind its head: the shelf waits until the photo is scrolled away.
    var hasPhoto = false
    let onClose: () -> Void
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content

    @Environment(PCChromeState.self) private var chrome: PCChromeState?

    var body: some View {
        GeometryReader { geo in
            PCPage(tab: .etel, shelfAfter: hasPhoto ? PEOTop.photo - 40 : 6) {
                HStack(spacing: 8) {
                    PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: onClose)
                    Spacer(minLength: 8)
                    trailing
                }
                .frame(height: 48)
            } content: {
                content
            }
            .environment(\.peoStatusBar, geo.safeAreaInsets.top)
            .coordinateSpace(.named(PEOTop.space))
        }
        // it opens and closes with the whole bar, whatever the page under it was scrolled to (as the Étel subpages)
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
    }
}

/// The measures of the full-width top.
enum PEOTop {
    static let space = "peo-page"
    /// The head (48 + 4) and the page's top padding (6): what the top reaches up through, under the status bar.
    static let head: CGFloat = 58
    /// How much of the photo shows under the head.
    static let photo: CGFloat = 196
}

extension EnvironmentValues {
    /// The status bar's height on a meal's or a recipe's page, so its top can start at the screen's edge.
    @Entry var peoStatusBar: CGFloat = 0
}

/// **The lead of a meal or a recipe:** no card, the full width of the screen (owner, 2026-12-22: „ne legyen hero kártya a
/// felső, hanem full screen width"). His photo starts at the screen's top edge, behind the status bar and the round
/// buttons, and melts into the honey light of the page; then Atlas's score as the seal, the name, the one word and the
/// sentence. Without a photo the honey light alone is the top. The values are tiles under it (`PEOMacroTiles`).
struct PEOLead<Sentence: View, Foot: View>: View {
    let photo: UIImage?
    let title: String
    /// The seal's number, 0…100; nil = „–" (not scored yet).
    let score: Int?
    /// The one word under the name (Atlas's verdict), or the state while there is none.
    let word: String?
    /// What VoiceOver says for the photo.
    let photoLabel: String
    /// What VoiceOver says for the seal.
    let scoreLabel: String
    @ViewBuilder var sentence: Sentence
    @ViewBuilder var foot: Foot

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.peoStatusBar) private var statusBar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let photo { picture(photo) }
            head
            sentence
            foot
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            LinearGradient(stops: [.init(color: PCHue.food.tint, location: 0), .init(color: PCHue.food.tint, location: 0.55),
                                   .init(color: PCHue.food.tint.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                .padding(.horizontal, -PC.margin).padding(.top, -rise).padding(.bottom, -PC.groupGap)
                .accessibilityHidden(true)
        }
    }

    /// From the lead's own place up to the screen's top edge.
    private var rise: CGFloat { statusBar + PEOTop.head }

    private func picture(_ photo: UIImage) -> some View {
        let still = reduceMotion, bar = statusBar
        return Color.clear
            .frame(height: rise + (typeSize.isAccessibilitySize ? 130 : PEOTop.photo))
            .overlay { Image(uiImage: photo).resizable().scaledToFill() }
            .clipped()
            // the clock and the battery stay readable on any photo
            .overlay(alignment: .top) {
                LinearGradient(colors: [PC.ground.opacity(0.6), PC.ground.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: rise)
            }
            .mask {
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.72),
                                       .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
            }
            // pulled down, the photo grows with the finger instead of leaving a gap above it
            .visualEffect { content, geo in
                let pull = still ? 0 : max(0, geo.frame(in: .named(PEOTop.space)).minY + bar)
                return content.scaleEffect(1 + pull / max(1, geo.size.height), anchor: .bottom)
            }
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(photoLabel)
            .accessibilityAddTraits(.isImage)
            .padding(.horizontal, -PC.margin)
            .padding(.top, -rise)
    }

    @ViewBuilder private var head: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        layout {
            PEtelScoreSeal(score: score, size: 62)
                .accessibilityHidden(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(scoreLabel)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let word { Text(word).font(PCFont.bodyStrong).foregroundStyle(PCHue.food.text).fixedSize(horizontal: false, vertical: true) }
            }
        }
    }
}

extension PEOLead where Foot == EmptyView {
    init(photo: UIImage?, title: String, score: Int?, word: String?, photoLabel: String, scoreLabel: String,
         @ViewBuilder sentence: () -> Sentence) {
        self.init(photo: photo, title: title, score: score, word: word, photoLabel: photoLabel,
                  scoreLabel: scoreLabel, sentence: sentence, foot: { EmptyView() })
    }
}

/// **Energy and the three macros as four equal tiles** (owner, 2026-12-22: „a makrók, kcal … jöjjenek ki a főoldalra,
/// az az eredetiben tetszett"): the clay icon, then the number with its unit in one line. Pressed in, they only show.
/// The largest text sizes list them in one well.
struct PEOMacroTiles: View {
    let macros: Macros
    /// The recipe's values are for one serving; VoiceOver says so, the page's head shows it.
    var perServing = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var values: [(macro: DayMacro, name: String, amount: Int, unit: String)] {
        [(.kcal, "energia", Int(macros.kcal.rounded()), "kcal"), (.protein, "fehérje", Int(macros.p.rounded()), "g"),
         (.carbs, "szénhidrát", Int(macros.c.rounded()), "g"), (.fat, "zsír", Int(macros.f.rounded()), "g")]
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                PCWell {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(values, id: \.name) { v in
                            HStack(spacing: 10) {
                                PEtelMacroIcon(macro: v.macro, size: 34)
                                Text("\(v.amount) \(v.unit)").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            }
                        }
                    }
                }
            } else {
                HStack(spacing: 8) {
                    ForEach(values, id: \.name) { v in
                        PCWell(padding: 0, radius: 20) {
                            VStack(spacing: 7) {
                                PEtelMacroIcon(macro: v.macro, size: 32)
                                HStack(alignment: .firstTextBaseline, spacing: 2) {
                                    Text("\(v.amount)").font(PCFont.number(20, .semibold, relativeTo: .title3)).monospacedDigit()
                                    Text(v.unit).font(PCFont.label)
                                }
                                .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                            }
                            .padding(.horizontal, 5).padding(.vertical, 12)
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((perServing ? "Egy adagban " : "") + values.map { "\($0.name) \($0.amount) \($0.unit == "g" ? "gramm" : "kilokalória")" }.joined(separator: ", "))
    }
}

/// **What the score is made of, on the page itself** (owner, 2026-12-22): a raised tile per dimension, four in a row,
/// with its clay icon, points, bar and short name; a tap opens it in full, one without data too. The weakest one's bar
/// is red. At the largest text sizes they are rows of one tray.
struct PEOScoreTiles: View {
    let entries: [DimensionEntry]
    let extremes: (weakest: String?, strongest: String?)
    let subject: ScoreSubject
    let onDimension: (DimensionEntry) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The clay picture of a dimension (`kepek.md`).
    static func picture(_ id: String) -> String {
        "pc-ico-" + (["macro": "chart", "nova": "kiserlet", "who": "heart", "micro": "jar", "fat_quality": "drop",
                      "plant_diversity": "leaf", "energy_density": "bolt", "context": "sun", "portion": "etel"][id] ?? "sparkle")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PCGroupHead("Miért ennyi?")
            if typeSize.isAccessibilitySize {
                PCTray {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                        if i > 0 { PCRule(inset: 16) }
                        button(e) { row(e) }
                    }
                }
            } else {
                let rows = stride(from: 0, to: entries.count, by: 4).map { Array(entries[$0..<min($0 + 4, entries.count)]) }
                VStack(spacing: 8) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, line in
                        HStack(spacing: 8) {
                            ForEach(line) { e in button(e) { tile(e) } }
                            ForEach(0..<(4 - line.count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity) }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
        }
    }

    private func button(_ e: DimensionEntry, @ViewBuilder label: () -> some View) -> some View {
        let mark = e.id == extremes.weakest ? subject.weakest : e.id == extremes.strongest ? subject.strongest : nil
        return Button { onDimension(e) } label: { label() }
            .buttonStyle(PCPress(tick: false))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([e.name, e.points.map { "\($0) pont" } ?? "nincs adat", mark].compactMap { $0 }.joined(separator: ", "))
            .accessibilityHint("Megnyitja a szempont részleteit")
            .accessibilityAddTraits(.isButton)
    }

    private func bar(_ e: DimensionEntry, height: CGFloat) -> some View {
        PCBar(fraction: Double(e.points ?? 0) / 100, hue: e.id == extremes.weakest ? .load : .food, height: height)
    }

    private func tile(_ e: DimensionEntry) -> some View {
        VStack(spacing: 6) {
            Image(Self.picture(e.id)).resizable().scaledToFit().frame(width: 34, height: 34)
            Text(e.points.map(String.init) ?? "–").font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink).monospacedDigit()
            bar(e, height: 5).padding(.horizontal, 6)
            Text(ScoreDimensionLook.short(e)).font(PCFont.label).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 5).padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { PCRaised(radius: 20) }
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func row(_ e: DimensionEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(e.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                bar(e, height: 6)
                Text(e.points.map(String.init) ?? "–").font(PCFont.number(17, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink).monospacedDigit()
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// **A door to the page of one thing:** a raised tile, its own clay icon on a honey seat, the name, the round arrow.
/// Only the name (owner, 2026-12-22: „subtitle nem kell a kártyákra, elég a cím"); VoiceOver still says its state.
struct PEODoor: View {
    let symbol: String
    let title: String
    /// The state of the thing, for VoiceOver only.
    let spoken: String?
    var hint = "Megnyitja"
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            PCTile {
                HStack(spacing: 14) {
                    PCGlyphSeat(symbol, hue: .food, size: 44)
                    Text(title).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                        .minimumScaleFactor(typeSize.isAccessibilitySize ? 0.6 : 1)
                    Spacer(minLength: 0)
                    // the largest text sizes: no arrow, the words need the width (the tile opens)
                    if !typeSize.isAccessibilitySize {
                        PCSymbol("arrow.right").font(.subheadline.weight(.bold)).foregroundStyle(PC.actionText)
                            .frame(width: 40, height: 40).background(Circle().fill(PC.actionSoft)).accessibilityHidden(true)
                    }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(spoken ?? "")
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }
}

/// A line that only tells (offline, a problem): one well with a drawn mark.
struct PEONote: View {
    let text: String
    var symbol = "wifi.slash"
    var body: some View {
        PCWell {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One ingredient on a shelf: the name, the amount, and (on a meal) what it brought in energy.
struct PEOIngredientRow: View {
    let name: String
    let amount: String
    var kcal: Int?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        layout {
            Text(name).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            HStack(spacing: 12) {
                Text(amount).font(PCFont.number(15, .medium, relativeTo: .subheadline)).foregroundStyle(PC.ink2).monospacedDigit()
                if let kcal { PEtelMacroValue(macro: .kcal, amount: kcal) }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([name, amount, kcal.map { "\($0) kilokalória" }].compactMap { $0 }.joined(separator: ", "))
    }
}

/// The expected blood-sugar shape over three hours, drawn in one hue: a flat hill, a gentle rise or a peak. The only
/// axis is time; it is an estimate, never a measurement.
struct PEOGlucoseShape: View {
    let level: GlucoseLevel
    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                let peak: CGFloat = switch level { case .low: 0.30; case .mid: 0.58; case .high: 0.92 }
                let at: CGFloat = switch level { case .low: 0.42; case .mid: 0.34; case .high: 0.24 }
                let base = h * 0.86
                let top = base - (base - 6) * peak
                let curve = Path { p in
                    p.move(to: CGPoint(x: 0, y: base))
                    p.addCurve(to: CGPoint(x: w * at, y: top), control1: CGPoint(x: w * at * 0.55, y: base),
                               control2: CGPoint(x: w * at * 0.6, y: top))
                    p.addCurve(to: CGPoint(x: w, y: base), control1: CGPoint(x: w * at + w * 0.18, y: top),
                               control2: CGPoint(x: w * 0.72, y: base))
                }
                ZStack {
                    Path { p in p.move(to: CGPoint(x: 0, y: base)); p.addLine(to: CGPoint(x: w, y: base)) }
                        .stroke(PC.hairline, lineWidth: 1)
                    curve.stroke(PCHue.food.strong, style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
                }
            }
            HStack {
                ForEach(Array(GlucoseCurve.axis.enumerated()), id: \.offset) { i, t in
                    Text(t).font(PCFont.label).foregroundStyle(PC.ink3)
                    if i < GlucoseCurve.axis.count - 1 { Spacer(minLength: 0) }
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(GlucoseCurve.spoken(level))
    }
}
