import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 3 · the plan cards (`mezo-r36n9.421.19`)
//
// A habit, an experiment, a recipe, a weekly menu, the Rutin, an own workout and the questions before one, in the
// Porcelán card frame. What does not fit a phone card (a recipe, a whole week) opens on `PChatPlanPage` (row 3b).
// Mirrors `ChatPlanCard` and its faces one to one.

struct PChatPlanCard: View {
    let action: ChatAction
    let now: Date
    let busy: Bool
    let problem: ChatActionProblem?
    let online: Bool
    @Binding var edited: ChatActionPayload?
    let onConfirm: ([ChatAction], [String: ChatActionPayload]) -> Void
    let onDismiss: ([ChatAction]) -> Void
    let onSay: (String) -> Void
    var onEdit: (ChatAction) -> Void = { _ in }
    @State private var editing = false
    @State private var page = false

    private var payload: Binding<ChatActionPayload> { Binding { edited ?? action.payload } set: { edited = $0 } }

    var body: some View {
        if let t = ChatActionText(action, payload: payload.wrappedValue, now: now) {
            let paged = t.kind == .recipe || t.kind == .menu
            let workout = t.kind == .customWorkout
            PChatCardFrame(symbol: PChatLook.symbol(t), title: t.title, hue: PChatLook.hue(t.kind), confirm: t.confirm,
                           busy: busy, problem: problem, online: online,
                           editing: paged || workout || t.kind == .rutin || t.kind == .questions ? nil : $editing,
                           writable: t.writable,
                           second: paged ? ("Megnézem", { page = true }) : workout ? ("Módosítom", { onEdit(action) }) : nil,
                           wide: t.kind == .rutin || t.kind == .questions,
                           onConfirm: confirm, onDismiss: { onDismiss([action]) }) {
                VStack(alignment: .leading, spacing: 14) {
                    switch t.kind {
                    case .habit: PHabitFace(text: t, editing: editing, payload: payload)
                    case .experiment: PExperimentFace(text: t, editing: editing, payload: payload)
                    case .recipe: PRecipeFace(text: t)
                    case .menu: PMenuFace(text: t, busy: busy || !online) { onSay("Kérek másik heti menüt.") }
                    case .rutin: PRutinFace(text: t)
                    case .customWorkout: PWorkoutFace(text: t)
                    case .questions: PQuestionsFace(text: t, payload: payload)
                    default: EmptyView()
                    }
                }
            }
            .sheet(isPresented: $page) {
                PChatPlanPage(action: action, now: now, payload: payload, online: online) { page = false; confirm() }
                    .pcSheetStyle([.large])
            }
            #if DEBUG
            .onAppear {
                if UserDefaults.standard.bool(forKey: "chatCardEdit") {
                    if t.kind == .customWorkout { onEdit(action) } else if paged { page = true } else { editing = true }
                }
            }
            #endif
        }
    }

    private func confirm() { editing = false; onConfirm([action], edited.map { [action.id: $0] } ?? [:]) }
}

// MARK: - Shared pieces

/// „változott": what is new since the card this one replaced.
private struct PChangedTag: View {
    var body: some View { PCStatusPill("változott", hue: .load).fixedSize() }
}

private struct PPlanValue: View {
    let words: String
    var changed = false
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if changed { PChangedTag() }
            PChatBig(value: words, size: 24)
        }
    }
}

/// „Mikor   reggeli kávé után" — one shelf line in the card's well.
private struct PPlanRow: View {
    let label: String
    let value: String
    var changed = false
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        layout {
            Text(label).font(PCFont.label).foregroundStyle(PC.ink3)
                .frame(width: typeSize.isAccessibilitySize ? nil : 84, alignment: .leading)
            Text(value).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            if changed { PChangedTag() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }
}

/// Facts that only show sit in one well, with hairlines between them.
private struct PPlanRows<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        Group(subviews: content) { rows in
            // nothing to show (a habit with no when / where / why): no empty well
            if !rows.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                        if i > 0 { PCRule(inset: 0) }
                        row
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 2)
                .background { PCPressed(radius: 18) }
            }
        }
    }
}

// MARK: - Habit

private struct PHabitFace: View {
    let text: ChatActionText
    let editing: Bool
    @Binding var payload: ChatActionPayload

