import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 3 · the proposal cards under an answer (`mezo-r36n9.421.19`)
//
// What Atlas prepared for him, in Porcelán: one white tray per card, the thing's clay icon on a seat in **its own
// area's hue** (the chat itself stays neutral, #274), the title, a round close; then the card's picture; at the foot
// the problem line, a round pencil for „Módosítom" and the one filled action. A written card sinks into a well (read
// only) with „Visszavonom" raised beside it. Same router, stores and payload logic as `ChatActionCards`.

/// The cards of one answer. Mirrors `ChatActionCards` one to one (the same filtering, sharing and expiry).
struct PChatActionCards: View {
    let actions: [ChatAction]
    let busy: Set<String>
    let problems: [String: ChatActionProblem]
    let online: Bool
    let onConfirm: ([ChatAction], [String: ChatActionPayload]) -> Void
    let onUndo: (ChatAction) -> Void
    let onDismiss: ([ChatAction]) -> Void
    let onReopen: (ChatAction) -> Void
    let onOpen: (String) -> Void
    var onSay: (String) -> Void = { _ in }
    var onEdit: (ChatAction) -> Void = { _ in }
    @State private var edited: [String: ChatActionPayload] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The same cards and actions `BoopTabView` builds for the old look: one builder, two drawings.
    init(_ c: ChatActionCards) {
        actions = c.actions; busy = c.busy; problems = c.problems; online = c.online
        onConfirm = c.onConfirm; onUndo = c.onUndo; onDismiss = c.onDismiss; onReopen = c.onReopen; onOpen = c.onOpen
        onSay = c.onSay; onEdit = c.onEdit
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = max(context.date, Date())
            let open = actions.filter { $0.kind != .openScreen && $0.status(at: now) == .pending }
            VStack(alignment: .leading, spacing: 12) {
                let quick = open.filter { !$0.isPlan && !$0.standsAlone }
                if quick.count > 1 {
                    PChatMultiCard(actions: quick, now: now, busy: quick.contains { busy.contains($0.id) },
                                   problem: quick.lazy.compactMap { problems[$0.id] }.first, online: online,
                                   edited: $edited, onConfirm: onConfirm, onDismiss: onDismiss)
                }
                ForEach(actions) { a in
                    if a.kind == .openScreen {
                        if a.status(at: now) == .pending || a.status(at: now) == .expired { PChatOpenCard(action: a, onOpen: onOpen) }
                    } else if a.status(at: now) == .pending {
                        if a.isPlan {
                            PChatPlanCard(action: a, now: now, busy: busy.contains(a.id), problem: problems[a.id], online: online,
                                          edited: $edited[a.id], onConfirm: onConfirm, onDismiss: onDismiss, onSay: onSay,
                                          onEdit: onEdit)
                        } else if a.standsAlone {
                            PChatDailyCard(action: a, now: now, busy: busy.contains(a.id), problem: problems[a.id], online: online,
                                           edited: $edited[a.id], onConfirm: onConfirm, onDismiss: onDismiss)
                        } else if quick.count == 1 {
                            PChatSingleCard(action: a, now: now, busy: busy.contains(a.id), problem: problems[a.id],
                                            online: online, edited: $edited[a.id], onConfirm: onConfirm, onDismiss: onDismiss)
                        }
                    } else {
                        PChatClosedCard(action: a, now: now, busy: busy.contains(a.id), problem: problems[a.id],
                                        onUndo: onUndo, onReopen: onReopen, onOpen: onOpen)
                    }
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.86), value: actions)
        }
        .sensoryFeedback(.success, trigger: actions.filter { $0.rawStatus == "done" }.count) { old, new in new > old }
    }
}

