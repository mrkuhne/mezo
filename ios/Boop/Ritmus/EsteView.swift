import SwiftUI
import BoopCore
import BoopDesign

/// The evening close, full screen (spec §5.4, approved spike `RitmusEste.swift`; new look S6 `mezo-r36n9.288.10`): a lit head, "ESTI ZÁRÁS · EGY PERC /
/// Zárjuk le a napot", four numbered steps that tick when answered — energy on ten living orbs, the goal of the day with
/// *Sikerült · Részben · Nem* and Boop's own goals, the day on five living orbs, *Mesélj* (voice or typed) — and
/// *Lezárom a napot*, enabled by the rating. Closed: "LEZÁRVA · 21:33 / Jó éjszakát", Boop's sentence, "A MAI NAPOD",
/// the bedtime line, *Kész* and *Módosítom*. Offline: saved on the phone, Boop's sentence later.
struct EsteView: View {
    let env: RitmusEnvironment
    let brief: Brief?
    let onClose: () -> Void
    @State private var flow: EsteFlow
    @State private var voice: VoiceRowPhase = .idle
    @State private var micProblem: String?
    /// The „Új kinézet" switch: the evening close's shared door (every caller builds this view), so with it on every
    /// entry shows the Porcelán face over the same flow and the same recording logic (Átépítés 10, `mezo-r36n9.421.33`).
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The evening's colour: the sleep violet (S6) — the day is turning into the night.
    private static let hue = VK.alvas2

    init(env: RitmusEnvironment, brief: Brief?, date: String? = nil, onClose: @escaping () -> Void) {
        self.env = env; self.brief = brief; self.onClose = onClose
        _flow = State(initialValue: EsteFlow(env: env, brief: brief, date: date))
    }

    var body: some View {
        Group {
            PEsteFace(env: env, flow: flow, voice: voice, micProblem: micProblem, onMic: mic, onTyped: typed,
                      onResetVoice: { voice = .idle; micProblem = nil }, onClose: onClose)
        }
        // the new face moves its own pages (none under Reduce Motion); the old one keeps its fade
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: flow.phase)
        .vkScheme()
        .onDisappear {
            if case .recording = voice, let recorder = env.recorder { Task { if let c = await recorder.stop() { recorder.discard(c) } } }
            // closed without closing the day: a kept recording goes
            flow.abandon()
        }
        .task { await flow.refresh() }
        .onChange(of: brief?.generatedAt) { flow.use(brief) }
        // the close reached the server (now, or later when the net came back): Boop's sentence can be asked for
        .task(id: flow.closed?.pending) {
            if flow.closed?.pending == false { await env.refreshCloseLine(flow.date) }
        }
    }

// MARK: - Mesélj

    private func typed(_ text: String) {
        guard flow.typed(text) else { return }
        voice = .saved(text: text.trimmingCharacters(in: .whitespacesAndNewlines), typed: true)
    }

    /// One tap to talk, one to stop: the phone's transcript, or the recording kept for the upload.
    private func mic() {
        guard let recorder = env.recorder else { return }
        switch voice {
        case .idle:
            micProblem = nil
            Task {
                do { try await recorder.start(); voice = .recording(seconds: 0); tick() }
                catch { voice = .idle; micProblem = MicCopy.line(for: error) }
            }
        case .recording:
            voice = .transcribing
            Task {
                switch await recorder.stop() {
                case .transcript(let text)?:
                    flow.recorded(.transcript(text))
                    voice = .saved(text: text, typed: false)
                case .recording(let name)?:
                    flow.recorded(.recording(fileName: name))
                    voice = .saved(text: nil, typed: false)
                case nil:
                    voice = .idle
                }
            }
        default: break
        }
    }

    private func tick() {
        Task {
            while case .recording(let s) = voice {
                try? await Task.sleep(for: .seconds(1))
                if case .recording = voice { voice = .recording(seconds: s + 1) }
            }
        }
    }

}