    var body: some View {
        if editing {
            PChatField(label: "Mi legyen a szokás?", key: "title", payload: $payload)
            PChatField(label: "Mikor, mi után?", key: "anchorCopy", payload: $payload)
            VStack(alignment: .leading, spacing: 8) {
                Text("Hová kerüljön?").font(PCFont.label).foregroundStyle(PC.ink3)
                RTWrap(spacing: 8) {
                    ForEach(chains, id: \.key) { c in
                        PChatChip(c.full ? c.title + " · tele van" : c.title, selected: text.text("chainKey") == c.key) {
                            payload["chainKey"] = .string(c.key); payload["chainTitle"] = .string(c.title)
                        }
                        .disabled(c.full).opacity(c.full ? 0.5 : 1)
                    }
                }
            }
        } else {
            PPlanValue(words: text.value, changed: text.changed("title"))
            PPlanRows {
                if let when = text.text("anchorCopy") { PPlanRow(label: "Mikor", value: when, changed: text.changed("anchorCopy")) }
                if let chain = text.text("chainTitle") { PPlanRow(label: "Hová", value: chain, changed: text.changed("chainKey")) }
                if let why = text.text("why") { PPlanRow(label: "Miért", value: why, changed: text.changed("why")) }
            }
        }
    }

    private var chains: [(key: String, title: String, full: Bool)] {
        (payload["chains"]?.list ?? []).compactMap { v in
            guard let o = v.object, let k = o["key"]?.text, let t = o["title"]?.text else { return nil }
            return (k, t, o["full"] == .bool(true))
        }
    }
}

// MARK: - Experiment

private struct PExperimentFace: View {
    let text: ChatActionText
    let editing: Bool
    @Binding var payload: ChatActionPayload

    var body: some View {
        let n = text.whole("lengthDays") ?? 14
        if editing {
            PChatField(label: "Mit próbálsz ki?", key: "title", payload: $payload)
        } else {
            PPlanValue(words: text.value, changed: text.changed("title"))
        }
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(n) nap").font(PCFont.tile).foregroundStyle(PC.ink).contentTransition(.numericText())
                Spacer(minLength: 8)
                if text.changed("lengthDays") { PChangedTag() }
                Text(text.span).font(PCFont.footnote).foregroundStyle(PC.ink2)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 14), spacing: 5) {
                ForEach(0..<n, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 4, style: .continuous).fill(i == 0 ? PC.sleep : PCHue.lavender.soft).frame(height: 14)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        if editing {
            PCStepper(label: "Hossz", value: "\(n) nap", onDown: { payload["lengthDays"] = .number(Double(max(7, n - 1))) },
                      onUp: { payload["lengthDays"] = .number(Double(min(28, n + 1))) })
        } else if let watch = text.text("watch") {
            PPlanRows { PPlanRow(label: "Mit figyelek", value: watch) }
        }
    }
}

// MARK: - Recipe

private struct PRecipeFace: View {
    let text: ChatActionText
    var body: some View {
        let per = Double(text.servings)
        PPlanValue(words: text.value, changed: text.changed("name"))
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("kb.").font(.title3.weight(.medium)).foregroundStyle(PC.ink2)
            Text("\(Int((text.kcal / per).rounded()))").font(PCFont.number(40, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                .contentTransition(.numericText())
            Text("kcal egy adag").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
        }
        .accessibilityElement(children: .combine)
        PChatMacros(protein: text.protein / per, carbs: text.carbs / per, fat: text.fat / per)
        VStack(alignment: .leading, spacing: 8) {
            PPlanRows {
                ForEach(text.foods.prefix(5)) { f in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(f.name).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        if text.changed("item:" + f.name) { PChangedTag() }
                        Spacer(minLength: 8)
                        Text(f.amountText).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                    }
                    .padding(.vertical, 9)
                    .accessibilityElement(children: .combine)
                }
            }
            let more = text.foods.count - 5
            PChatQuiet([more > 0 ? "és még \(more) hozzávaló" : nil, "\(text.servings) adag", "\(text.steps.count) lépés"]
                .compactMap(\.self).joined(separator: " · "))
        }
    }
}

// MARK: - Own workout (mezo-r36n9.449)

