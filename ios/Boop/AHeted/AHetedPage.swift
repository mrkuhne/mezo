import SwiftUI
import BoopCore
import BoopDesign

enum AHetedMemoirSplit {
    static func paragraphs(_ s: String) -> [String] {
        let p = s.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return p.isEmpty ? [s] : p
    }
}
