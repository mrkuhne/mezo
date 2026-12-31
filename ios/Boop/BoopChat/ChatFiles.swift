import QuickLook
import SwiftUI
import UniformTypeIdentifiers
import BoopCore
import BoopDesign

/// Boop chat 1c (mezo-r36n9.314): the file card for the composer and for his bubble, and the preview that opens it.

/// What a card shows: the name (middle-truncated) and a quiet line (kind · pages or size).
struct ChatFileShown: Equatable {
    let name: String
    let line: String
}

/// A file as a card: the drawn file icon, the name and its line. In the composer it has a remove button; in the
/// bubble a tap opens the preview.
struct ChatFileCard: View {
    let file: ChatFileShown
    var onRemove: (() -> Void)? = nil
    var onOpen: (() -> Void)? = nil

    var body: some View {
        let card = HStack(spacing: 12) {
            Image("kaja-ikon-file").resizable().scaledToFit().frame(width: 36, height: 36).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(file.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .lineLimit(1).truncationMode(.middle)
                Text(file.line).font(.caption).foregroundStyle(VK.fg.opacity(0.6))
            }
            Spacer(minLength: 0)
            if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark").font(.caption2.weight(.bold)).foregroundStyle(VK.ink)
                        .frame(width: 26, height: 26).background(Circle().fill(VK.fg.opacity(0.15)))
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPlain())
                .accessibilityLabel("Fájl eltávolítása")
            }
        }
        .padding(.leading, 12).padding(.trailing, onRemove == nil ? 14 : 2).padding(.vertical, 10)
        .frame(maxWidth: 280, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.fg.opacity(0.12)))

        if let onOpen {
            Button(action: onOpen) { card }.buttonStyle(PCPlain())
                .accessibilityLabel("Elküldött fájl: \(file.name), \(file.line)")
                .accessibilityHint("Megnyitja a fájlt")
        } else {
            card.accessibilityElement(children: .contain)
                .accessibilityLabel("Csatolt fájl: \(file.name), \(file.line)")
        }
    }
}

extension ChatFileShown {
    init(_ picked: ChatPickedFile) { self.init(name: picked.name, line: picked.line) }
    init(_ ref: ChatFileRef) { self.init(name: ref.name, line: ref.line) }
}

/// The file types the picker offers (the server reads exactly these).
enum ChatFileTypes {
    static let all: [UTType] = [.pdf, UTType("org.openxmlformats.wordprocessingml.document") ?? .data,
                                UTType("org.openxmlformats.spreadsheetml.sheet") ?? .data,
                                .commaSeparatedText, .plainText, UTType("net.daringfireball.markdown") ?? .plainText]

    /// The toast for a file that cannot go.
    static func line(for error: Error) -> String {
        switch error as? ChatFileError {
        case .tooLarge: "Ez a fájl túl nagy — legfeljebb 20 MB mehet"
        case .officeTooLarge: "Word- és Excel-fájlból legfeljebb 10 MB mehet"
        case .unsupported: "Ezt a fájltípust nem tudom elolvasni"
        default: "Ezt a fájlt nem tudtam megnyitni"
        }
    }
}

/// A sent file to open: its bytes are written to a temporary file under its own name for the preview.
struct FileViewing: Identifiable {
    let id = UUID()
    let url: URL
}

/// The system preview (PDF, Word, Excel, text) with a Kész button.
struct ChatFilePreview: UIViewControllerRepresentable {
    let url: URL
    let onDone: () -> Void

    func makeUIViewController(context: Context) -> UINavigationController {
        let preview = QLPreviewController()
        preview.dataSource = context.coordinator
        preview.navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .done, primaryAction: UIAction { _ in onDone() })
        return UINavigationController(rootViewController: preview)
    }

    func updateUIViewController(_ controller: UINavigationController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL
        init(url: URL) { self.url = url }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem { url as NSURL }
    }

    /// Writes the bytes under the file's own name in a fresh temporary folder (so the preview knows the kind).
    static func temporaryURL(name: String, data: Data) -> URL? {
        sweepTemporary()
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("chat-file-\(UUID().uuidString)", isDirectory: true)
        let safe = name.replacingOccurrences(of: "/", with: "-")
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent(safe)
            try data.write(to: url, options: .completeFileProtection)
            return url
        } catch { return nil }
    }
}

extension ChatFilePreview {
    /// mezo-r36n9.347: removes the temporary folder a preview file was written to.
    static func removeTemporary(_ url: URL) {
        let dir = url.deletingLastPathComponent()
        if dir.lastPathComponent.hasPrefix("chat-file-") { try? FileManager.default.removeItem(at: dir) }
    }

    /// Folders left behind by an earlier run (a crash, a swipe away) go with the next opening.
    static func sweepTemporary() {
        let tmp = FileManager.default.temporaryDirectory
        let left = (try? FileManager.default.contentsOfDirectory(at: tmp, includingPropertiesForKeys: nil)) ?? []
        for url in left where url.lastPathComponent.hasPrefix("chat-file-") { try? FileManager.default.removeItem(at: url) }
    }
}

#if DEBUG
enum ChatFileSamples {
    /// A small invented PDF for the previews ("például").
    static var lelet: ChatPickedFile {
        let text = "%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj 2 0 obj<</Type/Pages/Kids[]/Count 0>>endobj\ntrailer<</Root 1 0 R>>\n%%EOF"
        return try! ChatPickedFile(name: "Laborlelet_2026_november.pdf", data: Data(text.utf8))
    }
}
#endif
