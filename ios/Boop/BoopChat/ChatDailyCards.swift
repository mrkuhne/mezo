import SwiftUI
import BoopCore
import BoopDesign

// The everyday cards (mezo-r36n9.417) that stand alone under an answer: several ticks on one card, a supplement, a food
// setting, a correction of an entry, a deletion. (Sport and pantry are small records: they share the daily card.)

extension ChatAction {
    var standsAlone: Bool {
        switch kind { case .tick, .supplement, .foodSettings, .fix, .remove: true; default: false }
    }
}

struct ChatDailyCard: View {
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
            ChatCardFrame(art: ChatActionLook.art(t), title: t.title, hue: ChatActionLook.hue(t.kind), confirm: t.confirm,
                          busy: busy, problem: problem, online: online,
                          editing: t.kind == .supplement && !away ? $editing : nil,
                          writable: t.writable, wide: t.kind == .tick || weakens, destructive: away,
                          onConfirm: { if weakens { asking = true } else { confirm() } },
                          onDismiss: { onDismiss([action]) }) {
                VStack(alignment: .leading, spacing: 14) {
                    switch t.kind {
                    case .tick: TickFace(text: t, payload: payload)
                    case .supplement: SupplementFace(text: t, editing: editing, away: away, payload: payload)
                    case .foodSettings, .fix: ChangeFace(text: t)
                    case .remove: RemoveFace(text: t)
                    default: EmptyView()
                    }
                    if let w = t.text("warning") { DailyWarning(words: w) }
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

/// What he should know before the tap.
private struct DailyWarning: View {
    let words: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(VKHue.terheles.text).accessibilityHidden(true)
            Text(words).font(.footnote.weight(.medium)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VK.terheles.opacity(0.14)))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Ticks

private struct TickFace: View {
    let text: ChatActionText
    @Binding var payload: ChatActionPayload
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 2) {
            ForEach(text.ticks) { r in
                let on = r.on && !r.done
                Button {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) { payload = ChatActionText.toggling(payload, tick: r.id) }
                } label: {
                    HStack(spacing: 12) {
                        Image(art(r.kind)).resizable().scaledToFit().frame(width: 30, height: 30)
                            .saturation(on ? 1 : 0).opacity(on ? 1 : 0.5).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(r.name).font(.body.weight(.medium)).foregroundStyle(on ? VK.ink : VK.ink2)
                            if let sub = r.done ? "Már megvolt" : r.sub {
                                Text(sub).font(.caption).foregroundStyle(VK.ink2)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Image(systemName: r.done || on ? "checkmark.circle.fill" : "circle").font(.title2)
                            .foregroundStyle(r.done ? VK.ink3 : on ? VK.better : VK.ink3)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .frame(minHeight: 52).contentShape(Rectangle())
                }
                .buttonStyle(.plain).disabled(r.done)
                .accessibilityLabel(r.name + ((r.done ? "már megvolt" : r.sub).map { ", " + $0 } ?? ""))
                .accessibilityValue(r.done ? "" : on ? "kipipálom" : "kihagyom")
            }
        }
        .sensoryFeedback(.selection, trigger: payload)
    }

    private func art(_ kind: String) -> String {
        switch kind { case "supplement": "kaja-ikon-supplements"; case "shopping": "kaja-veg-fruit"; default: "kaja-regularity" }
    }
}

// MARK: - Supplement

private struct SupplementFace: View {
    let text: ChatActionText
    let editing: Bool
    let away: Bool
    @Binding var payload: ChatActionPayload

    var body: some View {
        Text(text.value).font(.title2.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
        if editing {
            TextField("Adag, ha szeretnéd", text: Binding { payload["dose"]?.text ?? "" } set: { payload["dose"] = .string($0) })
                .font(.body).foregroundStyle(VK.ink).padding(.horizontal, 14).padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.track)).accessibilityLabel("Adag")
            RTWrap(spacing: 8) {
                ForEach(slots, id: \.key) { s in
                    VKChip(s.title, on: text.text("slotKey") == s.key) {
                        payload["slotKey"] = .string(s.key); payload["slotTitle"] = .string(s.title)
                    }
                }
            }
        } else if !away {
            VStack(alignment: .leading, spacing: 12) {
                ChangeRow(label: "Mikor", from: text.text("fromSlotTitle"), to: text.text("slotTitle") ?? "")
                if let dose = text.text("dose") { ChangeRow(label: "Adag", from: text.text("fromDose"), to: dose) }
            }
        } else if let when = text.text("slotTitle") {
            Text([when, text.text("dose")].compactMap(\.self).joined(separator: " · ")).font(.subheadline).foregroundStyle(VK.ink2)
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

/// „Étkezések naponta" over „4 → 3".
private struct ChangeRow: View {
    let label: String
    let from: String?
    let to: String
    var body: some View {
        let old = from == to ? nil : from
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let old {
                        was(old)
                        Image(systemName: "arrow.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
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
        Text(v).font(.body).foregroundStyle(VK.ink3).strikethrough().fixedSize(horizontal: false, vertical: true)
    }
    private var now: some View {
        Text(to).font(.title3.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
    }
}

private struct ChangeFace: View {
    let text: ChatActionText
    var body: some View {
        if let what = text.text("name") {
            Text([what, text.date.map { _ in text.day }].compactMap(\.self).joined(separator: " · "))
                .font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        ForEach(text.changes) { ChangeRow(label: $0.label, from: $0.from, to: $0.to) }
        if let effect = text.text("effect") {
            Text(effect).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Taking an entry away

private struct RemoveFace: View {
    let text: ChatActionText
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(text.value).font(.title3.weight(.bold)).foregroundStyle(VK.ink).lineLimit(4).fixedSize(horizontal: false, vertical: true)
            Text([ChatActionText.capital(text.day) + (text.time("time").map { " " + $0 } ?? ""), text.text("sub")]
                .compactMap(\.self).joined(separator: " · ")).font(.subheadline).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
