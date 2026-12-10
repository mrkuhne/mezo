import SwiftUI
import BoopCore
import BoopDesign

// The fact's editing sheet and its „Honnan tudom” card (mezo-r36n9.319).

struct TudasEditSheet: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    @Environment(\.dismiss) private var dismiss
    let fact: TudasFact
    @State private var text: String
    @State private var error: String?
    @State private var saving = false
    @FocusState private var focused: Bool

    init(fact: TudasFact) {
        self.fact = fact
        _text = State(initialValue: fact.text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Javítom").font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                Spacer()
                VKCloseButton(symbol: "xmark", label: "Mégse") { dismiss() }
            }
            Text("Írd át úgy, ahogy igaz. Ezután így emlékszem rá.").font(.subheadline).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
            TextEditor(text: $text)
                .focused($focused)
                .font(.body).foregroundStyle(VK.ink)
                .scrollContentBackground(.hidden)
                .padding(12)
                .frame(minHeight: 140)
                .background(RoundedRectangle(cornerRadius: 18).fill(VK.track))
                .accessibilityLabel("A tény szövege")
            HStack {
                if let error {
                    Text(error).font(.footnote.weight(.semibold)).foregroundStyle(VK.worse).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Text("\(text.count) / 500").font(.caption).foregroundStyle(text.count > 500 ? VK.worse : VK.ink3)
            }
            VKButton(saving ? "Mentem…" : "Mentés") { save() }
                .disabled(saving || text.trimmingCharacters(in: .whitespacesAndNewlines) == fact.text)
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(VK.ground.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .onAppear { focused = true }
        .vkScheme()
    }

    private func save() {
        guard let store else { return }
        saving = true; error = nil
        Task {
            let line: String? = if let pid = fact.personID {
                await store.editPersonFact(personID: pid, factID: fact.id, text: text)
            } else {
                await store.edit(factID: fact.id, text: text)
            }
            saving = false
            if let line { error = line } else { dismiss() }
        }
    }
}

/// „Honnan tudom”: the records behind a fact, loaded when its page shows. Nothing is shown when there is none.
struct TudasEvidenceCard: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    let factID: String
    let hue: VKHue

    private var items: [FactEvidenceItem] { store?.evidence[factID] ?? [] }

    var body: some View {
        Group {
            let lines = Self.lines(items)
            if !lines.isEmpty {
                VKCard(padding: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            VKGlossIcon(symbol: "magnifyingglass", hue: VK.ink, size: 20, art: "ikon-search")
                            Text("Honnan tudom").font(.headline).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                        }
                        ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                            HStack(alignment: .top, spacing: 10) {
                                RoundedRectangle(cornerRadius: 2).fill(hue.strong).frame(width: 3).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 3) {
                                    if let head = l.head { Text(head).font(.caption.weight(.semibold)).foregroundStyle(VK.ink3) }
                                    Text(l.body).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
        .task(id: factID) { await store?.loadEvidence(factID: factID) }
    }

    struct Line { let head: String?; let body: String }

    static func lines(_ items: [FactEvidenceItem]) -> [Line] {
        items.prefix(3).compactMap { e in
            if e.type == "record" {
                let head = [e.date.map { TudasShelves.shortDate($0) }, e.source.map(sourceLabel)].compactMap { $0 }.joined(separator: " · ")
                let body = e.quote.map { "„\($0)”" }
                    ?? e.fields.map { $0.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", ") }
                guard let body, !body.isEmpty else { return nil }
                return Line(head: head.isEmpty ? nil : head, body: body)
            }
            guard let t = e.text, !t.isEmpty else { return nil }
            return Line(head: nil, body: t)
        }
    }

    static func sourceLabel(_ s: String) -> String {
        switch s.lowercased() {
        case let x where x.contains("chat"): "beszélgetés"
        case let x where x.contains("journal") || x.contains("napl"): "napló"
        case let x where x.contains("meal") || x.contains("food"): "étkezés"
        case let x where x.contains("sleep"): "alvás"
        case let x where x.contains("workout") || x.contains("train"): "edzés"
        case let x where x.contains("checkin") || x.contains("check_in"): "napi kérdések"
        default: "feljegyzés"
        }
    }
}
