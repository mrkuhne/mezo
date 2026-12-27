import SwiftUI
import BoopCore
import BoopDesign

/// One answer of Boop (mezo-r36n9.18, spike round 3): the text full width, then one row — three drawn icon pills with
/// counts (what Boop looked up, what it remembered, what it knows about him), each opening a nearly full-screen card
/// over the blurred chat (mezo-r36n9.318), and on the right the three drawn reaction faces. Under it, what the
/// question taught Boop.
enum ChatAnswerView {

    static func art(_ r: ChatReaction) -> String {
        switch r { case .up: "kaja-ikon-react-good"; case .neutral: "kaja-ikon-react-neutral"; case .down: "kaja-ikon-react-bad" }
    }

    static func label(_ r: ChatReaction) -> String {
        switch r { case .up: "Jó válasz"; case .neutral: "Semleges"; case .down: "Rossz válasz" }
    }

    nonisolated static func symbol(_ domain: String) -> String {
        switch domain {
        case "sleep": "moon.fill"; case "food": "fork.knife"; case "training": "dumbbell.fill"
        case "calendar": "calendar"; case "body": "figure"; case "plan": "flag.fill"
        case "memory": "clock.arrow.circlepath"
        default: "chart.bar.fill"
        }
    }

    static func hue(_ domain: String) -> Color {
        switch domain {
        case "sleep": VK.alvas2; case "food": VKHue.kaja.strong; case "training": VK.terheles
        case "calendar": VK.regen; case "body": VK.worse; case "plan": VK.terheles2; case "memory": VK.alvas2
        default: VK.ink2
        }
    }

    static func memoryLabel(_ kind: String, _ label: String) -> String { ChatMemoryText.label(kind, label) }

    /// `2026-12-01` → „dec. 1.”
    static func day(_ iso: String) -> String {
        let p = iso.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, (1...12).contains(p[1]) else { return iso }
        let months = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]
        return "\(months[p[1] - 1]) \(p[2])."
    }
}

