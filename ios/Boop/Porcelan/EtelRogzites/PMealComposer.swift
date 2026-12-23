import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// The Porcelán face of the meal capture (Átépítés 13 · Étkezés rögzítése, `mezo-r36n9.421.41`). `MealComposerSheet`
// picks it with the switch on, so every entry (the „+" panel, the Étel page, its search, a card, the ready drawer, the
// pantry's „Megeszem", a correction) lands here. The composer's model, its outbox path, the barcode lookup and the save
// are the old sheet's own (`MealComposerModel.sheet`, `.begin`): only the drawing differs. Étel's honey hue.

struct PMealComposer: View {
    let start: MealStart
    let onDone: (MealSaved?) -> Void
    @State private var model: MealComposerModel
    @State private var cardPhoto: UIImage?
    @State private var scan: BarcodeScanModel
    @State private var showLibrary = false
    @State private var showCamera = false
    /// The uncertain line whose „Melyik volt?" sheet is open.
    @State private var swapping: Int?
    @State private var confirmDiscard = false
    @State private var savingProblem: String?
    @State private var listQuery = ""
    @State private var listFilter: String?
    @FocusState private var typing: Bool
    private let food: FoodClient
    @Environment(CreditStore.self) private var credit: CreditStore?
    @Environment(\.dynamicTypeSize) private var typeSize

    init(start: MealStart, food: FoodClient, ritmus: RitmusEnvironment?, onDone: @escaping (MealSaved?) -> Void) {
        self.start = start; self.food = food; self.onDone = onDone
        let made = MealComposerModel.sheet(start: start, food: food, ritmus: ritmus)
        _model = State(initialValue: made.model)
        _cardPhoto = State(initialValue: made.cardPhoto)
        _scan = State(initialValue: BarcodeScanModel(lookup: { code in try await food.lookup(barcode: code) }))
    }

