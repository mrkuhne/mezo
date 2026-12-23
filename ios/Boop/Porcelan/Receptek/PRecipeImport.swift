import SwiftUI
import BoopCore
import BoopDesign

/// **A recipe from a link, a text or a photo, in Porcelán** (row 14b): one source at a time, one action; then Atlas
/// reads, and the review. The model, the camera, the library and the pantry form are `RecipeImportSheet`'s.
struct PRecipeImport: View {
    @Bindable var model: RecipeImportModel
    var profile: SensitivityProfile? = nil
    let onSaved: (Recipe) -> Void
    var onSavedLog: ((Recipe) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var showLibrary = false
    @State private var showCamera = false
    @State private var camera = PRecipeCamera.now
    @State private var shot: UIImage?
    @State private var leaving = false
    @FocusState private var typing: Bool

    /// The model's stage; `-pRecipeState working|empty|stopped` holds one for a look.
    private var stage: RecipeImportModel.Stage {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "pRecipeState") {
        case "working": return .working
        case "empty": return .empty
        case "stopped": return .failed("Nincs internet. A recept beolvasásához kell.")
        default: break
        }
        #endif
        return model.stage
    }

    var body: some View {
        Group {
            switch stage {
            case .input: input
            case .working:
                PRecipeWorking(title: "Olvasom a receptet", image: model.mode == .photo ? shot : nil,
                               steps: ["Olvasom a receptet…", "Kiveszem a hozzávalókat…", "Megkeresem őket a kamrádban…"],
                               closable: true, onClose: { dismiss() })
            case .review:
                PCSheetPage("Új recept", onClose: { if !model.saving { leaving = true } }) {   // a save on its way finishes first
                    PRecipeReview(model: model, profile: profile)
                } foot: {
                    PRecipeReviewFoot(model: model, onSaved: onSaved, onSavedLog: onSavedLog)
                }
            case .empty:
                PRecipeStopped(title: "Nem találtam ebben receptet",
                               text: "Nincsenek rajta hozzávalók és lépések, vagy nem tudtam elolvasni. Próbálj másik oldalt, másold be a szöveget, vagy fotózd le.",
                               action: "Másik forrás", onAction: { model.back() }, onClose: { dismiss() })
            case .failed(let line):
                PRecipeStopped(title: "Nem sikerült beolvasni", text: line, action: "Vissza", onAction: { model.back() }, onClose: { dismiss() })
            }
        }
        .environment(\.pcSkin, .etel)
        .pRecipeTypingRoom()
        .interactiveDismissDisabled(model.stage == .review || model.saving)
        .modifier(PRecipeLeaveGuard(asking: $leaving) { dismiss() })
        .reviewFoodForm(model, profile: profile)
        .mealPhotoLibrary(isPresented: $showLibrary) { data in if let data { read(data) } }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(onPick: { data in showCamera = false; read(data) }, onCancel: { showCamera = false }).ignoresSafeArea()
        }
        .onChange(of: showCamera) { _, open in if !open { camera = .now } }   // he may have refused it just now
        .onAppear {
            guard model.mode == .photo, model.stage == .input else { return }
            switch camera {
            case .ready: showCamera = PhotoCapture.cameraAvailable
            case .missing: showLibrary = true
            case .refused: break   // the page says how to allow it
            }
        }
        #if DEBUG
        .task {
            guard UserDefaults.standard.bool(forKey: "etelImportRun"), model.stage == .input else { return }
            model.link = "https://pelda.hu/gorog-csirkesalata"
            await model.read()
        }
        #endif
    }

    private func read(_ data: Data) {
        Task {
            guard let jpeg = await Task.detached(operation: { MealPhoto.jpeg(from: data) }).value else { return }
            shot = UIImage(data: jpeg)
            await model.read(.photo(jpeg))
        }
    }

    private func read() { typing = false; Task { await model.read() } }

    private var input: some View {
        PCSheetPage("Új recept", scene: "recept", figureShown: !typing, onClose: { dismiss() }) {
            modes
            switch model.mode {
            case .link:
                PCWell(padding: 0, radius: 22) {
                    TextField("", text: $model.link, prompt: Text("https://…").foregroundStyle(PC.ink3))
                        .foregroundStyle(PC.ink).tint(PC.action).keyboardType(.URL).textContentType(.URL)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().focused($typing).submitLabel(.go).onSubmit(read)
                        .accessibilityLabel("A receptoldal címe")
                        .padding(.horizontal, 18).frame(minHeight: 54)
                }
            case .text:
                PCWell(padding: 0, radius: 22) {
                    TextField("", text: $model.pasted, prompt: Text("Másold be a hozzávalókat és a lépéseket").foregroundStyle(PC.ink3), axis: .vertical)
                        .lineLimit(6...14).foregroundStyle(PC.ink).tint(PC.action).focused($typing).accessibilityLabel("A recept szövege")
                        .padding(18)
                }
            case .photo:
                if camera == .refused { PRecipeCameraNote() }
                PCSheetNote("Egy könyvoldal vagy egy képernyő is jó. A fotót csak elolvasom, nem őrzöm meg.")
            }
        } foot: {
            if model.mode == .photo {
                if camera == .ready {
                    PCStepFoot("Fotózok", quiet: "Kiválasztok egyet", onQuiet: { showLibrary = true }) { showCamera = true }
                } else {
                    PCStepFoot("Kiválasztok egyet") { showLibrary = true }
                }
            } else {
                PCStepFoot("Kiolvasom", disabled: !model.canRead, action: read)
            }
        }
    }

    /// One of three, as the search page's modes: one raised tray, the chosen one pressed in.
    private var modes: some View {
        HStack(spacing: 4) { mode("Link", .link); mode("Szöveg", .text); mode("Fotó", .photo) }
            .padding(5).background { PCRaised(radius: 25) }.sensoryFeedback(.selection, trigger: model.mode)
    }

    private func mode(_ title: String, _ m: RecipeImportModel.Mode) -> some View {
        let on = model.mode == m
        return Button { typing = false; model.mode = m } label: {
            Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(on ? PCHue.food.text : PC.ink2)
                .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, minHeight: 40)
                .background { if on { PCPressed(radius: 20, tint: .food) } }.contentShape(Capsule())
        }
        .buttonStyle(PCPress(tick: false)).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}
