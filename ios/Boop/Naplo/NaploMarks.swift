import Foundation
import BoopCore

/// Napi jelölők on the phone (`mezo-r36n9.288.5`): a tap shows at once (the day-marks file), the whole count is queued
/// for the server, and a read from the server replaces whatever the queue no longer holds a write for.
extension RitmusEnvironment {
    /// Moves the day's count of `kind` by `delta` from what the phone holds now (so two quick taps both count, and a
    /// tap after midnight starts the new day). Returns the new count, or nil when it would leave 0...30. The phone's
    /// copy changes before any await; it is put back when the write could not be kept.
    @discardableResult
    func stepDayMark(_ kind: DayMarkKind, by delta: Int, day: String? = nil) async throws -> Int? {
        let day = day ?? today
        let before = dayMarks.counts(day: day)[kind]
        let next = (before ?? 0) + delta
        guard next >= 0, next <= DayMarkerPayload.maxCount else { return nil }
        try await setDayMark(kind, count: next, day: day, restoring: before)
        return next
    }

    /// Sets the day's whole count of `kind` (clamped to 0...30). Throws when the phone could not keep the write.
    func setDayMark(_ kind: DayMarkKind, count: Int, day: String? = nil) async throws {
        let day = day ?? today
        try await setDayMark(kind, count: count, day: day, restoring: dayMarks.counts(day: day)[kind])
    }

    private func setDayMark(_ kind: DayMarkKind, count: Int, day: String, restoring before: Int?) async throws {
        let c = min(max(count, 0), DayMarkerPayload.maxCount)
        let key = DayMarksStore.key(day, kind)
        dayMarks.set(day: day, kind: kind, count: c)
        dayMarkGeneration += 1
        dayMarkWrittenAt[key] = dayMarkGeneration
        dayMarksChanged()
        // an older write of the same day/kind the server refused must not be resent over this newer count later
        for old in await outbox.queue where old.failure != nil && DayMarksStore.pendingKeys([old]).contains(key) {
            await outbox.remove(old.id)
        }
        do {
            try await outbox.enqueue(DayMarkerPayload(day: day, kind: kind, count: c).item(capturedAt: clock()),
                                     rollbackOnFailure: true)
        } catch {
            if let before { dayMarks.set(day: day, kind: kind, count: before) } else { dayMarks.clear(day: day, kind: kind) }
            dayMarksChanged()
            throw error
        }
        sendNow()
    }

    /// The server's markers of the Napló span merged in; quietly nothing offline or without a source. A day/kind the
    /// queue still holds, or one tapped after this read started, keeps the phone's value.
    func refreshDayMarks() async {
        guard let source = dayMarkersSource else { return }
        let started = dayMarkGeneration
        let range = NaploDays.range(endingOn: today)
        guard let server = try? await source(range.from, range.to) else { return }
        var pending = DayMarksStore.pendingKeys(await outbox.queue)
        pending.formUnion(dayMarkWrittenAt.filter { $0.value > started }.keys)
        dayMarks.merge(server: server, days: NaploDays.days(from: range.from, to: range.to), pending: pending)
        dayMarksChanged()
    }
}
