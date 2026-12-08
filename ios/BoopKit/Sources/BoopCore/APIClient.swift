import Foundation
import HTTPTypes
import OpenAPIRuntime
import OpenAPIURLSession
import BoopAPI

/// Adds `Authorization: Bearer <token>` to every request when a token is stored.
struct AuthMiddleware: ClientMiddleware {
    let tokens: TokenStore
    func intercept(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String,
                   next: @Sendable (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)) async throws -> (HTTPResponse, HTTPBody?) {
        var r = request
        if let t = tokens.read() { r.headerFields[.authorization] = "Bearer \(t)" }
        return try await next(r, body, baseURL)
    }
}

/// The app's transport: its own ephemeral session (no shared connection/Alt-Svc cache) and a 20 s request limit,
/// so a stalled connection ends in the offline message instead of an endless spinner.
public func makeTransport() -> URLSessionTransport {
    let cfg = URLSessionConfiguration.ephemeral
    cfg.timeoutIntervalForRequest = 20
    cfg.timeoutIntervalForResource = 40
    cfg.waitsForConnectivity = false
    return URLSessionTransport(configuration: .init(session: URLSession(configuration: cfg)))
}

/// `timeZone`: the zone timestamps are written in (the device's, following it when it changes) — see the transcoder.
/// `photos`: the stored food pictures; nil = none kept. Their middleware is the outermost one, so the account's folder is
/// read before the token: an answer fetched with the next account's token can never land in this account's folder.
public func makeClient(baseURL: URL = BoopConfig.apiBaseURL, tokens: TokenStore, transport: any ClientTransport = makeTransport(),
                       timeZone: TimeZone = .autoupdatingCurrent, photos: FoodPhotoStore? = nil) -> Client {
    let photoMiddleware: [any ClientMiddleware] = photos.map { [FoodPhotoMiddleware(store: $0)] } ?? []
    return Client(serverURL: baseURL, configuration: .init(dateTranscoder: FlexibleISO8601Transcoder(timeZone: timeZone)),
           transport: transport, middlewares: photoMiddleware + [AuthMiddleware(tokens: tokens)])
}

/// ISO-8601 dates with or without fractional seconds. The backend writes Java `Instant`s, which carry
/// microseconds when they have them (the Boop brief's `generatedAt`); the runtime's default transcoder
/// rejects those, and every live brief failed to decode. Encodes without fractions, carrying the phone's own UTC offset
/// ("2026-11-13T00:30:00+01:00", never "…Z"): the server takes the local date of a `capturedAt` as the record's day, so a
/// 00:30 Budapest meal sent as UTC would land on the previous day. The instant is the same either way.
struct FlexibleISO8601Transcoder: DateTranscoder {
    var timeZone: TimeZone = .autoupdatingCurrent
    func encode(_ date: Date) throws -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withColonSeparatorInTimeZone]
        f.timeZone = timeZone
        return f.string(from: date)
    }
    func decode(_ string: String) throws -> Date {
        if let date = try? ISO8601DateTranscoder.iso8601WithFractionalSeconds.decode(string) { return date }
        return try ISO8601DateTranscoder.iso8601.decode(string)
    }
}

/// Which kind of network failure (mezo-r36n9.303): no way to reach the server, or the server took too long.
/// A timeout is not „no net" — the request reached a slow server — so callers that can tell the owner which one it
/// was use `networkFailure(_:)`.
public enum NetworkFailure: Equatable, Sendable { case offline, slow }

/// `.slow` for a timeout, `.offline` for every other transport error (no connection, DNS, lost link…), nil when the
/// failure is the server's answer, not the network.
public func networkFailure(_ error: Error) -> NetworkFailure? {
    let url = (error as? URLError) ?? ((error as? ClientError)?.underlyingError as? URLError)
    guard let url else { return nil }
    return url.code == .timedOut ? .slow : .offline
}

/// True when the failure is the network (no connection, timeout, DNS…), not the server.
func isNetworkFailure(_ error: Error) -> Bool { networkFailure(error) != nil }
