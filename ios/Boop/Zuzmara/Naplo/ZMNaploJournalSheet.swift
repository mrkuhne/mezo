import SwiftUI
import BoopCore
import BoopDesign

/// The journal sheet in Atlas · Zúzmara (mezo-r36n9.439): `JournalSheet` shows this when the look is on. Same
/// behaviour line for line — the field, „Melyik nap" (Ma · Tegnap · Más nap, a week back), the same save through
/// `captureJournal` at the chosen day, the same toast and error — on the frost ground with the kit's tiles.
/// Opened from the Napló's book tile and the „+" panel's Napló door. Codex-átvétel: the window head („Mi jár a
/// fejedben?" over the dusk lake), a calm writing well, a mic that fills the field (the phone's transcript, or online
/// the server's — as the goal field's mic) and a round check that saves.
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
    @State private var listening = false

    private var words: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZM.gap) {
                head
                field
                whenTile
            }
            .padding(.horizontal, ZM.margin)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { ZMGround() }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Kész") { focused = false }
            }
        }
        .onAppear { focused = true }
        .onDisappear {
            // a recording left running when the sheet goes is stopped and thrown away
            if listening, let recorder = ritmus?.recorder { Task { if let c = await recorder.stop() { recorder.discard(c) } } }
        }
        .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: picking)
    }

    // MARK: - parts

    /// The window head: the chosen day and Atlas's question over the Napló's dusk lake; the close button on the glass.
    private var head: some View {
        let label = whenLabel(when, now: BoopClock.now(), withTime: false, calendar: .current)
        return ZMWindow(.naplo, height: 196) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    ZMGlyphView(.naplo, size: 13, weight: 1.6)
                    Text(label.uppercased()).font(.caption.weight(.bold)).tracking(1.6)
                }
                .opacity(0.9)
                Text("Mi jár a fejedben?").font(.system(.title, design: .serif).weight(.medium))
                    .lineLimit(2).minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
            }
            .shadow(color: .black.opacity(0.3), radius: 5, y: 1)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Napló, \(label). Mi jár a fejedben?")
        }
        .overlay(alignment: .topTrailing) {
            ZMCoinButton(.close, label: "Bezárom") { dismiss() }.padding(12)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.top, 16)
    }

    /// The calm writing well; under it the mic (left) and the round check that saves (right).
    private var field: some View {
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                TextField("Mi történt?", text: $text, prompt: Text("Írj pár sort…").foregroundStyle(ZM.ink3), axis: .vertical)
                    .lineLimit(4...10)
                    .font(.system(.body, design: .serif)).foregroundStyle(ZM.ink).lineSpacing(3)
                    .focused($focused)
                    .padding(14)
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ZM.sunk))
                    .accessibilityHint("A Napló oldalon látod a nap sorai között; az esti zárás külön kérdez rá a napra.")
                if let problem {
                    Text(problem).font(.footnote).foregroundStyle(ZM.watch)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 10) {
                    if let ritmus, ritmus.recorder != nil {
                        ZMRoundButton(.mic, label: listening ? "Felvétel leállítása" : "Diktálás",
                                      hint: listening ? "Leállítja, és beírja, amit hallott" : "Elindítja a felvételt; amit mondasz, a mezőbe kerül",
                                      kind: listening ? .prominent : .quiet) { mic() }
                            .disabled(!listening && !ritmus.voiceInputAvailable(ritmus.recorder))
                            .opacity(!listening && !ritmus.voiceInputAvailable(ritmus.recorder) ? 0.5 : 1)
                        if listening {
                            Circle().fill(ZM.watch).frame(width: 8, height: 8).accessibilityHidden(true)
                        }
                    }
                    Spacer(minLength: 0)
                    ZMRoundButton(.check, label: "Mentem", hint: "Elmenti a napló-sort a választott napra",
                                  kind: words.isEmpty ? .quiet : .prominent, busy: busy) { Task { await save() } }
                        .disabled(busy || words.isEmpty)
                        .opacity(words.isEmpty ? 0.55 : 1)
                }
            }
        }
    }

    /// One tap to talk, one to stop; what was heard is added to the field (the owner saves it) — the goal field's way.
    private func mic() {
        guard let ritmus, let recorder = ritmus.recorder else { return }
        if !listening {
            Task {
                do { try await recorder.start(); listening = true; problem = nil }
                catch { listening = false; problem = MicCopy.line(for: error) }
            }
            return
        }
        listening = false
        Task {
            guard let capture = await recorder.stop() else { return }
            switch await ritmus.heardSpeech(capture, speechDenied: recorder.speechDenied) {
            case .text(let heard):
                let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                text = t.isEmpty ? heard : t + " " + heard
            case .problem(let line): problem = line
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
