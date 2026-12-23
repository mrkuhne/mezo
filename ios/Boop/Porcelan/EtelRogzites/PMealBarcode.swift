import SwiftUI
import BoopCore
import BoopDesign

/// **The barcode step**: the camera reads the code inside a drawn frame (VisionKit's scanner, `BarcodeScanner`); without
/// camera access the well says so and the typed code is the way in. Looking up, found, unknown and failed are the old
/// screen's states (`BarcodeScanModel`), each with its own sentence and its one action. The Kamra keeps the old
/// `BarcodeScanView`; this face is the composer's only.
struct PMealBarcodePage: View {
    let model: BarcodeScanModel
    let profile: SensitivityProfile?
    let onServing: (LookupItem, LookupSource, String) -> Void
    let onLabelPhoto: (String) -> Void
    let onWords: (String) -> Void
    let onBack: () -> Void
    @State private var typed = ""
    @State private var scannerOn = false
    @FocusState private var typing: Bool

    var body: some View {
        PMealStepPage(title: "Vonalkód", scene: "bevasarlas", back: onBack, figureShown: !typing) {
            switch model.state {
            case .scanning: scanning
            case .looking(let code): looking(code)
            case .found(let item, let source, let code): found(item, source, code)
            case .miss(let code): miss(code)
            case .failed(let code, let offline): failed(code, offline: offline)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            // back from Settings (or the permission prompt): the camera may be allowed now
            scannerOn = BarcodeScanner.isAvailable
        }
        .onAppear {
            scannerOn = BarcodeScanner.isAvailable
            #if DEBUG
            // `-previewCode <digits>` looks that code up as if typed; `-previewServing YES` goes on to the serving
            if let code = UserDefaults.standard.string(forKey: "previewCode"), model.state == .scanning {
                Task {
                    await model.submit(code)
                    if UserDefaults.standard.bool(forKey: "previewServing"), case .found(let item, let source, let c) = model.state { onServing(item, source, c) }
                }
            }
            #endif
        }
        .onChange(of: model.state) { _, new in if new == .scanning { scannerOn = BarcodeScanner.isAvailable } }
    }

    // MARK: Scanning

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
            PCSheetNote("Tartsd a vonalkódot a keretbe — magától felismeri.")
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

    // MARK: Found

    @ViewBuilder private func found(_ item: LookupItem, _ source: LookupSource, _ code: String) -> some View {
        let badges = draftBadges(for: ServingConfirmation(facts: item).line(), profile: profile)
        PCTile(tint: .food, lead: true) {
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
                if !badges.isEmpty {
                    NKFlowRow(spacing: 6, rowSpacing: 6) { ForEach(badges) { PMealBadge(badge: $0) } }
                }
            }
        }
        if let line = scanSensitivityLine(item, profile: profile) { PMealWellLine(symbol: "exclamationmark.triangle.fill", text: line) }
        PCPrimaryButton("Mennyit ettél belőle?") { onServing(item, source, code) }
        PCSecondaryButton("Másik kód", symbol: PMealDoorRow.barcode) { typed = ""; model.reset() }
    }

    // MARK: Unknown and failure

    @ViewBuilder private func miss(_ code: String) -> some View {
        PMealWellLine(symbol: PMealDoorRow.barcode, text: code, mono: true)
        Text("Se nálad, se a nyilvános adatbázisban nincs meg ez a kód. Fotózd le a tápértéktáblát, és abból kiszámolom — a kódot is odateszem a vázlathoz.")
            .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
        PCPrimaryButton("Lefotózom a címkét", symbol: "camera.fill") { onLabelPhoto(code) }
        PCSecondaryButton("Leírom szavakkal", symbol: "pencil") { onWords(code) }
        PCSecondaryButton("Másik kód", symbol: PMealDoorRow.barcode) { typed = ""; model.reset() }
    }

    @ViewBuilder private func failed(_ code: String, offline: Bool) -> some View {
        PMealWellLine(symbol: offline ? "wifi.slash" : PMealDoorRow.barcode, text: code, mono: true)
        Text(offline
             ? "Nincs net, ezért a kódot most nem tudom megkeresni. Ez nem azt jelenti, hogy nincs meg — csak nem értem el. Próbáld újra, ha van jel, vagy írd le szavakkal, mit ettél."
             : "A kódot most nem tudtam megkeresni, a szolgáltatás nem válaszolt. Ez nem azt jelenti, hogy nincs meg. Próbáld újra, vagy írd le szavakkal, mit ettél.")
            .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
        PCPrimaryButton("Újra", symbol: "arrow.clockwise") { Task { await model.submit(code) } }
        PCSecondaryButton("Leírom szavakkal", symbol: "pencil") { onWords(code) }
        PCSecondaryButton("Másik kód", symbol: PMealDoorRow.barcode) { typed = ""; model.reset() }
    }
}

