import SwiftUI
import BoopCore
import BoopDesign

// The small shared parts of the Porcelán meal capture (Átépítés 13 · Étkezés rögzítése, `mezo-r36n9.421.41`): the
// page frame with a back step, the row of doors, the „Mikor" row, the line of four values. Every decision stays in
// `MealComposerModel`; these only draw.

/// **A step of the capture sheet**: the Porcelán sheet (`PCSheetPage`) with a round back on the left when the step has
/// one, the title, the step's one scene, the round close; the foot rides above the keyboard.
struct PMealStepPage<Content: View, Foot: View>: View {
    let title: String
    var scene: String?
    var back: (() -> Void)?
    var closable = true
    var figureShown = true
    /// The step's own full-width head in place of the title (the confirmation card's plate); it carries the heading.
    var hero: AnyView?
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    @Environment(\.pcSkin) private var skin
    @Environment(\.dismiss) private var dismiss
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize

    private var figure: Bool {
        guard figureShown, let scene else { return false }
        return PCFigure.shows(scene, sex: sex, typeSize: typeSize)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if let hero {
                    hero.overlay(alignment: .topTrailing) {
                        if closable {
                            PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }
                                .padding(.top, 22).padding(.trailing, PC.margin)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 18) {
                    if hero == nil {
                        if let back {
                            PCRoundButton("chevron.left", label: "Vissza", size: 40, action: back)
                                .padding(.bottom, -8)
                        }
                        head
                    }
                    content
                }
                .padding(.horizontal, PC.margin).padding(.top, hero == nil ? 22 : 18).padding(.bottom, 28)
            }
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .pcNarrow()   // a step of a flow, on a sheet: its cards keep the margin, whoever presents it (`PCWide`)
        .background { PCGround(lean: .pale) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if Foot.self != EmptyView.self {
                foot
                    .padding(.horizontal, PC.margin).padding(.top, 10).padding(.bottom, 12)
                    .background { PCFootFloor() }
            }
        }
    }

    private var head: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Text(title).font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, figure ? 8 : 0)
                .padding(.trailing, figure || back != nil ? 0 : 52)
            if let scene, figure { PCHeadFigure(scene, height: 120, maxWidth: 140, melts: true).padding(.trailing, back == nil ? 30 : 0) }
        }
        .frame(minHeight: 44)
        .overlay(alignment: .topTrailing) {
            if closable, back == nil { PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() } }
        }
        .overlay(alignment: .topTrailing) {
            // with a back step the close sits on the back's row, so the title keeps its width
            if closable, back != nil { PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }.offset(y: -58) }
        }
        .padding(.bottom, figure ? -6 : 0)
    }
}

extension PMealStepPage where Foot == EmptyView {
    init(title: String, scene: String? = nil, back: (() -> Void)? = nil, closable: Bool = true, figureShown: Bool = true,
         @ViewBuilder content: () -> Content) {
        self.init(title: title, scene: scene, back: back, closable: closable, figureShown: figureShown,
                  content: content, foot: { EmptyView() })
    }
}

/// One door of a capture row: its bare clay icon and its name on one line, what is behind it under them (the „+" panel's door, `PCapturePanel`).
struct PMealDoor: Identifiable {
    let symbol: String
    let title: String
    var label: String?
    /// What is behind it, in a few words (the Étel page's doors); the capture's own ways in need none.
    var line: String?
    /// A picture of the catalog in place of the symbol's clay one (the Edzés page's doors).
    var icon: String?
    var hue = PCHue.food
    let action: () -> Void
    var id: String { title }
}

/// **The ways in that need no describing** (a recipe, a shelf food, a barcode, a usual meal; on a draft also a photo):
/// each its own raised card, two a row (one a row from xxLarge, where a name no longer fits beside its icon on the smallest phone): the clay icon and the name on one line,
/// what is behind it under them on the same left edge, as in `PCCardHead`.
struct PMealDoorRow: View {
    let doors: [PMealDoor]
    @Environment(\.dynamicTypeSize) private var typeSize

