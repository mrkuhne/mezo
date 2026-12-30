import SwiftUI
import BoopCore
import BoopDesign

// The plan cards (mezo-r36n9.414): a habit, an experiment, a recipe, a weekly menu, the Rutin. Each has a card of its own
// in the chat's frame; what does not fit on a phone card (a recipe, a whole week) opens on a page of its own.

extension ChatAction {
    var isPlan: Bool {
        switch kind { case .habit, .experiment, .recipe, .menu, .rutin, .customWorkout, .questions: true; default: false }
    }
}

/// „változott": what is new since the card this one replaced.
private struct ChangedTag: View {
    var body: some View {
        Text("változott").font(.caption2.weight(.semibold)).foregroundStyle(VKHue.terheles.text)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(Capsule().fill(VK.terheles.opacity(0.18))).fixedSize()
    }
}

struct ChatPlanCard: View {
    let action: ChatAction
    let now: Date
    let busy: Bool
    let problem: ChatActionProblem?
    let online: Bool
    @Binding var edited: ChatActionPayload?
    let onConfirm: ([ChatAction], [String: ChatActionPayload]) -> Void
    let onDismiss: ([ChatAction]) -> Void
    let onSay: (String) -> Void
    /// *Módosítom* on an own workout: the workout editor opens over the chat with the card's rows.
    var onEdit: (ChatAction) -> Void = { _ in }
    @State private var editing = false
    @State private var page = false

    private var payload: Binding<ChatActionPayload> { Binding { edited ?? action.payload } set: { edited = $0 } }

    var body: some View {
        if let t = ChatActionText(action, payload: payload.wrappedValue, now: now) {
            let paged = t.kind == .recipe || t.kind == .menu
            let workout = t.kind == .customWorkout
            ChatCardFrame(art: ChatActionLook.art(t), title: t.title, hue: ChatActionLook.hue(t.kind), confirm: t.confirm,
                          busy: busy, problem: problem, online: online, editing: paged || workout || t.kind == .rutin || t.kind == .questions ? nil : $editing,
                          writable: t.writable,
                          second: paged ? ("Megnézem", { page = true }) : workout ? ("Módosítom", { onEdit(action) }) : nil,
                          wide: t.kind == .rutin || t.kind == .questions,
                          onConfirm: confirm, onDismiss: { onDismiss([action]) }) {
                VStack(alignment: .leading, spacing: 14) {
                    switch t.kind {
                    case .habit: HabitFace(text: t, editing: editing, payload: payload)
                    case .experiment: ExperimentFace(text: t, editing: editing, payload: payload)
                    case .recipe: RecipeFace(text: t)
                    case .menu: MenuFace(text: t, busy: busy || !online) { onSay("Kérek másik heti menüt.") }
                    case .rutin: RutinFace(text: t)
                    case .customWorkout: WorkoutFace(text: t)
                    case .questions: QuestionsFace(text: t, payload: payload)
                    default: EmptyView()
                    }
                }
            }
            .sheet(isPresented: $page) {
                ChatPlanPage(action: action, now: now, payload: payload, online: online) { page = false; confirm() }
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

private struct PlanValue: View {
    let words: String
    var changed = false
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if changed { ChangedTag() }
            Text(words).font(.title2.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                .contentTransition(.numericText())
        }
    }
}

/// „Mikor   reggeli kávé után"
private struct PlanRow: View {
    let label: String
    let value: String
    var changed = false
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        layout {
            Text(label).font(.subheadline).foregroundStyle(VK.ink2)
                .frame(width: typeSize.isAccessibilitySize ? nil : 84, alignment: .leading)
            Text(value).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            if changed { ChangedTag() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct PlanField: View {
    let label: String
    let key: String
    @Binding var payload: ChatActionPayload
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
            TextField(label, text: Binding { payload[key]?.text ?? "" } set: { payload[key] = .string($0) }, axis: .vertical)
                .font(.body).foregroundStyle(VK.ink).lineLimit(1...4)
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.track))
                .accessibilityLabel(label)
        }
    }
}

/// The energy split and its three numbers.
private struct PlanMacros: View {
    let protein, carbs, fat: Double
    var body: some View {
        let total = max(1, protein * 4 + carbs * 4 + fat * 9)
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { g in
                HStack(spacing: 3) {
                    Capsule().fill(VK.protein).frame(width: max(6, (g.size.width - 6) * protein * 4 / total))
                    Capsule().fill(VK.carbs).frame(width: max(6, (g.size.width - 6) * carbs * 4 / total))
                    Capsule().fill(VK.fat)
                }
            }
            .frame(height: 10).accessibilityHidden(true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { parts }
                VStack(alignment: .leading, spacing: 4) { parts }
            }
        }
        .accessibilityElement(children: .combine)
    }
    @ViewBuilder private var parts: some View {
        part("fehérje", protein, VK.protein); part("szénhidrát", carbs, VK.carbs); part("zsír", fat, VK.fat)
    }
    private func part(_ n: String, _ v: Double, _ c: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 7, height: 7)
            Text("\(Int(v.rounded())) g \(n)").font(.caption.weight(.medium)).foregroundStyle(VK.ink2).fixedSize()
        }
    }
}

