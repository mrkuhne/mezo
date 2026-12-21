import SwiftUI
import BoopCore
import BoopDesign

// The small shared parts of the Porcelán meal capture (Átépítés 13 · Étkezés rögzítése, `mezo-r36n9.421.41`): the
// page frame with a back step, the row of doors, the „Mikor" row, the line of four values. Every decision stays in
// `MealComposerModel`; these only draw.

/// **A step of the capture sheet**: the Porcelán sheet (`PCSheetPage`) with a round back on the left when the step has
/// one, the title, the step's one scene, the round close; the foot rides above the keyboard.
struct PMealPage<Content: View, Foot: View>: View {
    let title: String
    var scene: String?
    var back: (() -> Void)?
    var closable = true
    var figureShown = true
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
            VStack(alignment: .leading, spacing: 18) {
                if let back {
                    PCRoundButton("chevron.left", label: "Vissza", size: 40, action: back)
                        .padding(.bottom, -8)
                }
                head
                content
            }
            .padding(.horizontal, PC.margin).padding(.top, 22).padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { PCGround(lean: .pale) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if Foot.self != EmptyView.self {
                foot
                    .padding(.horizontal, PC.margin).padding(.top, 10).padding(.bottom, 12)
                    .background(skin.ground.opacity(0.92))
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

extension PMealPage where Foot == EmptyView {
    init(title: String, scene: String? = nil, back: (() -> Void)? = nil, closable: Bool = true, figureShown: Bool = true,
         @ViewBuilder content: () -> Content) {
        self.init(title: title, scene: scene, back: back, closable: closable, figureShown: figureShown,
                  content: content, foot: { EmptyView() })
    }
}

/// One door of a capture row: its clay icon on a raised disc and its name under it (the „+" panel's door, `PCapturePanel`).
struct PMealDoor: Identifiable {
    let symbol: String
    let title: String
    var label: String?
    let action: () -> Void
    var id: String { title }
}

/// **The ways in that need no describing** (a recipe, a shelf food, a barcode, a usual meal; on a draft also a photo):
/// one raised tray, the doors side by side; one a row at the accessibility sizes.
struct PMealDoorRow: View {
    let doors: [PMealDoor]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top),
                            count: typeSize.isAccessibilitySize ? 1 : doors.count)
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(doors) { door in
                Button(action: door.action) {
                    let icon = PCSymbol(door.symbol, size: 24).foregroundStyle(PC.ink2)
                        .frame(width: 50, height: 50)
                        .background { PCRaised(radius: 25) }
                    let name = Text(door.title).font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink2)
                    if typeSize.isAccessibilitySize {
                        // the largest sizes: one door a row, the name beside its icon, never broken mid-word
                        HStack(spacing: 14) { icon; name.frame(maxWidth: .infinity, alignment: .leading) }
                            .padding(.horizontal, 6).padding(.vertical, 4)
                            .contentShape(Rectangle())
                    } else {
                        VStack(spacing: 7) {
                            icon
                            name.lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                }
                .buttonStyle(PCPress())
                .accessibilityLabel(door.label ?? door.title)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 12)
        .background { PCRaised() }
    }

    /// The clay icons of the capture's doors (the „+" panel's choices, `PCapturePanel.symbol`).
    static let recipe = "text.book.closed.fill"
    static let pantry = "cabinet.fill"
    static let barcode = "barcode.viewfinder"
    static let usual = "clock.arrow.circlepath"
    static let photo = "camera.fill"
    static let gallery = "photo.on.rectangle"
}

/// **Energy and the three macros in one line, of equal weight** (owner, 2026-12-19: „a kcal ne subtitle legyen"):
/// protein, carbohydrate, fat, then the energy, each with its own clay icon (`PEtelMacroIcon`). `big` is the lead
/// card's total. A value the label does not give reads „–", never a made-up zero.
struct PMealMacroLine: View {
    let kcal: Double?
    let p: Double?
    let c: Double?
    let f: Double?
    var big = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                Text(Self.spoken(kcal: kcal, p: p, c: c, f: f))
                    .font(big ? PCFont.bodyStrong : PCFont.footnote).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: big ? 16 : 10) { values }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: big ? 16 : 10) { value(.protein, p); value(.carbs, c); value(.fat, f) }
                        value(.kcal, kcal)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(kcal: kcal, p: p, c: c, f: f))
    }

    @ViewBuilder private var values: some View {
        value(.protein, p); value(.carbs, c); value(.fat, f); value(.kcal, kcal)
    }

    private func value(_ macro: DayMacro, _ amount: Double?) -> some View {
        HStack(spacing: big ? 5 : 3) {
            PEtelMacroIcon(macro: macro, size: big ? 24 : 17)
            Text(Self.text(macro, amount)).monospacedDigit().foregroundStyle(PC.ink)
        }
        .font(big ? PCFont.number(20, .semibold, relativeTo: .title3) : .system(.footnote, design: .rounded).weight(.semibold))
        .lineLimit(1).fixedSize()
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    static func text(_ macro: DayMacro, _ amount: Double?) -> String {
        guard let amount else { return "–" }
        let n = huInt(Int(amount.rounded()))
        return macro == .kcal ? "\(n) kcal" : n
    }

    /// The four values in words, for VoiceOver and the largest text sizes.
    static func spoken(kcal: Double?, p: Double?, c: Double?, f: Double?) -> String {
        func g(_ name: String, _ v: Double?) -> String { v.map { "\(name) \(huInt(Int($0.rounded()))) gramm" } ?? "\(name) nincs adat" }
        let energy = kcal.map { "\(huInt(Int($0.rounded()))) kilokalória" } ?? "kalória nincs adat"
        return [g("fehérje", p), g("szénhidrát", c), g("zsír", f), energy].joined(separator: ", ")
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
        Self.label(slot: etelSlotLabel(model.slot(at: model.capturedAt)), at: model.capturedAt, now: model.chosenAt == nil)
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
            .buttonStyle(PCPress(tick: false))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(model.kind == .drink ? "Mikor ittad" : "Mikor etted"): \(label)")
            .accessibilityHint(open ? "Bezárja a választást" : "Megnyitja az időpont választását")
            .accessibilityAddTraits(.isButton)
            if open {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        PCChip("Most", selected: model.chosenAt == nil) { model.setTime(nil); picking = false }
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
                    DatePicker("Mikor etted", selection: Binding(get: { model.capturedAt }, set: { model.setTime($0) }),
                               in: model.earliestTime...BoopClock.now(), displayedComponents: [.date, .hourAndMinute])
                        .datePickerStyle(.compact).labelsHidden().tint(PC.action)
                        .environment(\.locale, Locale(identifier: "hu_HU"))
                        .padding(.horizontal, 14).frame(minHeight: 44)
                }
            }
        }
        .padding(.bottom, open ? 12 : 0)
        .background { PCRaised(radius: 24) }
        .onAppear {
            // a moment chosen before (a window's „+", a correction) shows its chips at once
            #if DEBUG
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
        .accessibilityElement(children: .combine)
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
        Text(text).font(PCFont.footnote).foregroundStyle(PC.worse)
            .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
            .accessibilityLabel("Gond: \(text)")
    }
}

/// A sensitivity or processing mark on a line or a product, in Porcelán: a stop is filled in the canon's red, a
/// warning sits in honey, a notice in a well, the processed mark has a rim.
struct PMealBadge: View {
    let badge: DraftBadge
    var body: some View {
        let stop = badge.tone == .stop
        Text(badge.text).font(.system(.caption, design: .rounded).weight(.semibold))
            .foregroundStyle(stop ? Color.white : (badge.tone == .warn ? PCHue.food.text : PC.ink2))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background {
                switch badge.tone {
                case .stop: Capsule().fill(PC.worse)
                case .warn: Capsule().fill(PCHue.food.soft)
                case .notice: Capsule().fill(PC.well)
                case .processed: Capsule().strokeBorder(PC.ink3.opacity(0.5), lineWidth: 1)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
    }
}
