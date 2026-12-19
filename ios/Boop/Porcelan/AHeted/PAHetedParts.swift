import SwiftUI
import BoopCore
import BoopDesign

// „A heted" in Porcelán (row 5, `mezo-r36n9.421.23`) — the shared pieces of the weekly page, its sheets and the
// reward page. The store, the models and every decision are `AHetedStore`'s, shared with the old `AHetedPage`.

/// The area's hue and the main page whose skin it wears: Napló's blue — the every-day door sits on Napló, the Monday
/// card on Ma and the bell already wear it. DEBUG `-pAHetedHue lavender` shows the alternative (the old page's violet).
enum PAHeted {
    static var hue: PCHue { lavender ? .lavender : .sky }
    static var tab: PCTab { lavender ? .test : .naplo }
    private static var lavender: Bool {
        #if DEBUG
        UserDefaults.standard.string(forKey: "pAHetedHue") == "lavender"
        #else
        false
        #endif
    }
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
    @State private var tallest: CGFloat = 0

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: PC.gap) { ForEach(items) { page($0) } }
        } else {
            VStack(spacing: 12) {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: PC.gap) {
                        ForEach(items) { item in
                            page(item).frame(height: tallest > 0 ? tallest : nil)
                                .background(alignment: .top) {
                                    page(item).fixedSize(horizontal: false, vertical: true).hidden()
                                        .background(GeometryReader { g in Color.clear.preference(key: PAHetedTallest.self, value: g.size.height) })
                                        .accessibilityHidden(true).allowsHitTesting(false)
                                }
                                .containerRelativeFrame(.horizontal) { w, _ in (w - 2 * PC.margin) * 0.9 }
                                .id(item.id)
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.vertical, 14)   // room for the tiles' shadows
                }
                .contentMargins(.horizontal, PC.margin, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $current, anchor: .leading)
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                .padding(.horizontal, -PC.margin)
                .padding(.vertical, -14)
                if items.count > 1 {
                    PCDots(count: items.count, index: items.firstIndex { $0.id == current } ?? 0)
                }
            }
            .onAppear { if current == nil { current = items.first?.id } }
            .onPreferenceChange(PAHetedTallest.self) { h in if abs(h - tallest) > 0.5 { tallest = h } }
        }
    }
}

private struct PAHetedTallest: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// The answer, sunk into the card: a pressed-in well with its mark, the words, and the round undo while it may still
/// be taken back (the old stamp's texts, one for one).
struct PAHetedStamp: View {
    let verdict: AHetedVerdict
    let kind: AHetedAsk.Kind
    var canUndo = true
    let undo: () -> Void

    static func words(_ verdict: AHetedVerdict, _ kind: AHetedAsk.Kind) -> (text: String, symbol: String, good: Bool?) {
        switch verdict {
        case .yes: (kind == .pattern ? "Igaz — beépítem" : "Megjegyeztem", "checkmark", true)
        case .watch: ("Figyeljük tovább", "eye", nil)
        case .no: (kind == .pattern ? "Nem rólad szól" : "Elfelejtettem", "xmark", false)
        case .refined: ("Pontosítva megjegyeztem", "pencil", true)
        }
    }

    var body: some View {
        let w = Self.words(verdict, kind)
        let mark: Color = w.good == true ? PC.better : (w.good == false ? PC.worse : PC.load)
        PCWell(padding: 0) {
            HStack(spacing: 12) {
                PCSymbol(w.symbol).font(.subheadline.weight(.heavy)).foregroundStyle(PC.onAction)
                    .frame(width: 30, height: 30).background(Circle().fill(mark))
                    .accessibilityHidden(true)
                Text(w.text).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if canUndo {
                    PCRoundButton("arrow.uturn.backward", label: "Visszavonom", size: 40, action: undo)
                }
            }
            .padding(.leading, 12).padding(.trailing, 6).frame(minHeight: 52)
        }
    }
}

/// A small ring: how often the pattern held (the old belief ring in the kind's hue).
struct PAHetedBelief: View {
    let hits: Int, misses: Int
    let hue: PCHue
    var body: some View {
        PCDial(value: Double(hits), max: Double(max(1, hits + misses)), hue: hue, size: 48, valueText: "\(hits)/\(hits + misses)",
               accessibilityName: "Ennyiszer volt igaz")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(hits + misses) alkalomból \(hits)-szer igaz")
    }
}

/// The 7 marks of the Heti tanulás week: 1 = teljes, 0 = hiányos, nil = még jelölni kell.
enum PAHetedMarks {
    static let short = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    static let long = ["Hétfő", "Kedd", "Szerda", "Csütörtök", "Péntek", "Szombat", "Vasárnap"]

    static func marks(monday: String, days: [TDIntakeDay]) -> [Int?] {
        (0..<7).map { i in
            guard let date = tdAddDays(monday, i), let d = days.first(where: { $0.date == date }) else { return nil }
            if d.mark == "complete" || d.status == "confirmed_complete" || d.status == "usable" { return 1 }
            if d.mark == "incomplete" || d.status == "marked_incomplete" { return 0 }
            return nil
        }
    }

    static func word(_ m: Int?) -> String { m == 1 ? "teljes" : (m == 0 ? "hiányos" : "még nincs jelölve") }
}
