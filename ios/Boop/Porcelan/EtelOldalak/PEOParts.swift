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
    let onClose: () -> Void
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content

    @Environment(PCChromeState.self) private var chrome: PCChromeState?

    var body: some View {
        PCPage(tab: .etel) {
            HStack(spacing: 8) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: onClose)
                Spacer(minLength: 8)
                trailing
            }
            .frame(height: 48)
        } content: {
            content
        }
        // it opens and closes with the whole bar, whatever the page under it was scrolled to (as the Étel subpages)
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
    }
}

/// **The lead of a meal or a recipe:** the one coloured card of the page, pressed in (it only shows). His photo on
/// top when there is one, then Atlas's score as the seal with its small still spark, the name and the one word,
/// Atlas's sentence, and the four values in one line of equal weight (owner, 2026-12-19).
struct PEOLead<Sentence: View, Foot: View>: View {
    let photo: UIImage?
    let title: String
    /// The seal's number, 0…100; nil = „–" (not scored yet).
    let score: Int?
    /// The one word under the name (Atlas's verdict), or the state while there is none.
    let word: String?
    let macros: Macros
    /// The recipe's values are for one serving: the line says so in front.
    var perServing = false
    /// What VoiceOver says for the seal.
    let scoreLabel: String
    @ViewBuilder var sentence: Sentence
    @ViewBuilder var foot: Foot

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var photoHeight: CGFloat = 184

    var body: some View {
        PCWell(padding: 0, radius: PC.tileRadius, tint: .food, lead: true) {
            VStack(alignment: .leading, spacing: 0) {
                if let photo {
                    Color.clear.frame(height: typeSize.isAccessibilitySize ? 140 : min(photoHeight, 230))
                        .overlay { Image(uiImage: photo).resizable().scaledToFill() }
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: PC.tileRadius - 4, bottomLeadingRadius: 16,
                                                          bottomTrailingRadius: 16, topTrailingRadius: PC.tileRadius - 4, style: .continuous))
                        .padding(6)
                        .accessibilityLabel(perServing ? "A recept fotója" : "Az étkezés fotója")
                        .accessibilityAddTraits(.isImage)
                }
                VStack(alignment: .leading, spacing: 14) {
                    head
                    sentence
                    PCRule(inset: 0)
                    PEOMacroLine(macros: macros, perServing: perServing)
                    foot
                }
                .padding(PC.tilePadding)
            }
        }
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
    init(photo: UIImage?, title: String, score: Int?, word: String?, macros: Macros, perServing: Bool = false, scoreLabel: String,
         @ViewBuilder sentence: () -> Sentence) {
        self.init(photo: photo, title: title, score: score, word: word, macros: macros, perServing: perServing,
                  scoreLabel: scoreLabel, sentence: sentence, foot: { EmptyView() })
    }
}

/// Protein, carbohydrate, fat and energy in one line, each with its own clay icon (the Étel page's meal row). A
/// recipe's line starts with „1 adag" so the values are never read as the whole pot.
struct PEOMacroLine: View {
    let macros: Macros
    var perServing = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var p: Int { Int(macros.p.rounded()) }
    private var c: Int { Int(macros.c.rounded()) }
    private var f: Int { Int(macros.f.rounded()) }
    private var kcal: Int { Int(macros.kcal.rounded()) }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                Text((perServing ? "Egy adagban: " : "") + "fehérje \(p) g · szénhidrát \(c) g · zsír \(f) g · \(kcal) kcal")
                    .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { serving; values }
                    VStack(alignment: .leading, spacing: 8) { serving; HStack(spacing: 14) { values } }
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((perServing ? "Egy adagban " : "") + "fehérje \(p) gramm, szénhidrát \(c) gramm, zsír \(f) gramm, \(kcal) kilokalória")
    }

    @ViewBuilder private var serving: some View {
        if perServing {
            Text("1 adag").font(PCFont.label).foregroundStyle(PC.ink2)
                .padding(.horizontal, 9).frame(height: 24).background(Capsule().fill(PC.well))
        }
    }

    @ViewBuilder private var values: some View {
        PEtelMacroValue(macro: .protein, amount: p)
        PEtelMacroValue(macro: .carbs, amount: c)
        PEtelMacroValue(macro: .fat, amount: f)
        PEtelMacroValue(macro: .kcal, amount: kcal)
    }
}

/// **A door to the page of one thing** (the Szakértők door's skeleton, `PSzkDoorCard`): a raised tile, its own clay icon
/// on a honey seat, the name, one plain line that tells its state, the round arrow.
struct PEODoor: View {
    let symbol: String
    let title: String
    let line: String?
    var hint = "Megnyitja"
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            PCTile {
                if typeSize.isAccessibilitySize {
                    // the largest text sizes: the icon above, the words the whole width, no arrow (the tile opens)
                    VStack(alignment: .leading, spacing: 10) {
                        PCGlyphSeat(symbol, hue: .food, size: 48)
                        Text(title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        if let line {
                            Text(line).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                HStack(spacing: 14) {
                    PCGlyphSeat(symbol, hue: .food, size: 48)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(PCFont.tile).foregroundStyle(PC.ink)
                        if let line {
                            Text(line).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                    PCSymbol("arrow.right").font(.subheadline.weight(.bold)).foregroundStyle(PC.actionText)
                        .frame(width: 40, height: 40).background(Circle().fill(PC.actionSoft)).accessibilityHidden(true)
                }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line.map { "\(title). \($0)" } ?? title)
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