/// A card's clay icon (a system symbol `PCSymbol` knows) and the hue of the area it writes into.
enum PChatLook {
    static func symbol(_ t: ChatActionText) -> String {
        switch t.kind {
        case .water: "drop.fill"
        case .weight: "scalemass.fill"
        case .journal: "book.fill"
        case .checkin: "heart.text.square"
        case .dayClose: "moon.fill"
        case .meal, .skipMeal: t.text("slot") == "breakfast" ? "cup.and.saucer.fill" : "fork.knife"
        case .moveWorkout, .workoutTime, .customWorkout: "dumbbell.fill"
        case .questions: "sparkles"
        case .skipWorkout: t.text("kind") == "sport" ? "sportscourt.fill" : "dumbbell.fill"
        case .recovery: "bed.double.fill"
        case .openScreen: screenSymbol(t.text("screen"))
        case .habit, .tick: "checklist"
        case .experiment: "flag.fill"
        case .recipe: "fork.knife"
        case .menu: "calendar"
        case .rutin: "target"
        case .sport, .sportEvent: sportSymbol(t.text("sport"))
        case .pantry: "cabinet.fill"
        case .supplement: "pills.fill"
        case .foodSettings: t.payload["weakens"] == .bool(true) ? "allergens" : "gearshape.fill"
        case .fix, .remove: targetSymbol(t.text("target"))
        }
    }

    static func hue(_ kind: ChatAction.Kind) -> PCHue {
        switch kind {
        case .water, .journal, .dayClose: .sky
        case .weight, .experiment: .lavender
        case .checkin, .recovery, .habit, .rutin: .recovery
        case .meal, .skipMeal, .recipe, .menu, .pantry, .supplement, .foodSettings: .food
        case .moveWorkout, .workoutTime, .skipWorkout, .customWorkout, .questions, .sport, .sportEvent: .load
        case .openScreen, .tick, .fix, .remove: .neutral
        }
    }

    static func sportSymbol(_ wire: String?) -> String {
        switch SportKind(wire: wire) {
        case .running: "figure.run"; case .hike: "figure.walk"; case .cross, .trx: "figure.strengthtraining.functional"
        case .volleyball: "volleyball.fill"; default: "sportscourt.fill"
        }
    }

    static func targetSymbol(_ target: String?) -> String {
        switch target {
        case "meal": "fork.knife"; case "water": "drop.fill"; case "weight": "scalemass.fill"; case "journal": "book.fill"
        case "sport": "sportscourt.fill"; case "supplement": "pills.fill"; default: "checklist"
        }
    }

    static func screenSymbol(_ screen: String?) -> String {
        switch screen {
        case "edzes": "calendar"; case "sajat_edzes": "dumbbell.fill"; case "etel": "fork.knife"; case "alvas": "bed.double.fill"
        case "suly": "scalemass.fill"; case "naplo": "book.fill"; case "testadatok", "test": "figure.stand"
        case "a_heted": "chart.line.uptrend.xyaxis"; default: "sun.max.fill"
        }
    }

    static func screenHue(_ screen: String?) -> PCHue {
        switch screen {
        case "edzes", "sajat_edzes": .load; case "etel": .food; case "alvas", "suly", "testadatok", "test": .lavender
        case "naplo", "a_heted": .sky; default: .recovery
        }
    }
}

// MARK: - The frame every open card shares

