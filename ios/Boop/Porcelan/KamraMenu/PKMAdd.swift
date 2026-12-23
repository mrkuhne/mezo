import SwiftUI
import BoopCore
import BoopDesign

// Putting a food on the shelf in Porcelán: the four ways as doors, each reader on its own step, and the ONE confirm
// every way ends in. The state, the readers and the save are `PantryAddModel` and `BarcodeScanModel`, as in the old
// sheet (`PantryAddSheet`, the shared door that picks by the switch).

/// The Kamra page's „+": first the ways, then the one he picked; its back returns to the ways.
struct PKMAddSheet: View {
    let profile: SensitivityProfile?
    let onSaved: (PantryRow) -> Void
    @Environment(\.foodClient) private var food
    @State private var route: PantryAddRoute?

    var body: some View {
        if let route {
            PKMAddDoor(route: route, profile: profile, prefillName: nil, replacing: nil, onBack: { self.route = nil }, onSaved: onSaved)
                .id(route)
        } else {
            PMealStepPage(title: "Új étel a kamrába", scene: "bevasarlas") {
                PMealDoorRow(doors: [
                    PMealDoor(symbol: PMealDoorRow.barcode, title: "Vonalkód") { route = .barcode },
                    PMealDoor(symbol: PMealDoorRow.photo, title: "Címkefotó") { route = .label },
                    PMealDoor(symbol: "link", title: "Link", label: "Termékoldal linkje") { route = .link },
                    PMealDoor(symbol: "pencil", title: "Kézzel") { route = .manual },
                ])
            }
        }
    }
}

/// One way in, whoever opened it; without a sign-in it says so.
struct PKMAddDoor: View {
    let route: PantryAddRoute
    let profile: SensitivityProfile?
    let prefillName: String?
    let replacing: PantryRow?
    var onBack: (() -> Void)?
    let onSaved: (PantryRow) -> Void
    @Environment(\.foodClient) private var foodClient

    var body: some View {
        if let foodClient {
            PKMAddHost(route: route, food: foodClient, mode: replacing.map { .replacing($0) } ?? .adding, prefillName: prefillName,
                       profile: profile, onBack: onBack, onSaved: onSaved)
        } else {
            PMealStepPage(title: "Most nem érem el", back: onBack) {
                PKMNote(text: "Jelentkezz be újra, és utána felvehetsz ételt a kamrádba.")
            }
        }
    }
}

private struct PKMAddHost: View {
    @State private var model: PantryAddModel
    @State private var scan: BarcodeScanModel
    @State private var url = ""
    @State private var showCamera = false
    @State private var showLibrary = false
    @FocusState private var typing: Bool
    let profile: SensitivityProfile?
    let onBack: (() -> Void)?
    let onSaved: (PantryRow) -> Void

    init(route: PantryAddRoute, food: FoodClient, mode: PantryAddModel.Mode, prefillName: String?, profile: SensitivityProfile?,
         onBack: (() -> Void)?, onSaved: @escaping (PantryRow) -> Void) {
        _model = State(initialValue: PantryAddModel(route: route, food: food, mode: mode, prefillName: prefillName))
        _scan = State(initialValue: BarcodeScanModel(lookup: { code in try await food.lookup(barcode: code) }))
        self.profile = profile; self.onBack = onBack; self.onSaved = onSaved
    }

    /// A step back: to the unknown code he came from (it went on to the label photo), then to the four ways. nil = this is
    /// the first step, so the page shows only its close button.
    private var back: (() -> Void)? {
        if model.route == .barcode, model.activeRoute != .barcode, case .miss(let code) = scan.state {
            return { model.carry(code: code, to: .barcode) }
        }
        return onBack
    }

