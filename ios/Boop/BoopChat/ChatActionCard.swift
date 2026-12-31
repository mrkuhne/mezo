import SwiftUI
import BoopCore
import BoopDesign

/// Boop's action cards under an answer (mezo-r36n9.407, approved spike 2026-12-12): what he is about to do, prepared; one
/// tap writes it, every number can be changed on the card, and for a day it can be taken back. Two or more untapped
/// cards of one answer make one card with one tap.
struct ChatActionCards: View {
    let actions: [ChatAction]
    let busy: Set<String>
    let problems: [String: ChatActionProblem]
    let online: Bool
    let onConfirm: ([ChatAction], [String: ChatActionPayload]) -> Void
    let onUndo: (ChatAction) -> Void
    let onDismiss: ([ChatAction]) -> Void
    let onReopen: (ChatAction) -> Void
    let onOpen: (String) -> Void
    /// Sends a message in his name („Kérek másikat").
    var onSay: (String) -> Void = { _ in }
    /// *Módosítom* on an own workout card: the workout editor opens with its rows (mezo-r36n9.449).
    var onEdit: (ChatAction) -> Void = { _ in }
    /// His changes by card id. Kept here, above the single and the shared card, so a change survives when one of
    /// several cards closes and the rest is drawn on its own (and a retry writes his number, not the first one).
    @State private var edited: [String: ChatActionPayload] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // an untapped card expires by itself while the chat is open
        TimelineView(.everyMinute) { context in
            let now = max(context.date, Date())
            let open = actions.filter { $0.kind != .openScreen && $0.status(at: now) == .pending }
            VStack(alignment: .leading, spacing: 10) {
                // a plan is always a card of its own; only the small daily ones share a tap
                let quick = open.filter { !$0.isPlan && !$0.standsAlone }
                if quick.count > 1 {
                    ChatMultiCard(actions: quick, now: now, busy: quick.contains { busy.contains($0.id) },
                                  problem: quick.lazy.compactMap { problems[$0.id] }.first, online: online,
                                  edited: $edited, onConfirm: onConfirm, onDismiss: onDismiss)
                }
                ForEach(actions) { a in
                    if a.kind == .openScreen {
                        if a.status(at: now) == .pending || a.status(at: now) == .expired { ChatOpenCard(action: a, onOpen: onOpen) }
                    } else if a.status(at: now) == .pending {
                        if a.isPlan {
                            ChatPlanCard(action: a, now: now, busy: busy.contains(a.id), problem: problems[a.id], online: online,
                                         edited: $edited[a.id], onConfirm: onConfirm, onDismiss: onDismiss, onSay: onSay,
                                         onEdit: onEdit)
                        } else if a.standsAlone {
                            ChatDailyCard(action: a, now: now, busy: busy.contains(a.id), problem: problems[a.id], online: online,
                                          edited: $edited[a.id], onConfirm: onConfirm, onDismiss: onDismiss)
                        } else if quick.count == 1 {
                            ChatSingleCard(action: a, now: now, busy: busy.contains(a.id), problem: problems[a.id],
                                           online: online, edited: $edited[a.id], onConfirm: onConfirm, onDismiss: onDismiss)
                        }
                    } else {
                        ChatClosedCard(action: a, now: now, busy: busy.contains(a.id), problem: problems[a.id],
                                       onUndo: onUndo, onReopen: onReopen, onOpen: onOpen)
                    }
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.86), value: actions)
        }
        .pcHaptic(.success, trigger: actions.filter { $0.rawStatus == "done" }.count) { old, new in new > old }
    }
}

/// The card's drawn icon and its area's colour.
enum ChatActionLook {
    static func art(_ t: ChatActionText) -> String {
        switch t.kind {
        case .water: "kaja-water"
        case .weight: "kaja-ikon-weight"
        case .journal: "kaja-ikon-journal"
        case .checkin: "kaja-ikon-checkin"
        case .dayClose: "kaja-ikon-evening"
        case .meal, .skipMeal:
            t.text("slot") == "snack" ? "kaja-meal-snack" : t.text("slot") == "breakfast" ? "kaja-search-recipe" : "kaja-meal-main"
        case .moveWorkout, .workoutTime, .customWorkout: "kaja-edzes-barbell"
        case .questions: "kaja-edzes-spark"
        case .skipWorkout: t.text("kind") == "sport" ? "kaja-ikon-ball" : "kaja-edzes-barbell"
        case .recovery: "kaja-ikon-recovery"
        case .openScreen: screenArt(t.text("screen"))
        case .habit: "kaja-regularity"
        case .experiment: "kaja-edzes-spark"
        case .recipe: "kaja-search-recipe"
        case .menu: "kaja-edzes-calendar"
        case .rutin: "kaja-ikon-target"
        case .tick: "kaja-edzes-check"
        case .sport, .sportEvent: sportArt(t.text("sport"))
        case .pantry: "kaja-search-pantry"
        case .supplement: "kaja-ikon-supplements"
        case .foodSettings: t.payload["weakens"] == .bool(true) ? "kaja-sensitivity" : "kaja-ikon-gear"
        case .fix, .remove: targetArt(t.text("target"))
        }
    }