    private var oneColumn: Bool { typeSize >= .xxLarge }

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: PC.gap), count: oneColumn ? 1 : 2)
        LazyVGrid(columns: columns, spacing: PC.gap) {
            ForEach(doors) { door in
                Button(action: door.action) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            PCLeadIcon(door.icon, fallback: door.symbol, hue: door.hue)
                            Text(door.title).font(PCCalm.says).foregroundStyle(PC.ink)
                                .lineLimit(1).minimumScaleFactor(0.75)
                        }
                        .frame(minHeight: 28)
                        // side by side both keep room for two lines: the pair stays one height
                        if let line = door.line {
                            Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                                .lineLimit(2, reservesSpace: !oneColumn).minimumScaleFactor(0.75)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background { PCRaised(radius: PC.tileRadius) }
                    .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
                }
                .buttonStyle(PCPress())
                .accessibilityLabel(door.label ?? door.title)
                .accessibilityHint(door.line ?? "")
            }
        }
    }

    /// The clay icons of the capture's doors (the „+" panel's choices, `PCapturePanel.symbol`).
    static let recipe = "text.book.closed.fill"
    static let pantry = "cabinet.fill"
    static let barcode = "barcode.viewfinder"
    static let usual = "clock.arrow.circlepath"
    static let photo = "camera.fill"
    static let gallery = "photo.on.rectangle"
}

/// **Energy and the three macros as four small tiles** (owner, 2026-12-22: „hiányzik hogy lássam kártyákon a logolt étel
/// makrót és kcalt szépen"; the order is his too: „mindenhol a kcal legyen elől és utána ch protein és fat"): the energy,
/// carbohydrate, protein, fat, each on a soft tile of its own hue with its
/// clay icon (`PEtelMacroIcon`), all of equal weight. `big` is a card's total: the icon above the number. A value the
/// label does not give reads „–", never a made-up zero.
struct PMealMacroTiles: View {
    let kcal: Double?
    let p: Double?
    let c: Double?
    let f: Double?
    var big = false
    /// On the honey lead card: an opaque ground under the tints keeps the hues clean (a `big` total always has it).
    var onLead = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                Text(Self.spoken(kcal: kcal, p: p, c: c, f: f))
                    .font(big ? PCFont.bodyStrong : PCFont.footnote).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: 6) {
                    tile(.kcal, kcal, .neutral)
                    tile(.carbs, c, .carbs); tile(.protein, p, .protein); tile(.fat, f, .fat)
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(kcal: kcal, p: p, c: c, f: f))
    }

    private func tile(_ macro: DayMacro, _ amount: Double?, _ hue: PCHue) -> some View {
        let layout = big ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            PEtelMacroIcon(macro: macro, size: big ? 30 : 20)
            Text(Self.text(macro, amount)).monospacedDigit().foregroundStyle(PC.ink)
                .font(big ? PCFont.number(17, .semibold, relativeTo: .body) : .system(.footnote, design: .rounded).weight(.semibold))
                .lineLimit(1).minimumScaleFactor(0.75)
        }
        // In a card's row the energy keeps the width its words need and the macros share the rest; a total's four are equal.
        .padding(.horizontal, !big && macro == .kcal ? 9 : 4).padding(.vertical, big ? 10 : 0)
        .frame(minWidth: !big && macro == .kcal ? 80 : nil, maxWidth: !big && macro == .kcal ? nil : .infinity, minHeight: big ? 72 : 36)
        .fixedSize(horizontal: !big && macro == .kcal, vertical: false)
        .background {
            let shape = RoundedRectangle(cornerRadius: big ? 18 : 12, style: .continuous)
            if big || onLead { shape.fill(PCGlass.chip) }
            shape.fill(hue.soft)
        }
    }

    static func text(_ macro: DayMacro, _ amount: Double?) -> String {
        guard let amount else { return "–" }
        let n = huInt(Int(amount.rounded()))
        return macro == .kcal ? "\(n) kcal" : "\(n) g"
    }

    /// The four values in words, for VoiceOver and the largest text sizes.
    static func spoken(kcal: Double?, p: Double?, c: Double?, f: Double?) -> String {
        func g(_ name: String, _ v: Double?) -> String { v.map { "\(name) \(huInt(Int($0.rounded()))) gramm" } ?? "\(name) nincs adat" }
        let energy = kcal.map { "\(huInt(Int($0.rounded()))) kilokalória" } ?? "kalória nincs adat"
        return [energy, g("szénhidrát", c), g("fehérje", p), g("zsír", f)].joined(separator: ", ")
    }
}

