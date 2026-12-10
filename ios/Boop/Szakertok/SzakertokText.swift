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
