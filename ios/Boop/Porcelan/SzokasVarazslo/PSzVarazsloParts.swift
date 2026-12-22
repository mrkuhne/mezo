import SwiftUI
import BoopCore
import BoopDesign

// The parts of the Porcelán habit wizard (row 29b). Raised = he can tap it, pressed in = picked, flat = text.

/// The clay icon of each choice of the wizard (the old glossy `art` names have no Porcelán picture).
enum PSzWizardIcons {
    static func anchor(_ o: SzOption, chain: SzChainView?, hue: SzHue) -> String {
        if o.key.hasPrefix("h:"), let h = chain?.habits.first(where: { "h:\($0.key)" == o.key }) { return h.pcSymbol(hue) }
        switch o.title {
        case "Felkeltem": return "sun.horizon.fill"
        case "Megittam a kávét": return "cup.and.saucer.fill"
        case "Fogat mostam": return "mouth.fill"
        case "Megvacsoráztam": return "fork.knife"
        case "Ágyba bújtam": return "bed.double.fill"
        default: return "pencil"                        // „Saját szavakkal": the drawn pencil, as every edit control
        }
    }

    static func idea(_ title: String, fallback: String = "sparkles") -> String {
        let t = title.lowercased()
        if t.contains("víz") || t.contains("vize") { return "drop.fill" }
        if t.contains("levegő") { return "lungs.fill" }
        if t.contains("fény") { return "sun.max.fill" }
        if t.contains("olvas") { return "book.pages.fill" }
        if t.contains("telefon") { return "iphone" }
        if t.contains("ruh") { return "tshirt.fill" }
        return fallback
    }

    static func cheer(_ key: String) -> String {
        switch key {
        case "Ökölrázás": return "hand.raised.fill"
        case "„Igen!”": return "bubble.left.fill"
        case "Mosoly a tükörbe": return "face.smiling.inverse"
        case "Mély levegő": return "lungs.fill"
        default: return "pencil"
        }
    }

    /// Time, effort, attention, fit — in the order of `SzChoices.effortQuestions`.
    static let effort = ["clock", "bolt.fill", "brain", "calendar"]

    static func metric(_ m: String) -> String {
        switch m {
        case "weight_logged_today": "scalemass.fill"
        case "training_done_today": "dumbbell.fill"
        case "breakfast_protein": "fork.knife"
        case "sleep_wake_window": "sun.horizon.fill"
        case "bedtime_next_day": "bed.double.fill"
        case "no_stim_after": "cup.and.saucer.fill"
        case "last_meal_before": "clock"
        case "intention_focus_set": "target"
        case "stim_intake_today": "mug.fill"
        default: "book.closed.fill"                       // napzárás, esti visszanézés
        }
    }
}

/// One chain to pick on the first step: its clay mark in the chain's own colour, its name, a bead per habit and an
/// open bead for the new one; „tele" when it is at the cap (one will rest). Locked while he edits a habit.
struct PSzChainTile: View {
    let chain: SzChainView
    let picked: Bool
    var locked = false
    let action: () -> Void

    var body: some View {
        let hue = PSz.hue(chain.hue)
        let full = chain.habits.count >= HabitChains.cap
        Button(action: action) {
            VStack(spacing: 10) {
                PCGlyphSeat(PSz.symbol(chain.hue), hue: hue, size: 56)
                Text(chain.title).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.center)
                HStack(spacing: 4) {
                    ForEach(0..<min(chain.habits.count, 6), id: \.self) { _ in Circle().fill(hue.strong).frame(width: 8, height: 8) }
                    Circle().strokeBorder(picked ? hue.strong : PC.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
                        .frame(width: 11, height: 11)
                }
                Text(full ? "tele, egy pihen" : "van hely").font(PCFont.footnote).foregroundStyle(full ? PC.worseText : PC.ink2)
            }
            .padding(.vertical, 18).padding(.horizontal, 10).frame(maxWidth: .infinity)
            .background { if picked { PCPressed(radius: 24) } else { PCRaised(radius: 24) } }
            .overlay(alignment: .topTrailing) { if picked { PSzPickedMark().padding(10) } }
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .opacity(locked && !picked ? 0.45 : 1)
        }
        .buttonStyle(PCPress(tick: false))
        .disabled(locked)
        .sensoryFeedback(.selection, trigger: picked)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(chain.title), \(chain.habits.count) szokás, \(full ? "tele, egy pihen" : "van hely")")
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
    }
}

/// The small filled tick a picked tile wears (as `PCChoiceTiles`).
struct PSzPickedMark: View {
    var body: some View {
        Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(PC.onAction)   // fixed, as its disc
            .frame(width: 22, height: 22).background(Circle().fill(PC.action)).accessibilityHidden(true)
    }
}