// MARK: - Habit

private struct HabitFace: View {
    let text: ChatActionText
    let editing: Bool
    @Binding var payload: ChatActionPayload

    var body: some View {
        if editing {
            PlanField(label: "Mi legyen a szokás?", key: "title", payload: $payload)
            PlanField(label: "Mikor, mi után?", key: "anchorCopy", payload: $payload)
            VStack(alignment: .leading, spacing: 8) {
                Text("Hová kerüljön?").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                RTWrap(spacing: 8) {
                    ForEach(chains, id: \.key) { c in
                        let on = text.text("chainKey") == c.key
                        Button {
                            payload["chainKey"] = .string(c.key); payload["chainTitle"] = .string(c.title)
                        } label: {
                            Text(c.full ? c.title + " · tele van" : c.title).font(.subheadline.weight(.semibold))
                                .foregroundStyle(on ? VK.ground : c.full ? VK.ink3 : VK.ink)
                                .padding(.horizontal, 14).frame(minHeight: 44)
                                .background(Capsule().fill(on ? AnyShapeStyle(VK.ink) : AnyShapeStyle(VK.track)))
                        }
                        .buttonStyle(PCPlain()).disabled(c.full).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
        } else {
            PlanValue(words: text.value, changed: text.changed("title"))
            VStack(alignment: .leading, spacing: 10) {
                if let when = text.text("anchorCopy") { PlanRow(label: "Mikor", value: when, changed: text.changed("anchorCopy")) }
                if let chain = text.text("chainTitle") { PlanRow(label: "Hová", value: chain, changed: text.changed("chainKey")) }
                if let why = text.text("why") { PlanRow(label: "Miért", value: why, changed: text.changed("why")) }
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

private struct ExperimentFace: View {
    let text: ChatActionText
    let editing: Bool
    @Binding var payload: ChatActionPayload

    var body: some View {
        let n = text.whole("lengthDays") ?? 14
        if editing {
            PlanField(label: "Mit próbálsz ki?", key: "title", payload: $payload)
        } else {
            PlanValue(words: text.value, changed: text.changed("title"))
        }
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(n) nap").font(.headline).foregroundStyle(VK.ink).contentTransition(.numericText())
                Spacer(minLength: 8)
                if text.changed("lengthDays") { ChangedTag() }
                Text(text.span).font(.footnote).foregroundStyle(VK.ink2)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 14), spacing: 5) {
                ForEach(0..<n, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 4, style: .continuous).fill(i == 0 ? VK.alvas : VK.alvas.opacity(0.3)).frame(height: 14)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        if editing {
            VKStepper(label: "Hossz", value: "\(n) nap", onDown: { payload["lengthDays"] = .number(Double(max(7, n - 1))) },
                      onUp: { payload["lengthDays"] = .number(Double(min(28, n + 1))) })
        } else if let watch = text.text("watch") {
            PlanRow(label: "Mit figyelek", value: watch)
        }
    }
}

// MARK: - Recipe

private struct RecipeFace: View {
    let text: ChatActionText
    var body: some View {
        let per = Double(text.servings)
        PlanValue(words: text.value, changed: text.changed("name"))
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("kb.").font(.title3.weight(.medium)).foregroundStyle(VK.ink2)
            Text("\(Int((text.kcal / per).rounded()))").font(.system(.largeTitle, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
                .contentTransition(.numericText())
            Text("kcal egy adag").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
        }
        .accessibilityElement(children: .combine)
        PlanMacros(protein: text.protein / per, carbs: text.carbs / per, fat: text.fat / per)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(text.foods.prefix(5)) { f in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(f.name).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    if text.changed("item:" + f.name) { ChangedTag() }
                    Spacer(minLength: 8)
                    Text(f.amountText).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                }
                .accessibilityElement(children: .combine)
            }
            let more = text.foods.count - 5
            Text([more > 0 ? "és még \(more) hozzávaló" : nil, "\(text.servings) adag", "\(text.steps.count) lépés"]
                .compactMap(\.self).joined(separator: " · ")).font(.footnote).foregroundStyle(VK.ink2)
        }
    }
}

// MARK: - Own workout (mezo-r36n9.449)

private struct WorkoutFace: View {
    let text: ChatActionText
    var body: some View {
        let rows = text.workoutRows
        PlanValue(words: text.value, changed: text.changed("name"))
        Text(["\(rows.count) gyakorlat", text.workoutMinutes.map { "kb. \($0) perc" }].compactMap(\.self).joined(separator: " · "))
            .font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
        VStack(alignment: .leading, spacing: 9) {
            ForEach(rows.prefix(8)) { r in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text(r.name).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                            if r.changed { ChangedTag() }
                        }
                        let sub = [r.weight, r.reserve].compactMap(\.self).joined(separator: " · ")
                        if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(VK.ink2) }
                        if r.technique != nil || r.challenge {
                            HStack(spacing: 6) {
                                if let tech = r.technique { WorkoutTag(words: "Utolsó: " + tech) }
                                if r.challenge { WorkoutTag(words: "Kihívás") }
                            }
                        }
                    }
                    Spacer(minLength: 8)
                    Text(r.sets).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
            if rows.count > 8 { Text("és még \(rows.count - 8) gyakorlat").font(.footnote).foregroundStyle(VK.ink2) }
        }
        if let style = text.workoutStyle {
            Text("Ismétlés, tartalék és technika: ahogy az app ajánlja (\(style.lowercased()) edzésmód)")
                .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        if let replaced = text.replacedWorkout {
            HStack(spacing: 8) {
                Image(systemName: "arrow.uturn.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2).accessibilityHidden(true)
                Text("\(replaced) mára kimarad").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

private struct WorkoutTag: View {
    let words: String
    var body: some View {
        Text(words).font(.caption.weight(.semibold)).foregroundStyle(VKHue.terheles.text)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(VKHue.terheles.text.opacity(0.14)))
    }
}

// MARK: - Questions before a plan (mezo-r36n9.449)

private struct QuestionsFace: View {
    let text: ChatActionText
    @Binding var payload: ChatActionPayload
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(text.questions) { q in
                VStack(alignment: .leading, spacing: 9) {
                    Text(q.text).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    NKFlowRow(spacing: 8, rowSpacing: 8) {
                        ForEach(q.options) { o in
                            VKChip(o.label, on: q.answer == o.id) {
                                payload = ChatActionText.answering(payload, question: q.id, option: o.id)
                            }
                            .accessibilityAddTraits(q.answer == o.id ? .isSelected : [])
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Weekly menu

private struct MenuFace: View {
    let text: ChatActionText
    let busy: Bool
    let onAnother: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            ForEach(text.menuDays) { d in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(d.short).font(.subheadline.weight(.bold)).foregroundStyle(VKHue.kaja.strong).frame(minWidth: 32, alignment: .leading)
                    Text(d.main).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if d.meals.contains(where: \.changed) { ChangedTag() }
                }
                .accessibilityElement(children: .ignore).accessibilityLabel(d.name + ": " + d.main)
            }
        }
        let foot = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        foot {
            Text("\(text.whole("shoppingCount") ?? 0) tétel kerül a bevásárlólistára").font(.footnote).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            Button("Kérek másikat", action: onAnother).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
                .buttonStyle(PCPlain()).frame(minHeight: 44).disabled(busy)
        }
    }
}

// MARK: - Rutin

private struct RutinFace: View {
    let text: ChatActionText
    var body: some View {
        let gym = text.weekdays("gymDays"), sport = text.weekdays("sportDays")
        PlanValue(words: text.rutinGoal, changed: text.changed("targetWeightKg"))
        HStack(spacing: 6) {
            ForEach(Array(["H", "K", "Sze", "Cs", "P", "Szo", "V"].enumerated()), id: \.offset) { i, short in
                VStack(spacing: 6) {
                    Text(short).font(.caption2.weight(.semibold)).foregroundStyle(gym.contains(i) ? VK.ink : VK.ink3)
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(gym.contains(i) ? AnyShapeStyle(LinearGradient(colors: [VK.terheles2, VK.terheles], startPoint: .top, endPoint: .bottom))
                                                  : AnyShapeStyle(VK.track))
                        if gym.contains(i) { Image("kaja-edzes-barbell").resizable().scaledToFit().padding(7) }
                        else if sport.contains(i) { Image("kaja-ikon-ball").resizable().scaledToFit().padding(10) }
                    }
                    .frame(height: 44)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore).accessibilityLabel("\(gym.count) edzésnap és \(sport.count) sportnap egy héten")
        VStack(alignment: .leading, spacing: 10) {
            PlanRow(label: "Hossz", value: "\(text.whole("weeks") ?? 8) hét, " + text.dates(text.text("startDate"), days: (text.whole("weeks") ?? 8) * 7), changed: text.changed("weeks"))
            if let k = text.whole("kcal") { PlanRow(label: "Étel", value: "kb. \(k) kcal naponta", changed: text.changed("kcal")) }
            if let s = text.whole("sleepMinutes") {
                PlanRow(label: "Alvás", value: s % 60 == 0 ? "\(s / 60) óra" : "\(s / 60) óra \(s % 60) perc", changed: text.changed("sleepMinutes"))
            }
            if let g = text.text("guess") { PlanRow(label: "Javaslatom", value: g) }
        }
        Text("Még semmi nem indul el. A végigvezetőben minden lépést átnézhetsz, és ott fogadod el.")
            .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - A recipe or a week on its own page

/// The Porcelán plan card opens its own `PChatPlanPage` (row 3b).
struct ChatPlanPage: View {
    let action: ChatAction
    let now: Date
    @Binding var payload: ChatActionPayload
    let online: Bool
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let t = ChatActionText(action, payload: payload, now: now) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top, spacing: 12) {
                        Text(t.kind == .recipe ? t.value : "Heti menü").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 0)
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                                .frame(width: 44, height: 44).background(Circle().fill(VK.track))
                        }
                        .buttonStyle(PCPlain()).accessibilityLabel("Bezárom")
                    }
                    if t.kind == .recipe { recipe(t) } else { week(t) }
                }
                .padding(20)
            }
            .background(VK.ground.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                VKButton(t.confirm, action: onConfirm).disabled(!online).padding(.horizontal, 20).padding(.vertical, 10)
                    .background(VK.ground)
            }
            .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
    }

    // MARK: Recipe

    @ViewBuilder private func recipe(_ t: ChatActionText) -> some View {
        let per = Double(t.servings)
        box {
            Text("kb. \(Int((t.kcal / per).rounded())) kcal egy adag").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                .contentTransition(.numericText())
            PlanMacros(protein: t.protein / per, carbs: t.carbs / per, fat: t.fat / per)
            VKStepper(label: "Adag", value: "\(t.servings)", onDown: { servings(t, -1) }, onUp: { servings(t, 1) })
        }
        head("Hozzávalók")
        VStack(spacing: 8) {
            ForEach(t.foods) { f in
                VKStepper(label: f.name + (t.changed("item:" + f.name) ? " · változott" : ""), value: f.amountText, onDown: {
                    // below one step the ingredient leaves the recipe
                    payload = f.amount - f.step > 0 ? ChatActionText.setting(payload, food: f.id, amount: f.amount - f.step)
                        : ChatActionText.removing(payload, food: f.id)
                }, onUp: { payload = ChatActionText.setting(payload, food: f.id, amount: f.amount + f.step) })
            }
        }
        head("Így készül")
        ForEach(Array(t.steps.enumerated()), id: \.offset) { i, s in
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("\(i + 1)").font(.title3.weight(.bold)).foregroundStyle(VKHue.kaja.strong).frame(minWidth: 22, alignment: .leading)
                Text(s).font(.body).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// The amounts follow the servings, so one serving stays what it was.
    private func servings(_ t: ChatActionText, _ by: Int) {
        if let next = Self.scaled(payload, servings: t.servings, by: by) { payload = next }
    }

    /// The pure step behind the servings stepper, shared with the Porcelán `PChatPlanPage`: nil when nothing changes.
    static func scaled(_ payload: ChatActionPayload, servings: Int, by: Int) -> ChatActionPayload? {
        let next = min(12, max(1, servings + by))
        guard next != servings, let items = payload["items"]?.list else { return nil }
        var p = payload
        let ratio = Double(next) / Double(servings)
        p["items"] = .list(items.map { v in
            guard var o = v.object, let a = o["amount"]?.number else { return v }
            o["amount"] = .number((a * ratio * 100).rounded() / 100)
            return .object(o)
        })
        p["servings"] = .number(Double(next))
        return p
    }

    // MARK: Week

    @ViewBuilder private func week(_ t: ChatActionText) -> some View {
        Text(t.dates(t.text("weekStart"), days: 7)).font(.headline).foregroundStyle(VK.ink)
        Text("A jóváhagyás után kerül a napi tervedbe, és elkészül a bevásárlólista \(t.whole("shoppingCount") ?? 0) tétellel.")
            .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        ForEach(t.menuDays) { d in
            box {
                HStack(alignment: .firstTextBaseline) {
                    Text(d.name).font(.headline).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Text("kb. \(d.kcal) kcal").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                }
                ForEach(d.meals) { m in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(m.slot).font(.caption.weight(.medium)).foregroundStyle(VK.ink2)
                            Text(m.name).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        }
                        if m.changed { ChangedTag() }
                        Spacer(minLength: 8)
                        Text("\(m.kcal)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink2)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func head(_ s: String) -> some View {
        Text(s).font(.title3.weight(.bold)).foregroundStyle(VK.ink).padding(.top, 6).accessibilityAddTraits(.isHeader)
    }
    private func box(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12, content: content).frame(maxWidth: .infinity, alignment: .leading)
            .padding(16).background { VKCardBackground(radius: 20) }
    }
}
