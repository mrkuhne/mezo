import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Étel: what he does not eat with his daily targets, and the supplements

/// Chips that wrap, for a list of names.
struct PRVNameChips: View {
    let items: [(key: String, name: String)]
    let on: (String) -> Bool
    let toggle: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) { ForEach(items.indices, id: \.self) { chip($0) } }
        } else {
            RTFlow(items: items.map(\.key)) { chip($0) }
        }
    }
    /// A long product name is cut, so its chip never runs off the page; VoiceOver reads it whole.
    private func chip(_ i: Int) -> some View {
        let n = items[i].name
        return PCChip(n.count > 32 ? n.prefix(31).trimmingCharacters(in: .whitespaces) + "…" : n, selected: on(items[i].key)) { toggle(items[i].key) }
            .accessibilityLabel(n)
    }
}

/// A read that failed: what is missing and why it does not stop him, with „Újra".
struct PRVUnreached: View {
    let title: String
    let line: String
    let again: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(PCFont.tile).foregroundStyle(PC.ink)
            Text(line).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            PCSecondaryButton("Újra", action: again)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background { PCRaised(radius: PC.tileRadius) }
    }
}

/// A row that opens a page of its own.
struct PRVDoor: View {
    let symbol: String
    let title: String
    var line: String?
    var enabled = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                PCGlyphSeat(symbol, hue: .food, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                    if let line {
                        Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
            }
            .padding(16)
            .background { PCRaised(radius: 24) }
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .opacity(enabled ? 1 : 0.5)
        }
        .buttonStyle(PCPress(tick: false))
        .disabled(!enabled)
    }
}

/// 15 · „Mit nem eszel?" The foods he avoids; his daily targets and limits behind one door.
struct PRVCelok: View {
    @Environment(RTModel.self) private var d
    @State private var goals = false

    var body: some View {
        PRVStep(step: .celok, title: "Mit nem eszel?", why: "A menü és a receptek ezt kerülik.") {
            PRVNameChips(items: RutinFood.offered.map { ($0, RTModel.sensitivityNames[$0] ?? $0) }, on: { d.excluded.contains($0) }) { key in
                var next = d.excluded
                if next.contains(key) { next.remove(key) } else { next.insert(key) }
                d.excluded = next
            }
            if !d.otherSensitivities.isEmpty {
                Text("Ezeket is kerülöd: \(d.otherSensitivities.joined(separator: ", ")). Az Étel beállításaiban módosíthatod.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if !d.goalLines.isEmpty {
                PRVDoor(symbol: "target", title: "Napi célok és korlátok",
                        line: d.goalsChanged == 0 ? "Rost, vitaminok, cukor, só: minden az ajánlott értéken" : "\(d.goalsChanged) értéket átírtál") { goals = true }
            } else if d.foodNet == .loading || d.foodNet == .idle {
                PCBone(height: 74, radius: 24).accessibilityLabel("Töltöm a céljaidat")
            } else {
                PRVUnreached(title: "A napi célokat most nem érem el",
                             line: "Addig maradnak, ahogy vannak. Később az Étel oldalon is átírhatod őket.") { Task { await d.loadFood() } }
            }
        }
        .sheet(isPresented: $goals) { PRVGoalsSheet().environment(d).pcSheetStyle([.large]) }
    }
}

/// His daily targets (at least) and limits (at most): each with its amount to step, the recommended value marked on the bar.
struct PRVGoalsSheet: View {
    @Environment(RTModel.self) private var d
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PCSheetPage("Napi célok", onClose: { dismiss() }) {
            group("Legalább ennyi", limit: false)
            group("Legfeljebb ennyi", limit: true)
            if d.goalsChanged > 0 { PCSecondaryButton("Vissza az ajánlottra") { d.resetGoals() } }
            Text("\(d.whoLine.isEmpty ? "" : "Rád szabva: \(d.whoLine.replacingOccurrences(of: " · ", with: ", ")). ")EFSA: az Európai Élelmiszerbiztonsági Hatóság ajánlása. WHO: az Egészségügyi Világszervezet felső korlátai. Ami mögött nincs ilyen ajánlás, azt nem állítom be helyetted.")
                .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        } foot: {
            PCStepFoot("Kész") { dismiss() }
        }
    }

