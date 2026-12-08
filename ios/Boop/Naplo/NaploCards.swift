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

struct NaploCheckinCard: View {
    let checkIn: NaploCheckinSummary?
    let calendar: Calendar
    let evening: Bool
    var isToday = true
    let onCheckIn: () -> Void
    let onClose: () -> Void

    var body: some View {
        VKTintCard(hue: VK.regen) {
            VStack(alignment: .leading, spacing: 14) {
                VKGlossCardHead(symbol: "checkmark.bubble.fill", art: "ikon-checkin", hue: VK.regen, title: "Bejelentkezés",
                           trailing: checkIn.map { "\(naploTime($0.time, calendar: calendar))" }, arrow: false)
                if let checkIn {
                    VStack(spacing: 10) {
                        ForEach(checkIn.items) { item in bar(item) }
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    Text(isToday ? "Még nincs mai bejelentkezés. Fél perc, és Boop jobban érti a napodat."
                                 : "Erre a napra nincs bejelentkezés.")
                        .font(.body).foregroundStyle(VK.ink.opacity(0.88)).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if isToday {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { buttons }
                        VStack(alignment: .leading, spacing: 10) { buttons }
                    }
                }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        NaploPillButton(title: checkIn == nil ? "Bejelentkezés" : "Új bejelentkezés", icon: "plus", prominent: checkIn == nil,
                        action: onCheckIn)
        if evening {
            NaploPillButton(title: "Napzárás", icon: "moon.stars.fill", prominent: false, action: onClose)
        }
    }

    private func bar(_ item: NaploCheckinSummary.Item) -> some View {
        HStack(spacing: 10) {
            Text(item.title).font(.subheadline).foregroundStyle(VK.ink2)
                .frame(minWidth: 78, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    if let v = item.value {
                        Capsule().fill(color(item, v)).frame(width: geo.size.width * CGFloat(v) / 10)
                    }
                }
            }
            .frame(height: 6)
            Text(item.value.map(String.init) ?? "–").font(.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(item.value == nil ? VK.ink3 : VK.ink).frame(minWidth: 22, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.value.map { "\(item.title): \($0) a tízből" } ?? "\(item.title): nincs válasz")
    }

    private func color(_ item: NaploCheckinSummary.Item, _ v: Int) -> Color {
        let good = item.higherIsWorse ? v <= 4 : v >= 7
        let bad = item.higherIsWorse ? v >= 7 : v <= 3
        return good ? VK.regen : (bad ? VK.worse : Color.white.opacity(0.55))
    }
}

struct NaploPillButton: View {
    let title: String
    let icon: String
    let prominent: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(prominent ? VK.ground : VK.ink)
                .padding(.horizontal, 18).frame(minHeight: 50)
                // §12.3: primary = white capsule, ground-colour label; secondary = white 8 % with a white 16 % rim
                .background {
                    if prominent { Capsule().fill(.white.opacity(0.95)) }
                    else { Capsule().fill(.white.opacity(0.08)).overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 1)) }
                }
        }
        .buttonStyle(PressStyle())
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
                    .background(Color.white.opacity(0.06), in: .rect(cornerRadius: 16, style: .continuous))
                    .accessibilityLabel("Napló sor")
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { actions }
                    VStack(alignment: .leading, spacing: 10) { actions }
                }
                } else {
                    NaploPillButton(title: "Hozzáírás", icon: "square.and.pencil", prominent: false, action: onLonger)
                }
                if let problem { Text(problem).font(.footnote).foregroundStyle(VK.worse) }
                if shown.isEmpty {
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
        NaploPillButton(title: saving ? "Mentés…" : "Mentés", icon: "checkmark", prominent: !words.isEmpty, action: onSave)
            .disabled(words.isEmpty || saving)
        NaploPillButton(title: "Másik napra", icon: "calendar", prominent: false, action: onLonger)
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
        VStack(spacing: VK.gap) {
            ForEach(0..<3, id: \.self) { _ in
                VKCardBackground().frame(height: 140)
            }
        }
        .redacted(reason: .placeholder)
        .accessibilityLabel("Betöltés")
    }
}