/// **One food as its own card** (owner, 2026-12-22: the lists „nagyon egybefolynak"): what it is in front (Atlas's score
/// or its picture), the name with one word that places it, the round „+", and under them the four values. The recipe,
/// pantry and usual lists all wear it.
struct PMealFoodCard<Lead: View>: View {
    let name: String
    /// What the values belong to, or when he eats it: „100 g", „1 adag", „Reggeli".
    let tag: String
    let kcal: Double?
    let p: Double?
    let c: Double?
    let f: Double?
    let action: () -> Void
    @ViewBuilder var lead: Lead
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                if typeSize.isAccessibilitySize {
                    HStack { lead; Spacer(minLength: 8); plus }
                    title
                } else {
                    HStack(spacing: 12) {
                        lead
                        title.frame(maxWidth: .infinity, alignment: .leading)
                        plus
                    }
                }
                // Nothing known (a usual meal without lines): no row of four dashes.
                if kcal != nil || p != nil || c != nil || f != nil { PMealMacroTiles(kcal: kcal, p: p, c: c, f: f) }
            }
            .padding(14)
            .background { PCRaised(radius: PC.tileRadius) }
            .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        .buttonStyle(PCPress())
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(name).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2).fixedSize(horizontal: false, vertical: true)
            PCStatusPill(tag, hue: .neutral)
        }
    }

    private var plus: some View {
        Image(systemName: "plus").font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(PC.actionText)
            .frame(width: 40, height: 40)
            .accessibilityHidden(true)
    }
}

/// A shelf food's picture: the pantry's own drawing of its food group (`EtelGroup`), so a jar of turmeric and a salmon
/// never look the same.
struct PMealGroupArt: View {
    let category: String?
    var size: CGFloat = 48
    static func picture(_ category: String?) -> String { "food-\(EtelGroup.of(category).art)" }

    var body: some View {
        Image(Self.picture(category)).resizable().scaledToFit().padding(size * 0.14)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// **When he ate**, folded to one raised row (the window and, when it is not now, the moment); a tap opens the quick
/// chips of today's row (Most · fél órája · 1 órája · 2 órája · Tegnap · Más időpont) and, for another moment, the
/// date and time. Every choice goes through `MealComposerModel.setTime`, as today.
struct PMealWhenRow: View {
    @Bindable var model: MealComposerModel
    @State private var open = false
    @State private var picking = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    /// „Most · Ebéd" for now; „Ebéd · tegnap 19:30" for another moment.
    static func label(slot: String, at: Date, now: Bool, calendar: Calendar = .current) -> String {
        if now { return "Most · \(slot)" }
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU")
        f.dateFormat = calendar.isDateInToday(at) ? "'ma' HH:mm" : calendar.isDateInYesterday(at) ? "'tegnap' HH:mm" : "MMM d. HH:mm"
        return "\(slot) · \(f.string(from: at))"
    }

    private var label: String {
        Self.label(slot: etelSlotLabel(model.slot(at: model.capturedAt)), at: model.capturedAt, now: model.isNow)
    }

    private var chevron: some View {
        Image(systemName: "chevron.down").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
            .rotationEffect(.degrees(open ? 180 : 0)).accessibilityHidden(true)
    }

    private var title: some View {
        Text(model.kind == .drink ? "Mikor ittad" : "Mikor etted").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { toggle() } label: {
                Group {
                if typeSize.isAccessibilitySize {
                    // the largest sizes: the question above, the moment under it, never broken mid-word
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            title
                            Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        chevron.padding(.top, 6)
                    }
                } else {
                    HStack(spacing: 12) {
                        PCGlyphSeat("clock", hue: .food, size: 38)
                        title
                        Spacer(minLength: 8)
                        Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.ink).multilineTextAlignment(.trailing)
                        chevron
                    }
                }
                }
                .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 58)
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(model.kind == .drink ? "Mikor ittad" : "Mikor etted"): \(label)")
            .accessibilityHint(open ? "Bezárja a választást" : "Megnyitja az időpont választását")
            .accessibilityAddTraits(.isButton)
            if open {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        PCChip("Most", selected: model.isNow) {
                            // a redone old capture falls back to its own old moment without a pick, so now is picked
                            model.setTime(model.redoesOldCapture ? BoopClock.now() : nil); picking = false
                        }
                        ForEach([(30, "fél órája"), (60, "1 órája"), (120, "2 órája")], id: \.0) { minutes, text in
                            PCChip(text, selected: model.chosenAt != nil && abs(model.minutesAgo - minutes) <= 1 && !picking) {
                                model.setTime(BoopClock.now().addingTimeInterval(-Double(minutes) * 60)); picking = false
                            }
                        }
                        PCChip("Tegnap", selected: model.chosenAt != nil && Calendar.current.isDateInYesterday(model.capturedAt) && !picking) {
                            model.setYesterday(); picking = true
                        }
                        PCChip("Más időpont", selected: picking) {
                            picking.toggle(); if picking, model.chosenAt == nil { model.setTime(model.capturedAt) }
                        }
                    }
                    .padding(.horizontal, 14)
                }
                if picking {
                    DatePicker("Mikor etted", selection: Binding(get: { model.capturedAt }, set: { model.setTime($0) }).haptic(),
                               in: model.earliestTime...BoopClock.now(), displayedComponents: [.date, .hourAndMinute])
                        .datePickerStyle(.compact).labelsHidden().pcOpenTap().tint(PC.action)
                        .environment(\.locale, Locale(identifier: "hu_HU"))
                        .padding(.horizontal, 14).frame(minHeight: 44)
                }
            }
        }
        .padding(.bottom, open ? 12 : 0)
        .background { PCRaised(radius: PC.tileRadius) }
        .onAppear {
            #if DEBUG
            // stills: `-pMealWhen YES` opens the chips
            if UserDefaults.standard.bool(forKey: "pMealWhen") { open = true }
            #endif
        }
    }

    private func toggle() {
        if reduceMotion { open.toggle() } else { withAnimation(PCMotion.component) { open.toggle() } }
        if !open { picking = false }
    }
}

