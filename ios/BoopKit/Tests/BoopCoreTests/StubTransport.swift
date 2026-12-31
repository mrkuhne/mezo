import Foundation
import HTTPTypes
import OpenAPIRuntime

/// Scripted transport: answers each operation from a queue, records every request.
final class StubTransport: ClientTransport, @unchecked Sendable {
    enum Reply {
        case json(Int, String), status(Int), fail(Error), slowJson(Int, String, ms: Int), jsonHeaders(Int, String, [String: String])
        /// Held until the test opens the gate: for "while the call is in flight" assertions, with no wall clock involved.
        case gatedJson(Int, String, gate: StubGate)
        /// The answer depends on what was asked: for two questions sent at once, whose order is not fixed.
        case answer(@Sendable (String) -> String)
    }
    struct Sent { let op: String; let path: String; let auth: String?; let body: String? }
    private let lock = NSLock()
    private var replies: [String: [Reply]] = [:]
    private(set) var sent: [Sent] = []

    func on(_ op: String, _ r: Reply) { lock.withLock { replies[op, default: []].append(r) } }
    var ops: [String] { lock.withLock { sent.map(\.op) } }

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
        var text: String?
        if let body { text = String(decoding: try await Data(collecting: body, upTo: 1 << 20), as: UTF8.self) }
        let reply: Reply? = lock.withLock {
            sent.append(Sent(op: operationID, path: request.path ?? "", auth: request.headerFields[.authorization], body: text))
            return replies[operationID]?.isEmpty == false ? replies[operationID]!.removeFirst() : nil
        }
        switch reply {
        case .json(let code, let json)?:
            var h = HTTPFields(); h[.contentType] = "application/json"
            return (HTTPResponse(status: .init(code: code), headerFields: h), HTTPBody(json))
        case .slowJson(let code, let json, let ms)?:
            try await Task.sleep(for: .milliseconds(ms))
            var h = HTTPFields(); h[.contentType] = "application/json"
            return (HTTPResponse(status: .init(code: code), headerFields: h), HTTPBody(json))
        case .gatedJson(let code, let json, let gate)?:
            await gate.pass()
            var h = HTTPFields(); h[.contentType] = "application/json"
            return (HTTPResponse(status: .init(code: code), headerFields: h), HTTPBody(json))
        case .jsonHeaders(let code, let json, let headers)?:
            var h = HTTPFields(); h[.contentType] = "application/json"
            for (k, v) in headers { h[HTTPField.Name(k)!] = v }
            return (HTTPResponse(status: .init(code: code), headerFields: h), HTTPBody(json))
        case .answer(let make)?:
            var h = HTTPFields(); h[.contentType] = "application/json"
            return (HTTPResponse(status: .init(code: 200), headerFields: h), HTTPBody(make(text ?? "")))
        case .status(let code)?: return (HTTPResponse(status: .init(code: code)), nil)
        case .fail(let e)?: throw e
        case nil: Issue.recordUnscripted(operationID); return (HTTPResponse(status: .init(code: 500)), nil)
        }
    }
}

/// A manual latch for `StubTransport.Reply.gatedJson`. The reply stays parked until `open()`;
/// `reached()` returns once a request is parked, so a test can assert the in-flight state and then let it finish.
/// It replaces "sleep N ms and hope the other task got there" in timing-sensitive tests (mezo-zlo4j).
/// A cancelled request stays parked until `open()`: open every gate the test creates.
final class StubGate: @unchecked Sendable {
    private let lock = NSLock()
    private var isOpen = false
    private var isReached = false
    private var openWaiters: [CheckedContinuation<Void, Never>] = []
    private var reachWaiters: [CheckedContinuation<Void, Never>] = []

    /// Releases the parked reply, and lets every later request through at once.
    func open() {
        let waiters: [CheckedContinuation<Void, Never>] = lock.withLock {
            isOpen = true
            defer { openWaiters = [] }
            return openWaiters
        }
        waiters.forEach { $0.resume() }
    }

    /// Returns once a request has arrived at the gate (at once if one already has).
    func reached() async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            let already: Bool = lock.withLock {
                if isReached { return true }
                reachWaiters.append(c)
                return false
            }
            if already { c.resume() }
        }
    }

    /// The parked side (the stub transport, or a test's own sender).
    func pass() async {
        let arrivals: [CheckedContinuation<Void, Never>] = lock.withLock {
            isReached = true
            defer { reachWaiters = [] }
            return reachWaiters
        }
        arrivals.forEach { $0.resume() }
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            let already: Bool = lock.withLock {
                if isOpen { return true }
                openWaiters.append(c)
                return false
            }
            if already { c.resume() }
        }
    }
}

import Testing
extension Issue { static func recordUnscripted(_ op: String) { Issue.record("unscripted call \(op)") } }

func meJSON(_ onboarded: Bool) -> String {
    #"{"id":"0b6f3c1e-1111-4a2b-9c3d-222233334444","email":"teszt@pelda.hu","name":"Teszt","role":"USER","onboarded":\#(onboarded),"mustChangePassword":false,"timezone":"Europe/Budapest","language":"hu"}"#
}
