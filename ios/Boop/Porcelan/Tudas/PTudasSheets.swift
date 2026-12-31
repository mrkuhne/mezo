import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 6 · the sheets and small parts of „Mit tud rólam Atlas" (`mezo-r36n9.421.35`)
//
// `TudasEditSheet`, `TudasEvidenceCard`, `TudasPauseRow`, `TudasPauseSheet` and `TudasPauseStrip` in Porcelán: the same
// stores, the same calls, the same words; the canon's sheet (title, one scene, round close, the one save at the bottom
// right), neutral (#274).

/// „Javítom": the fact's text in a well, the count of 500, the save; a person's fact goes to its own call, as before.
struct PTudasEditSheet: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    @Environment(\.dismiss) private var dismiss
    let fact: TudasFact
    @State private var text: String
    @State private var error: String?
    @State private var saving = false
    @FocusState private var focused: Bool

    init(fact: TudasFact) {
        self.fact = fact
        _text = State(initialValue: fact.text)
    }

    private var unchanged: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines) == fact.text }

    var body: some View {
        PCSheetPage("Javítom", scene: "iras", closeLabel: "Mégse", figureShown: !focused, onClose: { dismiss() }) {
            PCSheetNote("Írd át úgy, ahogy igaz. Ezután így emlékszem rá.")
            VStack(alignment: .trailing, spacing: 8) {
                TextEditor(text: $text)
                    .focused($focused)
                    .font(.body).foregroundStyle(PC.ink)
                    .scrollContentBackground(.hidden)
                    .padding(12)
                    .frame(minHeight: 140)
                    .background { PCPressed() }
                    .accessibilityLabel("A tény szövege")
                Text("\(text.count) / 500").font(PCFont.label).monospacedDigit()
                    .foregroundStyle(text.count > 500 ? PC.worseText : PC.ink3)
                    .accessibilityLabel("\(text.count) karakter az 500-ból")
            }
        } foot: {
            PCSheetFoot(saving ? "Mentem…" : "Mentés", busy: saving, disabled: unchanged, problem: error) { save() }
        }
        .onAppear { focused = true }
    }

    private func save() {
        guard let store else { return }
        saving = true; error = nil
        Task {
            let line: String? = if let pid = fact.personID {
                await store.editPersonFact(personID: pid, factID: fact.id, text: text)
            } else {
                await store.edit(factID: fact.id, text: text)
            }
            saving = false
            if let line { error = line } else { dismiss() }
        }
    }
}

/// „Honnan tudom": the records behind a fact, loaded when its page shows; nothing at all when there is none.
/// The lines are `TudasEvidenceCard.lines`, shared.
struct PTudasEvidence: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    let factID: String
    let hue: PCHue

    private var items: [FactEvidenceItem] { store?.evidence[factID] ?? [] }

    var body: some View {
        Group {
            let lines = TudasEvidenceCard.lines(items)
            if !lines.isEmpty {
                PCTile {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            PCSymbol("magnifyingglass", size: 16).foregroundStyle(PC.ink2).accessibilityHidden(true)
                            Text("Honnan tudom").font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                        }
                        PCWell {
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(Array(lines.enumerated()), id: \.offset) { i, l in
                                    if i > 0 { PCRule(inset: 0) }
                                    VStack(alignment: .leading, spacing: 3) {
                                        if let head = l.head { Text(head).font(PCFont.label).foregroundStyle(PC.ink3) }
                                        Text(l.body).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .accessibilityElement(children: .combine)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .task(id: factID) { await store?.loadEvidence(factID: factID) }
    }
}

// MARK: - „Most ne tanulj"

/// The switch at the foot of the page; turning it on asks how long first, turning it off resumes at once.
struct PTudasPauseRow: View {
    @Environment(LearningPauseStore.self) private var pause: LearningPauseStore?
    @State private var choosing = false

    var body: some View {
        if let pause {
            VStack(alignment: .leading, spacing: 8) {
                PCTray {
                    PCSwitchRow("Most ne tanulj",
                                line: pause.isPaused ? "Szünetel · \(pause.label)" : "Szüneteltetheted, hogy most semmit ne jegyezzek meg.",
                                symbol: "brain",
                                isOn: Binding(get: { pause.isPaused }, set: { on in
                                    if on { choosing = true } else { Task { await pause.resume() } }
                                }))
                        .disabled(pause.busy)
                }
                if let e = pause.error {
                    Text(e).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.worseText).padding(.horizontal, 4)
                }
            }
            .sheet(isPresented: $choosing) { PTudasPauseSheet().pcSheetStyle() }
            #if DEBUG
            .task { if UserDefaults.standard.string(forKey: "pTudasSheet") == "pause" { choosing = true } }
            #endif
        }
    }
}

/// How long: the promise in Atlas's voice, then the three durations; a tap starts the pause and closes the sheet.
struct PTudasPauseSheet: View {
    @Environment(LearningPauseStore.self) private var pause: LearningPauseStore?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PCSheetPage("Most ne tanulj", scene: "piheno", closeLabel: "Mégse", onClose: { dismiss() }) {
            PCAtlasNote(text: LearningPauseState.promise)
            VStack(alignment: .leading, spacing: PC.gap) {
                PCCalmCard("Meddig?", icon: "clock.fill", hue: .recovery) {
                    ForEach(Array(LearningPauseDuration.allCases.enumerated()), id: \.element.id) { i, d in
                        if i > 0 { PCRule() }
                        Button {
                            Task { await pause?.start(d); if pause?.error == nil { dismiss() } }
                        } label: {
                            PCShelfRow(title: PTudasLook.capitalized(d.title), opens: true)
                        }
                        .buttonStyle(PCPress())
                        .disabled(pause?.busy ?? true)
                    }
                }
            }
            if let e = pause?.error {
                Text(e).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.worseText)
            }
        }
    }
}

/// „Szünetel a tanulás · eddig: …" with one tap to learn again; nothing while learning runs.
struct PTudasPauseStrip: View {
    @Environment(LearningPauseStore.self) private var pause: LearningPauseStore?

    var body: some View {
        if let pause, pause.isPaused {
            PCWell(padding: 0) {
                HStack(spacing: 10) {
                    PCSymbol("pause.fill", size: 15).foregroundStyle(PC.ink2).accessibilityHidden(true)
                    Text("Szünetel a tanulás · \(pause.label)").font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink)
                        .lineLimit(2).minimumScaleFactor(0.85)
                    Spacer(minLength: 4)
                    Button("Újra tanulhatsz") { Task { await pause.resume() } }.buttonStyle(PCPlain())
                        .font(.system(.footnote, design: .rounded).weight(.bold)).foregroundStyle(PC.actionText)
                        .frame(minHeight: 44)
                        .disabled(pause.busy)
                }
                .padding(.horizontal, 14)
            }
            .accessibilityElement(children: .contain)
        }
    }
}
