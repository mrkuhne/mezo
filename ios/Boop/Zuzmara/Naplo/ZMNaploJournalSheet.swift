import SwiftUI
import BoopCore
import BoopDesign

/// The journal sheet in Atlas · Zúzmara (mezo-r36n9.439): `JournalSheet` shows this when the look is on. Same
/// behaviour line for line — the field, „Melyik nap" (Ma · Tegnap · Más nap, a week back), the same save through
/// `captureJournal` at the chosen day, the same toast and error — on the frost ground with the kit's tiles.
/// Opened from the Napló's „Másik napra" / „Hozzáírás" and the „+" panel's Napló door.
struct ZMNaploJournalSheet: View {
    let onDone: (String?) -> Void
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var text = ""
    @State private var busy = false
    @State private var problem: String?
    @FocusState private var focused: Bool
    @State private var when: WhenChoice = .previewDefault
    /// The date picker is open (the kit's „Más nap" chip).
    @State private var picking = false

    private var words: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZM.gap) {
                head
                field
                whenTile
                Text("A Napló oldalon látod a nap sorai között; az esti zárás külön kérdez rá a napra.")
                    .font(.footnote).foregroundStyle(ZM.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
            }
            .padding(.horizontal, ZM.margin)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { ZMGround() }
        .safeAreaInset(edge: .bottom) { foot }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Kész") { focused = false }
            }
        }
        .onAppear { focused = true }
        .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: picking)
    }

    // MARK: - parts

    private var head: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("ATLAS · GYORS RÖGZÍTÉS").font(.caption.weight(.bold)).tracking(2.4).foregroundStyle(ZM.glacier)
                    .accessibilityLabel("Gyors rögzítés")
                Text("Napló").font(.system(.largeTitle, weight: .light)).foregroundStyle(ZM.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 8)
            ZMCoinButton(.close, label: "Bezárom") { dismiss() }
        }
        .padding(.top, 22)
        .padding(.bottom, 6)
    }

    private var field: some View {
        ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                ZMLabel("Mi történt?", ink: .secondary)
                TextField("Mi történt?", text: $text, prompt: Text("Egy sor is elég…").foregroundStyle(ZM.ink3), axis: .vertical)
                    .lineLimit(3...8)
                    .font(.body).foregroundStyle(ZM.ink)
                    .focused($focused)
            }
        }
    }

    /// „Melyik nap": the same choice wiring as `VWhenRow` / `VKWhenRow`, in the kit's chips.
    private var whenTile: some View {
        let current = BoopClock.now()
        let calendar = Calendar.current
        let label = whenLabel(when, now: current, withTime: false, calendar: calendar)
        return ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    ZMNaploHead(.calendar, "Melyik nap")
                    Spacer(minLength: 8)
                    Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.glacier)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Melyik nap: \(label)")
                HStack(spacing: 8) {
                    chip("Ma", on: isNow && !picking) { picking = false; when = .now }
                    chip("Tegnap", on: isYesterday && !picking) { picking = false; when = .yesterday }
                    chip("Más nap", on: picking) {
                        picking.toggle()
                        if picking, case .now = when { when = .other(current) }
                    }
                }
                if picking {
                    DatePicker("Melyik nap", selection: Binding(get: { whenResolved(when, now: current, calendar: calendar) },
                                                                set: { when = .other(whenClamp($0, now: current, calendar: calendar)) }),
                               in: whenEarliest(now: current, calendar: calendar)...current, displayedComponents: [.date])
                        .datePickerStyle(.compact).labelsHidden().tint(ZM.glacier)
                        .environment(\.locale, Locale(identifier: "hu_HU"))
                    Text("Egy hétre visszamenőleg tudsz rögzíteni.").font(.footnote).foregroundStyle(ZM.ink3)
                }
            }
        }
    }

    private var isNow: Bool { if case .now = when { true } else { false } }
    private var isYesterday: Bool { if case .yesterday = when { true } else { false } }

    private func chip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZMChip(title, on: on).frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(ZMPressStyle(tick: false))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .sensoryFeedback(.selection, trigger: on)
    }

    private var foot: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let problem {
                Text(problem).font(.footnote).foregroundStyle(ZM.watch).frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer(minLength: 0)
                ZMButton(busy ? "Rögzítem…" : "Mentem", glyph: .check, kind: .primary) { Task { await save() } }
                    .disabled(busy || words.isEmpty)
                    .opacity(words.isEmpty ? 0.55 : 1)
            }
        }
        .padding(.horizontal, ZM.margin).padding(.top, 18).padding(.bottom, 10)
        // solid behind the button: with the keyboard up the short sheet's hint scrolls under the foot
        .background(LinearGradient(stops: [.init(color: ZM.ground2.opacity(0), location: 0),
                                           .init(color: ZM.ground2, location: 0.3)],
                                   startPoint: .top, endPoint: .bottom).allowsHitTesting(false))
    }

    // MARK: - save (as JournalSheet)

    private func save() async {
        guard let ritmus, !words.isEmpty else { return }
        busy = true
        defer { busy = false }
        let now = BoopClock.now()
        do {
            try await ritmus.captureJournal(text: words, at: whenResolved(when, now: now, calendar: .current))
            onDone(whenToast("Naplóba írva", choice: when, now: now, calendar: .current))
        } catch {
            problem = "Nem tudtam eltenni a telefonra — próbáld újra."
        }
    }
}
