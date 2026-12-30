import SwiftUI
import BoopCore
import BoopDesign

// The weekly review card of Ma, one design for both of its sources (Heti tanulás and A heted): the picture, the title,
// one plain line, one round button. The numbers live on the page it opens.

/// The shared face. The picture and words open the week; `trailing` is the card's one round button.
private struct PMaWeekFace<Trailing: View>: View {
    let line: String
    let hint: String
    let onOpen: () -> Void
    /// The whole card is the button: the faint arrow says so.
    var opens = false
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize
    private static var title: String { "Nézd át a múlt heted" }

    var body: some View {
        PCTile(padding: PMaTiszta.padding, tint: .sky) {
            HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: 14) {
                Button(action: onOpen) {
                    PMaHead(icon: "pc-obj-naplo", fallback: "book.closed", line: "book.closed", hue: .sky, name: Self.title, status: line,
                            end: opens ? .chevron : .none)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(Self.title). \(line)")
                .accessibilityHint(hint)
                .accessibilityAddTraits(.isButton)
                trailing
            }
        }
    }
}

/// „Heti tanulás": which week is waiting, and the dismiss.
struct PMaTanulasCard: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        PMaWeekFace(line: tdWeekRange(card.weekStart), hint: "Megnyitja a heti tanulást", onOpen: onOpen, opens: true) {
            Button(action: onDismiss) {
                Image(systemName: "xmark").font(.system(size: 15, weight: .medium)).foregroundStyle(PC.ink3)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(PCPress()).padding(.trailing, -14)
            .accessibilityLabel("Rendben, elrejtem")
        }
    }
}

/// „A heted": the weekly review entry.
struct PMaHetedCard: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    /// How many questions wait and how long they take, or how long the read is.
    private var line: String {
        let week = store.current ?? AHetedWeek(monday: store.reviewed)
        guard !week.asks.isEmpty, let time = ahWaitingLine(week).components(separatedBy: " · ").last else {
            return "Elolvasod két perc alatt"
        }
        return "\(week.asks.count) kérdés vár · \(time)"
    }

    var body: some View {
        PMaWeekFace(line: line, hint: "Megnyitja a heted", onOpen: onOpen, opens: true) { EmptyView() }
            .task { if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }
    }
}
