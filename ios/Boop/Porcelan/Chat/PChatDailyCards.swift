import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 3 · the everyday cards (`mezo-r36n9.421.19`)
//
// Several ticks on one card, a supplement, a food setting, a correction, a deletion, in the Porcelán card frame.
// Mirrors `ChatDailyCard` and its faces one to one (the same confirm, the same „Biztosan leveszed?" question).

struct PChatDailyCard: View {
    let action: ChatAction
    let now: Date
    let busy: Bool
    let problem: ChatActionProblem?
    let online: Bool
    @Binding var edited: ChatActionPayload?
    let onConfirm: ([ChatAction], [String: ChatActionPayload]) -> Void
    let onDismiss: ([ChatAction]) -> Void
    @State private var editing = false
    @State private var asking = false

    private var payload: Binding<ChatActionPayload> { Binding { edited ?? action.payload } set: { edited = $0 } }

    var body: some View {
        if let t = ChatActionText(action, payload: payload.wrappedValue, now: now) {
            let weakens = t.payload["weakens"] == .bool(true)
            let away = t.kind == .remove || t.kind == .supplement && t.text("action") == "remove"
            PChatCardFrame(symbol: PChatLook.symbol(t), title: t.title, hue: PChatLook.hue(t.kind), confirm: t.confirm,
                           busy: busy, problem: problem, online: online,
                           editing: t.kind == .supplement && !away ? $editing : nil,
                           writable: t.writable, wide: t.kind == .tick || weakens, destructive: away,
                           onConfirm: { if weakens { asking = true } else { confirm() } },
                           onDismiss: { onDismiss([action]) }) {
                VStack(alignment: .leading, spacing: 14) {
                    switch t.kind {
                    case .tick: PTickFace(text: t, payload: payload)
                    case .supplement: PSupplementFace(text: t, editing: editing, away: away, payload: payload)
                    case .foodSettings, .fix: PChangeFace(text: t)
                    case .remove: PRemoveFace(text: t)
                    default: EmptyView()
                    }
                    if let w = t.text("warning") { PDailyWarning(words: w) }
                }
            }
            .alert(t.text("ask") ?? "Biztosan leveszed?", isPresented: $asking) {
                Button("Leveszem", role: .destructive) { confirm() }
                Button("Mégse", role: .cancel) {}
            } message: {
                Text(t.text("warning") ?? "")
            }
            #if DEBUG
            .onAppear { if UserDefaults.standard.bool(forKey: "chatCardEdit") { if weakens { asking = true } else { editing = true } } }
            #endif
        }
    }

    private func confirm() { editing = false; onConfirm([action], edited.map { [action.id: $0] } ?? [:]) }
}

/// What he should know before the tap: a pressed-in line with a small drawn warning mark.
private struct PDailyWarning: View {
    let words: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(PCHue.load.text).accessibilityHidden(true)
            Text(words).font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background { PCPressed(radius: 14, tint: .load) }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Ticks

private struct PTickFace: View {
    let text: ChatActionText
    @Binding var payload: ChatActionPayload
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(text.ticks.enumerated()), id: \.element.id) { i, r in
                let on = r.on && !r.done
                if i > 0 { PCRule(inset: 54) }
                Button {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) { payload = ChatActionText.toggling(payload, tick: r.id) }
                } label: {
                    HStack(spacing: 12) {
                        PCSymbol(symbol(r.kind), quiet: !on).font(.title3).saturation(on ? 1 : 0).opacity(on ? 1 : 0.55)
                            .frame(width: 30).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(r.name).font(PCFont.bodyStrong).foregroundStyle(on ? PC.ink : PC.ink2)
                            if let sub = r.done ? "Már megvolt" : r.sub {
                                Text(sub).font(PCFont.footnote).foregroundStyle(PC.ink3)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Image(systemName: r.done || on ? "checkmark.circle.fill" : "circle").font(.title2)
                            .foregroundStyle(r.done ? PC.ink3 : on ? PC.better : PC.ink3)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 54).contentShape(Rectangle())
                }
                .buttonStyle(.plain).disabled(r.done)
                .accessibilityLabel(r.name + ((r.done ? "már megvolt" : r.sub).map { ", " + $0 } ?? ""))
                .accessibilityValue(r.done ? "" : on ? "kipipálom" : "kihagyom")
            }
        }
        .background { PCPressed(radius: 20) }
        .sensoryFeedback(.selection, trigger: payload)
    }

    private func symbol(_ kind: String) -> String {
        switch kind { case "supplement": "pills.fill"; case "shopping": "basket.fill"; default: "checklist" }
    }
}