    static func hue(_ kind: ChatAction.Kind) -> Color {
        switch kind {
        case .water: VK.fat
        case .weight, .checkin, .recovery: VK.regen
        case .journal, .dayClose: VK.alvas
        case .meal, .skipMeal: VKHue.kaja.strong
        case .moveWorkout, .workoutTime, .skipWorkout, .customWorkout, .questions: VK.terheles
        case .openScreen: VK.ink3
        case .habit: VK.regen
        case .experiment: VK.alvas
        case .recipe, .menu: VKHue.kaja.strong
        case .rutin: VK.terheles
        case .tick: VK.better
        case .sport, .sportEvent: VK.terheles
        case .pantry, .supplement, .foodSettings: VKHue.kaja.strong
        case .fix: VK.fat
        case .remove: VK.worse
        }
    }

    static func sportArt(_ wire: String?) -> String {
        switch SportKind(wire: wire) {
        case .running: "kaja-edzes-run"; case .bike: "kaja-ikon-cycling"; case .swim: "kaja-ikon-swim"; case .hike: "kaja-ikon-hike"
        case .cross, .trx: "kaja-edzes-dumbbell"; case .yoga: "kaja-ikon-yoga"; case .skiing: "kaja-edzes-check"; default: "kaja-ikon-ball"
        }
    }

    static func targetArt(_ target: String?) -> String {
        switch target {
        case "meal": "kaja-meal-main"; case "water": "kaja-water"; case "weight": "kaja-ikon-weight"; case "journal": "kaja-ikon-journal"
        case "sport": "kaja-ikon-ball"; case "supplement": "kaja-ikon-supplements"; default: "kaja-edzes-check"
        }
    }

    private static func screenArt(_ screen: String?) -> String {
        switch screen {
        case "edzes": "kaja-edzes-calendar"
        case "sajat_edzes": "kaja-edzes-barbell"
        case "etel": "kaja-meal-main"
        case "alvas": "kaja-ikon-bed"
        case "suly": "kaja-ikon-weight"
        case "naplo": "kaja-ikon-journal"
        case "testadatok", "test": "kaja-ikon-heart-rate"
        case "a_heted": "kaja-ikon-trend"
        default: "kaja-ikon-morning"
        }
    }
}

// MARK: - The frame every open card shares