    private func group(_ title: String, limit: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PRVGroupHead(title: title)
            VStack(spacing: 0) {
                ForEach(Array(d.goalLines.filter { $0.limit == limit }.enumerated()), id: \.element.id) { i, g in
                    if i > 0 { PCRule(inset: 16) }
                    row(g)
                }
            }
            .padding(.vertical, 4)
            .background { PCRaised(radius: PC.tileRadius) }
        }
    }

    /// The group's head already says „legalább ennyi".
    private func why(_ g: RTGoalLine) -> String { g.why.replacingOccurrences(of: "legalább ennyi: ", with: "") }
    private func fmt(_ v: Double, _ g: RTGoalLine) -> String { (g.step < 1 ? rtDec(v) : rtNum(v)) + "\u{00A0}" + g.unit }

    private func row(_ g: RTGoalLine) -> some View {
        let v = d.goalValue(g.key), rec = d.goalReference(g.key), same = abs(v - rec) < 0.0001
        let top = max(g.max, rec * 1.2, v)
        let down = { d.setGoal(g.key, max(0, v - g.step)) }, up = { d.setGoal(g.key, min(top, v + g.step)) }
        return VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { name(g); Spacer(minLength: 6); amount(fmt(v, g), down, up) }
                VStack(alignment: .leading, spacing: 6) { name(g); amount(fmt(v, g), down, up) }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(PC.well)
                    Capsule().fill((g.limit ? PCHue.load : PCHue.recovery).strong).frame(width: max(6, geo.size.width * v / top))
                    Capsule().fill(PC.ink).frame(width: 3, height: 14).offset(x: min(geo.size.width - 3, geo.size.width * rec / top))
                }
            }
            .frame(height: 8)
            Text(same ? why(g) : "ajánlott: \(fmt(rec, g))").font(PCFont.footnote).foregroundStyle(same ? PC.ink2 : PCHue.food.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(g.name), \(g.limit ? "legfeljebb" : "legalább") \(fmt(v, g)). \(same ? why(g) : "Ajánlott: \(fmt(rec, g))"). Forrás: \(g.source)")
        .accessibilityAdjustableAction { a in
            switch a { case .increment: up(); case .decrement: down(); default: break }
        }
    }
    private func name(_ g: RTGoalLine) -> some View {
        HStack(spacing: 8) { Text(g.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink); PCStatusPill(g.source, hue: .neutral) }
    }
    private func amount(_ text: String, _ down: @escaping () -> Void, _ up: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            PCRoundButton("minus", label: "Kevesebb", size: 36, action: down)
            Text(text).font(PCFont.number(18, .semibold, relativeTo: .body)).foregroundStyle(PC.ink).frame(minWidth: 72)
                .lineLimit(1).minimumScaleFactor(0.7).contentTransition(.numericText())
            PCRoundButton("plus", label: "Több", size: 36, action: up)
        }
    }
}

/// 16 · „Mit szedsz mellé?" Four that have evidence behind them, each its own card, and his own ones.
struct PRVKiegeszitok: View {
    @Environment(RTModel.self) private var d
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var why = false
    @State private var adding = false

    var body: some View {
        PRVStep(step: .kiegeszitok, title: "Mit szedsz mellé?") {
            VStack(spacing: 10) {
                ForEach(RutinSupplementKind.all, id: \.key) { card($0) }
                ForEach(d.ownSupplements, id: \.key) { own($0) }
                PRVDoor(symbol: "pills.fill", title: "Saját kiegészítő", line: "Amit ezeken felül szedsz") { adding = true }
            }
            PCSecondaryButton("Miért pont ezek?") { why = true }
        }
        .sheet(isPresented: $why) { PRVSuppWhySheet().pcSheetStyle([.large]) }
        .sheet(isPresented: $adding) { PRVOwnSuppSheet().environment(d).pcSheetStyle([.medium, .large]) }
    }

    private static let symbols = ["creatine": "bolt.fill", "vitd": "sun.max.fill", "omega3": "drop.fill", "caffeine": "cup.and.saucer.fill"]

    @ViewBuilder private func card(_ kind: RutinSupplementKind) -> some View {
        let s = d.supplement(kind.key), text = RTSuppText.all[kind.key]
        let amount = s.gramsPerDay ?? kind.standard
        VStack(spacing: 0) {
            PCSwitchRow(text?.name ?? kind.key, line: text?.what, symbol: Self.symbols[kind.key], isOn: Binding(
                get: { s.on }, set: { on in var n = s; n.on = on; n.gramsPerDay = amount; d.setSupplement(n) }))
            if s.on {
                VStack(alignment: .leading, spacing: 12) {
                    amountRow(kind, s, amount)
                    if PRVLines.doses(kind, amount: amount, meals: d.mealPlan.map(\.name)).count > 1 { doses(kind, amount) }
                }
                .padding(.horizontal, 16).padding(.bottom, 16).padding(.top, 2)
                .transition(.opacity)
            }
        }
        .padding(.vertical, 4)
        .background { PCRaised(radius: 24) }
        .animation(PCMotion.component, value: s.on)
    }