/// One proposal: the mark, the title and a round close on top; the card's own picture; the problem line, the round
/// pencil (or a second word) and the one filled action at the foot. Mirrors `ChatCardFrame`.
struct PChatCardFrame<Content: View>: View {
    let symbol: String
    let title: String
    let hue: PCHue
    let confirm: String
    let busy: Bool
    let problem: ChatActionProblem?
    let online: Bool
    var editing: Binding<Bool>?
    var writable = true
    var second: (title: String, action: () -> Void)?
    var wide = false
    var destructive = false
    let onConfirm: () -> Void
    let onDismiss: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                PCGlyphSeat(symbol, hue: hue, size: 44)
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                PCRoundButton("xmark", label: "Mégse", size: 36, action: onDismiss).disabled(busy)
            }
            content().disabled(busy)
            foot
        }
        .padding(18)
        .background { PCRaised() }
        .accessibilityElement(children: .contain)
    }

    private var problemLine: (String, Color)? {
        if !online { return ("Nincs net. Amint visszajön, itt folytathatod.", PC.ink2) }
        guard let problem, !busy else { return nil }
        switch problem {
        case .offline, .failed: return ("Nem sikerült beírni. Próbáld újra.", PC.worseText)
        case .refused(let why): return (why, PC.worseText)
        }
    }

    @ViewBuilder private var foot: some View {
        let label = busy ? "Írom…" : problem != nil && online ? "Újra" : confirm
        let stacked = typeSize.isAccessibilitySize || wide
        VStack(alignment: .leading, spacing: 10) {
            if let (words, color) = problemLine {
                Text(words).font(PCFont.footnote.weight(.medium)).foregroundStyle(color).fixedSize(horizontal: false, vertical: true)
            }
            if stacked {
                VStack(spacing: 10) { main(label); secondWide }
            } else {
                HStack(spacing: 10) { secondRound; main(label) }
            }
        }
    }

    private func main(_ label: String) -> some View {
        Group {
            if destructive {
                PCSecondaryButton(label, destructive: true, action: onConfirm).frame(maxWidth: .infinity)
            } else {
                PCPrimaryButton(label, action: onConfirm)
            }
        }
        .disabled(busy || !online || !writable)
        .opacity(busy || !online || !writable ? 0.55 : 1)
    }

    /// „Módosítom" as the round pencil beside the main action (kanon §5.3), „Bezárom" as the round tick.
    @ViewBuilder private var secondRound: some View {
        if let editing {
            PCRoundButton(editing.wrappedValue ? "checkmark" : "pencil", label: editing.wrappedValue ? "Bezárom" : "Módosítom",
                          size: 52) { toggle(editing) }
                .disabled(busy)
        } else if let second {
            PCSecondaryButton(second.title, action: second.action).disabled(busy)
        }
    }

    @ViewBuilder private var secondWide: some View {
        if let editing {
            PCSecondaryButton(editing.wrappedValue ? "Bezárom" : "Módosítom", symbol: editing.wrappedValue ? "checkmark" : "pencil") {
                toggle(editing)
            }
            .disabled(busy)
        } else if let second {
            PCSecondaryButton(second.title, action: second.action).disabled(busy)
        }
    }

    private func toggle(_ editing: Binding<Bool>) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.86)) { editing.wrappedValue.toggle() }
    }
}

// MARK: - Shared pieces of a card's picture

/// The big value of a card, in Porcelán's numbers face.
struct PChatBig: View {
    let value: String
    var size: CGFloat = 30
    var body: some View {
        Text(value).font(PCFont.display(size, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
            .contentTransition(.numericText()).fixedSize(horizontal: false, vertical: true)
    }
}

struct PChatQuiet: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
    }
}

/// The energy split as one drawn bar (protein rose, carbs honey, fat blue) and its three numbers.
struct PChatMacros: View {
    let protein, carbs, fat: Double
    var body: some View {
        let total = max(1, protein * 4 + carbs * 4 + fat * 9)
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { g in
                HStack(spacing: 3) {
                    Capsule().fill(PC.protein).frame(width: max(6, (g.size.width - 6) * protein * 4 / total))
                    Capsule().fill(PC.carbs).frame(width: max(6, (g.size.width - 6) * carbs * 4 / total))
                    Capsule().fill(PC.fat)
                }
            }
            .frame(height: 8).accessibilityHidden(true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { parts }
                VStack(alignment: .leading, spacing: 4) { parts }
            }
        }
        .accessibilityElement(children: .combine)
    }
    @ViewBuilder private var parts: some View {
        part("fehérje", protein, PC.protein); part("szénhidrát", carbs, PC.carbs); part("zsír", fat, PC.fat)
    }
    private func part(_ n: String, _ v: Double, _ c: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 7, height: 7)
            Text("\(Int(v.rounded())) g \(n)").font(PCFont.label).foregroundStyle(PC.ink2).fixedSize()
        }
    }
}

/// A text he writes on the card, in a well.
struct PChatField: View {
    let label: String
    let key: String
    @Binding var payload: ChatActionPayload
    var lines: ClosedRange<Int> = 1...4
    var titled = true
    /// One line, no line breaks (a dose); `voice` is the VoiceOver label when it differs from the placeholder.
    var single = false
    var voice: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if titled { Text(label).font(PCFont.label).foregroundStyle(PC.ink3) }
            Group {
                if single {
                    TextField(label, text: text)
                } else {
                    TextField(label, text: text, axis: .vertical).lineLimit(lines)
                }
            }
            .font(.body).foregroundStyle(PC.ink)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background { PCPressed(radius: 16) }
            .accessibilityLabel(voice ?? label)
        }
    }
    private var text: Binding<String> { Binding { payload[key]?.text ?? "" } set: { payload[key] = .string($0) } }
}

