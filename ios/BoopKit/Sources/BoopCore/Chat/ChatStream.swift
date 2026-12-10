import Foundation

/// One step of an answer arriving (`POST …/message/stream`, server-sent events).
public enum ChatStreamEvent: Equatable, Sendable {
    /// `planning | retrieving | answering`.
    case phase(String)
    /// A look-up started (its Hungarian name).
    case tool(String)
    case delta(String)
    /// The stored answer with everything around it.
    case done(ChatMessage)
    /// The server ended the answer with an error code.
    case failed(code: String)
}

public enum ChatStreamError: Error, Equatable, Sendable {
    case offline
    case http(Int)
    /// The bytes ended without a `done` (the answer broke off).
    case cut
}

/// Splits a server-sent event byte stream into `(event, data)` pairs. Lines may arrive split across chunks; comments
/// (`:`) and keep-alive blank lines are ignored; several `data:` lines of one event are joined with a newline.
public struct SSEParser: Sendable {
    private var buffer = Data()
    private var event = ""
    private var data: [String] = []

    public init() {}

    public mutating func feed(_ bytes: Data) -> [(event: String, data: String)] {
        buffer.append(bytes)
        var out: [(event: String, data: String)] = []
        while let nl = buffer.firstIndex(of: 0x0A) {
            var lineData = buffer[buffer.startIndex..<nl]
            buffer = Data(buffer[buffer.index(after: nl)...])
            if lineData.last == 0x0D { lineData = lineData.dropLast() }
            let line = String(decoding: lineData, as: UTF8.self)
            if line.isEmpty {
                if !data.isEmpty || !event.isEmpty {
                    out.append((event.isEmpty ? "message" : event, data.joined(separator: "\n")))
                }
                event = ""; data = []
            } else if line.hasPrefix(":") {
                continue
            } else if let colon = line.firstIndex(of: ":") {
                let field = String(line[..<colon])
                var value = String(line[line.index(after: colon)...])
                if value.hasPrefix(" ") { value.removeFirst() }
                switch field {
                case "event": event = value
                case "data": data.append(value)
                default: break
                }
            }
        }
        return out
    }
}

/// Streams one answer. It has its own connection settings — up to 60 s for the first byte and 5 minutes for the whole
/// answer — because the app's shared ones (20 / 40 s) would cut a long, thoughtful answer.
public struct ChatStreamClient: Sendable {
    /// Bytes of the response; throws `ChatStreamError.http` for a non-2xx answer and `.offline` without a connection.
    public typealias Source = @Sendable (URLRequest) -> AsyncThrowingStream<Data, Error>

    let baseURL: URL
    let token: @Sendable () -> String?
    let source: Source

    public init(baseURL: URL, token: @escaping @Sendable () -> String?, source: @escaping Source = ChatStreamClient.urlSession) {
        self.baseURL = baseURL; self.token = token; self.source = source
    }

    public init(raw: RawJSONClient, source: @escaping Source = ChatStreamClient.urlSession) {
        self.init(baseURL: raw.baseURL, token: raw.token, source: source)
    }

    public func stream(conversationId: String, text: String, mode: ChatMode,
                       photoIds: [String] = [], fileId: String? = nil) -> AsyncThrowingStream<ChatStreamEvent, Error> {
        var request = URLRequest(url: baseURL.appendingPathComponent("api/companion/conversation/\(conversationId)/message/stream"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        if let t = token() { request.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization") }
        struct Body: Encodable { let content: String; let mode: String; let photoIds: [String]?; let fileId: String? }
        request.httpBody = try? JSONEncoder().encode(Body(content: text, mode: mode.rawValue,
                                                          photoIds: photoIds.isEmpty ? nil : photoIds, fileId: fileId))
        let bytes = source(request)
        return AsyncThrowingStream { continuation in
            let task = Task {
                var parser = SSEParser()
                var finished = false
                do {
                    for try await chunk in bytes {
                        for (event, data) in parser.feed(chunk) {
                            guard let mapped = Self.map(event: event, data: data) else { continue }
                            continuation.yield(mapped)
                            if case .done = mapped { finished = true }
                            if case .failed = mapped { finished = true }
                        }
                    }
                    if finished { continuation.finish() } else { continuation.finish(throwing: ChatStreamError.cut) }
                } catch {
                    continuation.finish(throwing: finished ? nil : error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    static func map(event: String, data: String) -> ChatStreamEvent? {
        let json = Data(data.utf8)
        struct Text: Decodable { let text: String? }
        struct Name: Decodable { let name: String? }
        struct Phase: Decodable { let phase: String? }
        struct Code: Decodable { let code: String? }
        switch event {
        case "delta": return (try? JSONDecoder().decode(Text.self, from: json))?.text.map(ChatStreamEvent.delta)
        case "tool":
            guard let name = (try? JSONDecoder().decode(Name.self, from: json))?.name else { return nil }
            return .tool(ChatMapping.tools[ChatMapping.toolKey(name)]?.title ?? "Adatok")
        case "phase": return (try? JSONDecoder().decode(Phase.self, from: json))?.phase.map(ChatStreamEvent.phase)
        case "done":
            guard let wire = try? ChatJSON.decoder.decode(ChatWireMessage.self, from: json) else { return .failed(code: "UNREADABLE") }
            return .done(ChatMapping.message(wire))
        case "error": return .failed(code: (try? JSONDecoder().decode(Code.self, from: json))?.code ?? "ERROR")
        default: return nil
        }
    }

    /// The real connection: its own session with the long timeouts.
    public static let urlSession: Source = { request in
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await streamSession.bytes(for: request)
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    guard (200..<300).contains(status) else { throw ChatStreamError.http(status) }
                    var chunk = Data()
                    for try await byte in bytes {
                        chunk.append(byte)
                        if byte == 0x0A { continuation.yield(chunk); chunk = Data() }
                    }
                    if !chunk.isEmpty { continuation.yield(chunk) }
                    continuation.finish()
                } catch let error as ChatStreamError {
                    continuation.finish(throwing: error)
                } catch {
                    // only a request that never left the phone is "offline" (queued for later); a timeout or a
                    // dropped connection after sending is a broken answer — the server may already have the question
                    if let url = error as? URLError, ChatStreamClient.neverSent.contains(url.code) {
                        continuation.finish(throwing: ChatStreamError.offline)
                    } else {
                        continuation.finish(throwing: error)
                    }
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    static let neverSent: Set<URLError.Code> = [.notConnectedToInternet, .cannotConnectToHost, .cannotFindHost,
                                                .dataNotAllowed, .internationalRoamingOff, .dnsLookupFailed]

    private static let streamSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 300
        return URLSession(configuration: config)
    }()
}

/// Dates on the chat's wire: ISO-8601 with or without fractional seconds.
enum ChatJSON {
    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let s = try decoder.singleValueContainer().decode(String.self)
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = f.date(from: s) { return date }
            f.formatOptions = [.withInternetDateTime]
            if let date = f.date(from: s) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "date \(s)"))
        }
        return d
    }()
}