// MARK: - Supplement

private struct PSupplementFace: View {
    let text: ChatActionText
    let editing: Bool
    let away: Bool
    @Binding var payload: ChatActionPayload

    var body: some View {
        PChatBig(value: text.value, size: 24)
        if editing {
            PChatField(label: "Adag, ha szeretnéd", key: "dose", payload: $payload, titled: false, single: true, voice: "Adag")
            PChatChips(options: slots.map { ($0.key, $0.title) }, selected: text.text("slotKey")) { key in
                payload["slotKey"] = .string(key)
                payload["slotTitle"] = .string(slots.first { $0.key == key }?.title ?? "")
            }
        } else if !away {
            VStack(alignment: .leading, spacing: 12) {
                PChangeRow(label: "Mikor", from: text.text("fromSlotTitle"), to: text.text("slotTitle") ?? "")
                if let dose = text.text("dose") { PChangeRow(label: "Adag", from: text.text("fromDose"), to: dose) }
            }
        } else if let when = text.text("slotTitle") {
            Text([when, text.text("dose")].compactMap(\.self).joined(separator: " · ")).font(PCFont.body).foregroundStyle(PC.ink2)
        }
    }

    private var slots: [(key: String, title: String)] {
        (payload["slots"]?.list ?? []).compactMap { v in
            guard let o = v.object, let k = o["key"]?.text, let t = o["title"]?.text else { return nil }
            return (k, t)
        }
    }
}

// MARK: - What changes

/// „Étkezések naponta" over the old value struck through, a small drawn arrow, the new one.
private struct PChangeRow: View {
    let label: String
    let from: String?
    let to: String
    var body: some View {
        let old = from == to ? nil : from
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(PCFont.label).foregroundStyle(PC.ink3)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let old {
                        was(old)
                        Image(systemName: "arrow.right").font(.footnote.weight(.semibold)).foregroundStyle(PC.ink3)
                    }
                    now
                }
                VStack(alignment: .leading, spacing: 2) { if let old { was(old) }; now }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label + ": " + (old.map { $0 + " helyett " } ?? "") + to)
    }
    private func was(_ v: String) -> some View {
        Text(v).font(.body).foregroundStyle(PC.ink3).strikethrough().fixedSize(horizontal: false, vertical: true)
    }
    private var now: some View {
        Text(to).font(PCFont.display(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
    }
}

private struct PChangeFace: View {
    let text: ChatActionText
    var body: some View {
        if let what = text.text("name") {
            Text([what, text.date.map { _ in text.day }].compactMap(\.self).joined(separator: " · "))
                .font(PCFont.bodyStrong).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        }
        ForEach(text.changes) { PChangeRow(label: $0.label, from: $0.from, to: $0.to) }
        if let effect = text.text("effect") { PChatQuiet(effect) }
    }
}

// MARK: - Taking an entry away

private struct PRemoveFace: View {
    let text: ChatActionText
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(text.value).font(PCFont.display(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink).lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
            Text([ChatActionText.capital(text.day) + (text.time("time").map { " " + $0 } ?? ""), text.text("sub")]
                .compactMap(\.self).joined(separator: " · ")).font(PCFont.body).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