    var body: some View {
        Group {
            switch model.stage {
            case .reading: reading
            case .confirm: PKMConfirm(model: model, profile: profile, onBack: model.route == .manual ? onBack : { model.back() }, onSaved: onSaved)
            case .route: step
            }
        }
        .mealPhotoLibrary(isPresented: $showLibrary) { data in Task { await model.readLabel(data) } }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(onPick: { data in showCamera = false; Task { await model.readLabel(data) } }, onCancel: { showCamera = false })
                .ignoresSafeArea()
        }
        .interactiveDismissDisabled(model.stage == .reading || model.saving)
    }

    @ViewBuilder private var step: some View {
        switch model.activeRoute {
        case .barcode:
            PKMBarcodePage(model: scan, profile: profile,
                           onFound: { model.scanned($0) },
                           onLabelPhoto: { model.carry(code: $0, to: .label) },
                           onTyped: { model.typeFacts(code: $0) }, onBack: back)
        case .link:
            PMealStepPage(title: "Link", scene: "bevasarlas", back: back, figureShown: !typing) {
                Text("Illeszd be a termék oldalának címét, és kiolvasom belőle a tápértéket. Mielőtt a kamrádba kerül, átnézheted a számokat.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                PCWell(padding: 0) {
                    TextField("", text: $url, prompt: Text("https://…").foregroundStyle(PC.ink3), axis: .vertical)
                        .lineLimit(1...3).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .font(PCFont.body).foregroundStyle(PC.ink).focused($typing).accessibilityLabel("A termékoldal címe")
                        .padding(.horizontal, 16).padding(.vertical, 14)
                }
                if let p = model.problem { PMealProblem(text: p) }
            } foot: {
                PCSheetFoot("Kiolvasom", symbol: "arrow.right", disabled: url.trimmingCharacters(in: .whitespaces).isEmpty) {
                    typing = false; Task { await model.readLink(url) }
                }
            }
        case .label:
            PMealStepPage(title: "Címkefotó", scene: "foto", back: back) {
                Text("Fotózd le a csomagolás tápérték-táblázatát, és kiolvasom a számokat. Ha valamiben bizonytalan vagyok, szólok.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                if let p = model.problem { PMealProblem(text: p) }
                if PhotoCapture.cameraAvailable {
                    PCPrimaryButton("Lefotózom a címkét", symbol: "camera.fill") { showCamera = true }
                    PCSecondaryButton("Képet választok a képtárból", symbol: "photo.on.rectangle") { showLibrary = true }
                } else {
                    PCPrimaryButton("Kiválasztom a képet", symbol: "photo.on.rectangle") { showLibrary = true }
                }
            }
        case .manual:
            EmptyView()
        }
    }

    private var reading: some View {
        PMealStepPage(title: "Egy pillanat", scene: "foto", closable: false) {
            PCWell {
                HStack(spacing: 14) {
                    ProgressView().tint(PC.ink2)
                    Text(model.activeRoute == .link ? "Elolvasom az oldalt." : "Elolvasom a címkét.").font(PCFont.body).foregroundStyle(PC.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// **The barcode step for the shelf**: the camera, or the typed code; then what it found. It works as the meal's own
/// (`PMealBarcodePage`), with the shelf's words and its one next step: look through the facts and put the food away.
struct PKMBarcodePage: View {
    let model: BarcodeScanModel
    let profile: SensitivityProfile?
    let onFound: (LookupItem) -> Void
    let onLabelPhoto: (String) -> Void
    let onTyped: (String) -> Void
    let onBack: (() -> Void)?
    @State private var typed = ""
    @State private var scannerOn = false
    @FocusState private var typing: Bool

    var body: some View {
        PMealStepPage(title: "Vonalkód", scene: "bevasarlas", back: onBack, figureShown: !typing) {
            switch model.state {
            case .scanning: scanning
            case .looking(let code): looking(code)
            case .found(let item, _, _): found(item)
            case .miss(let code):
                PMealWellLine(symbol: PMealDoorRow.barcode, text: code, mono: true)
                words("Ezt a kódot se nálad, se a nyilvános adatbázisban nem találom. Fotózd le a tápérték-táblázatot, és abból kiolvasom, a kódot is mellé teszem.")
                PCPrimaryButton("Lefotózom a címkét", symbol: "camera.fill") { onLabelPhoto(code) }
                PCSecondaryButton("Beírom kézzel", symbol: "pencil") { onTyped(code) }
                another
            case .failed(let code, let offline):
                PMealWellLine(symbol: offline ? "wifi.slash" : PMealDoorRow.barcode, text: code, mono: true)
                words(offline ? "Nincs net, ezért a kódot most nem tudom megkeresni. Ez nem azt jelenti, hogy nincs meg. Próbáld újra, ha van jel, vagy írd be kézzel az adatokat."
                              : "A kódot most nem tudtam megkeresni, mert a szolgáltatás nem válaszolt. Ez nem azt jelenti, hogy nincs meg. Próbáld újra, vagy írd be kézzel az adatokat.")
                PCPrimaryButton("Újra", symbol: "arrow.clockwise") { Task { await model.submit(code) } }
                PCSecondaryButton("Beírom kézzel", symbol: "pencil") { onTyped(code) }
                another
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            scannerOn = BarcodeScanner.isAvailable   // back from Settings: the camera may be allowed now
        }
        .onAppear {
            scannerOn = BarcodeScanner.isAvailable
            #if DEBUG
            if let code = UserDefaults.standard.string(forKey: "previewCode"), model.state == .scanning { Task { await model.submit(code) } }
            #endif
        }
        .onChange(of: model.state) { _, new in if new == .scanning { scannerOn = BarcodeScanner.isAvailable } }
    }

    private var another: some View {
        PCSecondaryButton("Másik kód", symbol: PMealDoorRow.barcode) { typed = ""; model.reset() }
    }

    private func words(_ text: String) -> some View {
        Text(text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var scanning: some View {
        if scannerOn {
            ZStack {
                BarcodeScanner { code in Task { await model.submit(code) } }
                    .clipShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
                    .accessibilityLabel("Kamera: tartsd a vonalkódot a keretbe, magától felismeri")
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 2.5, dash: [26, 14]))
                    .frame(width: 240, height: 120).allowsHitTesting(false).accessibilityHidden(true)
            }
            .frame(height: 230)
            PCSheetNote("Tartsd a vonalkódot a keretbe, magától felismerem.")
        } else {
            PCWell {
                HStack(alignment: .top, spacing: 12) {
                    PCSymbol("camera.fill", size: 28).foregroundStyle(PC.ink3).accessibilityHidden(true)
                    Text("A kamera most nem érhető el, ezért írd be a csíkok alatti számokat. Ha engedélyezni akarod, a telefon Beállításaiban az app neve alatt kapcsolhatod be.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        HStack(spacing: 10) {
            PCWell(padding: 0) {
                TextField("", text: $typed, prompt: Text("Vonalkód, pl. 5998200312458").foregroundStyle(PC.ink3))
                    .keyboardType(.numberPad).font(.system(.body, design: .monospaced)).foregroundStyle(PC.ink).focused($typing)
                    .padding(.horizontal, 16).frame(minHeight: 52)
                    .accessibilityLabel("Vonalkód beírása")
            }
            PCRoundButton("magnifyingglass", label: "Megkeresem", filled: !typed.isEmpty, size: 50) {
                typing = false; Task { await model.submit(typed) }
            }
            .disabled(typed.isEmpty).opacity(typed.isEmpty ? 0.45 : 1)
        }
        if let p = model.problem { PMealProblem(text: p) }
    }

    private func looking(_ code: String) -> some View {
        PCWell {
            HStack(spacing: 14) {
                ProgressView().tint(PC.ink2)
                Text("Megkeresem a \(code) kódot.").font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func found(_ item: LookupItem) -> some View {
        let badges = draftBadges(for: ServingConfirmation(facts: item).line(), profile: profile)
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .food, lead: true) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    PCGlyphSeat("basket.fill", hue: .food, size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).font(PCFont.tile).foregroundStyle(PC.ink).lineLimit(3)
                        if let brand = item.brand, !brand.isEmpty { Text(brand).font(PCFont.footnote).foregroundStyle(PC.ink2) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                PMealFacts(item: item)
                if !badges.isEmpty { NKFlowRow(spacing: 6, rowSpacing: 6) { ForEach(badges) { PMealBadge(badge: $0) } } }
            }
        }
        if let line = scanSensitivityLine(item, profile: profile) { PMealWellLine(symbol: "exclamationmark.triangle.fill", text: line) }
        PCPrimaryButton("Átnézem és felveszem", symbol: "arrow.right") { onFound(item) }
        another
    }
}

// MARK: - The one confirm

/// What every way ends in: the name, the group and the numbers per 100 g, all editable; a value left empty stays „nincs
/// adat". A reading that doubts itself must be looked at first. No character: it is a number editor (`kanon.md` §6).
struct PKMConfirm: View {
    let model: PantryAddModel
    let profile: SensitivityProfile?
    let onBack: (() -> Void)?
    let onSaved: (PantryRow) -> Void

    var body: some View {
        @Bindable var m = model
        PMealStepPage(title: m.isReplacing ? "Pontosítom" : m.route == .manual || m.food.origin == .manual ? "Új étel" : "Nézd át", back: m.saving ? nil : onBack, closable: !m.saving) {
            if m.needsLook { doubt(m) }
            PCFieldTray {
                PCField("Név", text: $m.food.name)
                PCField("Márka, ha van", text: Binding(get: { m.food.brand ?? "" }, set: { m.food.brand = $0.isEmpty ? nil : $0 }), last: true)
            }
            menuRow("Csoport", value: NewPantryFood.categoryLabel(m.food.category) ?? "Egyéb") {
                Picker("Csoport", selection: Binding(get: { m.food.category ?? "other" }, set: { m.food.category = $0 })) {
                    ForEach(NewPantryFood.categories, id: \.key) { Text($0.label).tag($0.key) }
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                PCGroupHead(pkmPerHeading(per: m.food.per, unit: m.food.unit))
                PCFieldTray {
                    number("Energia", "kcal", $m.food.kcal, required: true)
                    number("Szénhidrát", "g", $m.food.carbsG)
                    number("Fehérje", "g", $m.food.proteinG)
                    number("Zsír", "g", $m.food.fatG, last: true)
                }
                PCFieldTray {
                    number("Rost", "g", $m.food.fiberG)
                    number("Cukor", "g", $m.food.sugarG)
                    number("Só", "g", $m.food.saltG)
                    number("Telített zsír", "g", $m.food.saturatedFatG, last: true)
                }
            }
            menuRow("Mennyire feldolgozott", value: m.food.nova.map { PKMNova.word($0) } ?? "nincs adat") {
                Picker("Mennyire feldolgozott", selection: Binding(get: { m.food.nova ?? 0 }, set: { m.food.nova = $0 == 0 ? nil : $0 })) {
                    Text("nincs adat").tag(0)
                    ForEach(1...4, id: \.self) { Text("\($0) · \(PKMNova.word($0))").tag($0) }
                }
            }
            notes
        } foot: {
            PCSheetFoot(m.isReplacing ? "Átírom a kamrában" : "Felveszem a kamrába", busy: m.saving, disabled: !m.canSave,
                        problem: m.problem ?? Self.hint(m)) {
                Task { if let row = await m.save() { onSaved(row) } }
            }
        }
    }

    /// The untouched form says nothing in red; once he has begun, what still holds the button.
    static func hint(_ m: PantryAddModel) -> String? {
        if m.canSave || m.saving { return nil }
        let untouched = m.food.origin == .manual && m.food.kcal == nil && m.food.name.trimmingCharacters(in: .whitespaces).isEmpty
        return untouched ? nil : why(m)
    }

    /// Where an unsure reading came from.
    static func source(_ origin: NewPantryFood.Origin) -> String {
        if case .link = origin { return "Ezeket a termék oldaláról olvastam le, és nem vagyok bennük egészen biztos." }
        return "Ezeket a csomagolásról olvastam le, és nem vagyok bennük egészen biztos."
    }

    /// Why the button rests, in one line.
    static func why(_ m: PantryAddModel) -> String {
        if m.food.name.trimmingCharacters(in: .whitespaces).isEmpty { return "Add meg a nevét." }
        if m.food.kcal == nil { return "Az energia kell hozzá, hogy számolni tudjak vele." }
        if !pantryAddReady(m.food) { return "Valamelyik szám nem lehet negatív." }
        return "Nézd át a számokat, aztán jelöld meg, hogy jók."
    }

    /// A reading that is not sure of itself: what it is about, and his „átnéztem".
    private func doubt(_ m: PantryAddModel) -> some View {
        Button { m.looked.toggle() } label: {
            PCTile(tint: .food, lead: true) {
                HStack(alignment: .top, spacing: 14) {
                    PKMTick(on: m.looked)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Átnéztem, jók a számok").font(PCFont.tile).foregroundStyle(PC.ink)
                        Text(Self.source(m.food.origin))
                            .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Átnéztem, jók a számok. Gép olvasta ki" + (m.food.confidence.map { ", \(Int(($0 * 100).rounded())) százalékos biztonsággal" } ?? "") + ".")
        .accessibilityAddTraits(m.looked ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private var notes: some View {
        let f = model.food
        let missing = model.missingMacros
        let lines = sensitivityLines(PantryRow(name: f.name, allergens: f.allergens), profile: profile)
        VStack(alignment: .leading, spacing: 10) {
            if !missing.isEmpty && f.kcal != nil {
                PCSheetNote("Hiányzik: \(missing.joined(separator: ", ")). Üresen hagyom, és nem számolok vele nullát.")
            }
            ForEach(lines, id: \.self) { PCSheetNote($0) }
            if f.allergens.isEmpty && f.origin != .manual {
                PCSheetNote("Ehhez nincs allergén-adat, ezért nem jelzek semmit. Ez nem azt jelenti, hogy nincs benne.")
            }
        }
    }

    /// A raised row that opens a menu of choices; its value on the right.
    private func menuRow<P: View>(_ title: String, value: String, @ViewBuilder picker: () -> P) -> some View {
        Menu { picker() } label: {
            HStack(spacing: 10) {
                Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Text(value).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.trailing)
                Image(systemName: "chevron.up.chevron.down").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
            }
            .padding(.horizontal, 18).padding(.vertical, 12).frame(minHeight: 54)
            .background { PCRaised(radius: PC.tileRadius) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title).accessibilityValue(value).accessibilityAddTraits(.isButton)
    }

    private func number(_ label: String, _ unit: String, _ value: Binding<Double?>, required: Bool = false, last: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text(label).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                TextField("", value: value, format: .number, prompt: Text(required ? "kell" : "nincs adat").foregroundStyle(PC.ink3))
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    .font(PCFont.number(18, .semibold, relativeTo: .body)).foregroundStyle(PC.ink).tint(PC.action)
                    .frame(minWidth: 90, maxWidth: 140, minHeight: 44)
                    .accessibilityLabel("\(label), \(unit == "g" ? "gramm" : "kilokalória")")
                Text(unit).font(PCFont.body).foregroundStyle(PC.ink2).accessibilityHidden(true)
            }
            .padding(.horizontal, 18).padding(.vertical, 4)
            if !last { PCRule(inset: 18) }
        }
    }
}
