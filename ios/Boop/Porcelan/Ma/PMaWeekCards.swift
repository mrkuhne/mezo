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

    @ViewBuilder private var picture: some View {
        if PMaIkon.place == .bent { PCObject("pc-obj-naplo", fallback: "book.closed", hue: .sky, size: 64, plinth: false) }
    }
    private var words: some View {
        VStack(alignment: .leading, spacing: 6) {
            PMaName(name: Self.title, color: PCHue.sky.text, icon: "pc-obj-naplo", fallback: "book.closed", hue: .sky)
            Text(line).font(PMaTiszta.says).foregroundStyle(PC.ink)
        }
        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    @ViewBuilder private var disc: some View { if opens { PMaDoorChevron() } }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        PCTile(padding: PMaTiszta.padding, tint: .sky) {
            HStack(alignment: big ? .top : .center, spacing: 14) {
                Button(action: onOpen) {
                    Group {
                        if big {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack { picture; Spacer(minLength: 8); disc }
                                words
                            }
                        } else {
                            HStack(spacing: 14) { picture; words; disc }
                        }
                    }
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
