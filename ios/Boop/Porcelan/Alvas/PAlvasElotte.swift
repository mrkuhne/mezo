import SwiftUI
import BoopCore
import BoopDesign

/// What happened before the night (`mezo-r36n9.595`): one small card that opens in place. Closed it says whether anything
/// stands out; open, a few sentences and then the evening itself, thing by thing on one line down to the bedtime.
struct PAlvasElotteCard: View {
    let before: NightBefore
    let night: Night

    @State private var open = PAlvasElotteCard.startsOpen
    /// Made when the card first opens: a page nobody opens it on asks the system nothing.
    @State private var place: PAlvasPlace?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static var startsOpen: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "previewNightOpen")   // stills of the open card
        #else
        false
        #endif
    }

    private var evening: NightBefore {
        guard let p = place?.place else { return before }
        return before.addingDusk(night, place: p, calendar: .current)
    }

    private var darkness: PAlvasText.Darkness {
        switch place?.permission {
        case nil: .told
        case .notAsked: .notAsked
        case .refused: .refused
        case .granted: place?.place != nil ? (evening == before ? .never : .told) : place?.lost == true ? .noPlace : .told
        }
    }
    /// Open with nothing to point at, the first sentence says what the line under the name did.
    private var status: String? { open && before.notableCount == 0 ? nil : PAlvasText.beforeStatus(before) }

    var body: some View {
        PCTile(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Button { withAnimation(reduceMotion ? nil : PCMotion.component) { open.toggle() } } label: {
                    PCCardHead(fallback: "sunset.fill", hue: .sleep, name: "Mi történt lefekvés előtt?",
                               status: status, stateColor: before.notableCount > 0 ? PCHue.food.text : PC.ink2,
                               end: .symbol(open ? "chevron.up" : "chevron.down"))
                        .padding(.horizontal, PCCalm.rowInset).padding(.vertical, 16)
                        .contentShape(.rect)
                }
                .buttonStyle(PCPlain())
                .accessibilityLabel("Mi történt lefekvés előtt? \(PAlvasText.beforeStatus(before)).")
                .accessibilityValue(open ? "Kinyitva" : "Összecsukva")
                .accessibilityHint(open ? "Összecsukja" : "Megmutatja az estédet")
                if open {
                    details.padding(.horizontal, PCCalm.rowInset).padding(.top, 2).padding(.bottom, PCCalm.padding)
                        .transition(.opacity)
                }
            }
        }
        .task(id: open) {
            guard open else { return }
            if place == nil { place = PAlvasPlace() }
            place?.refresh()
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(before.says).font(.body).foregroundStyle(PC.ink).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 0) {
                let items = evening.items
                ForEach(items) { i in PAlvasElotteRow(item: i, last: i.id == items.last?.id) }
            }
            if let left = PAlvasText.leftOut(before.notSeen, darkness: darkness) {
                Text(left).font(.subheadline).foregroundStyle(PC.ink2).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            }
            if darkness == .notAsked {
                PCQuietButton(title: "Mikor sötétedett be nálam?") { place?.ask() }
                    .accessibilityHint("A hozzávetőleges helyzetedre van szükség hozzá")
            }
        }
    }
}

/// One thing of the evening: its picture on the line, then when, what and how. What may have counted says so in words
/// and wears the warm colour; the rest stays quiet.
private struct PAlvasElotteRow: View {
    let item: NightBefore.Item
    let last: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    private var hue: PCHue { item.notable ? .food : .sleep }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) { seat; words }.padding(.bottom, last ? 0 : 26)
            } else {
                HStack(alignment: .top, spacing: 14) {
                    seat
                    words.padding(.top, item.notable ? 0 : 7).padding(.bottom, last ? 0 : 20)
                }
                .background(alignment: .topLeading) {
                    if !last {
                        Rectangle().fill(PC.hairline).frame(width: 1.5).padding(.top, 40).padding(.bottom, 4).offset(x: 17.25)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PAlvasText.spoken(item))
    }

    private var seat: some View {
        PCSymbol(PAlvasText.symbol(item), size: 18).foregroundStyle(hue.text)
            .frame(width: 36, height: 36)
            .background(Circle().fill(item.notable ? hue.soft : PC.well))
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 3) {
            if item.notable { Text("Számíthatott").font(PCCalm.state).foregroundStyle(hue.text) }
            let line = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            line {
                Text(item.title).font(PCCalm.says).foregroundStyle(PC.ink)
                if let time = item.time {
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                    Text(time).font(PCFont.number(15, .medium, relativeTo: .subheadline)).foregroundStyle(PC.ink2).fixedSize()
                }
            }
            Text(item.text).font(.subheadline).foregroundStyle(PC.ink2).lineSpacing(2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
