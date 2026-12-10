import Foundation

/// „12-ből”, „5-ből”, „6-ból” — the elative suffix that follows the spoken number (mezo-r36n9.362).
func szBol(_ n: Int) -> String {
    let back: Set<Int> = [3, 6, 8]          // három, hat, nyolc
    let backTens: Set<Int> = [2, 3, 6, 8]   // húsz, harminc, hatvan, nyolcvan
    let suffix: String
    if n % 10 != 0 { suffix = back.contains(n % 10) ? "ból" : "ből" }
    else if n % 100 == 0 { suffix = "ból" }   // száz
    else { suffix = backTens.contains((n / 10) % 10) ? "ból" : "ből" }
    return "\(n)-\(suffix)"
}

/// „az utolsó 5 jóslatból 4 bejött” — a row of hit dots read as one sentence (VoiceOver).
func szRecordLabel(_ recent: [Bool]) -> String {
    "az utolsó \(recent.count) jóslatból \(recent.filter { $0 }.count) bejött"
}

/// „az utolsó 5-ből 4” — the short line beside the dots.
func szRecordLine(_ recent: [Bool]) -> String {
    "az utolsó \(szBol(recent.count)) \(recent.filter { $0 }.count)"
}

/// The same line starting a sentence: „Az utolsó 5 jóslatból 4 bejött”.
func szSentence(_ line: String) -> String { line.prefix(1).uppercased() + line.dropFirst() }
