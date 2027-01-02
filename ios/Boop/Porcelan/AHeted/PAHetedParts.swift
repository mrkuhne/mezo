import SwiftUI
import BoopCore
import BoopDesign

// „A heted" in Porcelán (row 5, `mezo-r36n9.421.23`) — the shared pieces of the weekly page, its sheets and the
// reward page. The store, the models and every decision are `AHetedStore`'s, shared with the old `AHetedPage`.

/// The area's hue and the main page whose skin it wears: Napló's blue (owner, 2026-12-19: „Mehet, kék") — the
/// every-day door sits on Napló, the Monday card on Ma and the bell already wear it.
enum PAHeted {
    static let hue: PCHue = .sky
    static let tab: PCTab = .naplo
}

extension AHetedAsk {
    /// The kind's own mark: a pattern violet, what he told about himself teal, a life event rose — as on the old page.
    var pcHue: PCHue { switch kind { case .pattern: .lavender; case .fact: .recovery; case .lifeEvent: .load } }
    var pcSymbol: String { switch kind { case .pattern: "chart.line.uptrend.xyaxis"; case .fact: "brain"; case .lifeEvent: "calendar" } }
}

extension AHetedNumber {
    var pcSymbol: String {
        switch id {
        case "workouts": "dumbbell.fill"
        case "sleep": "bed.double.fill"
        case "best": "star.fill"
        case "hardest": "cloud.sun.fill"
        default: "checklist"
        }
    }
}

/// „3. hét sorban": the streak as a small mark (the old chip's words, a clay flame).
struct PAHetedStreak: View {
    let weeks: Int
    var body: some View {
        HStack(spacing: 6) {
            PCSymbol("flame.fill").font(.subheadline.weight(.semibold)).foregroundStyle(PC.load)
            Text("\(weeks). hét sorban").font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A deck the page can drive (it steps to the next card after an answer): raised cards that swipe on the bare ground,
/// every card as tall as the longest one, the dots under them. At accessibility sizes the cards stack.
struct PAHetedDeck<Item: Identifiable, Page: View>: View {
    let items: [Item]
    @Binding var current: Item.ID?
    @ViewBuilder let page: (Item) -> Page
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: PC.gap) { ForEach(items) { page($0) } }
        } else {
            VStack(spacing: 12) {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: PC.gap) {
                        ForEach(items) { item in
                            page(item)
                                .containerRelativeFrame(.horizontal) { w, _ in (w - 2 * PC.margin) * 0.9 }
                                .frame(maxHeight: .infinity, alignment: .top)
                                .id(item.id)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)   // the row is as tall as its longest card, and the cards fill it
                    .scrollTargetLayout()
                    .padding(.vertical, 14)   // room for the tiles' shadows
                }
                .contentMargins(.horizontal, PC.margin, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $current.hapticPage(), anchor: .leading)
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                .padding(.horizontal, -PC.margin)
                .padding(.vertical, -14)
                .pcNarrow()   // a card in a swipe row keeps its width, as in `PCCarousel`
                if items.count > 1 {
                    PCDots(count: items.count, index: items.firstIndex { $0.id == current } ?? 0)
                }
            }
            .onAppear { if current == nil { current = items.first?.id } }
        }
    }
}

/// The answer, sunk into the card: a pressed-in well with its mark, the words, and the round undo while it may still
/// be taken back (the old stamp's texts, one for one).
struct PAHetedStamp: View {
    let verdict: AHetedVerdict
    let kind: AHetedAsk.Kind
    var merge = false
    var canUndo = true
    /// SPIKE (mezo-r36n9.635.1): a running trial's own words in place of „Figyeljük tovább".
    var watchText: String?
    let undo: () -> Void

    static func words(_ verdict: AHetedVerdict, _ kind: AHetedAsk.Kind, merge: Bool = false) -> (text: String, symbol: String, good: Bool?) {
        switch verdict {
        case .yes where merge: ("Összevontam", "checkmark", true)
        case .no where merge: ("Külön hagyom őket", "xmark", false)
        case .yes: (kind == .pattern ? "Igaz — beépítem" : "Megjegyeztem", "checkmark", true)
        case .both: ("Mindkettőt megjegyeztem", "checkmark", true)
        case .watch: ("Figyeljük tovább", "eye", nil)
        case .no: (kind == .pattern ? "Nem rólad szól" : "Elfelejtettem", "xmark", false)
        case .refined: ("Pontosítva megjegyeztem", "pencil", true)
        }
    }

    var body: some View {
        let w = Self.words(verdict, kind, merge: merge)
        let mark: Color = w.good == true ? PC.better : (w.good == false ? PC.worse : PC.load)
        PCWell(padding: 0) {
            HStack(spacing: 12) {
                PCSymbol(w.symbol).font(.subheadline.weight(.heavy)).foregroundStyle(PC.onAction)
                    .frame(width: 30, height: 30).background(Circle().fill(mark))
                    .accessibilityHidden(true)
                Text(verdict == .watch ? (watchText ?? w.text) : w.text).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if canUndo {
                    PCRoundButton("arrow.uturn.backward", label: "Visszavonom", size: 40, action: undo)
                }
            }
            .padding(.leading, 12).padding(.trailing, 6).frame(minHeight: 52)
        }
    }
}

/// A card's own words. At the largest text a long word is wider than the card: it breaks at a syllable of ours
/// (`aHetedSoftHyphens`), and VoiceOver gets the plain sentence.
struct PAHetedText: View {
    let text: String
    @Environment(\.dynamicTypeSize) private var typeSize
    init(_ text: String) { self.text = text }

    var body: some View {
        if typeSize.isAccessibilitySize {
            Text(aHetedSoftHyphens(text)).accessibilityLabel(text)
        } else {
            Text(text)
        }
    }
}

/// Under a merge proposal: the facts its one sentence would replace, each on its own line (mezo-r36n9.606).
struct PAHetedMergeSources: View {
    let texts: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(aHetedMergeLine(texts.count)).font(PCFont.body).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(texts.enumerated()), id: \.offset) { _, t in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle().fill(PCHue.recovery.text).frame(width: 6, height: 6).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 3 }
                        .accessibilityHidden(true)
                    PAHetedText(t).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
                }
            }
        }
    }
}

/// The 7 marks of the Heti tanulás week: 1 = teljes, 0 = hiányos, nil = még jelölni kell.
enum PAHetedMarks {
    static let short = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    static let long = ["Hétfő", "Kedd", "Szerda", "Csütörtök", "Péntek", "Szombat", "Vasárnap"]

    static func word(_ m: Int?) -> String { m == 1 ? "teljes" : (m == 0 ? "hiányos" : "még nincs jelölve") }
}