struct ChatCardFrame<Content: View>: View {
    let art: String
    let title: String
    let hue: Color
    let confirm: String
    let busy: Bool
    let problem: ChatActionProblem?
    let online: Bool
    /// nil = nothing to change on the card.
    var editing: Binding<Bool>?
    /// false = as it stands there is nothing to write (an emptied text, an unchanged time).
    var writable = true
    /// A second button of its own in place of „Módosítom".
    var second: (title: String, action: () -> Void)?
    /// One wide button (its words are long).
    var wide = false
    /// It takes something away: the button says so in red.
    var destructive = false
    let onConfirm: () -> Void
    let onDismiss: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(art).resizable().scaledToFit().frame(width: 34, height: 34).accessibilityHidden(true)
                Text(title).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button(action: onDismiss) {
                    Image(systemName: "xmark").font(.footnote.weight(.bold)).foregroundStyle(VK.ink2)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPlain()).accessibilityLabel("Mégse").disabled(busy)
                .padding(.trailing, -12)
            }
            content().disabled(busy)
            if !online {
                line("Nincs net. Amint visszajön, itt folytathatod.", VK.ink2)
            } else if let problem, !busy {
                switch problem {
                case .offline, .failed: line("Nem sikerült beírni. Próbáld újra.", VK.worse)
                case .refused(let why): line(why, VK.worse)
                }
            }
            buttons
        }
        .padding(18)
        .background { VKCardBackground() }
        .vkTint(hue, at: .topLeading, strength: 0.2)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var buttons: some View {
        let main = VKButton(busy ? "Írom…" : problem != nil && online ? "Újra" : confirm,
                            style: destructive ? .destructive : .primary, action: onConfirm)
            .disabled(busy || !online || !writable)
        if typeSize.isAccessibilitySize || wide {
            VStack(spacing: 10) { main; edit }
        } else {
            HStack(spacing: 10) { main; edit.frame(maxWidth: 140) }
        }
    }

    @ViewBuilder private var edit: some View {
        if let editing {
            VKButton(editing.wrappedValue ? "Bezárom" : "Módosítom", primary: false) {
                withAnimation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.86)) { editing.wrappedValue.toggle() }
            }
            .disabled(busy)
        } else if let second {
            VKButton(second.title, primary: false, action: second.action).disabled(busy)
        }
    }

    private func line(_ t: String, _ c: Color) -> some View {
        Text(t).font(.footnote.weight(.medium)).foregroundStyle(c).fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - One card

private struct ChatSingleCard: View {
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
            ChatCardFrame(art: ChatActionLook.art(t), title: t.title, hue: ChatActionLook.hue(t.kind), confirm: t.confirm,
                          busy: busy, problem: problem, online: online, editing: $editing, writable: t.writable,
                          onConfirm: { editing = false; onConfirm([action], edited.map { [action.id: $0] } ?? [:]) },
                          onDismiss: { onDismiss([action]) }) {
                VStack(alignment: .leading, spacing: 14) {
                    ChatActionHero(text: t, editing: editing, payload: payload)
                    if editing { ChatActionEditor(text: t, payload: payload).transition(.opacity) }
                }
            }
            #if DEBUG
            .onAppear { if UserDefaults.standard.bool(forKey: "chatCardEdit") { editing = true } }
            #endif
        }
    }
}

/// The card's picture: the week for a move, the level for water, the energy and the macros for a meal, else the value.
private struct ChatActionHero: View {
    let text: ChatActionText
    let editing: Bool
    @Binding var payload: ChatActionPayload

