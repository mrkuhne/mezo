import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 3 · Beszélgetés · válaszok (`mezo-r36n9.421.19`)
//
// One answer of Atlas in Atlas · Porcelán: the words flat on the table, under them one row of raised marks (what Atlas
// looked up, remembered, knows about him, what the experts said) and the three reactions, the deeper answer, and what
// the question taught Atlas. Same inputs and actions as `ChatAnswerView`; the „miért / források" sheet behind the marks
// is `PChatDetailSheet` (row 3b). Neutral: the chat has no area hue (#274).

/// One answer of Atlas, drawn in Porcelán. Mirrors `ChatAnswerView` one to one.
struct PChatAnswer: View {
    let message: ChatMessage
    let newest: Bool
    let stepsOpen: Bool
    let learned: TurnMemory?
    var learnedProblem: TurnMemoryProblem? = nil
    var cards: PChatActionCards?
    let onReact: (ChatReaction) -> Void
    let onHide: (ChatMemory, Bool) -> Void
    let onDecide: (TurnMemory.Item, TurnMemory.Decision) -> Void
    let onUndo: (TurnMemory.Item) -> Void
    let onRestore: (TurnMemory.Item) -> Void
    let onRetry: () -> Void
    var onDeepen: (() -> Void)? = nil
    var deepening = false
    var deepNote: String? = nil
    @State private var detail: ChatDetail?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PChatRichText(text: message.text)
                .textSelection(.enabled)
            if message.state == .failed {
                HStack(spacing: 10) {
                    Text("A válasz megszakadt").font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink2)
                        .accessibilityHidden(true)
                    PCSecondaryButton("Újra", symbol: "arrow.clockwise", action: onRetry)
                        .accessibilityLabel("A válasz megszakadt, újra")
                }
            } else if message.state == .shown {
                if message.degraded {
                    Text("Most rövidebben válaszoltam, mert ma már sokat kérdeztél.").font(PCFont.footnote).foregroundStyle(PC.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                cards
                row
                if let price = message.deeperPriceTenths, let onDeepen { deepenButton(price, onDeepen) }
                if let deepNote { Text(deepNote).font(PCFont.footnote).foregroundStyle(PC.ink3) }
                if stepsOpen && !message.sources.isEmpty {
                    Text("Utánanéztem: " + message.sources.map(\.title).joined(separator: ", "))
                        .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                }
                if let learned, !learned.isEmpty {
                    PChatTurnMemory(memory: learned, problem: learnedProblem, onDecide: onDecide, onUndo: onUndo, onRestore: onRestore)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        #if DEBUG
        .task {
            guard newest else { return }
            switch UserDefaults.standard.string(forKey: "previewDetail") {
            case "chatSources": detail = .sources
            case "chatFacts": detail = .facts
            case "chatMemories": detail = .memories
            case "chatCouncil": detail = .council
            default: break
            }
        }
        #endif
        .sheet(item: $detail) { d in
            PChatDetailSheet(detail: d, message: message, onHide: onHide) { detail = nil }
                .pcSheetStyle([.large])
        }
    }

    // MARK: The marks and the reactions

    @ViewBuilder private var row: some View {
        if typeSize.isAccessibilitySize || pillCount > 2 {
            VStack(alignment: .leading, spacing: 10) {
                if hasMarks { ViewThatFits(in: .horizontal) { HStack(spacing: 8) { pills }; PCFlowMarks { pills } } }
                HStack(spacing: 8) { reactions }
            }
        } else if !hasMarks {
            HStack(spacing: 8) { reactions; Spacer(minLength: 0) }
        } else {
            HStack(spacing: 8) {
                pills
                Spacer(minLength: 0)
                reactions
            }
        }
    }

    private var hasMarks: Bool { message.smartModel || pillCount > 0 }

    private var pillCount: Int {
        [!message.sources.isEmpty, message.showsMemories, message.showsFacts, !message.council.isEmpty].filter { $0 }.count
    }

    @ViewBuilder private var pills: some View {
        if message.smartModel {
            PCSymbol("sparkles").font(.subheadline).foregroundStyle(PC.ink2)
                .frame(width: 26, height: 36)
                .accessibilityElement()
                .accessibilityLabel("Okos modell")
        }
        if !message.sources.isEmpty {
            pill(.sources, symbol: "magnifyingglass", count: message.sources.count, label: "Utánanézett", unit: "forrás")
        }
        if message.showsMemories {
            pill(.memories, symbol: "brain.head.profile", count: message.memoryCount, label: "Emlékek",
                 unit: message.isAttributed ? "emlékre építettem" : "emlék", pending: message.countsPending)
        }
        if message.showsFacts {
            pill(.facts, symbol: "book.pages.fill", count: message.facts.count, label: "Tudom rólad", unit: "tény",
                 pending: message.countsPending)
        }
        if !message.council.isEmpty {
            pill(.council, symbol: "person.2.fill", count: message.council.count, label: "Szakértők", unit: "vélemény")
        }
    }

    /// A raised mark: it opens what lies behind it. While the server still checks the counts it waits, pressed in.
    private func pill(_ key: ChatDetail, symbol: String, count: Int, label: String, unit: String,
                      pending: Bool = false) -> some View {
        Button { detail = key } label: {
            HStack(spacing: 8) {
                PCSymbol(symbol).font(.footnote).foregroundStyle(PC.ink2).frame(width: 24)
                if pending {
                    ProgressView().controlSize(.small).tint(PC.ink3)
                } else {
                    Text("\(count)").font(PCFont.number(17, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                }
            }
            .padding(.leading, 11).padding(.trailing, 14).frame(minHeight: 40)
            .background { if pending { PCPressed(radius: 20) } else { PCRaised(radius: 20) } }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .disabled(pending)
        .animation(PCMotion.micro, value: pending)
        .accessibilityLabel(pending ? "\(label), számolom" : "\(label), \(count) \(unit)")
        .accessibilityHint(pending ? "" : "Megnyitja a részleteket")
    }

    /// The three reactions as drawn round buttons; the picked one is pressed into the table.
    @ViewBuilder private var reactions: some View {
        ForEach(ChatReaction.allCases, id: \.self) { r in
            let picked = message.reaction == r
            Button { onReact(r) } label: {
                Image(systemName: Self.symbol(r, picked: picked))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(picked ? PC.actionText : message.reaction == nil ? PC.ink2 : PC.ink3)
                    .frame(width: 38, height: 38)
                    .background { if picked { PCPressed(radius: 19) } else { PCRaised(radius: 19) } }
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(PCPress())
            .accessibilityLabel(ChatAnswerView.label(r))
            .accessibilityAddTraits(picked ? .isSelected : [])
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    static func symbol(_ r: ChatReaction, picked: Bool) -> String {
        switch r {
        case .up: picked ? "hand.thumbsup.fill" : "hand.thumbsup"
        case .neutral: "minus"
        case .down: picked ? "hand.thumbsdown.fill" : "hand.thumbsdown"
        }
    }

    /// „Mélyebben · 1": the price on the button itself; a refusal opens the unlock sheet (the store decides).
    private func deepenButton(_ price: Int, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if deepening {
                    ProgressView().controlSize(.mini).tint(PC.ink2)
                } else {
                    PCSymbol("sparkles").font(.footnote.weight(.bold)).accessibilityHidden(true)
                }
                Text("Mélyebben · " + (price % 10 == 0 ? "\(price / 10)" : creditText(price)))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                VKCreditGlyph(color: PC.ink2, size: 13)
            }
            .foregroundStyle(PC.actionText)
            .padding(.horizontal, 16).frame(minHeight: 44)
            .background { PCRaised(radius: 22) }
            .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
        .disabled(deepening)
        .accessibilityLabel("Mélyebben, \(creditText(price)) kredit")
        .accessibilityHint("Az okos modell újra, részletesebben válaszol")
    }
}

/// Lays the marks left to right and wraps them (accessibility sizes, many marks).
private struct PCFlowMarks<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View { ChatFlow(spacing: 8) { content } }
}

// MARK: - The words

/// Atlas's Markdown in Porcelán: headings, bullet and numbered lists, **bold** and *italic* without the raw marks.
/// `cursor` adds the caret in the action colour while the answer is still arriving. Mirrors `ChatRichText`.
struct PChatRichText: View {
    let text: String
    var cursor = false

    var body: some View {
        let blocks = ChatText.blocks(text)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { i, block in
                line(block, last: i == blocks.count - 1)
            }
            if blocks.isEmpty && cursor { Text("▍").foregroundStyle(PC.action) }
        }
        .foregroundStyle(PC.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(ChatText.plain(text))
    }

    @ViewBuilder private func line(_ block: ChatTextBlock, last: Bool) -> some View {
        switch block {
        case .heading(let s):
            styled(s, last: last).font(PCFont.display(19, .semibold, relativeTo: .headline)).padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let s):
            styled(s, last: last).font(.body).lineSpacing(4)
        case .bullet(let s):
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Circle().fill(PC.ink3).frame(width: 6, height: 6)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
                styled(s, last: last).font(.body).lineSpacing(4)
            }
        case .numbered(let n, let s):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(n).").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink3)
                styled(s, last: last).font(.body).lineSpacing(4)
            }
        }
    }

    private func styled(_ s: String, last: Bool) -> Text {
        let body = Text(ChatText.inline(s))
        return cursor && last ? body + Text(" ▍").foregroundStyle(PC.action) : body
    }
}

// MARK: - What one question taught Atlas

/// „Megjegyezném" (*Igen* / *Ne*), „Megjegyeztem" (*Visszavonom*), „Már nem érvényes" (*Megint igaz*), „Elfelejtettem": Atlas's own small notes, each in
/// a well with the Atlas mark (read, with its one or two actions raised). Mirrors `TurnMemoryChips`.
struct PChatTurnMemory: View {
    let memory: TurnMemory
    @Environment(\.dynamicTypeSize) private var typeSize
    /// His last tap did not go through and the note came back: said under it, never silently.
    var problem: TurnMemoryProblem? = nil
    let onDecide: (TurnMemory.Item, TurnMemory.Decision) -> Void
    let onUndo: (TurnMemory.Item) -> Void
    let onRestore: (TurnMemory.Item) -> Void

    /// An answer said in words under the note's sentence, where an icon alone could be read the other way round.
    private struct WordAnswer { let title: String, hint: String, run: () -> Void }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(memory.proposed) { item in
                // mezo-r36n9.485.25: the third answer, when only he knows whether the two sentences exclude each other
                note("Megjegyezném", item.text, note: item.note, word: item.canKeepBoth
                     ? .init(title: "Mindkettő igaz", hint: "Megjegyzem, és a régit is megtartom") { onDecide(item, .keepBoth) } : nil,
                     stacks: item.canKeepBoth) {
                    PCRoundButton("xmark", label: "Ne", size: 40) { onDecide(item, .reject) }
                    PCRoundButton("checkmark", label: "Igen, jegyezd meg", filled: true, size: 40) { onDecide(item, .accept) }
                }
            }
            ForEach(memory.learned) { item in
                note("Megjegyeztem", item.text) {
                    if item.personId != nil || item.factId != nil {
                        PCRoundButton("arrow.uturn.backward", label: "Visszavonom", size: 40) { onUndo(item) }
                    }
                }
            }
            ForEach(memory.letGo) { item in
                note("Már nem érvényes", item.text,
                     word: .init(title: "Megint igaz", hint: "Visszahozom, és újra számítok rá") { onRestore(item) }) { EmptyView() }
            }
            ForEach(memory.restored) { item in
                note("Megint igaz", item.text) { EmptyView() }
            }
            ForEach(memory.forgotten) { item in
                note("Elfelejtettem", item.text) { EmptyView() }
            }
            if let problem {
                Text(problem.words).font(PCFont.footnote.weight(.medium)).foregroundStyle(problem == .offline ? PC.ink2 : PC.worseText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: problem) { _, now in
            if let now { AccessibilityNotification.Announcement(now.words).post() }
        }
    }

    private func note<Actions: View>(_ title: String, _ text: String, note: String? = nil, word: WordAnswer? = nil, stacks: Bool = false,
                                     @ViewBuilder actions: () -> Actions) -> some View {
        // three answers beside the words leave them no room at the largest text, so there the answers go under them
        let under = stacks && typeSize.isAccessibilitySize
        let row = under ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return row {
            PCAtlasMark(size: 22)
            VStack(alignment: .leading, spacing: 3) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(PCFont.label).foregroundStyle(PC.ink3)
                    Text(text).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    // Atlas 1.2 / mezo-r36n9.485.20: what accepting would replace, read before the Igen / Ne
                    if let note { Text(note).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
                }
                .accessibilityElement(children: .combine)
                if let word {
                    Button(action: word.run) {
                        Text(word.title).font(PCFont.label.weight(.semibold)).foregroundStyle(PC.actionText)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .padding(.bottom, -8)   // the word is small, its touch target reaches into the note's own margin
                    .buttonStyle(PCPress()).accessibilityHint(word.hint)
                }
            }
            if !under { Spacer(minLength: 4) }
            HStack(spacing: 6) { actions() }
        }
        .padding(.leading, 14).padding(.trailing, 8).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PCPressed(radius: 20) }
        .accessibilityElement(children: .contain)
    }
}