/// The act's own field: `PCField`'s look, but the words wrap (a longer act stays readable whole, as in the old wizard).
/// Return is „Tovább", never a line break in the habit's name.
struct PSzActField: View {
    @Binding var text: String
    let onReturn: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("A tett").font(PCFont.label).foregroundStyle(PC.ink3).accessibilityHidden(true)
            TextField("A tett", text: $text, prompt: Text("pl. kiiszom egy pohár vizet").foregroundStyle(PC.ink3.opacity(0.7)), axis: .vertical)
                .font(.system(.body)).foregroundStyle(PC.ink).tint(PC.action).submitLabel(.next)
                .frame(minHeight: 28).accessibilityLabel("A tett")
                .onSubmit(onReturn)
                .onChange(of: text) { _, s in   // a pasted line break
                    guard s.contains(where: \.isNewline) else { return }
                    text = s.split(whereSeparator: \.isNewline).joined(separator: " ")
                }
        }
        .padding(.horizontal, 18).padding(.vertical, 11)
    }
}

/// An idea that fills the act in one tap: a clay icon and the words, pressed in once it is the act.
struct PSzIdeaTile: View {
    let symbol: String
    let title: String
    let picked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                PCGlyphSeat(symbol, hue: picked ? .action : .neutral, size: 40)   // smaller: the clay lungs fall back to the drawn ones
                Text(title).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(10).frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .background { if picked { PCPressed(radius: 18) } else { PCRaised(radius: 18) } }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityLabel(title)
        .accessibilityHint("Ez lesz a tett")
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
    }
}

/// One of the four effort questions: its clay icon and the question, then three grades side by side, each with one to
/// three rising bars; the picked one pressed in, its bars in green, amber or red.
struct PSzEffortRow: View {
    let symbol: String
    let title: String
    let grades: [String]
    let picked: Int
    let onPick: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let tone: [Color] = [PC.better, PCHue.food.strong, PC.worse]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                PCGlyphSeat(symbol, size: 40)
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            }
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                ForEach(0..<3, id: \.self) { g in grade(g) }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .sensoryFeedback(.selection, trigger: picked)
    }

    private func grade(_ g: Int) -> some View {
        let on = picked == g
        return Button { onPick(g) } label: {
            VStack(spacing: 6) {
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(0..<3, id: \.self) { b in
                        Capsule().fill(b <= g ? (on ? Self.tone[g] : PC.ink3.opacity(0.55)) : PC.ink3.opacity(0.2))
                            .frame(width: 5, height: CGFloat(7 + b * 5))
                    }
                }
                .frame(height: 18, alignment: .bottom)
                Text(grades[g]).font(PCFont.label).foregroundStyle(on ? PC.ink : PC.ink2)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 9).padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 62)
            .background { if on { PCPressed(radius: 16) } else { PCRaised(radius: 16) } }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityLabel("\(title) \(grades[g])")
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

/// What ticks the habit from his data: a raised capsule with its clay icon, pressed in when picked.
struct PSzMetricChip: View {
    let symbol: String
    let name: String
    let picked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                PCGlyphSeat(symbol, hue: picked ? .action : .neutral, size: 28)
                Text(name).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink).lineLimit(2).minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            .padding(.leading, 6).padding(.trailing, 10).padding(.vertical, 6).frame(maxWidth: .infinity, minHeight: 44)
            .background { if picked { PCPressed(radius: 22) } else { PCRaised(radius: 22) } }
            .contentShape(Capsule())
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityLabel(name)
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
    }
}

/// The habit as one sentence on the last step, read-only in a well: „Miután …, … Ünneplésül: …".
struct PSzRecipe: View {
    let anchor: String?
    let act: String
    let cheer: String

