import SwiftUI
import VisionKit
import BoopCore
import BoopDesign

// Barcode scanning (B4 Task 11, spike `EBarcode`): the camera reads an EAN/UPC code, Boop looks it up, and a found product
// goes on to the serving confirmation. A code nobody knows is an honest screen offering the label photo — carrying the code.

enum BarcodeCode {
    /// A typed or scanned code reduced to its digits; nil unless it can be a barcode (the server treats 8+ digits as one).
    static func clean(_ raw: String) -> String? {
        let digits = raw.filter(\.isNumber)
        guard digits.count == raw.filter({ !$0.isWhitespace && $0 != "-" }).count, (8...14).contains(digits.count) else { return nil }
        return digits
    }
}

/// The lookup's state, apart from any view: scanning → looking → found / miss / failed.
@MainActor @Observable
final class BarcodeScanModel {
    enum State: Equatable {
        case scanning
        case looking(code: String)
        case found(LookupItem, LookupSource, code: String)
        /// Looked up, and neither the owner's catalog nor the public database knows it.
        case miss(code: String)
        /// Could not look it up at all (no net, upstream down) — not the same as "unknown".
        case failed(code: String, offline: Bool)

        /// The barcode the label photo should carry — only an unknown code offers it.
        var labelPhotoCode: String? { if case .miss(let c) = self { c } else { nil } }
    }

    private(set) var state: State = .scanning
    private(set) var problem: String?
    private let lookup: @Sendable (String) async throws -> LookupResult

    init(lookup: @escaping @Sendable (String) async throws -> LookupResult) { self.lookup = lookup }

    func submit(_ raw: String) async {
        if case .looking = state { return }
        guard let code = BarcodeCode.clean(raw) else {
            problem = "Ez nem vonalkód — 8–14 számjegy kell."
            return
        }
        problem = nil; state = .looking(code: code)
        do {
            let result = try await lookup(code)
            if result.source != .none, let hit = result.results.first { state = .found(hit, result.source, code: code) }
            else { state = .miss(code: code) }
        } catch FoodFetchError.offline {
            state = .failed(code: code, offline: true)
        } catch {
            state = .failed(code: code, offline: false)
        }
    }

    func reset() { problem = nil; state = .scanning }
}

/// VisionKit's live scanner, restricted to the codes food carries. `onCode` fires for the first code only; the host moves on.
struct BarcodeScanner: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    /// The scanner needs the hardware and the owner's camera permission (`isAvailable` is false when it was denied).
    @MainActor static var isAvailable: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    func makeUIViewController(context: Context) -> ScannerHost {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])],
            qualityLevel: .balanced, recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false, isPinchToZoomEnabled: true, isGuidanceEnabled: false, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        return ScannerHost(scanner)
    }

    func updateUIViewController(_ host: ScannerHost, context: Context) { context.coordinator.onCode = onCode }
    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    /// `DataScannerViewController` cannot be subclassed, so this container holds it as a child and starts it from
    /// `viewDidAppear`: scanning can only begin once there is a window, and a SwiftUI update may run before that and
    /// never run again. While the camera permission prompt is up the start fails; it retries a few times, and again
    /// whenever the app becomes active.
    final class ScannerHost: UIViewController {
        private let scanner: DataScannerViewController
        private var retries = 0
        private var visible = false
        private var observer: NSObjectProtocol?

        init(_ scanner: DataScannerViewController) { self.scanner = scanner; super.init(nibName: nil, bundle: nil) }
        required init?(coder: NSCoder) { nil }

        override func viewDidLoad() {
            super.viewDidLoad()
            addChild(scanner)
            scanner.view.frame = view.bounds
            scanner.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(scanner.view)
            scanner.didMove(toParent: self)
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            if let observer { NotificationCenter.default.removeObserver(observer) }
            visible = true
            retries = 0
            observer = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.start() }
            }
            start()
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            visible = false
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = nil
            if scanner.isScanning { scanner.stopScanning() }
        }

        private func start() {
            guard visible, !scanner.isScanning, view.window != nil else { return }
            do { try scanner.startScanning() } catch {
                guard retries < 20 else { return }
                retries += 1
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(500))
                    self?.start()
                }
            }
        }
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onCode: (String) -> Void
        private var delivered = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !delivered else { return }
            for case .barcode(let code) in addedItems {
                if let value = code.payloadStringValue, let clean = BarcodeCode.clean(value) {
                    delivered = true
                    scanner.stopScanning()
                    onCode(clean)
                    return
                }
            }
        }
    }
}

