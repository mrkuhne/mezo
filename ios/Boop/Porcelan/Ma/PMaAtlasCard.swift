import SwiftUI
import BoopCore
import BoopDesign

// Atlas on Ma, variant B „Atlas mondja el" (mezo-r36n9.532): the page's lead is Atlas saying the day's point, the figure
// on its right (owner, 2026-12-31). Under the title and its one sentence the message itself begins and fades out; a tap opens
// the whole of it in place, another closes it (owner, 2027-01-02: „lehetne hosszabb, fadelve és koppintásra expandel"). The
// sheet with the day's other messages and the earlier days is the „Többi üzenet" button under the open text; the review of a
// finished day is read there only.
// It has no pane of its own: the figure and the words stand in the page's landscape (`pcLandscape(.dusk)`, owner, 2026-12-31).

/// The text the card itself can open: the day's message, before the first one the brief in its own words. A brief of another
/// day (yesterday's, still on the screen after midnight) is not today's reading. nil = nothing but the title to say.
func maReadable(message: DayMessage?, brief: DayMessage?, day: String) -> DayMessage? {
    guard let m = message ?? (brief?.date == day ? brief : nil) else { return nil }
    let body = m.body.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    return body.isEmpty ? nil : DayMessage(date: m.date, part: m.part, title: m.title, lead: m.lead, body: body)
}

/// The sentence between the title and the text: never a long one (it is not cut), never what the text begins with.
func maLeadSentence(_ sentence: String?, body: [String]) -> String? {
    guard let s = sentence?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty, s.count <= 100,
          body.first?.hasPrefix(s) != true else { return nil }
    return s
}

struct PMaAtlasCard: View {
    /// The part of the day whose message leads; the morning's scene also stands with the brief's own sentence.
    var part: DayMessage.Part = .morning
    let headline: String
    /// The brief's one-sentence summary, the quiet second line. It stays at every text size: only the figure may go.
    var sentence: String? = nil
    /// What the card says aloud (whose message, the headline, the summary and its time).
    let spoken: String
    /// A message he has not opened yet.
    var isNew = false
    /// The message's own paragraphs (`maReadable`); empty when the card has no text of its own to open.
    var text: [String] = []
    /// The whole text is open.
    var open = false
    /// Only the sheet has more to read (the review of a finished day).
    var onlySheet = false
    var onToggle: () -> Void = {}
    /// The whole text stands on the card without opening it.
    var onRead: () -> Void = {}
    var onDiscuss: () -> Void = {}
    /// The sheet: the day's other messages, the earlier days.
    let onSheet: () -> Void
    /// How much of the text stands there before it is opened: about five lines.
    @ScaledMetric(relativeTo: .body) private var peek: CGFloat = 126
    @State private var full: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceTransparency) private var solid

    private var second: String? { maLeadSentence(sentence, body: text) }
    /// The largest text sizes show about as much of the screen, not five of their huge lines.
    private var limit: CGFloat { min(peek, 240) }
    /// A text hardly longer than the peek is not worth a tap.
    private var fits: Bool { full > 0 && full <= limit + 24 }
    private var whole: Bool { open || fits }
    private var opens: Bool { !text.isEmpty && !fits }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
            Button(action: opens ? onToggle : onSheet) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .bottom, spacing: 8) {
                        VStack(alignment: .leading, spacing: 12) {
                            messageChip
                            Text(headline).font(PCFont.display(28, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, PC.tilePadding).padding(.trailing, big ? PC.tilePadding : 0)
                        .padding(.bottom, second == nil && text.isEmpty ? 26 : 8)
                        .frame(maxHeight: .infinity, alignment: .center)
                        if !big {
                            PCFigureView(part.scene, object: part.object, fallback: part.fallback, hue: .recovery, height: 184, zoom: 1.2)
                                // never mirrored: every picture already looks left, towards the words (owner, 2026-12-31)
                                .frame(width: 128)
                                // the figure melts into the hill instead of ending on a line
                                .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                                     startPoint: .top, endPoint: .bottom))
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    if let second {
                        Text(second).font(PCFont.body).foregroundStyle(text.isEmpty ? PC.ink2 : PC.ink).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, PC.tilePadding).padding(.top, 6).padding(.bottom, text.isEmpty ? 16 : 10)
                    }
                }
                .padding(.top, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityValue(opens ? (open ? "Kinyitva" : "Összecsukva") : "")
            .accessibilityHint(opens ? (open ? "Összecsukja az üzenetet" : "Kinyitja az üzenetet") : "Megnyitja Atlas üzeneteit")
            // Voice Control taps what stands on the screen: the button's word, or the line on top
            .accessibilityInputLabels([readWord, isNew ? "Új üzenet" : "Atlas üzenete"])
            .accessibilityAddTraits(.isButton)
            .accessibilitySortPriority(1)
            if !text.isEmpty { words }
            if !text.isEmpty, whole { doors } else if !text.isEmpty || onlySheet { readButton }
            }
            .pcCard {
                // the landscape is not drawn with „Reduce Transparency" on: then the card is a card again
                if solid { PCRaised(tint: .recovery) } else { Color.clear }
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Whose words these are, and whether he has read them (owner, 2026-12-28).
    private var messageChip: some View {
        HStack(spacing: 6) {
            PCSymbol("bubble.left.and.text.bubble.right.fill").font(.system(size: 20))
            Text(isNew ? "Új üzenet" : "Atlas üzenete").font(PCCalm.name).lineLimit(1).fixedSize()
            if opens { Image(systemName: "chevron.down").font(.system(.footnote).weight(.semibold)).rotationEffect(.degrees(open ? 180 : 0)) }
        }
        .foregroundStyle(PCHue.recovery.text)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private var readWord: String { isNew ? "Elolvasom" : "Tovább olvasom" }

    /// The text itself: its beginning fading out, or the whole of it. VoiceOver reads it by paragraph once it is open.
    private var words: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, t in
                Text(t).font(PCFont.body).foregroundStyle(PC.ink2).lineSpacing(3).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { full = $0 }
        .frame(maxHeight: whole ? max(full, limit) : limit, alignment: .top)
        .fixedSize(horizontal: false, vertical: true)
        .clipped()
        .mask(LinearGradient(stops: [.init(color: .black, location: whole ? 1 : 0.35), .init(color: .black.opacity(whole ? 1 : 0), location: 1)],
                             startPoint: .top, endPoint: .bottom))
        .padding(.horizontal, PC.tilePadding).padding(.bottom, whole ? 16 : 8)
        .contentShape(Rectangle())
        .onTapGesture { if opens { onToggle() } }
        .accessibilityHidden(!whole)
        .onChange(of: fits, initial: true) { _, fits in if fits { onRead() } }
    }

    /// The visible door: strong while the message is new, quiet once read. VoiceOver has the card itself as the one door, so
    /// this is not read a second time.
    private var readButton: some View {
        let act = opens ? onToggle : onSheet
        return Group {
            if isNew { PCPrimaryButton(readWord, action: act) }
            else { PCQuietButton(title: readWord, chevron: onlySheet, action: act) }
        }
        .accessibilityHidden(true)
        .padding(.horizontal, PC.tilePadding).padding(.top, 4).padding(.bottom, PCCalm.padding)
    }

    /// Where the open text leads: into the chat about it, and to the day's other messages and the earlier days.
    private var doors: some View {
        let line = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return line {
            PCQuietButton(title: "Beszéljük meg", action: onDiscuss)
            PCQuietButton(title: "Többi üzenet", action: onSheet)
        }
        .padding(.horizontal, PC.tilePadding).padding(.top, 4).padding(.bottom, PCCalm.padding)
    }
}