/// Chips that wrap; the chosen one filled in the action colour.
struct PChatChips: View {
    let options: [(String, String)]
    let selected: String?
    let onPick: (String) -> Void
    var body: some View {
        RTWrap(spacing: 8) {
            ForEach(options, id: \.0) { wire, name in
                PChatChip(name, selected: selected == wire) { onPick(wire) }
            }
        }
    }
}

// MARK: - One card

private struct PChatSingleCard: View {
    let action: ChatAction
    let now: Date
    let busy: Bool
    let problem: ChatActionProblem?
    let online: Bool
    @Binding var edited: ChatActionPayload?
    let onConfirm: ([ChatAction], [String: ChatActionPayload]) -> Void
    let onDismiss: ([ChatAction]) -> Void
    @State private var editing = false

    private var payload: Binding<ChatActionPayload> {
        Binding { edited ?? action.payload } set: { edited = $0 }
    }

    var body: some View {
        if let t = ChatActionText(action, payload: payload.wrappedValue, now: now) {
            PChatCardFrame(symbol: PChatLook.symbol(t), title: t.title, hue: PChatLook.hue(t.kind), confirm: t.confirm,
                           busy: busy, problem: problem, online: online, editing: $editing, writable: t.writable,
                           onConfirm: { editing = false; onConfirm([action], edited.map { [action.id: $0] } ?? [:]) },
                           onDismiss: { onDismiss([action]) }) {
                VStack(alignment: .leading, spacing: 14) {
                    PChatActionHero(text: t, editing: editing, payload: payload)
                    if editing { PChatActionEditor(text: t, payload: payload).transition(.opacity) }
                }
            }
            #if DEBUG
            .onAppear { if UserDefaults.standard.bool(forKey: "chatCardEdit") { editing = true } }
            #endif
        }
    }
}

/// The card's picture: the week for a move, the level for water, the energy and the macros for a meal, else the value.
/// Mirrors `ChatActionHero`.
struct PChatActionHero: View {
    let text: ChatActionText
    let editing: Bool
    @Binding var payload: ChatActionPayload

    var body: some View {
        switch text.kind {
        case .water: water
        case .meal: meal
        case .moveWorkout: move
        case .journal:
            if !editing { Text(text.value).font(.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true) }
        case .checkin: checkin
        case .workoutTime: changed(from: text.time("fromTime"), to: text.value)
        case .dayClose: plain(text.value, eyebrow: "A nap mérlege")
        case .sport, .sportEvent: plain(text.value, eyebrow: text.sportName)
        case .pantry: pantry
        default: plain(text.value)
        }
    }