/// A quiet line in a well with its own icon: the offline state, the code that rides along, a capture kept on the phone.
struct PMealWellLine<Trailing: View>: View {
    let symbol: String
    let text: String
    var mono = false
    @ViewBuilder var trailing: Trailing

    var body: some View {
        PCWell(padding: 12) {
            HStack(spacing: 10) {
                PCSymbol(symbol, size: 18).foregroundStyle(PC.ink2).accessibilityHidden(true)
                Text(text).font(mono ? .system(.footnote, design: .monospaced) : PCFont.footnote).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                trailing
            }
        }
        // a line with its own button keeps the two apart, so activating the line never presses the button
        .accessibilityElement(children: Trailing.self == EmptyView.self ? .combine : .contain)
    }
}

extension PMealWellLine where Trailing == EmptyView {
    init(symbol: String, text: String, mono: Bool = false) {
        self.init(symbol: symbol, text: text, mono: mono) { EmptyView() }
    }
}

/// A problem line, in the canon's red; VoiceOver hears „Gond:" first, as today.
struct PMealProblem: View {
    let text: String
    var body: some View {
        Text(text).font(PCFont.footnote).foregroundStyle(PC.worseText)
            .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
            .accessibilityLabel("Gond: \(text)")
    }
}

/// A sensitivity or processing mark on a line or a product, in Porcelán: a stop is filled in the canon's red, a
/// warning sits in honey, a notice in a well, the processed mark has a rim.
struct PMealBadge: View {
    let badge: DraftBadge
    /// The canon's deep red: white on it stays readable at caption size.
    private static let stopRed = Color(.sRGB, red: 0xB3 / 255, green: 0x36 / 255, blue: 0x2E / 255)
    var body: some View {
        let stop = badge.tone == .stop
        Text(badge.text).font(.system(.caption, design: .rounded).weight(.semibold))
            .foregroundStyle(stop ? Color.white : (badge.tone == .warn ? PCHue.food.text : PC.ink2))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background {
                switch badge.tone {
                case .stop: Capsule().fill(Self.stopRed)
                case .warn: Capsule().fill(PCHue.food.soft)
                case .notice: Capsule().fill(PC.well)
                case .processed: Capsule().strokeBorder(PC.ink3.opacity(0.5), lineWidth: 1)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
    }
}
