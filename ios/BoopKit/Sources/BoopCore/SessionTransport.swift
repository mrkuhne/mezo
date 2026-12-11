import Foundation
import HTTPTypes
import OpenAPIRuntime

/// mezo-r36n9.381: whether the stored login was refused, set on any thread by the transport, read by the session.
final class LoginExpiry: @unchecked Sendable {
    private let lock = NSLock()
    private var refused = false
    private var handler: (@Sendable () -> Void)?

    func onRefused(_ handler: @escaping @Sendable () -> Void) { lock.withLock { self.handler = handler } }

    func refuse() {
        let h: (@Sendable () -> Void)? = lock.withLock { refused = true; return handler }
        h?()
    }

    /// True once since the last call.
    func take() -> Bool { lock.withLock { defer { refused = false }; return refused } }
}

/// Every call of the app goes through here (the generated client and the hand-decoded calls share it):
/// - a fresh token in `X-Mezo-Token` (the server renews a login in use) replaces the stored one;
/// - a 401 on a call made with the stored token means the login ran out → the session ends with „Lejárt a belépésed”.
/// A call made with an older token (an answer that arrives after a re-login) changes nothing.
struct SessionTransport: ClientTransport {
    static let freshToken = HTTPField.Name("X-Mezo-Token")!

    let base: any ClientTransport
    let tokens: TokenStore
    let expiry: LoginExpiry

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
        let sent = request.headerFields[.authorization]
        let (response, responseBody) = try await base.send(request, body: body, baseURL: baseURL, operationID: operationID)
        if let sent, let current = tokens.read(), sent == "Bearer \(current)" {
            if response.status.code == 401 {
                expiry.refuse()
            } else if let fresh = response.headerFields[Self.freshToken], !fresh.isEmpty, fresh != current {
                try? tokens.write(fresh)
            }
        }
        return (response, responseBody)
    }
}
