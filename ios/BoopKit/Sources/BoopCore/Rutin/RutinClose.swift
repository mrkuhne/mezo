/// Closing a Rutin (mezo-r36n9.357). The season and the training block are separate: closing the season alone leaves
/// the block running, so Edzés keeps showing its days. The close dialog therefore offers both — the Rutin only, or the
/// Rutin together with the running block.
public enum RutinCloseOutcome: Equatable, Sendable {
    /// Everything asked for is closed.
    case done
    /// The Rutin closed, but the block could not be stopped — it still runs.
    case blockStillRunning(PlanFetchError)
}

public enum RutinClose {
    /// Closes the season first (a failure there throws and nothing changed), then — when `blockId` is given — the
    /// running block. A block failure after the season closed is not thrown: the season is already gone, so the
    /// caller reports the half-done state instead of offering a retry of the whole close.
    public static func run(isolation: isolated (any Actor)? = #isolation,
                           closeSeason: () async throws(PlanFetchError) -> Void,
                           blockId: String?,
                           closeBlock: (String) async throws(PlanFetchError) -> Void) async throws(PlanFetchError) -> RutinCloseOutcome {
        try await closeSeason()
        guard let blockId else { return .done }
        do throws(PlanFetchError) {
            try await closeBlock(blockId)
            return .done
        } catch {
            return .blockStillRunning(error)
        }
    }
}