    private func plain(_ value: String, eyebrow: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let eyebrow { Text(eyebrow).font(PCFont.label).foregroundStyle(PC.ink3) }
            PChatBig(value: value)
            if let note = text.note, !editing { PChatQuiet(note) }
        }
        .accessibilityElement(children: .combine)
    }

    private var pantry: some View {
        VStack(alignment: .leading, spacing: 14) {
            PChatBig(value: text.value)
            if !editing {
                if let note = text.note { PChatQuiet((text.text("source") == "estimate" ? "Becslés: kb. " : "") + note) }
                PChatMacros(protein: text.number("proteinG") ?? 0, carbs: text.number("carbsG") ?? 0, fat: text.number("fatG") ?? 0)
            }
        }
    }

    private var water: some View {
        let before = text.number("dayTotalMl") ?? 0, now = text.number("amountMl") ?? 0
        let full = max(2500, before + now)
        return VStack(alignment: .leading, spacing: 10) {
            PChatBig(value: text.value)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(PC.well)
                    Capsule().fill(PC.fat).frame(width: g.size.width * (before + now) / full)
                    Capsule().fill(PCHue.sky.soft).frame(width: g.size.width * before / full)
                }
            }
            .frame(height: 10).accessibilityHidden(true)
            if let note = text.note { PChatQuiet(note) }
        }
        .accessibilityElement(children: .combine)
    }

    private var checkin: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !editing {
                ForEach(text.answers) { a in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(a.label).font(PCFont.body).foregroundStyle(PC.ink)
                            Spacer(minLength: 8)
                            Text("\(a.value)").font(PCFont.number(19, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)
                        }
                        PCBar(fraction: Double(a.value) / 10, hue: .recovery, height: 6)
                    }
                    .accessibilityElement(children: .ignore).accessibilityLabel("\(a.label): \(a.value) a 10-ből")
                }
                if let note = text.note { PChatQuiet(note) }
            }
        }
    }

    private var meal: some View {
        VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 6) { kcal }
                VStack(alignment: .leading, spacing: 0) { kcal }
            }
            .accessibilityElement(children: .combine)
            PChatMacros(protein: text.protein, carbs: text.carbs, fat: text.fat)
            if !editing {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(text.foods.enumerated()), id: \.element.id) { i, f in
                        if i > 0 { PCRule(inset: 0) }
                        HStack(alignment: .firstTextBaseline) {
                            Text(f.name).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            Text((f.guess ? "kb. " : "") + f.amountText).font(PCFont.bodyStrong)
                                .foregroundStyle(f.guess ? PCHue.load.text : PC.ink2)
                        }
                        .padding(.vertical, 8)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    @ViewBuilder private var kcal: some View {
        Text("kb.").font(.title3.weight(.medium)).foregroundStyle(PC.ink2)
        Text(text.value).font(PCFont.number(40, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
            .contentTransition(.numericText())
        Text("kcal").font(.title3.weight(.medium)).foregroundStyle(PC.ink2)
    }

    /// Workout from → to: the old one struck through, a small drawn arrow, the new one big.
    private func changed(from: String?, to: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .lastTextBaseline, spacing: 10) {
                old(from)
                if from != nil { Image(systemName: "arrow.right").font(.headline).foregroundStyle(PC.ink3) }
                PChatBig(value: to)
            }
            VStack(alignment: .leading, spacing: 4) { old(from); PChatBig(value: to) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(from.map { "\($0) helyett " } ?? "")\(to)")
    }
    @ViewBuilder private func old(_ v: String?) -> some View {
        if let v { Text(v).font(.title3.weight(.semibold)).foregroundStyle(PC.ink3).strikethrough() }
    }

    /// The week: the day it leaves dashed, the day it moves to raised in the workout's hue, the free days open while
    /// he changes it.
    private var move: some View {
        VStack(alignment: .leading, spacing: 14) {
            changed(from: text.dayName(text.text("fromDate")).capitalizedFirst, to: text.value)
            HStack(spacing: 6) {
                ForEach(text.week) { d in
                    let open = editing && d.free
                    Button { if open { payload["toDate"] = .string(d.id) } } label: {
                        VStack(spacing: 6) {
                            Text(d.short).font(.caption2.weight(.semibold)).foregroundStyle(d.to ? PC.ink : PC.ink3)
                            cell(d, open: open).frame(height: 44)
                        }
                        .frame(maxWidth: .infinity).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).allowsHitTesting(open)
                    .accessibilityLabel(d.name + (d.to ? ", ide kerül" : d.from ? ", innen kerül el" : d.gym || d.other ? ", van edzés" : ", szabad"))
                    .accessibilityRemoveTraits(open ? [] : .isButton)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
    }

    @ViewBuilder private func cell(_ d: ChatActionText.WeekDay, open: Bool) -> some View {
        ZStack {
            if d.to {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PCHue.load.soft)
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(PC.load, lineWidth: 1.5))
            } else if open {
                PCRaised(radius: 12)
            } else {
                PCPressed(radius: 12)
            }
            if d.from {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(PC.ink3.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            }
            if d.to { PCSymbol("dumbbell.fill").font(.subheadline) }
            else if d.gym && !d.from { PCSymbol("dumbbell.fill", quiet: true).font(.caption).opacity(0.75) }
            else if d.other { PCSymbol("sportscourt.fill", quiet: true).font(.caption).opacity(0.75) }
            else if open { Image(systemName: "plus").font(.footnote.weight(.bold)).foregroundStyle(PC.actionText) }
        }
    }
}

// MARK: - Changing a card

/// The card's own editors: drawn steppers, chips, a field in a well. Mirrors `ChatActionEditor`.
struct PChatActionEditor: View {
    let text: ChatActionText
    @Binding var payload: ChatActionPayload

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch text.kind {
            case .water:
                number("Mennyiség", "amountMl", step: 50, 50...3000) { ChatActionText.decimal($0 / 1000) + " l" }
            case .weight:
                number("Súly", "weightKg", step: 0.1, 30...300) { ChatActionText.decimal($0) }
            case .journal:
                PChatField(label: "Amit a naplóba írsz", key: "text", payload: $payload, lines: 2...10, titled: false)
            case .checkin:
                ForEach(text.answers) { a in
                    PCStepper(label: a.label, value: "\(a.value)", onDown: { answer(a, -1) }, onUp: { answer(a, 1) })
                }
            case .dayClose:
                number("A nap mérlege", "dayBalance", step: 1, 1...10) { "\(Int($0))" }
                if text.number("eveningEnergy") != nil {
                    number("Esti energia", "eveningEnergy", step: 1, 1...10) { "\(Int($0))" }
                }
                if payload["journalText"] != nil {
                    PChatField(label: "Amit a napról írsz", key: "journalText", payload: $payload, lines: 2...10, titled: false)
                }
            case .meal: foods
            case .moveWorkout, .workoutTime:
                PCStepper(label: "Kezdés", value: text.time("time") ?? text.time("fromTime") ?? "17:30",
                          onDown: { shift(-15) }, onUp: { shift(15) })
                if text.kind == .moveWorkout {
                    PChatQuiet("A napot a heti sávon választhatod ki.")
                }
            case .skipWorkout: chips(ChatActionText.reasons(meal: false).map { ($0.wire, $0.name) }, "reason", clears: "NONE")
            case .skipMeal: chips(ChatActionText.reasons(meal: true).map { ($0.wire, $0.name) }, "reason", clears: "NONE")
            case .recovery:
                chips(ChatActionText.categories, "category")
                Text("Meddig?").font(PCFont.label).foregroundStyle(PC.ink3).padding(.top, 4)
                chips(ChatActionText.estimates, "estimate")
            case .sport:
                number("Hossz", "durationMin", step: 5, 5...600) { "\(Int($0)) p" }
                number("Erősség", "rpe", step: 1, 1...10) { "\(Int($0))" }
                PCStepper(label: "Kezdés", value: text.time("time") ?? "18:00", onDown: { shift(-15) }, onUp: { shift(15) })
            case .sportEvent:
                PCStepper(label: "Kezdés", value: text.time("time") ?? "18:00", onDown: { shift(-15) }, onUp: { shift(15) })
                number("Hossz", "durationMin", step: 15, 15...360) { "\(Int($0)) p" }
            case .pantry:
                if text.text("source") == "estimate" {
                    number("Energia", "kcal", step: 5, 0...900) { "\(Int($0))" }
                    number("Fehérje", "proteinG", step: 0.5, 0...100) { ChatActionText.decimal($0) }
                    number("Szénhidrát", "carbsG", step: 0.5, 0...100) { ChatActionText.decimal($0) }
                    number("Zsír", "fatG", step: 0.5, 0...100) { ChatActionText.decimal($0) }
                }
            case .openScreen, .habit, .experiment, .recipe, .menu, .rutin, .tick, .supplement, .foodSettings, .fix, .remove, .customWorkout, .questions: EmptyView()
            }
        }
    }

    private func number(_ label: String, _ key: String, step: Double, _ range: ClosedRange<Double>,
                        show: @escaping (Double) -> String) -> some View {
        let now = text.number(key) ?? range.lowerBound
        func set(_ v: Double) { payload[key] = .number((min(range.upperBound, max(range.lowerBound, v)) * 100).rounded() / 100) }
        return PCStepper(label: label, value: show(now), onDown: { set(now - step) }, onUp: { set(now + step) })
    }

    private func answer(_ a: ChatActionText.Answer, _ by: Int) {
        guard var all = payload["answers"]?.object else { return }
        all[a.id] = .number(Double(min(10, max(1, a.value + by))))
        payload["answers"] = .object(all)
    }

    private func shift(_ minutes: Int) {
        payload["time"] = .string(ChatActionText.shifted(text.text("time") ?? text.text("fromTime"), by: minutes))
    }

    private func chips(_ options: [(String, String)], _ key: String, clears: String? = nil) -> some View {
        PChatChips(options: options, selected: text.text(key)) { wire in
            if text.text(key) != wire { payload[key] = .string(wire) } else if let clears { payload[key] = .string(clears) }
        }
    }

    private var foods: some View {
        ForEach(text.foods) { f in
            PCStepper(label: f.name, value: f.amountText, onDown: {
                // below one step the food leaves the card
                payload = f.amount - f.step > 0 ? ChatActionText.setting(payload, food: f.id, amount: f.amount - f.step)
                    : ChatActionText.removing(payload, food: f.id)
            }, onUp: { payload = ChatActionText.setting(payload, food: f.id, amount: f.amount + f.step) })
        }
    }
}

// MARK: - Several things at once: one card, one tap

/// Two or more small daily things: shelf rows on one tray, each with its own tick; a row opens its editor in place.
/// Mirrors `ChatMultiCard`.
private struct PChatMultiCard: View {
    let actions: [ChatAction]
    let now: Date
    let busy: Bool
    let problem: ChatActionProblem?
    let online: Bool
    @Binding var edited: [String: ChatActionPayload]
    let onConfirm: ([ChatAction], [String: ChatActionPayload]) -> Void
    let onDismiss: ([ChatAction]) -> Void
    @State private var off: Set<String> = []
    @State private var opened: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var kept: [ChatAction] { actions.filter { !off.contains($0.id) } }
    private var writable: Bool {
        kept.allSatisfy { ChatActionText($0, payload: edited[$0.id], now: now)?.writable ?? true }
    }
    private var confirm: String {
        guard kept.count == actions.count, !typeSize.isAccessibilitySize else { return "Beírom" }
        return switch actions.count { case 2: "Mindkettőt beírom"; case 3: "Mindhármat beírom"; default: "Mindet beírom" }
    }

    var body: some View {
        PChatCardFrame(symbol: "checklist", title: "\(kept.count) dolog egyszerre", hue: .neutral, confirm: confirm,
                       busy: busy, problem: problem, online: online, editing: nil, writable: writable,
                       onConfirm: {
                           opened = nil
                           let left = actions.filter { off.contains($0.id) }
                           if !left.isEmpty { onDismiss(left) }
                           onConfirm(kept, edited)
                       }, onDismiss: { onDismiss(actions) }) {
            VStack(spacing: 0) {
                ForEach(Array(actions.enumerated()), id: \.element.id) { i, a in
                    if i > 0 { PCRule(inset: 56) }
                    row(a)
                }
            }
            .padding(.vertical, 2)
            .environment(\.pcSeatLift, false)
            .background { PCPressed(radius: 20) }
        }
        #if DEBUG
        .onAppear { if UserDefaults.standard.bool(forKey: "chatCardEdit") { opened = actions.first?.id } }
        #endif
    }

    @ViewBuilder private func row(_ a: ChatAction) -> some View {
        let payload = Binding { edited[a.id] ?? a.payload } set: { edited[a.id] = $0 }
        if let t = ChatActionText(a, payload: payload.wrappedValue, now: now) {
            let on = !off.contains(a.id), open = opened == a.id
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    Button { if on { animated { opened = open ? nil : a.id } } } label: {
                        HStack(spacing: 12) {
                            PCGlyphSeat(PChatLook.symbol(t), hue: on ? PChatLook.hue(t.kind) : .neutral, size: 38)
                                .saturation(on ? 1 : 0)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.title).font(PCFont.label).foregroundStyle(PC.ink3)
                                Text(t.kind == .meal ? "kb. \(t.value) kcal" : t.value).font(PCFont.tile).foregroundStyle(PC.ink).lineLimit(3)
                                if let sub = t.kind == .meal ? t.foods.map(\.name).joined(separator: ", ") : t.note {
                                    Text(sub).font(PCFont.footnote).foregroundStyle(PC.ink2)
                                }
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityHint(open ? "Bezárom a módosítást" : "Átírom")
                    Button { animated { toggle(a.id, on) } } label: {
                        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title2)
                            .foregroundStyle(on ? PC.better : PC.ink3).frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel(t.title + (on ? " nem kell" : " mégis kell"))
                }
                if open {
                    if t.kind == .moveWorkout { PChatActionHero(text: t, editing: true, payload: payload) }
                    PChatActionEditor(text: t, payload: payload)
                }
            }
            .opacity(on ? 1 : 0.5)
            .padding(.leading, 12).padding(.trailing, open ? 12 : 4).padding(.vertical, 10)
            .accessibilityElement(children: .contain)
        }
    }

    private func toggle(_ id: String, _ on: Bool) {
        if !on { off.remove(id) } else if kept.count > 1 { off.insert(id); opened = nil }
    }
    private func animated(_ change: () -> Void) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.86), change)
    }
}

