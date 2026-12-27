import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// „Ezt főztem" (mezo-r36n9.63, spec 2026-11-17-boop-ezt-foztem-design.md §4): he says or types what he cooked from
// and how much, adds up to six photos, taps „Elemzés" — and lands in the same review every recipe route ends in, with
// its three row faces. Approved look: the simulator spike + docs/superpowers/specs/assets/ezt-foztem/*.jpg.

/// How the sheet opens (review hooks open it further along).
enum CookedStart: Equatable {
    case input
    #if DEBUG
    /// Text and three photos already in it.
    case filled
    /// Read straight away: the review.
    case review
    #endif
}

/// Holds the capture and, once read, the review model for the life of the sheet (the content closure re-runs; these must not).
struct CookedCaptureSheet: View {
    @State private var capture: CookedCaptureModel
    @State private var review: RecipeImportModel?
    @State private var showCamera = false
    @State private var showLibrary = false
    @FocusState private var typing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let food: FoodClient?
    private let profile: SensitivityProfile?
    private let start: CookedStart
    let onSaved: (Recipe) -> Void
    let onSavedLog: (Recipe) -> Void

    init(food: FoodClient?, profile: SensitivityProfile?, start: CookedStart = .input,
         onSaved: @escaping (Recipe) -> Void, onSavedLog: @escaping (Recipe) -> Void) {
        _capture = State(initialValue: CookedCaptureModel(
            reader: { text, photos in
                guard let food else { throw FoodFetchError.unauthorized }
                return try await food.cooked(text: text, photos: photos)
            },
            dictation: VoiceDictation()))
        self.food = food; self.profile = profile; self.start = start
        self.onSaved = onSaved; self.onSavedLog = onSavedLog
    }

    private var title: String {
        if case .review = capture.stage, let r = review?.review { return r.name.isEmpty ? "Új recept" : r.name }
        return "Miből főztél?"
    }

    /// Porcelán (row 14b, `mezo-r36n9.421.61`): the switch picks the face; the models, pickers and hooks are shared.
    var body: some View {
        Group {
            PCookedCapture(capture: capture, review: review, profile: profile, showCamera: $showCamera, showLibrary: $showLibrary,
                           onBack: { capture.back(); review = nil }, onSaved: onSaved, onSavedLog: onSavedLog)
        }
        .reviewFoodForm(review, profile: profile)
        .scrollDismissesKeyboard(.interactively)
        .photoLibrary(isPresented: $showLibrary, limit: capture.photoSlotsLeft) { picked in
            Task { for data in picked { await add(data) } }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(onPick: { data in showCamera = false; Task { await add(data) } }, onCancel: { showCamera = false })
                .ignoresSafeArea()
        }
        .onChange(of: capture.stage) { _, stage in
            if case .review(let draft) = stage {
                review = RecipeImportModel(mode: .text, food: food, review: RecipeReview(draft: draft), eyebrow: "EZT FŐZTEM")
            }
        }
        .interactiveDismissDisabled(capture.stage == .working || review?.saving == true || review != nil)
        #if DEBUG
        .task { await debugStart() }
        #endif
    }

    private func add(_ data: Data) async {
        guard let jpeg = await Task.detached(operation: { MealPhoto.jpeg(from: data) }).value else { return }
        capture.addPhoto(jpeg)
    }

    #if DEBUG
    private func debugStart() async {
        guard start != .input, capture.stage == .input, capture.text.isEmpty else { return }
        capture.text = "Fél kiló csirkemell, 30 deka rizs, két evőkanál olaj, egy fej hagyma, egy teáskanál kurkuma, egy doboz kókusztej."
        for (n, label) in ["CSOMAGOLÁS", "MÉRLEG", "CETLI"].enumerated() { capture.addPhoto(Self.samplePhoto(n, label)) }
        if start == .review { await capture.analyse() }
    }

    /// A stand-in photo for the simulator review: a warm gradient with a label.
    static func samplePhoto(_ n: Int, _ label: String) -> Data {
        let size = CGSize(width: 600, height: 600)
        return UIGraphicsImageRenderer(size: size).jpegData(withCompressionQuality: 0.8) { ctx in
            let hues: [(CGFloat, CGFloat, CGFloat)] = [(0.78, 0.6, 0.4), (0.55, 0.62, 0.5), (0.7, 0.55, 0.62)]
            let c = hues[n % hues.count]
            let colors = [UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1).cgColor, UIColor(red: c.0 * 0.5, green: c.1 * 0.5, blue: c.2 * 0.5, alpha: 1).cgColor]
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }
            (label as NSString).draw(at: CGPoint(x: 40, y: 520), withAttributes: [.font: UIFont.monospacedSystemFont(ofSize: 40, weight: .medium),
                                                                                  .foregroundColor: UIColor.white.withAlphaComponent(0.8)])
        }
    }
    #endif

}