    var body: some View {
        switch text.kind {
        case .water: water
        case .meal: meal
        case .moveWorkout: move
        case .journal:
            if !editing { Text(text.value).font(.body).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true) }
        case .checkin: checkin
        case .workoutTime: changed(from: text.time("fromTime"), to: text.value)
        case .dayClose:
            plain(text.value, eyebrow: "A nap mérlege")
        case .sport, .sportEvent: plain(text.value, eyebrow: text.sportName)
        case .pantry: pantry
        default: plain(text.value)
        }
    }

    private func plain(_ value: String, eyebrow: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let eyebrow { Text(eyebrow).font(.footnote.weight(.medium)).foregroundStyle(VK.ink2) }
            big(value)
            if let note = text.note, !editing { quiet(note) }
        }
        .accessibilityElement(children: .combine)
    }

    private func big(_ v: String) -> some View {
        Text(v).font(.title.weight(.bold)).foregroundStyle(VK.ink).contentTransition(.numericText())
            .fixedSize(horizontal: false, vertical: true)
    }
    private func quiet(_ v: String) -> some View {
        Text(v).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Pantry

    private var pantry: some View {
        VStack(alignment: .leading, spacing: 14) {
            big(text.value)
            if !editing {
                if let note = text.note { quiet((text.text("source") == "estimate" ? "Becslés: kb. " : "") + note) }
                macroBar
            }
        }
    }

    // MARK: Water

    private var water: some View {
        let before = text.number("dayTotalMl") ?? 0, now = text.number("amountMl") ?? 0
        let full = max(2500, before + now)
        return VStack(alignment: .leading, spacing: 10) {
            big(text.value)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    Capsule().fill(VK.fat).frame(width: g.size.width * (before + now) / full)
                    Capsule().fill(VK.fat.mix(with: VK.ground, by: 0.45)).frame(width: g.size.width * before / full)
                }
            }
            .frame(height: 10).accessibilityHidden(true)
            if let note = text.note { quiet(note) }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Check-in

    private var checkin: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !editing {
                ForEach(text.answers) { a in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(a.label).font(.subheadline).foregroundStyle(VK.ink)
                            Spacer(minLength: 8)
                            Text("\(a.value)").font(.headline).monospacedDigit().foregroundStyle(VK.ink)
                        }
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(VK.track)
                                Capsule().fill(VK.regen).frame(width: g.size.width * Double(a.value) / 10)
                            }
                        }
                        .frame(height: 6)
                    }
                    .accessibilityElement(children: .ignore).accessibilityLabel("\(a.label): \(a.value) a 10-ből")
                }
                if let note = text.note { quiet(note) }
            }
        }
    }

    // MARK: Meal

    private var meal: some View {
        VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 6) { kcal }
                VStack(alignment: .leading, spacing: 0) { kcal }
            }
            .accessibilityElement(children: .combine)
            macroBar
            if !editing {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(text.foods) { f in
                        HStack(alignment: .firstTextBaseline) {
                            Text(f.name).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            Text((f.guess ? "kb. " : "") + f.amountText).font(.subheadline.weight(.semibold))
                                .foregroundStyle(f.guess ? VKHue.terheles.text : VK.ink2)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    @ViewBuilder private var kcal: some View {
        Text("kb.").font(.title3.weight(.medium)).foregroundStyle(VK.ink2)
        Text(text.value).font(.system(.largeTitle, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
            .contentTransition(.numericText())
        Text("kcal").font(.title3.weight(.medium)).foregroundStyle(VK.ink2)
    }

    private var macroBar: some View {
        let food = text.kind == .pantry
        let p = food ? text.number("proteinG") ?? 0 : text.protein
        let c = food ? text.number("carbsG") ?? 0 : text.carbs
        let f = food ? text.number("fatG") ?? 0 : text.fat
        let total = max(1, p * 4 + c * 4 + f * 9)
        return VStack(alignment: .leading, spacing: 8) {
            GeometryReader { g in
                HStack(spacing: 3) {
                    Capsule().fill(VK.protein).frame(width: max(6, (g.size.width - 6) * p * 4 / total))
                    Capsule().fill(VK.carbs).frame(width: max(6, (g.size.width - 6) * c * 4 / total))
                    Capsule().fill(VK.fat)
                }
            }
            .frame(height: 10)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { macros(p, c, f) }
                VStack(alignment: .leading, spacing: 4) { macros(p, c, f) }
            }
        }
        .accessibilityElement(children: .combine)
    }
    @ViewBuilder private func macros(_ p: Double, _ c: Double, _ f: Double) -> some View {
        macro("fehérje", p, VK.protein); macro("szénhidrát", c, VK.carbs); macro("zsír", f, VK.fat)
    }
    private func macro(_ n: String, _ v: Double, _ c: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 7, height: 7)
            Text("\(Int(v.rounded())) g \(n)").font(.caption.weight(.medium)).foregroundStyle(VK.ink2).fixedSize()
        }
    }

    // MARK: Workout: from → to

    private func changed(from: String?, to: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .lastTextBaseline, spacing: 10) {
                old(from)
                Image(systemName: "arrow.right").font(.headline).foregroundStyle(VK.ink3)
                big(to)
            }
            VStack(alignment: .leading, spacing: 4) { old(from); big(to) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(from.map { "\($0) helyett " } ?? "")\(to)")
    }
    @ViewBuilder private func old(_ v: String?) -> some View {
        if let v { Text(v).font(.title3.weight(.semibold)).foregroundStyle(VK.ink3).strikethrough() }
    }

    private var move: some View {
        VStack(alignment: .leading, spacing: 14) {
            changed(from: text.dayName(text.text("fromDate")).capitalizedFirst, to: text.value)
            HStack(spacing: 6) {
                ForEach(text.week) { d in
                    let open = editing && d.free
                    Button { if open { payload["toDate"] = .string(d.id) } } label: {
                        VStack(spacing: 6) {
                            Text(d.short).font(.caption2.weight(.semibold)).foregroundStyle(d.to ? VK.ink : VK.ink3)
                            cell(d, open: open).frame(height: 44)
                        }
                        .frame(maxWidth: .infinity).contentShape(Rectangle())
                    }
                    .buttonStyle(PCPlain()).allowsHitTesting(open)
                    .accessibilityLabel(d.name + (d.to ? ", ide kerül" : d.from ? ", innen kerül el" : d.gym || d.other ? ", van edzés" : ", szabad"))
                    .accessibilityRemoveTraits(open ? [] : .isButton)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
    }

    private func cell(_ d: ChatActionText.WeekDay, open: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(d.to ? AnyShapeStyle(LinearGradient(colors: [VK.terheles2, VK.terheles], startPoint: .top, endPoint: .bottom))
                           : AnyShapeStyle(VK.track))
            if d.from {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(VK.terheles2.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            }
            if d.to { Image("kaja-edzes-barbell").resizable().scaledToFit().padding(7) }
            else if d.gym && !d.from { Image("kaja-edzes-barbell").resizable().scaledToFit().padding(9).opacity(0.75) }
            else if d.other { Image("kaja-ikon-ball").resizable().scaledToFit().padding(10).opacity(0.75) }
            else if open { Image(systemName: "plus").font(.footnote.weight(.bold)).foregroundStyle(VK.ink2) }
        }
    }
}

// MARK: - Changing a card

private struct ChatActionEditor: View {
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
                words("text", "Amit a naplóba írsz")
            case .checkin:
                ForEach(text.answers) { a in
                    VKStepper(label: a.label, value: "\(a.value)", onDown: { answer(a, -1) }, onUp: { answer(a, 1) })
                }
            case .dayClose:
                number("A nap mérlege", "dayBalance", step: 1, 1...10) { "\(Int($0))" }
                if text.number("eveningEnergy") != nil {
                    number("Esti energia", "eveningEnergy", step: 1, 1...10) { "\(Int($0))" }
                }
                if payload["journalText"] != nil { words("journalText", "Amit a napról írsz") }
            case .meal: foods
            case .moveWorkout, .workoutTime:
                VKStepper(label: "Kezdés", value: text.time("time") ?? text.time("fromTime") ?? "17:30",
                          onDown: { shift(-15) }, onUp: { shift(15) })
                if text.kind == .moveWorkout {
                    Text("A napot a heti sávon választhatod ki.").font(.footnote).foregroundStyle(VK.ink2)
                }
            case .skipWorkout: chips(ChatActionText.reasons(meal: false).map { ($0.wire, $0.name) }, "reason", clears: "NONE")
            case .skipMeal: chips(ChatActionText.reasons(meal: true).map { ($0.wire, $0.name) }, "reason", clears: "NONE")
            case .recovery:
                chips(ChatActionText.categories, "category")
                Text("Meddig?").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2).padding(.top, 4)
                chips(ChatActionText.estimates, "estimate")
            case .sport:
                number("Hossz", "durationMin", step: 5, 5...600) { "\(Int($0)) p" }
                number("Erősség", "rpe", step: 1, 1...10) { "\(Int($0))" }
                VKStepper(label: "Kezdés", value: text.time("time") ?? "18:00", onDown: { shift(-15) }, onUp: { shift(15) })
            case .sportEvent:
                VKStepper(label: "Kezdés", value: text.time("time") ?? "18:00", onDown: { shift(-15) }, onUp: { shift(15) })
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
        return VKStepper(label: label, value: show(now), onDown: { set(now - step) }, onUp: { set(now + step) })
    }

    private func words(_ key: String, _ label: String) -> some View {
        TextField(label, text: Binding { payload[key]?.text ?? "" } set: { payload[key] = .string($0) }, axis: .vertical)
            .font(.body).foregroundStyle(VK.ink).lineLimit(2...10)
            .padding(14).background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.track))
            .accessibilityLabel(label)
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
        RTWrap(spacing: 8) {
            ForEach(options, id: \.0) { wire, name in
                let on = text.text(key) == wire
                VKChip(name, on: on) { if !on { payload[key] = .string(wire) } else if let clears { payload[key] = .string(clears) } }
            }
        }
    }

    private var foods: some View {
        ForEach(text.foods) { f in
            VKStepper(label: f.name, value: f.amountText, onDown: {
                // below one step the food leaves the card
                payload = f.amount - f.step > 0 ? ChatActionText.setting(payload, food: f.id, amount: f.amount - f.step)
                    : ChatActionText.removing(payload, food: f.id)
            }, onUp: { payload = ChatActionText.setting(payload, food: f.id, amount: f.amount + f.step) })
        }
    }
}