    var body: some View {
        stage
            .environment(\.pcSkin, .etel)
            .pcNarrow()   // a flow of steps: its cards keep the margin (`PCWide`)
            .vkScheme()
            .onChange(of: model.sent) { _, message in if let message { onDone(.toast(message)) } }
            .sheet(item: Binding(get: { swapping.map(SwapRow.init) }, set: { swapping = $0?.index })) { row in
                if let item = model.draft?.items[safe: row.index] {
                    PMealSwapSheet(item: item) { alt in model.swap(row.index, to: alt); swapping = nil }
                        .environment(\.pcSkin, .etel)
                        .pcSheetStyle([.medium, .large])
                }
            }
            .confirmationDialog("Biztosan elveted? A vázlat és a fotó véglegesen törlődik.", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Elvetem", role: .destructive) { Task { await model.discardCard(); onDone(model.adopted ? .toast("Elvetettem") : nil) } }
                Button("Mégsem", role: .cancel) {}
            }
            .mealPhotoLibrary(isPresented: $showLibrary) { data in Task { await took(data) } }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker(onPick: { data in showCamera = false; Task { await took(data) } }, onCancel: { showCamera = false })
                    .ignoresSafeArea()
            }
            #if DEBUG
            .task { await model.previewCompose(food: food) }
            .task { await previewStage() }
            #endif
            .task {
                switch await model.begin(start) {
                case .photo: choosePhoto()
                case .type: typing = true
                case .none: break
                }
            }
            .task { model.profile = try? await food.sensitivity() }
            .task(id: model.stage) {
                listQuery = ""; listFilter = nil
                if model.stage == .recipes || model.stage == .pantry || model.stage == .usuals { await model.loadLists() }
            }
            .interactiveDismissDisabled(model.stage == .working || model.saving)
    }

    private struct SwapRow: Identifiable { let index: Int; var id: Int { index } }

    @ViewBuilder private var stage: some View {
        switch model.stage {
        case .pick: pick
        case .working: PMealWorking(image: model.photo.flatMap(UIImage.init(data:)), title: workingTitle)
        case .draft:
            PMealDraftPage(model: model, cardPhoto: cardPhoto, typing: $typing, savingProblem: savingProblem,
                           onSwap: { swapping = $0 }, onPhoto: { choosePhoto() },
                           onBarcode: { scan.reset(); model.addMore(.barcode) },
                           onSave: { Task { await save() } }, onDiscard: { confirmDiscard = true })
        case .queued: queued
        case .recipes, .pantry, .usuals: PMealListPage(model: model, query: $listQuery, filter: $listFilter)
        case .barcode:
            PMealBarcodePage(model: scan, profile: model.profile,
                             onServing: { item, source, code in model.showServing(item, source: source, code: code) },
                             onLabelPhoto: { code in model.carryCode(code); model.show(.pick); choosePhoto() },
                             onWords: { code in model.carryCode(code); model.show(.pick); typing = true },
                             onBack: { model.adding ? model.cancelAdding() : model.show(.pick) })
        case .serving:
            if let scanned = model.scanned {
                PMealServingPage(facts: scanned.item, onConfirm: { model.confirmServing($0) },
                                 onBack: { scanned.code.isEmpty ? (model.adding ? model.cancelAdding() : onDone(nil)) : model.show(.barcode) })
            }
        }
    }

    private var workingTitle: String { model.hasPhoto ? "Nézem a tányért" : "Egy pillanat" }

    private func choosePhoto() {
        if PhotoCapture.cameraAvailable { showCamera = true } else { showLibrary = true }
    }

    /// A picture came back from the camera or the library: into the capture, or into the draft that is already open.
    private func took(_ data: Data?) async {
        if model.stage == .draft { await model.addPhotoToDraft(data) } else { await model.setPhoto(data) }
    }

    private func save() async {
        savingProblem = nil
        switch await model.save() {
        case .saved(let saved): onDone(saved)
        case .failed(let why): savingProblem = why
        }
    }

    // MARK: - Pick: what he ate

    private var hasWords: Bool { !model.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The submit's spoken word (the round button is drawn): what Atlas will read.
    private var submitTitle: String {
        guard model.isOnline else { return "Elteszem a telefonon" }
        return model.hasPhoto && hasWords ? "Kiszámolom a fotóból és a leírásból" : model.hasPhoto ? "Kiszámolom a fotóból" : "Kiszámolom"
    }

    private var pick: some View {
        PMealStepPage(title: model.kind == .drink ? "Mit ittál?" : "Mit ettél?", scene: model.kind == .drink ? "kave" : "foto",
                  figureShown: !typing) {
            if !model.isOnline { PMealWellLine(symbol: "wifi.slash", text: "Nincs net · a telefonon tartom, és elküldöm, amint lesz") }
            if model.redated {
                PCSheetNote("Ez a rögzítés több mint egy hete készült, a szerver már nem fogadja el a régi napra — a mai napra kerül.")
            }
            if model.kind == .drink { usualDrinks }
            PMealWhenRow(model: model)
            photoTile
            PCGroupHead(model.hasPhoto ? "Segíts Atlasnak a fotóhoz" : "Vagy írd le").padding(.top, 4).padding(.bottom, -6)
            words
            if let code = model.barcode {
                PMealWellLine(symbol: PMealDoorRow.barcode, text: "Vonalkód: \(code) · a vázlathoz teszem") {
                    PCRoundButton("xmark", label: "Vonalkód törlése", size: 34) { model.clearCode() }
                }
            }
            PCGroupHead("Vagy válassz").padding(.top, 4).padding(.bottom, -6)
            PMealDoorRow(doors: [
                PMealDoor(symbol: PMealDoorRow.recipe, title: "Recept") { model.show(.recipes) },
                PMealDoor(symbol: PMealDoorRow.pantry, title: "Kamra") { model.show(.pantry) },
                PMealDoor(symbol: PMealDoorRow.barcode, title: "Vonalkód") { scan.reset(); model.show(.barcode) },
                PMealDoor(symbol: PMealDoorRow.usual, title: "Szokásos") { model.show(.usuals) },
            ])
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Leírás nélkül")
            if model.kind == .drink {
                PCSheetNote("Beszámít a napi keretbe és a görbébe, de étkezési ablakot nem foglal, és pontot sem kap.")
            }
        } foot: {
            VStack(spacing: 8) {
                if let p = model.problem { PMealProblem(text: p) }
                PCSheetFoot(submitTitle, symbol: model.isOnline ? "arrow.right" : "tray.and.arrow.down", disabled: !model.canSubmit) {
                    typing = false; Task { await model.submit() }
                }
            }
        }
    }

    /// The photo, or the place it goes: the page's one coloured card. Without a photo it says what Atlas
    /// does with one, and its button takes it (the camera, or the library where there is no camera); a round button
    /// opens the library; the price of Atlas's reading sits small under the words.
    @ViewBuilder private var photoTile: some View {
        if let data = model.photo, let image = UIImage(data: data) {
            Color.clear.frame(maxWidth: .infinity).frame(height: 210)
                .overlay { Image(uiImage: image).resizable().scaledToFill() }
                .clipShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    HStack(spacing: 10) {
                        PCRoundButton("arrow.triangle.2.circlepath", label: "Másik kép", size: 42) { choosePhoto() }
                        PCRoundButton("trash", label: "Törlöm a fotót", size: 42) { model.clearPhoto() }
                    }
                    .padding(12)
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("A fotó megvan")
        } else {
            let price = credit?.overview?.doorPrice("BASE_AI").map { "\(creditText($0)) kredit" }
            let reads = model.kind == .drink ? "Atlas felismeri, mi van benne és mennyi" : "Atlas felismeri, mi van rajta és mennyi"
            PCTile(tint: .food, lead: true) {
                VStack(alignment: .leading, spacing: 16) {
                    let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 16))
                    row {
                        PCSymbol(PMealDoorRow.photo, size: 44).foregroundStyle(PCHue.food.text)
                            .frame(width: 76, height: 76).background { PCRaised(radius: 38) }
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(model.kind == .drink ? "Fotózd le a poharat" : "Fotózd le a tányért")
                                .font(PCFont.display(21, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                            Text(reads).font(PCFont.body).foregroundStyle(PC.ink2)
                            if let price { PCStatusPill(price, hue: .food) }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityElement(children: .combine)
                    HStack(spacing: 10) {
                        PCPrimaryButton(PhotoCapture.cameraAvailable ? "Fotózok" : "Képet választok") { choosePhoto() }
                        if PhotoCapture.cameraAvailable {
                            PCRoundButton(PMealDoorRow.gallery, label: "Képtárból", size: 52) { showLibrary = true }
                        }
                    }
                }
            }
        }
    }

    /// His own words: alone, or beside the photo to help with what a picture cannot show. The prompt says which.
    private var words: some View {
        PCWell(padding: 0) {
            HStack(alignment: .top, spacing: 10) {
                if !typeSize.isAccessibilitySize {
                    PCSymbol("pencil", size: 16).foregroundStyle(PC.ink3).padding(.top, 2).accessibilityHidden(true)
                }
                TextField("", text: $model.text,
                          // the largest sizes: a short prompt, so the example is never cut to „…"
                          prompt: Text(typeSize.isAccessibilitySize ? (model.hasPhoto ? "Segíts a fotóhoz" : model.kind == .drink ? "Írd le, mit ittál" : "Írd le, mit ettél")
                                       : model.hasPhoto ? "pl. másfél adag, olívaolajjal sütve, a szósz tejszínes"
                                       : model.kind == .drink ? "pl. gombakávé zabtejjel mézzel" : "pl. vacsora: csirke rizzsel és salátával")
                              .foregroundStyle(PC.ink3),
                          axis: .vertical)
                    .lineLimit(2...5)
                    .font(PCFont.body).foregroundStyle(PC.ink).focused($typing)
                    .accessibilityLabel(model.hasPhoto ? "Segíts Atlasnak a fotóhoz" : "Vagy írd le")
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
        }
        .overlay(RoundedRectangle(cornerRadius: PC.wellRadius, style: .continuous).stroke(typing ? PC.action.opacity(0.6) : .clear, lineWidth: 1.5))
    }

    /// Drink mode: his usual drinks one tap away, learned from what he logged (`mezo-r36n9.160`).
    @ViewBuilder private var usualDrinks: some View {
        let usuals = model.usualDrinks
        if usuals.isEmpty {
            PCSheetNote("Az első italodat írd le vagy fotózd — Atlas megjegyzi, és legközelebb egy koppintás.")
        } else {
            PCGroupHead("Szokásos italaid").padding(.bottom, -6)
            NKFlowRow(spacing: 8, rowSpacing: 8) {
                ForEach(usuals, id: \.key) { u in
                    Button { Task { await model.chooseUsual(u) } } label: {
                        HStack(spacing: 6) {
                            Text(u.title).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink)
                            if let kcal = u.kcal {
                                PEtelMacroIcon(macro: .kcal, size: 16)
                                Text("\(kcal)").font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink2)
                            }
                        }
                        .padding(.horizontal, 14).frame(minHeight: 44)
                        .background { PCRaised(radius: 22) }
                    }
                    .buttonStyle(PCPress())
                    .accessibilityLabel(u.kcal.map { "\(u.title), \($0) kilokalória" } ?? u.title)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Szokásos italaid")
        }
    }

    // MARK: - Queued: kept on the phone

    private var queued: some View {
        PMealStepPage(title: "Eltettem", scene: "nincsnet") {
            if let data = model.photo, let image = UIImage(data: data) {
                Color.clear.frame(maxWidth: .infinity).frame(height: 150)
                    .overlay { Image(uiImage: image).resizable().scaledToFill() }
                    .clipShape(RoundedRectangle(cornerRadius: PC.wellRadius, style: .continuous))
                    .accessibilityHidden(true)
            }
            PCTile {
                Text("\(model.hasPhoto ? "A fotó" : "A leírás") a telefonodon van. Amint lesz net, kiszámolom, és egy koppintással jóváhagyod — addig semmi nem mentődik el.")
                    .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let note = model.usualNote { PCSheetNote(note) }
            // offline the tile above already says it; the line stays for any other reason it was kept
            if let chip = model.chip, model.isOnline { PMealWellLine(symbol: "wifi.slash", text: chip) }
        } foot: {
            PCSheetFoot("Rendben") { onDone(.toast("Eltettem a telefonra")) }
        }
    }

    #if DEBUG
    /// Simulator review: `-pMealStage queued|recipes|pantry|usuals|offline` opens that step with sample state.
    private func previewStage() async {
        guard let raw = UserDefaults.standard.string(forKey: "pMealStage") else { return }
        switch raw {
        case "recipes": model.show(.recipes)
        case "pantry": model.show(.pantry)
        case "usuals": model.show(.usuals)
        case "queued": model.show(.queued)
        default: break
        }
    }
    #endif
}

/// The sheet with no food client (signed out): one line and the close, in the new look.
struct PMealComposerOffline: View {
    let onClose: () -> Void
    var body: some View {
        PMealStepPage(title: "Most nem érem el", scene: "nincsnet") {
            PCTile {
                Text("Jelentkezz be újra, és utána rögzíthetsz.").font(PCFont.body).foregroundStyle(PC.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .environment(\.pcSkin, .etel)
        .vkScheme()
    }
}

// MARK: - Working: Atlas reading the plate

/// The working step. With a photo: the picture in a well, corner marks, and a line of the action colour sweeping down
/// and back while the pill says what Atlas is doing (the old sheet's steps, `MealScanView.steps`). With words only:
/// Atlas's pearl breathing and the same pill. Still when motion is reduced. No close while it works, as today.
struct PMealWorking: View {
    let image: UIImage?
    let title: String
    @State private var sweep: CGFloat = 0
    @State private var step = 0
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var steps: [String] { MealScanView.steps(photo: image != nil) }

    var body: some View {
        PMealStepPage(title: title, closable: false) {
            VStack(spacing: 18) {
                if let image {
                    GeometryReader { g in
                        ZStack(alignment: .top) {
                            Image(uiImage: image).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                            Color.black.opacity(0.12)
                            if !reduceMotion {
                                LinearGradient(colors: [PC.actionGlow.opacity(0), PC.actionGlow.opacity(0.35)], startPoint: .top, endPoint: .bottom)
                                    .frame(height: 80).offset(y: sweep * (g.size.height - 2) - 80)
                                Capsule().fill(.white).frame(height: 2.5).shadow(color: PC.actionGlow, radius: 8)
                                    .offset(y: sweep * (g.size.height - 2))
                            }
                            corners.padding(16)
                        }
                    }
                    .frame(height: 330)
                    .clipShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
                    .overlay(alignment: .bottom) { pill.padding(.bottom, 16) }
                } else {
                    VStack(spacing: 22) {
                        PCAtlasMark(size: 96)
                            .scaleEffect(pulse ? 1.06 : 0.96)
                        pill
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 40)
                }
                Text("Semmi nem mentődik el, amíg át nem nézted.").font(PCFont.footnote).foregroundStyle(PC.ink3)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(steps[min(step, steps.count - 1)])
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.25).repeatForever(autoreverses: true)) { sweep = 1 }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
        }
        .task {
            while !Task.isCancelled, step < steps.count - 1 {
                try? await Task.sleep(for: .milliseconds(image == nil ? 900 : 1150))
                if Task.isCancelled { return }
                if reduceMotion { step += 1 } else { withAnimation(.easeInOut(duration: 0.25)) { step += 1 } }
            }
        }
    }

    private var pill: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small).tint(PC.ink2)
            Text(steps[min(step, steps.count - 1)]).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                .contentTransition(.opacity)
        }
        .padding(.horizontal, 18).frame(minHeight: 44)
        .background { PCRaised(radius: 22, floating: true) }
    }

    private var corners: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, l: CGFloat = 26
            Path { p in
                p.move(to: CGPoint(x: 0, y: l)); p.addLine(to: .zero); p.addLine(to: CGPoint(x: l, y: 0))
                p.move(to: CGPoint(x: w - l, y: 0)); p.addLine(to: CGPoint(x: w, y: 0)); p.addLine(to: CGPoint(x: w, y: l))
                p.move(to: CGPoint(x: w, y: h - l)); p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: w - l, y: h))
                p.move(to: CGPoint(x: l, y: h)); p.addLine(to: CGPoint(x: 0, y: h)); p.addLine(to: CGPoint(x: 0, y: h - l))
            }
            .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
    }
}
