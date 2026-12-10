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

/// „Mai négy" (mezo-r36n9.340 spec §5.6, the approved spike): the day's four check-in moments side by side — done
/// with its time and an energy ring (tap → its answers), missed with *Pótlom* inside the 7-day window, the open one
/// with *Most kitöltöm*, the rest still ahead. At large type the four columns wrap 2 × 2.
struct NaploFourStrip: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let checkIns: [LedgerCheckIn]
    let detail: (LedgerCheckIn) -> AnyView
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    /// Today with the open moment already done: a fresh check-in overwrites it (nil on other days).
    var onNew: (() -> Void)? = nil
    @State private var selected: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let hues: [String: Color] = [
        "06:30": Color(red: 1.0, green: 0.80, blue: 0.35), "10:00": VK.terheles, "14:00": VK.fat, "20:00": VK.alvas,
    ]

    private var doneCount: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            let title = Text("A nap négy bejelentkezése").font(.headline).foregroundStyle(VK.ink)
                .accessibilityAddTraits(.isHeader)
            let count = Text("\(doneCount) / 4 kész").font(.subheadline.weight(.semibold)).foregroundStyle(VK.regen)
            if typeSize >= .accessibility1 {
                VStack(alignment: .leading, spacing: 4) { title; count }
            } else {
                HStack { title; Spacer(); count }
            }
            let columns = typeSize >= .accessibility1 ? [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)]
                : Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 4)
            LazyVGrid(columns: columns, alignment: .center, spacing: 14) {
                ForEach(moments) { column($0) }
            }
            if let slot = selected, let c = checkIns.filter({ $0.slot == slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
                detail(c).transition(.opacity)
            } else if doneCount > 0 {
                Text("Koppints egy kész bejelentkezésre a válaszaidért.").font(.footnote).foregroundStyle(VK.ink3)
            }
            if let onNew, !moments.contains(where: { $0.state == .now }) {
                NaploPillButton(title: "Új bejelentkezés", icon: "plus", prominent: false, action: onNew)
            }
        }
        .padding(18).background { VKCardBackground() }
        .vkTint(VK.regen, strength: 0.12)
        .animation(.easeInOut(duration: 0.25), value: selected)
    }

    @ViewBuilder private func column(_ m: DayFour.Moment) -> some View {
        let hue = Self.hues[m.slot] ?? VK.regen
        VStack(spacing: 8) {
            Text(m.title.uppercased()).font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(VK.ink2)
                .lineLimit(1).minimumScaleFactor(0.7)
            ZStack {
                Circle().fill(VK.track)
                switch m.state {
                case .done(_, let energy):
                    if let energy {
                        Circle().trim(from: 0, to: CGFloat(energy) / 10).stroke(hue, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Text("\(energy)").font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
                    } else {
                        Circle().stroke(hue, lineWidth: 5)
                    }
                    if selected == m.slot { Circle().strokeBorder(VK.fg.opacity(0.8), lineWidth: 1.5).padding(-4) }
                case .missed:
                    Circle().strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                case .now:
                    Circle().strokeBorder(hue, lineWidth: 2)
                    Circle().fill(hue.opacity(0.25)).padding(8)
                case .upcoming:
                    Circle().strokeBorder(VK.hairline, lineWidth: 2)
                }
            }
            .frame(width: 54, height: 54)
            switch m.state {
            case .done(let time, _):
                Text(naploTime(time, calendar: calendar)).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
                Text("energia").font(.caption2).foregroundStyle(VK.ink3)
            case .missed(let catchUp):
                Text("kimaradt").font(.footnote).foregroundStyle(VK.ink2)
                if catchUp { pill("Pótlom") { onCatchUp(m.slot) } }
            case .now:
                pill("Most kitöltöm") { onNow(m.slot) }
            case .upcoming(let when):
                Text(when).font(.footnote).foregroundStyle(VK.ink3).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            if case .done = m.state { selected = selected == m.slot ? nil : m.slot }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(a11y(m))
        .accessibilityAddTraits({ if case .done = m.state { return .isButton } else { return [] } }())
    }

    private func pill(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.caption.weight(.bold)).foregroundStyle(VK.onHue).lineLimit(2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 10).padding(.vertical, 5).frame(minHeight: 32).background(Capsule().fill(Color.white))
        }
        .buttonStyle(.plain)
    }

    private func a11y(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, let energy):
            "\(m.title): kész \(naploTime(time, calendar: calendar))-kor" + (energy.map { ", energia \($0)" } ?? "")
        case .missed(let catchUp): "\(m.title): kimaradt" + (catchUp ? ", pótolható" : "")
        case .now: "\(m.title): most kitölthető"
        case .upcoming(let when): "\(m.title): \(when)"
        }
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
                    if prominent { Capsule().fill(VK.fg.opacity(0.95)) }
                    else { Capsule().fill(VK.fg.opacity(0.08)).overlay(Capsule().strokeBorder(VK.fg.opacity(0.16), lineWidth: 1)) }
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
                    .background(VK.fg.opacity(0.06), in: .rect(cornerRadius: 16, style: .continuous))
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