// MARK: - Several things at once: one card, one tap

private struct ChatMultiCard: View {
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
        ChatCardFrame(art: "kaja-ikon-checkin", title: "\(kept.count) dolog egyszerre", hue: VK.alvas, confirm: confirm,
                      busy: busy, problem: problem, online: online, editing: nil, writable: writable,
                      onConfirm: {
                          opened = nil
                          let left = actions.filter { off.contains($0.id) }
                          if !left.isEmpty { onDismiss(left) }
                          onConfirm(kept, edited)
                      }, onDismiss: { onDismiss(actions) }) {
            VStack(spacing: 10) { ForEach(actions) { row($0) } }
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
                HStack(spacing: 12) {
                    Button { if on { animated { opened = open ? nil : a.id } } } label: {
                        HStack(spacing: 12) {
                            Image(ChatActionLook.art(t)).resizable().scaledToFit().frame(width: 38, height: 38)
                                .saturation(on ? 1 : 0).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.title).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
                                Text(t.kind == .meal ? "kb. \(t.value) kcal" : t.value).font(.headline).foregroundStyle(VK.ink).lineLimit(3)
                                if let sub = t.kind == .meal ? t.foods.map(\.name).joined(separator: ", ") : t.note {
                                    Text(sub).font(.caption).foregroundStyle(VK.ink2)
                                }
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PCPlain()).accessibilityHint(open ? "Bezárom a módosítást" : "Átírom")
                    Button { animated { toggle(a.id, on) } } label: {
                        PCSymbol(on ? "checkmark.circle.fill" : "circle").font(.title2)
                            .foregroundStyle(on ? VK.better : VK.ink3).frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(PCPlain()).accessibilityLabel(t.title + (on ? " nem kell" : " mégis kell"))
                }
                if open {
                    if t.kind == .moveWorkout { ChatActionHero(text: t, editing: true, payload: payload) }
                    ChatActionEditor(text: t, payload: payload)
                }
            }
            .opacity(on ? 1 : 0.45)
            .padding(.leading, 12).padding(.trailing, open ? 12 : 4).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.track))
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

