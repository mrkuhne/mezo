import Foundation

/// Boop chat 1c (mezo-r36n9.314): a file sent with a chat question — PDF, Word, Excel, CSV, text — at most 20 MB.

/// The file a question carried, as the bubble shows it.
public struct ChatFileRef: Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let pages: Int?
    public init(id: String, name: String, pages: Int?) { self.id = id; self.name = name; self.pages = pages }

    /// „PDF · 4 oldal” / „Word” / „Excel” — the quiet line under the name.
    public var line: String {
        let kind = ChatFileKind(name: name)?.label ?? "Fájl"
        if let pages { return "\(kind) · \(pages) oldal" }
        return kind
    }
}

public enum ChatFileKind: String, CaseIterable, Sendable {
    case pdf, docx, xlsx, csv, txt, md

    public init?(name: String) {
        let ext = (name as NSString).pathExtension.lowercased()
        self.init(rawValue: ext)
    }

    public var label: String {
        switch self {
        case .pdf: "PDF"
        case .docx: "Word"
        case .xlsx: "Excel"
        case .csv: "CSV"
        case .txt, .md: "Szöveg"
        }
    }

    public var mimeType: String {
        switch self {
        case .pdf: "application/pdf"
        case .docx: "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        case .xlsx: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        case .csv: "text/csv"
        case .txt: "text/plain"
        case .md: "text/markdown"
        }
    }
}

public enum ChatFileError: Error, Equatable {
    case tooLarge, officeTooLarge, unsupported, unreadable
}

/// A file picked for the next question: its bytes, name and the size line for the composer card.
public struct ChatPickedFile: Equatable, Sendable {
    public static let maxBytes = 20 * 1024 * 1024
    /// Word and Excel inflate when opened: the server takes at most 10 MB of them.
    public static let maxOfficeBytes = 10 * 1024 * 1024

    public let name: String
    public let kind: ChatFileKind
    public let data: Data

    public init(name: String, data: Data) throws {
        guard let kind = ChatFileKind(name: name) else { throw ChatFileError.unsupported }
        guard data.count <= Self.maxBytes else { throw ChatFileError.tooLarge }
        if kind == .docx || kind == .xlsx, data.count > Self.maxOfficeBytes { throw ChatFileError.officeTooLarge }
        guard !data.isEmpty else { throw ChatFileError.unreadable }
        self.name = name; self.kind = kind; self.data = data
    }

    /// Reads a file the system picker handed over (security-scoped), checking size before reading it whole.
    public static func make(url: URL) throws -> ChatPickedFile {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard ChatFileKind(name: url.lastPathComponent) != nil else { throw ChatFileError.unsupported }
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > maxBytes { throw ChatFileError.tooLarge }
        guard let data = Self.coordinatedRead(url) else { throw ChatFileError.unreadable }
        return try ChatPickedFile(name: url.lastPathComponent, data: data)
    }

    /// mezo-r36n9.347: the same, off the main actor — a not-yet-downloaded iCloud file takes a while to arrive.
    public static func load(url: URL) async throws -> ChatPickedFile {
        try await Task.detached(priority: .userInitiated) { try make(url: url) }.value
    }

    /// A coordinated read, so a file that only exists in iCloud is downloaded first instead of failing.
    static func coordinatedRead(_ url: URL) -> Data? {
        var coordinationError: NSError?
        var data: Data?
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &coordinationError) { readable in
            data = try? Data(contentsOf: readable)
        }
        return coordinationError == nil ? data : nil
    }

    /// „Excel · 1,2 MB” — before upload the page count is unknown.
    public var line: String {
        let mb = Double(data.count) / 1_048_576
        let size = mb >= 1 ? String(format: "%.1f MB", mb).replacingOccurrences(of: ".", with: ",")
                           : "\(max(1, data.count / 1024)) kB"
        return "\(kind.label) · \(size)"
    }
}
