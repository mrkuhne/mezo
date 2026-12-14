import SwiftUI
import BoopCore
import BoopDesign

/// **The weight entry in the Menta look** — the redesigned data-entry flow of the Test page. It writes through exactly
/// the call the existing quick sheet uses (`RitmusEnvironment.captureWeight`, offline-first: queued on the phone, sent
/// when the net allows), keeps its bounds (30–250 kg, one decimal), its day choice (today, yesterday or a day of the
/// last week) and its failure words. The value is the price tag; the last weight stands struck through beside it.
struct MentaWeightSheet: View {
    /// The last weigh-in, in the page's words („81,6"), shown as the compared value; nil = none yet.
    var last: String? = nil
    /// „Ma mérve" / „Tegnap mérve" … for the line under the value.
    var lastWhen: String? = nil
    let onClose: () -> Void

    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @State private var kg: Double = WeightSheet.lastKg
    @State private var typed = ""
    @State private var when: WhenChoice = .previewDefault
    @State private var otherDay = Date()
    @State private var busy = false
    @State private var problem: String?
    @State private var saved: String?
    @FocusState private var typing: Bool

    private enum Pick: Hashable { case now, yesterday, other }
    private var pick: Binding<Pick> {
        Binding(get: {
            switch when { case .now: .now; case .yesterday: .yesterday; case .other: .other }
        }, set: {
            switch $0 {
            case .now: when = .now
            case .yesterday: when = .yesterday
            case .other: when = .other(otherDay)
            }
        })
    }

    private static let range: ClosedRange<Double> = 30...250

    /// Start from the last weigh-in the page knows when this phone has never typed one (the shared default is 80 kg,
    /// which put a 4–5 kg „change" on screen before the person touched anything).
    private func startFromLast() {
        guard UserDefaults.standard.double(forKey: "quick.weightKg") <= 0,
              let last, let v = Double(last.replacingOccurrences(of: ",", with: ".")) else { return }
        kg = min(Self.range.upperBound, max(Self.range.lowerBound, (v * 10).rounded() / 10))
    }

    var body: some View {
        MTSheetFrame(eyebrow: "Gyors rögzítés", title: "Súly", onClose: onClose) {
            VStack(alignment: .leading, spacing: MT.s6) {
                value
                steppers
                dayChoice
                Text("Reggel, étkezés előtt a legjobb. Egy napra a legutóbb beírt mérés számít.")
                    .font(MT.caption).foregroundStyle(MT.ink3).fixedSize(horizontal: false, vertical: true)
                if let problem { MTProblem(kind: .error, text: problem) }
            }
        } foot: {
            if let saved {
                MTPill(title: saved, symbol: "checkmark") {}
                    .accessibilityLabel(saved)
            } else {
                MTIconPill(symbol: "checkmark", label: "Rögzítem", kind: .primary, busy: busy) { Task { await save() } }
            }
        }
        .mtSheet([.large])
        .scrollDismissesKeyboard(.interactively)
        .onAppear(perform: startFromLast)
    }

    // MARK: the value

