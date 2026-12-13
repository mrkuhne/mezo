import SwiftUI
import BoopCore
import BoopDesign

// „Igaz még?” (mezo-r36n9.319, spike round 3): a swipe deck of facts heard only once. Right / „Igaz” confirms;
// left / „Már nem igaz” asks Javítom or Felejtsd el. The queue is fixed when the review opens.

struct TudasReview: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var queue: [TudasFactRef]
    @State private var index = 0
    @State private var drag: CGSize = .zero
    @State private var confirmed = 0
    @State private var fixed = 0
    @State private var forgotten = 0
    @State private var asking: TudasFactRef?
    @State private var editing: TudasFact?

    init(queue: [TudasFactRef]) { _queue = State(initialValue: queue) }

    private var finished: Bool { index >= queue.count }

    var body: some View {
        ZStack {
            PRGround().ignoresSafeArea()
            LinearGradient(colors: [VK.alvas.opacity(0.55), VK.ground], startPoint: .top, endPoint: .center).ignoresSafeArea()
            VStack(spacing: 18) {
                HStack {
                    VKCloseButton(symbol: "xmark", label: "Bezárom") { close() }
                    Spacer()
                    Text(finished ? "Kész" : "\(index + 1) / \(queue.count)").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink2)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.horizontal, 16).padding(.top, 8)
                if finished { doneView } else { deck }
                Spacer(minLength: 0)
            }
        }
        .confirmationDialog("Mi a helyzet vele?", isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
                            titleVisibility: .visible, presenting: asking) { ref in
            Button("Javítom") { editing = ref.fact; asking = nil }
            Button("Felejtsd el", role: .destructive) {
                store?.forget(factID: ref.fact.id); forgotten += 1; asking = nil; advance()
            }
            Button("Mégse", role: .cancel) { asking = nil; withAnimation(.spring) { drag = .zero } }
        }
        .sheet(item: $editing, onDismiss: { advanceIfEdited() }) { f in TudasEditSheet(fact: f) }
        .vkScheme()
    }

    // MARK: Deck

    private var deck: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text("Igaz még?").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                Text("Ezeket csak egyszer hallottam. Húzd jobbra, ha igaz, balra, ha már nem.")
                    .font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center).padding(.horizontal, 30)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ZStack {
                ForEach(Array(queue.enumerated().reversed()), id: \.element.id) { i, ref in
                    if i >= index && i < index + 3 { card(ref, depth: i - index) }
                }
            }
            .frame(maxHeight: 400).padding(.horizontal, 24)
            HStack(spacing: 40) {
                roundButton("xmark", "Már nem igaz", VK.worse) { notTrue() }
                roundButton("checkmark", "Igaz", VK.better) { isTrue() }
            }
            .disabled(!(store?.canWrite ?? false))
        }
    }

    private func card(_ ref: TudasFactRef, depth: Int) -> some View {
        let top = depth == 0
        let hue = TudasLook.groupHue(store?.page, ref.groupID)
        let group = store?.page?.group(ref.groupID)
        return ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 30).fill(VK.ground)
            RoundedRectangle(cornerRadius: 30).fill(LinearGradient(colors: [hue.strong, hue.strong.opacity(0.6)],
                                                                   startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().fill(.white.opacity(0.15)).frame(width: 220).offset(x: 160, y: -150).accessibilityHidden(true)
            VKGlossIcon(symbol: "circle", hue: .white, size: 90, art: group?.art ?? "ikon-facts")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(24)
            VStack(alignment: .leading, spacing: 10) {
                Text((group?.name ?? "").uppercased()).font(.caption.weight(.heavy)).tracking(1.2).foregroundStyle(.white.opacity(0.85))
                Text(ref.fact.text).font(.title2.weight(.bold)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    .minimumScaleFactor(0.7)
                Text([ref.fact.sourceWord, TudasShelves.shortDate(ref.fact.createdAt)].compactMap { $0 }.joined(separator: " · "))
                    .font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
            }
            .padding(24)
            if top && abs(drag.width) > 30 {
                Text(drag.width > 0 ? "IGAZ" : "MÁR NEM").font(.title.weight(.heavy)).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12).fill(drag.width > 0 ? VK.better : VK.worse))
                    .rotationEffect(.degrees(reduceMotion ? 0 : (drag.width > 0 ? -12 : 12)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: drag.width > 0 ? .topLeading : .topTrailing).padding(24)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 30)).shadow(color: .black.opacity(0.3), radius: 18, y: 12)
        .scaleEffect(1 - CGFloat(depth) * 0.05).offset(y: CGFloat(depth) * 14)
        .offset(x: top ? drag.width : 0)
        .rotationEffect(.degrees(top && !reduceMotion ? Double(drag.width / 20) : 0))
        .gesture(top && (store?.canWrite ?? false) ? DragGesture().onChanged { drag = $0.translation }.onEnded { v in
            if v.translation.width > 110 { isTrue() }
            else if v.translation.width < -110 { notTrue() }
            else { withAnimation(.spring) { drag = .zero } }
        } : nil)
        .accessibilityElement(children: .combine)
        .accessibilityHidden(!top)
        .accessibilityAction(named: "Igaz") { isTrue() }
        .accessibilityAction(named: "Már nem igaz") { notTrue() }
    }

    private func isTrue() {
        guard !finished else { return }
        let id = queue[index].fact.id
        confirmed += 1
        advance()
        Task { if await store?.confirm(factID: id) == false { confirmed -= 1 } }
    }

    private func notTrue() {
        guard !finished else { return }
        asking = queue[index]
    }

    private func advance() {
        if reduceMotion { index += 1; drag = .zero } else {
            withAnimation(.spring(duration: 0.35)) { index += 1; drag = .zero }
        }
    }

    /// After the edit sheet closes: a saved text counts as fixed and moves on; a cancelled one returns to the card.
    private func advanceIfEdited() {
        guard !finished else { return }
        let ref = queue[index]
        let now = store?.page?.group(ref.groupID)?.facts.first { $0.id == ref.fact.id }?.text
        if let now, now != ref.fact.text { fixed += 1; advance() } else { withAnimation(.spring) { drag = .zero } }
    }

    private func close() {
        if let store, store.hasPendingForgets { Task { await store.commitPendingForgets() } }
        dismiss()
    }

    // MARK: Pieces

    private func roundButton(_ symbol: String, _ title: String, _ tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol).font(.title.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 72, height: 72).background(Circle().fill(tint)).shadow(color: tint.opacity(0.5), radius: 12, y: 6)
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityAddTraits(.isButton)
    }

    private var doneView: some View {
        VStack(spacing: 16) {
            VKBoopFace(size: 110).padding(.top, 60)
            Text("Köszönöm!").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
            Text(summary).font(.title3).foregroundStyle(VK.ink2).multilineTextAlignment(.center).padding(.horizontal, 30)
                .fixedSize(horizontal: false, vertical: true)
            Text("Amit megerősítesz, abban biztosabb vagyok, és többször használom.")
                .font(.subheadline).foregroundStyle(VK.ink3).multilineTextAlignment(.center).padding(.horizontal, 40)
                .fixedSize(horizontal: false, vertical: true)
            VKButton("Vissza az oldalra") { close() }.padding(.horizontal, 24).padding(.top, 10)
        }
    }

    private var summary: String {
        var parts: [String] = []
        if confirmed > 0 { parts.append("\(confirmed) dolgot megerősítettél") }
        if fixed > 0 { parts.append("\(fixed) dolgot kijavítottál") }
        if forgotten > 0 { parts.append("\(forgotten) dolgot elfelejtettem") }
        guard !parts.isEmpty else { return "Most nem változott semmi." }
        let text = parts.count == 1 ? parts[0] : parts.dropLast().joined(separator: ", ") + " és " + parts.last!
        return text + "."
    }
}
