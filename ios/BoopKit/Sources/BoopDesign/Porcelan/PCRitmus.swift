import SwiftUI

// ATLAS · Porcelán — the daily check-in's shared pieces (Átépítés 9 · Bejelentkezés, `mezo-r36n9.421.22`): one
// check-in's answers with what the watch said, and the „one more sentence" row (talk or type). The Porcelán faces of
// `VKCheckInDetail` and `VKVoiceRecorderRow`: same inputs, same phases, same words. The evening close (row 10) can
// take them as they are.

/// One check-in read back: the moment and the time, its answers, the note, and what the watch said then. A reading,
/// so it is a pressed-in well; a check-in still on the phone says so beside the head.
public struct PCCheckInDetail: View {
    let heading: String, pending: Bool, answers: [CheckInDetailAnswer], note: String?, snapshot: CheckInSnapshotFigures

    public init(heading: String, pending: Bool, answers: [CheckInDetailAnswer], note: String?, snapshot: CheckInSnapshotFigures) {
        self.heading = heading; self.pending = pending; self.answers = answers; self.note = note; self.snapshot = snapshot
    }

    public var body: some View {
        PCWell(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 6) {
                    Text(heading).font(PCFont.label).tracking(1.2).foregroundStyle(PC.ink2)
                    Spacer(minLength: 0)
                    if pending {
                        PCSymbol("icloud.slash", size: 13).foregroundStyle(PC.ink3)
                            .accessibilityHidden(true)
                        Text("még a telefonon").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: 3),
                          alignment: .leading, spacing: 12) {
                    ForEach(answers.indices, id: \.self) { i in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(answers[i].value ?? "—").font(PCFont.number(24, .semibold, relativeTo: .title2))
                                .monospacedDigit().foregroundStyle(PC.ink)
                            Text(answers[i].label).font(PCFont.footnote).foregroundStyle(PC.ink3).lineLimit(1).minimumScaleFactor(0.8)
                            if let detail = answers[i].detail {
                                Text(detail).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if let note, !note.isEmpty {
                    Text("„\(note)”").font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                Rectangle().fill(PC.hairline).frame(height: 1)
                Text("AZ ÓRÁD EKKOR").font(PCFont.label).tracking(1.2).foregroundStyle(PC.ink3)
                    .accessibilityHidden(true)
                HStack(spacing: 0) {
                    cell("heart.fill", snapshot.hr.map(String.init) ?? "—", "pulzus")
                    cell("waveform.path.ecg", snapshot.hrv.map { String(Int($0.rounded())) } ?? "—",
                         snapshotHrvLabel(hrv: snapshot.hrv, usual: snapshot.hrvUsual))
                    cell("figure.walk", snapshot.steps ?? "—", "lépés")
                    cell("moon.fill", snapshotSleep(minutes: snapshot.sleepMinutes), "alvás")
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Az órád ekkor")
            }
        }
    }

    private func cell(_ symbol: String, _ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                PCSymbol(symbol, size: 18).foregroundStyle(PC.ink2)
                Text(value).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
            }
            Text(label).font(.caption).foregroundStyle(PC.ink3).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// „Mondj hozzá egy mondatot": one tap to talk, one to stop, or type it in the field under the microphone. The row only
/// shows the phase (`VoiceRowPhase`); the app owns the recording. A raised tile: it does something.
public struct PCVoiceRow: View {
    let phase: VoiceRowPhase, prompt: String, micEnabled: Bool, onMic: () -> Void, onTyped: (String) -> Void
    @State private var draft = ""
    @FocusState private var typing: Bool

    public init(phase: VoiceRowPhase, prompt: String, micEnabled: Bool = true, onMic: @escaping () -> Void,
                onTyped: @escaping (String) -> Void) {
        self.phase = phase; self.prompt = prompt; self.micEnabled = micEnabled; self.onMic = onMic; self.onTyped = onTyped
    }

    private var recording: Bool { if case .recording = phase { true } else { false } }

    public var body: some View {
        PCTile {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Button {
                        typing = false
                        onMic()
                    } label: {
                        ZStack {
                            if recording {
                                Circle().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                                RoundedRectangle(cornerRadius: 4).fill(PC.onAction).frame(width: 18, height: 18)
                            } else {
                                PCRaised(radius: 29)
                                Image(systemName: "mic.fill").font(.system(size: 22, weight: .semibold, design: .rounded))
                                    .foregroundStyle(PC.actionText)
                            }
                        }
                        .frame(width: 58, height: 58)
                        .contentShape(Circle())
                    }
                    .buttonStyle(PCPress(.primary))
                    .disabled(!micEnabled || !(phase == .idle || recording))
                    .opacity(micEnabled ? 1 : 0.45)
                    .accessibilityLabel(recording ? "Felvétel leállítása" : "Felvétel indítása")
                    VStack(alignment: .leading, spacing: 4) { caption }
                    Spacer(minLength: 0)
                }
                if phase == .idle {
                    HStack(spacing: 10) {
                        TextField("", text: $draft, prompt: Text("Vagy írd be…").foregroundStyle(PC.ink3), axis: .vertical)
                            .lineLimit(1...5).font(PCFont.body).foregroundStyle(PC.ink).tint(PC.action)
                            .focused($typing).submitLabel(.done)
                            .onSubmit(commitTyped)
                        if !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            PCRoundButton("arrow.up", label: "Elküldöm", filled: true, size: 34, weight: .bold, action: commitTyped)
                        }
                    }
                    .padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 6)
                    .frame(minHeight: 48)
                    .background { PCPressed(radius: 24) }
                    .transition(.opacity)
                }
                if case .saved(let text?, _) = phase {
                    Text("„\(text)”").font(PCFont.body).lineSpacing(3).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
        }
        .animation(PCMotion.component, value: phase)
    }

    @ViewBuilder private var caption: some View {
        switch phase {
        case .recording(let seconds):
            PCVoiceWave().frame(height: 26)
            Text(String(format: "%d:%02d · koppints, ha kész", seconds / 60, seconds % 60))
                .font(PCFont.footnote).foregroundStyle(PC.ink2)
        case .transcribing:
            Text("Leírom…").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
        case .saved(let text, let typed):
            Text(typed ? "Elmentve" : (text == nil ? "Felvétel elmentve" : "Leírtam")).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
            Text(text == nil ? "szöveggé alakítom, amint lesz net" : "a nap mellé kerül").font(PCFont.footnote).foregroundStyle(PC.ink3)
        case .idle:
            Text(prompt).font(PCFont.tile).foregroundStyle(PC.ink)
            Text("ha van kedved · mondd be vagy írd le").font(PCFont.footnote).foregroundStyle(PC.ink3)
        }
    }

    private func commitTyped() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        typing = false
        draft = ""
        onTyped(text)
    }
}

/// The recording's moving bars, in the action colour (still under Reduce Motion).
struct PCVoiceWave: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { tl in
            let t = reduceMotion ? 1.0 : tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 3) {
                ForEach(0..<22, id: \.self) { i in
                    let v = 0.25 + 0.75 * abs(sin(t * 5 + Double(i) * 0.7) * cos(t * 2.3 + Double(i) * 0.31))
                    Capsule().fill(PC.action.opacity(0.85)).frame(width: 3, height: 26 * v)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