    var sentence: String {
        let c = cheer.trimmingCharacters(in: .whitespaces)
        let a = act.trimmingCharacters(in: .whitespaces)
        var s = anchor.map { "Miután \($0), " } ?? ""
        s += a.isEmpty ? "…" : a
        s += "."
        if !c.isEmpty { s += " Ünneplésül: \(c.lowercased().hasPrefix("„") ? c : c.prefix(1).lowercased() + c.dropFirst())." }
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    var body: some View {
        PCWell {
            Text(sentence).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The chain as a rope on one tray, as on the Szokások page: a bead per habit, the new one (or the one he edits)
/// filled in the chain's colour with its word; when the chain is full a tap rests a habit (dimmed, „pihen").
struct PSzChainRope: View {
    let rules: SzWizardRules
    let mine: String
    let mineSymbol: String
    let onPark: (String) -> Void

    var body: some View {
        let hue = PSz.hue(rules.szHue)
        let all = rules.chain?.habits ?? []
        let draft = rules.draft
        VStack(alignment: .leading, spacing: 0) {
            if rules.editing {
                ForEach(Array(all.enumerated()), id: \.element.key) { i, h in
                    let me = h.defId == draft.editingDefId
                    bead(me ? mine : h.title, me ? mineSymbol : h.pcSymbol(rules.szHue), hue: hue, state: me ? .editing : .plain,
                         last: i == all.count - 1)
                }
            } else {
                let habits = all.filter { $0.defId != draft.editingDefId }
                ForEach(habits) { h in
                    let resting = draft.parkDefId == h.defId
                    let row = bead(h.title, h.pcSymbol(rules.szHue), hue: hue, state: resting ? .resting : .plain, last: false)
                    if rules.needsPark {
                        Button { onPark(h.defId) } label: { row }
                            .buttonStyle(.plain)
                            .accessibilityLabel(resting ? "\(h.title), pihen" : h.title)
                            .accessibilityHint("koppints, ha ez pihenjen")
                    } else {
                        row   // nothing to tap: a plain row, not a dimmed button
                    }
                }
                bead(mine, mineSymbol, hue: hue, state: .new, last: true)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background { PCRaised() }
    }

    enum State { case plain, resting, new, editing }

    private func bead(_ title: String, _ symbol: String, hue: PCHue, state: State, last: Bool) -> some View {
        let lit = state == .new || state == .editing
        return HStack(spacing: 12) {
            ZStack {
                if !last { Rectangle().fill(state == .resting ? PC.ink3.opacity(0.25) : hue.strong.opacity(0.5)).frame(width: 3).offset(y: 26) }
                Circle().fill(lit ? hue.strong : (state == .resting ? PC.ink3.opacity(0.18) : hue.soft)).frame(width: 40, height: 40)
                PCSymbol(symbol, size: 18).foregroundStyle(lit ? PC.onAction : hue.text)
                    .saturation(state == .resting ? 0 : 1).opacity(state == .resting ? 0.5 : 1)
            }
            .frame(width: 40, height: 54)
            .accessibilityHidden(true)
            Text(title).font(lit ? PCFont.bodyStrong : PCFont.body).foregroundStyle(state == .resting ? PC.ink3 : PC.ink)
                .strikethrough(state == .resting).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            if state != .plain {
                Text(state == .resting ? "pihen" : state == .editing ? "ezt írod át" : "új")
                    .font(PCFont.label).foregroundStyle(state == .resting ? PC.ink2 : PC.onAction)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(Capsule().fill(state == .resting ? PC.ink3.opacity(0.18) : hue.strong))
            }
        }
        .contentShape(Rectangle())
    }
}

/// The promise before „Vállalom": a raised row with a round tick that fills when he takes it on.
struct PSzVowRow: View {
    let line: String
    let vowed: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(vowed ? AnyShapeStyle(PC.action) : AnyShapeStyle(PC.well)).frame(width: 34, height: 34)
                    if vowed { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(PC.onAction) }
                    else { Circle().strokeBorder(PC.ink3.opacity(0.5), lineWidth: 1.5).frame(width: 34, height: 34) }
                }
                .accessibilityHidden(true)
                Text(line).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background { if vowed { PCPressed(radius: 24) } else { PCRaised(radius: 24) } }
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(PCPress(tick: false))
        .sensoryFeedback(.success, trigger: vowed) { _, on in on }
        .accessibilityLabel("Vállalom: \(line.prefix(1).lowercased() + line.dropFirst())")
        .accessibilityAddTraits(vowed ? [.isButton, .isSelected] : .isButton)
    }
}

#if DEBUG
/// Review stills only: `-pSzStep N` opens the wizard on that step, `-pSzVow YES` with the vow taken, `-pSzSample YES`
/// with sample answers (invented, never his data).
enum PSzVarazsloPreview {
    @MainActor static func apply(_ draft: inout HabitDraft, _ vowed: inout Bool) {
        let d = UserDefaults.standard
        if d.bool(forKey: "pSzSample") {
            if draft.act.isEmpty { draft.act = "kiiszom egy pohár vizet" }
            if draft.anchor == nil { draft.anchor = .moment("Megittam a kávét") }
            if draft.celebration.isEmpty { draft.celebration = "Ökölrázás" }
            draft.effort = [0, 1, 0, 0]
        }
        if d.integer(forKey: "pSzStep") > 0 { draft.step = d.integer(forKey: "pSzStep") }
        if d.bool(forKey: "pSzVow") { vowed = true }
    }
}
#endif

/// What the habit costs now, live above the four questions (the old floating gauge): one to three rising bars in
/// green, amber or red and the word.
struct PSzEffortVerdict: View {
    let level: Int
    private static let tone: [Color] = [PC.better, PCHue.food.strong, PC.worse]
    private static let words = ["Könnyű", "Közepes", "Nehéz"]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<3, id: \.self) { b in
                    Capsule().fill(b <= level ? Self.tone[level] : PC.ink3.opacity(0.2)).frame(width: 6, height: CGFloat(9 + b * 6))
                }
            }
            .frame(height: 22, alignment: .bottom)
            Text(Self.words[level]).font(PCFont.group).foregroundStyle(PC.ink).contentTransition(.interpolate)
            Text("ennyibe kerül most a szokás").font(PCFont.footnote).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(PCMotion.component, value: level)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Nehézség: \(Self.words[level])")
    }
}
