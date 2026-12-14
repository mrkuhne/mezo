import Foundation

/// mezo-r36n9.458 §4.5: the words a failed chat question shows when the reason is worth saying. The AI cost fuse
/// (HTTP 429 `LLM_BUDGET_EXHAUSTED`, before or inside the stream) reads honestly; anything else keeps the retry line.
public enum ChatFailure {
    public static let fuse = "Ma túl sok volt; holnap újra megy."

    public static func note(status: Int?, code: String?) -> String? {
        if status == 429 || code == "LLM_BUDGET_EXHAUSTED" { return fuse }
        return nil
    }
}
