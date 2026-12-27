import Foundation

/// A clock that only moves when the test moves it.
final class ManualClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date
    init(_ start: Date) { current = start }
    var now: Date { lock.withLock { current } }
    func advance(by seconds: TimeInterval) { lock.withLock { current += seconds } }
}

/// Stands in for `Task.sleep`: the sleeping task stays parked until `wake()`, and `requested()` returns the asked-for
/// duration once a task is parked. One sleep per instance.
final class ManualSleeper: @unchecked Sendable {
    private let lock = NSLock()
    private var duration: Duration?
    private var isAwake = false
    private var sleeping: CheckedContinuation<Void, Never>?
    private var requestWaiter: CheckedContinuation<Duration, Never>?

    func sleep(_ d: Duration) async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            let (waiter, awake): (CheckedContinuation<Duration, Never>?, Bool) = lock.withLock {
                duration = d
                if !isAwake { sleeping = c }
                defer { requestWaiter = nil }
                return (requestWaiter, isAwake)
            }
            waiter?.resume(returning: d)
            if awake { c.resume() }
        }
    }

    func requested() async -> Duration {
        await withCheckedContinuation { (c: CheckedContinuation<Duration, Never>) in
            let already: Duration? = lock.withLock {
                if duration == nil { requestWaiter = c }
                return duration
            }
            if let already { c.resume(returning: already) }
        }
    }

    func wake() {
        let c: CheckedContinuation<Void, Never>? = lock.withLock {
            isAwake = true
            defer { sleeping = nil }
            return sleeping
        }
        c?.resume()
    }
}