    private var value: some View {
        VStack(alignment: .leading, spacing: MT.s2) {
            MTPriceTag(value: Self.number(kg), unit: "kg", was: last, delta: delta)
            if let last, let lastWhen { Text("\(lastWhen): \(last) kg").font(MT.caption).foregroundStyle(MT.ink3) }
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk(radius: MT.rHero)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Súly: \(Self.number(kg)) kilogramm")
    }

    private var delta: MTDelta? {
        guard let last, let l = Double(last.replacingOccurrences(of: ",", with: ".")) else { return nil }
        let d = ((kg - l) * 10).rounded() / 10
        if d == 0 { return MTDelta(text: "ugyanannyi", way: .flat, ink: .neutral) }
        return MTDelta(text: (d > 0 ? "+" : "−") + Self.number(abs(d)) + " kg", way: d > 0 ? .up : .down, ink: .sky)
    }

    // MARK: the controls

    private var steppers: some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            HStack(spacing: MT.s3) {
                labelled("Egész kilók") {
                    MTStepper(text: "\(Int(kg))", label: "Egész kilók", canDown: kg - 1 >= Self.range.lowerBound,
                              canUp: kg + 1 <= Self.range.upperBound,
                              onDown: { nudge(-1) }, onUp: { nudge(1) })
                }
                labelled("Tizedek") {
                    MTStepper(text: ",\(Int(((kg * 10).rounded().truncatingRemainder(dividingBy: 10) + 10).truncatingRemainder(dividingBy: 10)))",
                              label: "Tizedek", canDown: kg - 0.1 >= Self.range.lowerBound - 0.001,
                              canUp: kg + 0.1 <= Self.range.upperBound + 0.001,
                              onDown: { nudge(-0.1) }, onUp: { nudge(0.1) })
                }
            }
            HStack(spacing: MT.s3) {
                Image(systemName: "keyboard").font(.system(size: 15, weight: .semibold)).foregroundStyle(MT.ink3)
                    .accessibilityHidden(true)
                TextField("Beírom: pl. 81,6", text: $typed)
                    .keyboardType(.decimalPad)
                    .focused($typing)
                    .font(MT.body).foregroundStyle(MT.ink)
                    .onChange(of: typed) { _, text in
                        // the typed-value fallback of the ruler: a comma is accepted, the value is clamped to 30–250
                        if let v = Double(text.replacingOccurrences(of: ",", with: ".")) {
                            kg = min(Self.range.upperBound, max(Self.range.lowerBound, v))
                        }
                    }
                    .accessibilityLabel("Súly beírása kilogrammban")
                if typing {
                    Button("Kész") { typing = false }.font(MT.label).foregroundStyle(MT.leafText).frame(minHeight: 44)
                }
            }
            .padding(.horizontal, MT.s4).frame(minHeight: 48)
            .background(MT.milkStrong, in: .capsule)
            .overlay { Capsule().strokeBorder(MT.hairline, lineWidth: 1) }
        }
    }

    private func labelled<V: View>(_ title: String, @ViewBuilder _ content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: MT.s1) {
            Text(title).font(MT.caption).foregroundStyle(MT.ink3)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var dayChoice: some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            Text("Melyik nap").font(MT.label).foregroundStyle(MT.ink2)
            MTSegment(options: [(Pick.now, "Ma"), (Pick.yesterday, "Tegnap"), (Pick.other, "Másik nap")], selection: pick)
            if case .other = when {
                let now = BoopClock.now()
                DatePicker("Melyik nap", selection: Binding(get: { otherDay }, set: { otherDay = $0; when = .other($0) }),
                           in: whenEarliest(now: now, calendar: .current)...now, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .environment(\.locale, Locale(identifier: "hu_HU"))
                    .tint(MT.leaf)
                    .frame(minHeight: 44)
            }
        }
    }

    // MARK: the writes

    private func nudge(_ step: Double) {
        typed = ""
        typing = false
        let next = ((kg + step) * 10).rounded() / 10
        kg = min(Self.range.upperBound, max(Self.range.lowerBound, next))
    }

    private static func number(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }

    private func save() async {
        guard let ritmus else { problem = "Most nem tudom eltenni."; return }
        busy = true
        problem = nil
        defer { busy = false }
        let now = BoopClock.now()
        do {
            try await ritmus.captureWeight(kg: kg, at: whenResolved(when, now: now, calendar: .current))
            UserDefaults.standard.set(kg, forKey: "quick.weightKg")
            MTHaptic.done()
            saved = whenToast("Súly \(kgText(kg)) rögzítve", choice: when, now: now, calendar: .current)
            try? await Task.sleep(for: .milliseconds(1100))
            onClose()
        } catch {
            problem = "Nem tudtam eltenni a telefonra — próbáld újra."
        }
    }
}