    private func amountRow(_ kind: RutinSupplementKind, _ s: RutinSupplement, _ amount: Double) -> some View {
        let down = { var n = s; n.gramsPerDay = max(kind.min, amount - kind.step); d.setSupplement(n) }
        let up = { var n = s; n.gramsPerDay = min(kind.max, amount + kind.step); d.setSupplement(n) }
        let l = PRVLines.doses(kind, amount: amount, meals: d.mealPlan.map(\.name))
        let when = l.count == 1 ? "Naponta, \(l[0].at)" : "Naponta"
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            Text(when).font(PCFont.bodyStrong).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                PCRoundButton("minus", label: "Kevesebb", size: 40, action: down)
                Text("\(rtNum(amount)) \(kind.unit)").font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                    .frame(minWidth: 84).lineLimit(1).minimumScaleFactor(0.7).contentTransition(.numericText())
                PCRoundButton("plus", label: "Több", size: 40, action: up)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(when): \(rtNum(amount)) \(kind.unit)")
        .accessibilityAdjustableAction { a in
            switch a { case .increment: up(); case .decrement: down(); default: break }
        }
    }

    private func doses(_ kind: RutinSupplementKind, _ amount: Double) -> some View {
        let l = PRVLines.doses(kind, amount: amount, meals: d.mealPlan.map(\.name))
        return VStack(alignment: .leading, spacing: 8) {
            RTFlow(items: l.map(\.at)) { i in
                HStack(spacing: 6) {
                    Text(l[i].amount).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text(l[i].at).font(PCFont.footnote).foregroundStyle(PCHue.food.text)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Capsule().fill(PCHue.food.soft))
            }
            Text("Egyszerre legfeljebb \(rtNum(kind.cap)) \(kind.unit): így kíméli a gyomrod.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func own(_ s: RutinSupplement) -> some View {
        HStack(spacing: 14) {
            PCGlyphSeat("pills.fill", hue: .food, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(String(s.key.dropFirst(4))).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(s.dose.map { "A sajátod, \($0)" } ?? "A sajátod").font(PCFont.footnote).foregroundStyle(PC.ink2)
            }
            Spacer(minLength: 6)
            PCRoundButton("trash", label: "Törlöm: \(s.key.dropFirst(4))", size: 40) { d.draft.supplements.removeAll { $0.key == s.key } }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background { PCRaised(radius: 24) }
        .accessibilityElement(children: .contain)
    }
}

/// What stands behind the four, each with its source; and why there are no more.
struct PRVSuppWhySheet: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        PCSheetPage("Miért pont ezek?", onClose: { dismiss() }) {
            Text("Csak az került ide, ami mögött erős kutatás vagy hatósági ajánlás áll. A legtöbb más kiegészítőnél egészséges, jól étkező embernél nincs meggyőző bizonyíték.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            ForEach(RutinSupplementKind.all, id: \.key) { kind in
                if let t = RTSuppText.all[kind.key] {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(t.name).font(PCFont.tile).foregroundStyle(PC.ink)
                        Text(t.evidence).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        PCStatusPill(t.source.replacingOccurrences(of: " · ", with: ", "), hue: .neutral)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background { PCRaised(radius: 24) }
                    .accessibilityElement(children: .combine)
                }
            }
        } foot: {
            PCStepFoot("Értem") { dismiss() }
        }
    }
}

/// His own supplement: a name and, if he wants, a dose.
struct PRVOwnSuppSheet: View {
    @Environment(RTModel.self) private var d
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var dose = ""
    @FocusState private var onDose: Bool

    var body: some View {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        PCSheetPage("Saját kiegészítő", onClose: { dismiss() }) {
            PCFieldTray {
                PCField("Neve", text: $name, prompt: "például magnézium") { onDose = true }
                PCField("Adagja", text: $dose, prompt: "például 1 kapszula", last: true) { if !clean.isEmpty { add(clean) } }
                    .focused($onDose)
            }
        } foot: {
            PCStepFoot("Hozzáadom", disabled: clean.isEmpty) { add(clean) }
        }
    }
    private func add(_ clean: String) {
        let amount = dose.trimmingCharacters(in: .whitespacesAndNewlines)
        d.setSupplement(RutinSupplement(key: "own:" + clean, on: true, dose: amount.isEmpty ? nil : amount))
        dismiss()
    }
}