// MARK: - A closed card, and the way to a screen

/// A written, undone, expired or put-away card: read only, so pressed into the table; its one action raised beside it.
/// Mirrors `ChatClosedCard`.
private struct PChatClosedCard: View {
    let action: ChatAction
    let now: Date
    let busy: Bool
    let problem: ChatActionProblem?
    let onUndo: (ChatAction) -> Void
    let onReopen: (ChatAction) -> Void
    let onOpen: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let t = ChatActionText(action, now: now), let status = action.status(at: now) {
            let done = status == .done
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(spacing: 12))
            layout {
                PCSymbol(PChatLook.symbol(t), quiet: !done).font(.title3).saturation(done ? 1 : 0).opacity(done ? 1 : 0.55)
                    .frame(width: 32).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            if done { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(PC.better).accessibilityHidden(true) }
                            Text(word(status)).font(PCFont.label).foregroundStyle(done ? PC.better : PC.ink3)
                        }
                        Text(t.line).font(PCFont.bodyStrong).foregroundStyle(done ? PC.ink : PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                        if let why = why(status) {
                            Text(why).font(PCFont.footnote).foregroundStyle(status == .done ? PC.worseText : PC.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    if done, t.kind == .menu {
                        door("Megnyitom a listát") { onOpen("lista") }
                    }
                    if done, t.kind == .customWorkout, let id = t.workoutId {
                        door("Indítom") { onOpen("edzes_indit:" + id) }
                    }
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                if action.canUndo(at: now) {
                    if busy {
                        ProgressView().controlSize(.small).tint(PC.ink3).frame(width: 44, height: 44)
                            .accessibilityLabel("Egy pillanat")
                    } else {
                        PCRoundButton("arrow.uturn.backward", label: "Visszavonom", size: 40) { onUndo(action) }
                    }
                } else if status == .dismissed {
                    PCSecondaryButton("Mégis") { onReopen(action) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 14).padding(.trailing, 8).padding(.vertical, 8)
            .background { PCPressed(radius: 20) }
            .accessibilityElement(children: .contain)
        }
    }

    private func door(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Text(title).font(.system(.footnote, design: .rounded).weight(.semibold))
                Image(systemName: "chevron.right").font(.caption2.weight(.bold)).accessibilityHidden(true)
            }
            .foregroundStyle(PC.actionText).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
    }

    private func word(_ s: ChatAction.Status) -> String {
        switch s {
        case .done: "Kész"; case .undone: "Visszavontam"; case .expired: "Lejárt"
        case .superseded: "Újabb kártya váltotta"; case .dismissed, .pending: "Elvetve"
        }
    }

    private func why(_ s: ChatAction.Status) -> String? {
        if s == .expired { return action.reason }
        switch problem {
        case .refused(let words): return words
        case .offline: return "Nincs net, most nem tudom visszavonni."
        case .failed: return "Nem sikerült visszavonni. Próbáld újra."
        case nil: return nil
        }
    }
}

/// „Megnyitom neked": a raised row that opens another screen; its mark wears that screen's hue.
private struct PChatOpenCard: View {
    let action: ChatAction
    let onOpen: (String) -> Void
    var body: some View {
        if let t = ChatActionText(action, now: Date()), let screen = t.text("screen") {
            Button { onOpen(screen) } label: {
                PCShelfRow(symbol: PChatLook.symbol(t), hue: PChatLook.screenHue(screen), title: t.title, line: "Megnyitom neked",
                           opens: true)
                    .background { PCRaised() }
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .combine)
        }
    }
}
