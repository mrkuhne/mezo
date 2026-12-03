import Foundation
import HTTPTypes
import OpenAPIRuntime

/// How the RPG app runs (mezo-r36n9.247.2, spec §5.7, decision #172): on invented data until the owner says yes to
/// connecting his account. Then `accountConnected` flips in its own step — never before `.249` and `.251` are fixed.
public enum RpgMode {
    /// His account is not connected in this version: every room reads the preview transports.
    public static let accountConnected = false
    /// The invented-data mode: on while the account is not connected.
    public static var demo: Bool { !accountConnected }
    /// A test process (XCTest or Swift Testing host): never reaches a real server.
    public static var testing: Bool {
        let env = ProcessInfo.processInfo.environment
        return env["XCTestConfigurationFilePath"] != nil || env["XCTestBundlePath"] != nil || NSClassFromString("XCTestCase") != nil
    }
}

/// The one switch every real network client asks before a request leaves the phone (spec §5.7, plan Review focus 3):
/// the API transport, the Health and background clients built on it, and the weather client.
public enum NetworkGuard {
    /// Overridable by tests that check the guard itself.
    nonisolated(unsafe) public static var forceBlocked: Bool?
    /// True when nothing may leave the phone: a demo build or a test run.
    public static var blocked: Bool { forceBlocked ?? (RpgMode.demo || RpgMode.testing) }
    /// Whether a request to `url` may go out now. Only blocked hosts are refused; file URLs always pass.
    public static func allows(_ url: URL) -> Bool { url.isFileURL || !blocked }
}

/// Wraps the real transport: a blocked request fails as „offline" before it reaches the network, so every page shows
/// its own offline state instead of an error.
struct GuardedTransport: ClientTransport {
    let inner: any ClientTransport
    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
        guard NetworkGuard.allows(baseURL) else { throw URLError(.notConnectedToInternet) }
        return try await inner.send(request, body: body, baseURL: baseURL, operationID: operationID)
    }
}
