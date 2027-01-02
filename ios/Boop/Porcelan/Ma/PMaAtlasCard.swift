import SwiftUI
import BoopCore
import BoopDesign

// Atlas on Ma, variant B „Atlas mondja el" (mezo-r36n9.532): the page's lead is Atlas saying the day's point, the figure
// on its right (owner, 2026-12-31). The whole card opens his message, and the button under it says that there is more to
// read there (owner, 2027-01-02: „el van rejtve, hogy ha rámész, akkor van gazdagabb üzenet"; the „Következik" row that
// stood in its place is gone). The review of yesterday is a step back in that sheet (owner, 2026-12-28: no logo and no
// „Tegnap" button on the card).
// It has no pane of its own: the figure and the words stand in the page's landscape (`pcLandscape(.dusk)`, owner, 2026-12-31).

/// Is there more behind the card than what it already says? Only then does it offer the reading. `brief` is the brief in
/// its own words: one of another day (yesterday's, still on the screen after midnight) is not what the sheet opens on.
func maHasMoreToRead(message: DayMessage?, hasReview: Bool, brief: DayMessage?, day: String) -> Bool {
    if hasReview { return true }
    let texts = message?.body ?? (brief?.date == day ? brief?.body : nil) ?? []
    return texts.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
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
    let onToday: () -> Void
    /// There is a longer text behind the card (`maHasMoreToRead`).
    var hasMore = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceTransparency) private var solid

    /// The summary only when it is short enough to sit in about two lines; a longer one is never cut.
    private var second: String? {
        guard let sentence, !sentence.isEmpty, sentence.count <= 100 else { return nil }
        return sentence
    }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
            Button(action: onToday) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .bottom, spacing: 8) {
                        VStack(alignment: .leading, spacing: 12) {
                            messageChip
                            Text(headline).font(PCFont.display(28, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, PC.tilePadding).padding(.trailing, big ? PC.tilePadding : 0)
                        .padding(.bottom, second == nil ? 26 : 8)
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
                        Text(second).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, PC.tilePadding).padding(.top, 6).padding(.bottom, 16)
                    }
                }
                .padding(.top, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityHint("Megnyitja Atlas üzenetét")
            // Voice Control taps what stands on the screen: the button's word, or the line on top
            .accessibilityInputLabels([readWord, isNew ? "Új üzenet" : "Atlas üzenete"])
            .accessibilityAddTraits(.isButton)
            .accessibilitySortPriority(1)
            if hasMore { readButton }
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
        }
        .foregroundStyle(PCHue.recovery.text)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private var readWord: String { isNew ? "Elolvasom" : "Tovább olvasom" }

    /// The visible door to the whole message: strong while it is new, quiet once read. VoiceOver has the card itself as
    /// the one door, so this is not read a second time.
    private var readButton: some View {
        Group {
            if isNew { PCPrimaryButton(readWord, action: onToday) }
            else { PCQuietButton(title: readWord, chevron: true, action: onToday) }
        }
        .accessibilityHidden(true)
        .padding(.horizontal, PC.tilePadding).padding(.top, 4).padding(.bottom, PCCalm.padding)
    }
}
