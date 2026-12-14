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
        VKTintCard(hue: VK.alvas2, strength: 0.18) {
            VStack(alignment: .leading, spacing: 14) {
                if isToday {
                TextField("", text: $draft, prompt: Text("Mi történt ma?").foregroundStyle(VK.ink3), axis: .vertical)
                    .lineLimit(2...6)
                    .font(.body).foregroundStyle(VK.ink)
                    .focused(typing)
                    .padding(14)
                    .background(VK.fg.opacity(0.06), in: .rect(cornerRadius: 16, style: .continuous))
                    .accessibilityLabel("Napló sor")
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { actions }
                    VStack(alignment: .leading, spacing: 10) { actions }
                }
                } else if GLLook.on {
                    GLIconButton("square.and.pencil", label: "Hozzáírás", action: onLonger)
                } else {
                    VKButton("Hozzáírás", primary: false, icon: "square.and.pencil", action: onLonger).vkHug()
                }
                if let problem { Text(problem).font(.footnote).foregroundStyle(VK.worse) }
                // in the Gleccser look the empty field is the empty state: no line under it
                if shown.isEmpty, GLLook.on {
                    EmptyView()
                } else if shown.isEmpty {
                    Text(isToday ? "Ma még nincs napló-sor." : "Erre a napra nincs napló-sor.").font(.footnote).foregroundStyle(VK.ink3)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(shown) { line in row(line) }
                    }
                }
            }
        }
    }

    @ViewBuilder private var actions: some View {
        if GLLook.on {
            // one row of round icon buttons: check = save, calendar = another day (faint while there is nothing to save)
            GLIconButton("checkmark", label: saving ? "Mentés folyamatban" : "Mentés", action: onSave)
                .disabled(words.isEmpty || saving)
            GLIconButton("calendar", label: "Másik napra", action: onLonger)
        } else {
            VKButton(saving ? "Mentés…" : "Mentés", primary: !words.isEmpty, icon: "checkmark", action: onSave).vkHug()
                .disabled(words.isEmpty || saving)
            VKButton("Másik napra", primary: false, icon: "calendar", action: onLonger).vkHug()
        }
    }

    private func row(_ line: LedgerJournal) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(naploTime(line.capturedAt, calendar: calendar)).font(.footnote.weight(.semibold)).monospacedDigit()
                .foregroundStyle(VK.ink3)
            Text(line.text ?? "").font(.body).foregroundStyle(VK.ink.opacity(0.9)).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if line.pending {
                Image(systemName: "icloud.slash").font(.footnote).foregroundStyle(VK.ink3)
                    .accessibilityLabel("Még nincs elküldve")
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Placeholder

struct NaploPlaceholderCards: View {
    var body: some View {
        VKSkeletonList("Töltöm a naplódat", heights: [140, 140, 140])
    }
}
