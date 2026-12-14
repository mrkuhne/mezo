import SwiftUI
import BoopCore
import BoopDesign

/// **„Írok egy sort”** — the journal entry as a Menta data-entry flow. It saves through exactly what the existing
/// `JournalSheet` saves through (`RitmusEnvironment.captureJournal`: outbox first with rollback, then the ledger as
/// pending, then a send), with the same fields (the text, „Melyik nap”: now / yesterday / a moment of his own within
/// the last seven days) and the same words for success and failure. Presented from the page root.
struct MentaJournalSheet: View {
    let env: RitmusEnvironment
    /// Where „Melyik nap” starts: now, or the day the page shows when that is a recent past day.
    var initial: WhenChoice = .now
    /// Called with the success line („Naplóba írva · tegnap”) after the line is kept on the phone.
    let onDone: (String) -> Void
    let onClose: () -> Void

    @State private var text = ""
    @State private var when: WhenChoice
    @State private var busy = false
    @State private var problem: String?
    @FocusState private var focused: Bool

    init(env: RitmusEnvironment, initial: WhenChoice = .now, onDone: @escaping (String) -> Void, onClose: @escaping () -> Void) {
        self.env = env
        self.initial = initial
        self.onDone = onDone
        self.onClose = onClose
        _when = State(initialValue: initial)
        #if DEBUG
        _text = State(initialValue: UserDefaults.standard.string(forKey: "mtJournalText") ?? "")
        #endif
    }

    private enum Pick: Hashable { case now, yesterday, other }

    private var words: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var calendar: Calendar { .current }

    private var pick: Binding<Pick> {
        Binding(get: {
            switch when { case .now: .now; case .yesterday: .yesterday; case .other: .other }
        }, set: { p in
            let now = BoopClock.now()
            switch p {
            case .now: when = .now
            case .yesterday: when = .yesterday
            case .other:
                if case .other = when { return }
                when = .other(whenClamp(whenResolved(when, now: now, calendar: calendar), now: now, calendar: calendar))
            }
        })
    }

    var body: some View {
        let now = BoopClock.now()
        MTSheetFrame(eyebrow: "Napló", title: "Egy sor a napról", onClose: onClose) {
            VStack(alignment: .leading, spacing: MT.s5) {
                VStack(alignment: .leading, spacing: MT.s3) {
                    HStack(spacing: MT.s3) {
                        MTObject(name: "notebook", size: 44, grounded: false)
                        Text("Mi történt?").font(MT.head).foregroundStyle(MT.ink)
                    }
                    TextField("Mi történt?", text: $text,
                              prompt: Text("Egy sor is elég…").foregroundStyle(MT.ink3), axis: .vertical)
                        .lineLimit(4...10)
                        .font(MT.display(18, .medium, relativeTo: .body))
                        .foregroundStyle(MT.ink)
                        .focused($focused)
                        .padding(MT.s4)
                        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                        .background(MT.milkStrong, in: .rect(cornerRadius: MT.rTile, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: MT.rTile, style: .continuous).strokeBorder(MT.hairline, lineWidth: 1) }
                }
                .padding(MT.s5)
                .mtMilk()

                VStack(alignment: .leading, spacing: MT.s3) {
                    Text("Melyik nap").font(MT.head).foregroundStyle(MT.ink)
                    MTSegment(options: [(Pick.now, "Ma"), (Pick.yesterday, "Tegnap"), (Pick.other, "Másik nap")],
                              selection: pick)
                    if case .other(let date) = when {
                        DatePicker("Mikor", selection: Binding(
                            get: { date },
                            set: { when = .other(whenClamp($0, now: BoopClock.now(), calendar: calendar)) }),
                                   in: whenEarliest(now: now, calendar: calendar)...now,
                                   displayedComponents: [.date, .hourAndMinute])
                            .datePickerStyle(.compact)
                            .tint(MT.leaf)
                            .frame(minHeight: 44)
                            .environment(\.locale, Locale(identifier: "hu_HU"))
                    }
                    Text("Ide kerül: \(whenLabel(when, now: now, withTime: true, calendar: calendar))")
                        .font(MT.caption).foregroundStyle(MT.ink3)
                }
                .padding(MT.s5)
                .mtMilk()

                Text("A Napló oldalon látod a nap sorai között; az esti zárás külön kérdez rá a napra.")
                    .font(MT.caption).foregroundStyle(MT.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } foot: {
            VStack(spacing: MT.s3) {
                if let problem { MTProblem(kind: .error, text: problem) }
                MTIconPill(symbol: "checkmark", label: "Mentem", kind: .primary, busy: busy) { Task { await save() } }
                    .disabled(words.isEmpty || busy)
                    .opacity(words.isEmpty ? 0.5 : 1)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Kész") { focused = false }
            }
        }
        .onAppear { focused = true }
    }

    private func save() async {
        guard !words.isEmpty, !busy else { return }
        busy = true
        defer { busy = false }
        let now = BoopClock.now()
        do {
            try await env.captureJournal(text: words, at: whenResolved(when, now: now, calendar: calendar))
            MTHaptic.done()
            onDone(whenToast("Naplóba írva", choice: when, now: now, calendar: calendar))
        } catch {
            MTHaptic.warn()
            problem = "Nem tudtam eltenni a telefonra — próbáld újra."
        }
    }
}
