/// The credit number's text; the counter itself is drawn in `PCChrome`.
enum VKCreditCounter {
    /// One decimal, Hungarian comma (the same rule as BoopCore's `creditText`).
    static func text(_ tenths: Int) -> String {
        "\(tenths < 0 ? "−" : "")\(abs(tenths) / 10),\(abs(tenths) % 10)"
    }
}
