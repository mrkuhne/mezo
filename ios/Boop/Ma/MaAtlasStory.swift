import SwiftUI
import BoopCore
import BoopDesign

/// What Atlas says about today, for the story page (text diet round 2, owner 2026-12-14).
struct MaAtlasStory: Equatable {
    let title: String
    let text: String
    let time: String?
    let today: Bool
}

/// The page behind the morning card: a tall photo header with Atlas's headline, the time small, his whole message in
/// the quote face, then „A tegnapod” (his short review of yesterday, opening its own sheet) and the chat pill.
struct MaAtlasStoryPage: View {
    let story: MaAtlasStory
    let review: DayReview?
    let onChat: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var reviewOpen: DayReview?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                RZPhotoCard(photo: .ma, title: story.title, height: 320)
                    .padding(.top, 56)
                if let time = story.time {
                    Text(story.today ? "Ma \(time)" : time).rzLabel(RZ.ink3)
                        .accessibilityLabel(story.today ? "Ma \(time)-kor" : time)
                }
                Text(story.text).font(RZType.quote).lineSpacing(6).foregroundStyle(RZ.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let review {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("A tegnapod").font(RZType.title).foregroundStyle(RZ.ink).accessibilityAddTraits(.isHeader)
                        RZPillRow(symbol: "moon.stars", medal: .cocoa, title: review.preview, detail: nil) { reviewOpen = review }
                            .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
                    }
                }
                RZPillButton("Beszéljük meg", style: .primary, action: onChat)
                    .padding(.top, 6)
            }
            .padding(.horizontal, RZ.Space.page)
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background { RZGround(.ma) }
        .vkPageBar(onBack: { dismiss() })
        .sheet(item: $reviewOpen) { review in
            NapErtekelesSheet(review: review,
                              eyebrow: NaploDate.label(review.date, today: evadToday(BoopClock.now()), calendar: .current),
                              onAsk: { reviewOpen = nil; onChat() })
                .vkSheetStyle([.large])
        }
    }
}