private struct PWorkoutFace: View {
    let text: ChatActionText
    var body: some View {
        let rows = text.workoutRows
        PPlanValue(words: text.value, changed: text.changed("name"))
        Text(["\(rows.count) gyakorlat", text.workoutMinutes.map { "kb. \($0) perc" }].compactMap(\.self).joined(separator: " · "))
            .font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
        PPlanRows {
            ForEach(rows.prefix(8)) { r in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(r.name).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            if r.changed { PChangedTag() }
                        }
                        let sub = [r.weight, r.reserve].compactMap(\.self).joined(separator: " · ")
                        if !sub.isEmpty { Text(sub).font(PCFont.footnote).foregroundStyle(PC.ink2) }
                        if r.technique != nil || r.challenge {
                            HStack(spacing: 6) {
                                if let tech = r.technique { PCStatusPill("Utolsó: " + tech, hue: .load) }
                                if r.challenge { PCStatusPill("Kihívás", hue: .load) }
                            }
                        }
                    }
                    Spacer(minLength: 8)
                    Text(r.sets).font(PCFont.number(16, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink2)
                }
                .padding(.vertical, 9)
                .accessibilityElement(children: .combine)
            }
        }
        if rows.count > 8 { PChatQuiet("és még \(rows.count - 8) gyakorlat") }
        if let style = text.workoutStyle {
            PChatQuiet("Ismétlés, tartalék és technika: ahogy az app ajánlja (\(style.lowercased()) edzésmód)")
        }
        if let replaced = text.replacedWorkout {
            HStack(spacing: 8) {
                Image(systemName: "arrow.uturn.right").font(.footnote.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                Text("\(replaced) mára kimarad").font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Questions before a plan (mezo-r36n9.449)

private struct PQuestionsFace: View {
    let text: ChatActionText
    @Binding var payload: ChatActionPayload
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(text.questions) { q in
                VStack(alignment: .leading, spacing: 9) {
                    Text(q.text).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    NKFlowRow(spacing: 8, rowSpacing: 8) {
                        ForEach(q.options) { o in
                            PChatChip(o.label, selected: q.answer == o.id) {
                                payload = ChatActionText.answering(payload, question: q.id, option: o.id)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Weekly menu

private struct PMenuFace: View {
    let text: ChatActionText
    let busy: Bool
    let onAnother: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        PPlanRows {
            ForEach(text.menuDays) { d in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(d.short).font(PCFont.bodyStrong).foregroundStyle(PCHue.food.text).frame(minWidth: 32, alignment: .leading)
                    Text(d.main).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if d.meals.contains(where: \.changed) { PChangedTag() }
                }
                .padding(.vertical, 9)
                .accessibilityElement(children: .ignore).accessibilityLabel(d.name + ": " + d.main)
            }
        }
        let foot = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        foot {
            PChatQuiet("\(text.whole("shoppingCount") ?? 0) tétel kerül a bevásárlólistára")
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            PCRoundButton("arrow.clockwise", label: "Kérek másikat", size: 40, action: onAnother).disabled(busy)
        }
    }
}

// MARK: - Rutin

private struct PRutinFace: View {
    let text: ChatActionText
    var body: some View {
        let gym = text.weekdays("gymDays"), sport = text.weekdays("sportDays")
        PPlanValue(words: text.rutinGoal, changed: text.changed("targetWeightKg"))
        HStack(spacing: 6) {
            ForEach(Array(["H", "K", "Sze", "Cs", "P", "Szo", "V"].enumerated()), id: \.offset) { i, short in
                VStack(spacing: 6) {
                    Text(short).font(.caption2.weight(.semibold)).foregroundStyle(gym.contains(i) ? PC.ink : PC.ink3)
                    ZStack {
                        if gym.contains(i) {
                            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PCHue.load.soft)
                        } else {
                            PCPressed(radius: 12)
                        }
                        if gym.contains(i) { PCSymbol("dumbbell.fill").font(.subheadline) }
                        else if sport.contains(i) { PCSymbol("sportscourt.fill", quiet: true).font(.caption) }
                    }
                    .frame(height: 44)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore).accessibilityLabel("\(gym.count) edzésnap és \(sport.count) sportnap egy héten")
        PPlanRows {
            PPlanRow(label: "Hossz", value: "\(text.whole("weeks") ?? 8) hét, " + text.dates(text.text("startDate"), days: (text.whole("weeks") ?? 8) * 7), changed: text.changed("weeks"))
            if let k = text.whole("kcal") { PPlanRow(label: "Étel", value: "kb. \(k) kcal naponta", changed: text.changed("kcal")) }
            if let s = text.whole("sleepMinutes") {
                PPlanRow(label: "Alvás", value: s % 60 == 0 ? "\(s / 60) óra" : "\(s / 60) óra \(s % 60) perc", changed: text.changed("sleepMinutes"))
            }
            if let g = text.text("guess") { PPlanRow(label: "Javaslatom", value: g) }
        }
        PChatQuiet("Még semmi nem indul el. A végigvezetőben minden lépést átnézhetsz, és ott fogadod el.")
    }
}