/// A product's values on its own basis („100 g"): the four values in one line, a value the label lacks as „–", or the
/// plain sentence when it has no energy at all.
struct PMealFacts: View {
    let item: LookupItem
    var body: some View {
        if item.kcal == nil {
            Text("Ehhez a termékhez nincs tápérték-adat").font(PCFont.footnote).foregroundStyle(PC.ink2)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                PCStatusPill("\(huNumber(item.per)) \(item.unit)", hue: .neutral)
                PMealMacroTiles(kcal: item.kcal, p: item.proteinG, c: item.carbsG, f: item.fatG, onLead: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(huNumber(item.per)) \(item.unit)-ban: " + PMealMacroTiles.spoken(kcal: item.kcal, p: item.proteinG, c: item.carbsG, f: item.fatG))
        }
    }
}

/// **„Mennyit ettél belőle?"**: a scanned product never becomes a line by itself, he says how much (`ServingConfirmation`).
/// The ways to say it are chips (the basis, the label's serving when there is one, his own grams); grams are the canon's
/// drawn ruler, the number typeable. Under it the four values of that amount; the filled „Hozzáadom" in the foot.
/// Deliberately no figure (a small number editor).
struct PMealServingPage: View {
    let onConfirm: (DraftItem) -> Void
    let onBack: () -> Void
    @State private var state: ServingConfirmation

    init(facts: LookupItem, onConfirm: @escaping (DraftItem) -> Void, onBack: @escaping () -> Void) {
        _state = State(initialValue: ServingConfirmation(facts: facts))
        self.onConfirm = onConfirm; self.onBack = onBack
    }

    /// What he typed over the drawn amount: the field holds the unit and grouping spaces too („1 250 g").
    static func amount(_ typed: String) -> Double? {
        Double(typed.filter { $0.isNumber || $0 == "," || $0 == "." }.replacingOccurrences(of: ",", with: "."))
    }

    var body: some View {
        PMealStepPage(title: "Mennyit ettél belőle?", back: onBack) {
            HStack(spacing: 12) {
                PCGlyphSeat("basket.fill", hue: .food, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.facts.name).font(PCFont.tile).foregroundStyle(PC.ink).lineLimit(3)
                    if let brand = state.facts.brand, !brand.isEmpty { Text(brand).font(PCFont.footnote).foregroundStyle(PC.ink2) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(state.modes, id: \.self) { mode in
                        PCChip(state.label(mode), selected: state.mode == mode) { state.mode = mode }
                    }
                }
            }
            .scrollClipDisabled()
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Mennyiség")
            if state.mode == .grams {
                PCScale(label: "Mennyiség", value: state.grams, step: 5, range: 5...max(1000, state.grams), hue: .food,
                        format: { "\(huNumber($0)) \(state.facts.unit)" },
                        onChange: { state.grams = $0 },
                        onSet: { typed in
                            if let v = Self.amount(typed) { state.grams = min(ServingConfirmation.maxGrams, max(5, v)) }
                        })
            } else {
                PCWell {
                    Text(state.mode == .basis ? "\(huNumber(state.facts.per)) \(state.facts.unit)" : state.servingNote)
                        .font(PCFont.number(state.mode == .basis ? 32 : 20, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if state.hasNutrition {
                PMealMacroTiles(kcal: state.kcal, p: state.facts.proteinG.map { _ in state.proteinG },
                               c: state.facts.carbsG.map { _ in state.carbsG }, f: state.facts.fatG.map { _ in state.fatG }, big: true)
            } else {
                PCSheetNote("Ehhez a termékhez nincs tápérték-adat, ezért a kalóriát nem tudom számolni — a vázlatban kézzel javíthatod.")
            }
        } foot: {
            PCSheetFoot("Hozzáadom", symbol: "plus", disabled: !state.canConfirm) { onConfirm(state.line()) }
        }
    }
}
