import SwiftUI
import BoopCore
import BoopDesign

/// **„Igaz még?" in Porcelán** (row 6, `mezo-r36n9.421.35`): the facts heard only once, as the canon's question deck
/// (A heted, row 5): raised cards in a swipe row with dots, each with its clay seat, the group in its topic's hue, the
/// fact, where and when; „Igaz" is the filled action, „Már nem igaz" the raised one. An answer sinks into the card as a
/// stamp and the deck steps on. „Már nem igaz" asks Javítom or Felejtsd el, exactly as before; a saved fix counts as
/// fixed, a cancelled one leaves the card open. The queue is fixed when the review opens; when every card is answered
/// the thank-you page shows the same summary.
struct PTudasReview: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var queue: [TudasFactRef]
    @State private var answers: [String: Answer] = [:]
    @State private var current: String?
    @State private var asking: TudasFactRef?
    @State private var editing: TudasFact?
    @State private var editedRef: TudasFactRef?
    @State private var allDone = false
    /// Each card's group as it was when the review opened: a forgotten fact can empty its group, and an answered card
    /// stays reachable in the deck, so it must not lose its name, hue and icon.
    @State private var groups: [String: TudasGroup] = [:]
    /// A fixed card shows the text he saved, under its „Kijavítottad" stamp.
    @State private var fixedText: [String: String] = [:]
    @State private var tick = 0

    enum Answer: Equatable { case confirmed, fixed, forgotten }

    init(queue: [TudasFactRef]) { _queue = State(initialValue: queue) }

    private var finished: Bool { allDone || queue.isEmpty }
    private var canWrite: Bool { store?.canWrite ?? false }
    private func count(_ a: Answer) -> Int { answers.values.filter { $0 == a }.count }

    var body: some View {
        ZStack {
            PCGround(lean: .pale).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                header
                if finished {
                    done.transition(.opacity)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: PC.groupGap) {
                            PCPageLead("Igaz még?", scene: "beszelget", height: 140, gap: PC.gap)
                            Text("Ezeket csak egyszer hallottam. Ha igaz, erősítsd meg; ha már nem, javítsd ki vagy felejtsd el.")
                                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                                .padding(.top, -PC.gap)
                            PAHetedDeck(items: queue, current: $current) { ref in card(ref) }
                        }
                        .padding(.horizontal, PC.margin).padding(.top, 6).padding(.bottom, 40)
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.settle, value: finished)
        .pcHaptic(.success, trigger: tick)
        .confirmationDialog("Mi a helyzet vele?", isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
                            titleVisibility: .visible, presenting: asking) { ref in
            PCSystemButton("Javítom") { editedRef = ref; editing = ref.fact; asking = nil }
            PCSystemButton("Felejtsd el", role: .destructive) {
                store?.forget(factID: ref.fact.id); answer(ref, .forgotten); asking = nil
            }
            PCSystemButton("Mégse", role: .cancel) { asking = nil }
        }
        .sheet(item: $editing, onDismiss: { fixedIfEdited() }) { f in PTudasEditSheet(fact: f).pcSheetStyle() }
        .onAppear {
            guard groups.isEmpty, let page = store?.page else { return }
            for ref in queue where groups[ref.groupID] == nil { groups[ref.groupID] = page.group(ref.groupID) }
        }
        .vkScheme()
    }

    // MARK: Head

    private var header: some View {
        let shown = queue.firstIndex { $0.id == current } ?? 0
        return HStack {
            PCRoundButton("xmark", label: "Bezárom", size: 40, weight: .regular) { close() }
            Spacer()
            Text(finished ? "Kész" : "\(shown + 1) / \(queue.count)")
                .font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(PC.ink2)
                .padding(.horizontal, 12).frame(minHeight: 36)
                .background { PCPressed(radius: 18) }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .padding(.horizontal, PC.margin - 4).frame(height: 52)
    }

    // MARK: A card

    private func card(_ ref: TudasFactRef) -> some View {
        let group = groups[ref.groupID] ?? store?.page?.group(ref.groupID)
        let hue = PTudasLook.groupHue(group)
        let text = fixedText[ref.id] ?? ref.fact.text
        let foot = [ref.fact.sourceWord, TudasShelves.shortDate(ref.fact.createdAt)].compactMap { $0 }.joined(separator: " · ")
        return PCTile {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    PCGlyphSeat(group.map(PTudasLook.groupSymbol) ?? PTudasLook.symbol(art: "ikon-facts"), hue: hue, size: 44)
                        .accessibilityHidden(true)
                    Text((group?.name ?? "").uppercased()).font(PCFont.label).tracking(1.2).foregroundStyle(hue.text)
                        .lineLimit(1).accessibilityHidden(true)
                    Spacer(minLength: 0)
                }
                // The card's label carries the group, the fact and its foot; inside it VoiceOver meets the answers.
                Text(text).font(PCFont.display(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true).accessibilityHidden(true)
                Text(foot).font(PCFont.label).foregroundStyle(PC.ink3).accessibilityHidden(true)
                Spacer(minLength: 0)
                if let a = answers[ref.id] {
                    PTudasStamp(answer: a)
                } else {
                    // Side by side where both words fit whole (not on the smallest iPhone, nor at the largest
                    // text sizes); stacked otherwise, so „Már nem igaz" is never cut.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { answerButtons(ref) }
                        VStack(alignment: .leading, spacing: 10) { answerButtons(ref) }
                    }
                    .disabled(!canWrite)
                    .opacity(canWrite ? 1 : 0.5)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(group?.name ?? ""): " + PTudasLook.spoken([text, foot]))
        .accessibilityAction(named: "Igaz") { if answers[ref.id] == nil, canWrite { isTrue(ref) } }
        .accessibilityAction(named: "Már nem igaz") { if answers[ref.id] == nil, canWrite { asking = ref } }
    }

    @ViewBuilder private func answerButtons(_ ref: TudasFactRef) -> some View {
        PCSecondaryButton("Már nem igaz", symbol: "xmark") { asking = ref }
        PCPrimaryButton("Igaz", symbol: "checkmark") { isTrue(ref) }
    }

    private func isTrue(_ ref: TudasFactRef) {
        guard answers[ref.id] == nil else { return }
        answer(ref, .confirmed)
        Task {
            guard await store?.confirm(factID: ref.fact.id) == false else { return }
            // Not saved: the card waits again; if nothing else waits, go back to it rather than sit on a stamp.
            answers[ref.id] = nil
            allDone = false
            if !queue.contains(where: { answers[$0.id] == nil && $0.id != ref.id }) {
                if reduceMotion { current = ref.id } else { withAnimation(PCMotion.navigate) { current = ref.id } }
            }
        }
    }

    private func answer(_ ref: TudasFactRef, _ a: Answer) {
        answers[ref.id] = a
        tick += 1
        // after the stamp has shown: step on to the next card still waiting, or to the thank-you page
        let next = queue.firstIndex { $0.id == ref.id }.flatMap { i in
            (queue[(i + 1)...] + queue[..<i]).first { answers[$0.id] == nil }
        }
        Task {
            try? await Task.sleep(for: .milliseconds(650))
            if let next {
                if reduceMotion { current = next.id } else { withAnimation(PCMotion.navigate) { current = next.id } }
            } else if answers.count >= queue.count {
                allDone = true
            }
        }
    }

    /// After the edit sheet closes: a saved text counts as fixed and moves on; a cancelled one leaves the card.
    private func fixedIfEdited() {
        guard let ref = editedRef, answers[ref.id] == nil else { return }
        editedRef = nil
        let now = store?.page?.group(ref.groupID)?.facts.first { $0.id == ref.fact.id }?.text
        if let now, now != ref.fact.text { fixedText[ref.id] = now; answer(ref, .fixed) }
    }

    private func close() {
        if let store, store.hasPendingForgets { Task { await store.commitPendingForgets() } }
        dismiss()
    }

    // MARK: Done

    private var done: some View {
        ScrollView {
            VStack(spacing: 14) {
                PCHeadFigure("siker", height: 190, maxWidth: 190).padding(.top, 30)
                Text("Köszönöm!").font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(PTudasLook.reviewSummary(confirmed: count(.confirmed), fixed: count(.fixed), forgotten: count(.forgotten)))
                    .font(.title3).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Amit megerősítesz, abban biztosabb vagyok, és többször használom.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink3).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                PCPrimaryButton("Vissza az oldalra") { close() }.padding(.top, 10)
            }
            .padding(.horizontal, PC.margin + 8).padding(.bottom, 40)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }
}

/// The answer sunk into the card (the A heted stamp's look): the mark, the words. No undo, as before.
struct PTudasStamp: View {
    let answer: PTudasReview.Answer

    static func words(_ a: PTudasReview.Answer) -> (text: String, symbol: String, good: Bool) {
        switch a {
        case .confirmed: ("Megerősítetted", "checkmark", true)
        case .fixed: ("Kijavítottad", "pencil", true)
        case .forgotten: ("Elfelejtettem", "xmark", false)
        }
    }

    var body: some View {
        let w = Self.words(answer)
        PCWell(padding: 0) {
            HStack(spacing: 12) {
                PCSymbol(w.symbol).font(.subheadline.weight(.heavy)).foregroundStyle(PC.onAction)
                    .frame(width: 30, height: 30).background(Circle().fill(w.good ? PC.better : PC.worse))
                    .accessibilityHidden(true)
                Text(w.text).font(PCFont.tile).foregroundStyle(PC.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).frame(minHeight: 52)
        }
        .accessibilityElement(children: .combine)
    }
}
