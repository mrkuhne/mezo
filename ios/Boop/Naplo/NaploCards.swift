import SwiftUI
import BoopCore
import BoopDesign

// The Napló tab's cards (`mezo-r36n9.288.5`), all from the S1 kit (spec §11).

// MARK: - Check-in

/// Today's latest check-in as the card shows it: the five core answers (1–10) and its time; nil = none today.
struct NaploCheckinSummary: Equatable {
    struct Item: Equatable, Identifiable { let id: String; let title: String; let value: Int?; let higherIsWorse: Bool }
    let time: Date
    let items: [Item]
    let count: Int

    static let order: [(key: String, title: String, worse: Bool)] = [
        ("energy", "Energia", false), ("mood", "Hangulat", false), ("stress", "Stressz", true),
        ("body", "Test", false), ("mental", "Fej", false),
    ]

    init?(_ checkIns: [LedgerCheckIn]) {
        // the newest answer of each item, so a short evening check-in does not blank the morning's other answers
        let sorted = checkIns.sorted { $0.capturedAt > $1.capturedAt }
        guard let latest = sorted.first(where: { c in Self.order.contains { c.values[$0.key] != nil } }) else { return nil }
        time = latest.capturedAt
        count = checkIns.count
        items = Self.order.map { o in
            Item(id: o.key, title: o.title, value: sorted.lazy.compactMap { $0.values[o.key] }.first, higherIsWorse: o.worse)
        }
    }
}

// MARK: - Journal

struct NaploJournalCard: View {
    let lines: [LedgerJournal]
    let calendar: Calendar
    @Binding var draft: String
    var typing: FocusState<Bool>.Binding
    let saving: Bool
    let problem: String?
    let onSave: () -> Void
    let onLonger: () -> Void
    var isToday = true

    private var shown: [LedgerJournal] {
        lines.filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.capturedAt > $1.capturedAt }
    }
    private var words: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if isToday {
                TextField("", text: $draft, prompt: Text("Mi történt ma?").foregroundStyle(RZ.ink3), axis: .vertical)
                    .lineLimit(2...6)
                    .font(.body).foregroundStyle(RZ.ink)
                    .focused(typing)
                    .rzWell(padding: 14)
                    .accessibilityLabel("Napló sor")
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { actions }
                    VStack(alignment: .leading, spacing: 10) { actions }
                }
            } else {
                RZPillButton("Hozzáírás", symbol: "square.and.pencil", style: .secondary, fill: false, action: onLonger)
            }
            if let problem { Text(problem).font(.footnote).foregroundStyle(RZ.alert) }
            if shown.isEmpty {
                Text(isToday ? "Ma még nincs napló-sor." : "Erre a napra nincs napló-sor.").font(.footnote).foregroundStyle(RZ.ink3)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { i, line in
                        if i > 0 || isToday || problem != nil { Rectangle().fill(RZ.hairline).frame(height: 0.6) }
                        row(line)
                    }
                }
            }
        }
        .rzPane()
    }

    @ViewBuilder private var actions: some View {
        RZPillButton(saving ? "Mentés…" : "Mentés", symbol: "checkmark", style: .secondary, fill: false, action: onSave)
            .disabled(words.isEmpty || saving)
        RZPillButton("Másik napra", symbol: "calendar", style: .quiet, fill: false, action: onLonger)
    }

    private func row(_ line: LedgerJournal) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(naploTime(line.capturedAt, calendar: calendar)).font(.footnote.weight(.semibold)).monospacedDigit()
                .foregroundStyle(RZ.copperText)
            Text(line.text ?? "").font(RZType.quote).foregroundStyle(RZ.ink).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if line.pending {
                Image(systemName: "icloud.slash").font(.footnote).foregroundStyle(RZ.ink3)
                    .accessibilityLabel("Még nincs elküldve")
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// „Atlas a napról" — a past day's review (the same chips, good and next as the review card) as a Rosé pane.
/// Built here from the review data, because the review card itself says „Boop" (mezo-r36n9.327).
struct NaploAtlasReview: View {
    let review: DayReview

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 8) {
                RZAtlasCoin(size: 44).accessibilityHidden(true)
                Text("Atlas a napról").font(RZType.title).foregroundStyle(RZ.ink).accessibilityAddTraits(.isHeader)
                RZOrnament()
            }
            .frame(maxWidth: .infinity)
            if !review.chips.isEmpty { NapErtekelesChips(chips: review.chips) }
            Text(review.good).font(RZType.quote).lineSpacing(3).foregroundStyle(RZ.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let next = review.next {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Másnapra").rzLabel(RZ.copperText, tracking: 1.6)
                    Text(next).font(RZType.quote).lineSpacing(3).foregroundStyle(RZ.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .rzWell(padding: 14)
                .accessibilityElement(children: .combine)
            }
        }
        .rzPane(lift: .floating)
    }
}

// MARK: - Placeholder

struct NaploPlaceholderCards: View {
    var body: some View {
        VKSkeletonList("Töltöm a naplódat", heights: [140, 140, 140])
    }
}