private struct ChatClosedCard: View {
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
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(spacing: 12))
            layout {
                Image(ChatActionLook.art(t)).resizable().scaledToFit().frame(width: 30, height: 30)
                    .saturation(done ? 1 : 0).opacity(done ? 1 : 0.5).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        if done { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(VK.better).accessibilityHidden(true) }
                        Text(word(status)).font(.caption.weight(.semibold)).foregroundStyle(done ? VK.better : VK.ink2)
                    }
                    Text(t.line).font(.subheadline.weight(.medium)).foregroundStyle(done ? VK.ink : VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let why = why(status) {
                        Text(why).font(.caption).foregroundStyle(status == .done ? VK.worse : VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                if done, t.kind == .menu {
                    Button("Megnyitom a listát") { onOpen("lista") }.font(.footnote.weight(.semibold))
                        .foregroundStyle(VKHue.kaja.text).buttonStyle(PCPlain()).frame(minHeight: 44)
                }
                if done, t.kind == .customWorkout, let id = t.workoutId {
                    Button("Indítom") { onOpen("edzes_indit:" + id) }.font(.footnote.weight(.semibold))
                        .foregroundStyle(VKHue.terheles.text).buttonStyle(PCPlain()).frame(minHeight: 44)
                }
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                if action.canUndo(at: now) {
                    quiet(busy ? "Egy pillanat…" : "Visszavonom") { onUndo(action) }.disabled(busy)
                } else if status == .dismissed {
                    quiet("Mégis") { onReopen(action) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.track))
            .accessibilityElement(children: .contain)
        }
    }

    private func quiet(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(title, action: action).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2).buttonStyle(PCPlain())
            .frame(minHeight: 44)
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

private struct ChatOpenCard: View {
    let action: ChatAction
    let onOpen: (String) -> Void
    var body: some View {
        if let t = ChatActionText(action, now: Date()), let screen = t.text("screen") {
            Button { onOpen(screen) } label: {
                HStack(spacing: 14) {
                    Image(ChatActionLook.art(t)).resizable().scaledToFit().frame(width: 42, height: 42).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t.title).font(.headline).foregroundStyle(VK.ink)
                        Text("Megnyitom neked").font(.footnote).foregroundStyle(VK.ink2)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right").font(.headline).foregroundStyle(VK.ink2).accessibilityHidden(true)
                }
                .padding(16).background { VKCardBackground(radius: 20) }.contentShape(Rectangle())
            }
            .buttonStyle(PCPlain())
            .accessibilityElement(children: .combine)
        }
    }
}
