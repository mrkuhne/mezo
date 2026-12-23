import SwiftUI
import BoopCore
import BoopDesign

/// **„Ezt főztem" in Porcelán** (row 14b): what he cooked from, said, typed or photographed, then the same review. The
/// capture model, the review model and the photo pickers belong to `CookedCaptureSheet`, which hands them in.
struct PCookedCapture: View {
    @Bindable var capture: CookedCaptureModel
    let review: RecipeImportModel?
    let profile: SensitivityProfile?
    @Binding var showCamera: Bool
    @Binding var showLibrary: Bool
    let onBack: () -> Void
    let onSaved: (Recipe) -> Void
    let onSavedLog: (Recipe) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var leaving = false
    @State private var camera = PRecipeCamera.now
    @FocusState private var typing: Bool

    var body: some View {
        Group {
            switch capture.stage {
            case .input: input
            case .working:
                PRecipeWorking(title: "Miből főztél?", image: capture.photos.first.flatMap(UIImage.init(data:)),
                               steps: capture.photos.isEmpty
                                ? ["Olvasom, amit mondtál…", "Összevetem a kamráddal…", "Kiszámolom a mennyiségeket…"]
                                : ["Megnézem a képeket…", "Kiolvasom a hozzávalókat…", "Összevetem a kamráddal…"])
            case .review:
                if let review {
                    PCSheetPage("Új recept", onClose: { leaving = true }) {
                        PCSecondaryButton("Vissza a leíráshoz", symbol: "chevron.left", action: onBack)
                        PRecipeReview(model: review, profile: profile)
                    } foot: {
                        PRecipeReviewFoot(model: review, onSaved: onSaved, onSavedLog: onSavedLog)
                    }
                }
            case .empty:
                PRecipeStopped(title: "Ebből nem tudtam hozzávalókat kiolvasni",
                               text: "Írd le egyszerűbben, mit és mennyit használtál, például: „fél kiló csirkemell, 30 deka rizs”, vagy fotózd le a csomagolást.",
                               kept: kept, action: "Újra próbálom", onAction: { capture.back() }, onClose: { dismiss() })
            case .failed(let line):
                PRecipeStopped(title: "Nem sikerült elolvasni", text: line, kept: kept, action: "Vissza", onAction: { capture.back() }, onClose: { dismiss() })
            }
        }
        .environment(\.pcSkin, .etel)
        .interactiveDismissDisabled(reviewing)
        .modifier(PRecipeLeaveGuard(asking: $leaving) { dismiss() })
        .onChange(of: showCamera) { _, open in if !open { camera = .now } }
    }

    private var reviewing: Bool { if case .review = capture.stage { true } else { false } }

    private var kept: [String] {
        (capture.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? [] : ["a szöveged megmaradt"])
            + (capture.photos.isEmpty ? [] : ["\(capture.photos.count) fotó megmaradt"])
    }

    private var input: some View {
        PCSheetPage("Miből főztél?", scene: "fozes", figureShown: !typing, onClose: { dismiss() }) {
            PCWell(padding: 0, radius: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("", text: $capture.text,
                              prompt: Text("Fél kiló csirkemell, 30 deka rizs, két evőkanál olaj, egy fej hagyma…").foregroundStyle(PC.ink3), axis: .vertical)
                        .lineLimit(4...10).foregroundStyle(PC.ink).tint(PC.action).focused($typing)
                        .accessibilityLabel("Miből főztél, és mennyit használtál")
                    mic
                }
                .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 12)
            }
            if let micNote { PCSheetNote(micNote) }
            photos
            if camera == .refused { PRecipeCameraNote() }
        } foot: {
            PCStepFoot("Elemzés", disabled: !capture.canAnalyse) { typing = false; Task { await capture.analyse() } }
                .accessibilityHint(capture.canAnalyse ? "" : "Írj vagy mondj valamit, vagy tegyél hozzá egy fotót.")
        }
    }

    // MARK: the mic, in the field's corner

    private var mic: some View {
        let listening = capture.mic == .listening, working = capture.mic == .transcribing
        return HStack(spacing: 10) {
            Spacer(minLength: 0)
            if listening || working {
                Text(listening ? "Hallgatlak… koppints, ha kész" : "Leírom, amit mondtál…").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if working { ProgressView().tint(PC.ink2).frame(width: 44, height: 44) } else {
                PCRoundButton(listening ? "stop.fill" : "mic.fill", label: listening ? "Diktálás leállítása" : "Diktálás indítása", filled: listening) {
                    typing = false
                    Task { await capture.toggleMic() }
                }
            }
        }
    }

    /// Only when there is something to know; an idle mic explains nothing.
    private var micNote: String? {
        switch capture.mic {
        case .denied: "A diktáláshoz engedélyezd a mikrofont és a beszédfelismerést a Beállításokban. Addig írd be a mezőbe."
        case .unavailable: "Ez a telefon nem tud magyarul diktálni a hang elküldése nélkül. Írd be a mezőbe."
        case .idle where capture.heardNothing: "Nem hallottam semmit. Próbáld újra, közelebbről."
        default: nil
        }
    }

    // MARK: photos

    private var photos: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(Array(capture.photos.enumerated()), id: \.offset) { i, data in
                        Color.clear.frame(width: 96, height: 96)
                            .overlay { if let image = UIImage(data: data) { Image(uiImage: image).resizable().scaledToFill() } }
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(alignment: .topTrailing) {
                                Button { capture.removePhoto(at: i) } label: {
                                    Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(.white)
                                        .frame(width: 26, height: 26).background(Circle().fill(.black.opacity(0.55)))
                                        .frame(width: 44, height: 44, alignment: .center).contentShape(Rectangle())
                                }
                                .buttonStyle(PCPress(tick: false)).accessibilityLabel("A(z) \(i + 1). fotó törlése")
                            }
                    }
                    if capture.photoSlotsLeft > 0 {
                        Menu {
                            if camera == .ready { Button("Fotózok", systemImage: "camera") { showCamera = true } }
                            Button("Képtárból", systemImage: "photo") { showLibrary = true }
                        } label: {
                            HStack(spacing: 10) {
                                PCSymbol("camera.fill", size: 28).foregroundStyle(PCHue.food.text)
                                if capture.photos.isEmpty {
                                    Text("Fotót adok hozzá").font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(.horizontal, capture.photos.isEmpty ? 20 : 0)
                            .frame(minWidth: 96, minHeight: capture.photos.isEmpty ? 64 : 96)
                            .background { PCRaised(radius: 20) }
                        }
                        .accessibilityLabel("Fotó hozzáadása")
                    }
                }
                .padding(.horizontal, PC.margin).padding(.vertical, 14)
            }
            .scrollIndicators(.hidden).padding(.horizontal, -PC.margin).padding(.vertical, -14)
            PCSheetNote("Csomagolás, a mérleg kijelzője vagy egy cetli. A fotókat csak elolvasom, nem őrzöm meg.")
        }
    }
}
