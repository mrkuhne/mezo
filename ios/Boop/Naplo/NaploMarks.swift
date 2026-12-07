import Foundation
import BoopCore

/// Napi jelölők on the phone (`mezo-r36n9.288.5`): a tap shows at once (the day-marks file), the whole count is queued
/// for the server, and a read from the server replaces whatever the queue no longer holds a write for.
extension RitmusEnvironment {
    /// Sets the day's whole count of `kind` (clamped to 0...30). Throws when the phone could not keep the write.
    func setDayMark(_ kind: DayMarkKind, count: Int, day: String? = nil) async throws {
        let day = day ?? today
        let c = min(max(count, 0), DayMarkerPayload.maxCount)
        try await outbox.enqueue(DayMarkerPayload(day: day, kind: kind, count: c).item(capturedAt: clock()),
                                 rollbackOnFailure: true)
        dayMarks.set(day: day, kind: kind, count: c)
        dayMarksChanged()
        sendNow()
    }

    /// The server's markers of the Napló span merged in; quietly nothing offline or without a source.
    func refreshDayMarks() async {
        guard let source = dayMarkersSource else { return }
        let range = NaploDays.range(endingOn: today)
        guard let server = try? await source(range.from, range.to) else { return }
        let pending = DayMarksStore.pendingKeys(await outbox.queue)
        dayMarks.merge(server: server, days: NaploDays.days(from: range.from, to: range.to), pending: pending)
        dayMarksChanged()
    }
}
