import Foundation
import Observation
import BoopDesign

/// The payoff's „Mondj hozzá egy mondatot" row: one tap to talk, one to stop, or type it. The phone's transcript becomes
/// the note right away; a recording it could not write down waits as a `voice` item and becomes the note once the
/// server has written it (spec §7.2, Task 10 ruling). Shared by both faces of the payoff (`CheckinDone` and the
/// Porcelán `PCheckinDone`), so the recording logic lives once.
@MainActor @Observable
final class CheckinNoteModel {
    private(set) var voice: VoiceRowPhase = .idle
    private(set) var micProblem: String?

    /// The page went: a recording that starts after this is stopped and thrown away at once.
    @ObservationIgnored private var left = false
    @ObservationIgnored private let env: RitmusEnvironment
    @ObservationIgnored private let flow: CheckinFlow

    init(env: RitmusEnvironment, flow: CheckinFlow) {
        self.env = env; self.flow = flow
    }

    /// The row shows "Elmentve" only once the phone has kept the sentence.
    func typed(_ text: String) {
        Task { if await flow.addNote(text) { voice = .saved(text: text, typed: true) } }
    }

    func mic() {
        guard let recorder = env.recorder else { return }
        switch voice {
        case .idle:
            micProblem = nil
            Task {
                do {
                    try await recorder.start()
                    if left { if let c = await recorder.stop() { recorder.discard(c) }; return }
                    voice = .recording(seconds: 0); tick()
                }
                catch { voice = .idle; micProblem = MicCopy.line(for: error) }
            }
        case .recording:
            voice = .transcribing
            Task {
                switch await recorder.stop() {
                case .transcript(let raw)?:
                    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    voice = await flow.addNote(text) ? .saved(text: text, typed: false) : .idle
                case .recording(let name)?:
                    switch await flow.addVoiceNote(fileName: name) {
                    case .transcribed(let text): voice = .saved(text: text.isEmpty ? nil : text, typed: false)
                    case .waiting: voice = .saved(text: nil, typed: false)
                    case .failed: voice = .idle
                    }
                case nil:
                    voice = .idle
                }
            }
        default: break
        }
    }

    /// The page goes while recording: the recording is stopped and thrown away, and the seconds stop counting.
    func leave() {
        left = true
        if case .recording = voice {
            voice = .idle
            if let recorder = env.recorder { Task { if let c = await recorder.stop() { recorder.discard(c) } } }
        }
    }

    /// The recording's seconds.
    private func tick() {
        Task {
            while case .recording(let s) = voice {
                try? await Task.sleep(for: .seconds(1))
                if case .recording = voice { voice = .recording(seconds: s + 1) }
            }
        }
    }
}
