import SwiftUI
import BoopCore
import BoopDesign

// The weekly review card of Ma, one design for both of its sources (Heti tanulás and A heted): the shared head
// and, on Heti tanulás, the dismiss. The numbers live on the page it opens.

/// The shared face. The card opens the week; `trailing` is its own action, on the head's row beside the chevron, so
/// the line under the head keeps the card's full width.
private struct PMaWeekFace<Trailing: View>: View {
    let line: String
    let about: String
    let hint: String
    /// The width the head leaves free for `trailing`.
    var trailingRoom: CGFloat = 0
    let onOpen: () -> Void
    @ViewBuilder var trailing: Trailing
    private static var title: String { "Nézd át a múlt heted" }

    var body: some View {
        PCTile(padding: PCCalm.padding, tint: .sky) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 10) {
                    PCCardHead(icon: "pc-obj-naplo", fallback: "book.closed", hue: .sky, name: Self.title, status: line)
                        .padding(.trailing, trailingRoom)
                    PCAbout(about)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Self.title). \(line). \(about)")
            .accessibilityHint(hint)
            .accessibilityAddTraits(.isButton)
            .overlay(alignment: .topTrailing) { trailing }
        }
    }
}

/// „Heti tanulás": which week is waiting, and the dismiss.
struct PMaTanulasCard: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PMaWeekFace(line: tdWeekRange(card.weekStart), about: PAbout.weeklyLearning, hint: "Megnyitja a heti tanulást", trailingRoom: 44, onOpen: onOpen) {
            Button(action: onDismiss) {
                Image(systemName: "xmark").font(.system(size: 15, weight: .medium)).foregroundStyle(PC.ink3)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(PCPress()).padding(.trailing, -14)
            .offset(y: typeSize.isAccessibilitySize ? -9 : 0)   // there the chevron's row is lower than the 44 pt button
            .accessibilityLabel("Rendben, elrejtem")
        }
    }
}

/// „A heted": the weekly review entry.
struct PMaHetedCard: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    private var week: AHetedWeek { store.current ?? AHetedWeek(monday: store.reviewed) }

    /// How many questions wait and how long they take, or how long the read is.
    private var line: String {
        guard !week.asks.isEmpty, let time = ahWaitingLine(week).components(separatedBy: " · ").last else {
            return "Elolvasod két perc alatt"
        }
        return "\(week.asks.count) kérdés vár · \(time)"
    }

    var body: some View {
        PMaWeekFace(line: line, about: PAbout.week(asks: !week.asks.isEmpty), hint: "Megnyitja a heted", onOpen: onOpen) { EmptyView() }
            .task { if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }
    }
}
