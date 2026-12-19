import SwiftUI
import BoopCore
import BoopDesign

// Map row 11 „Napló aloldalai" (`mezo-r36n9.421.11`). The days list and the day sheet (`NapokTab`, `NaploDayDetail`)
// were dropped with „Korábbi napok" on 2026-12-07 (`mezo-r36n9.288.9`): the Napló page with its calendar is a day's
// details. Two things went with them and are back on the Porcelán Napló (owner, 2026-12-19: „A: a kettő vissza"):
// the past day's gym catch-up („Megvolt", #104) and the closed day's evening summary. Same models as the old sheet.

// MARK: - The evening summary

/// The closed day's summary as the Porcelán Napló shows it: `EsteFlow.summaryRows` (same rows, values and order), each
/// with its icon, and the evening's line unless the writing well already shows it.
@MainActor
enum PNaploEvening {
    struct Row: Equatable {
        let symbol: String
        let label: String
        let value: String
    }

    static func rows(for close: LedgerClose) -> [Row] {
        EsteFlow.summaryRows(for: close).map { r in
            switch r.label {
            case "A nap mérlege": Row(symbol: "star.fill", label: r.label, value: r.value)
            case "A nap célja": Row(symbol: "target", label: r.label, value: r.value)
            case "Energia este": Row(symbol: "bolt.fill", label: r.label, value: r.value)
            // „Boop céljai": the companion's visible name is Atlas
            default: Row(symbol: "checklist", label: r.label.replacingOccurrences(of: "Boop", with: "Atlas"), value: r.value)
            }
        }
    }

    /// The evening's line; nil when the same words already stand in the day's writing well.
    static func quote(for close: LedgerClose, in day: DayLedger) -> EsteFlow.Quote? {
        guard let quote = EsteFlow.quote(for: close, in: day, voiceFailed: false) else { return nil }
        if case .text(let text) = quote {
            let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if day.journal.contains(where: { ($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) == key }) { return nil }
        }
        return quote
    }
}

/// The closed day's evening, pressed in (it only shows): the summary rows and the evening's line.
struct PNaploEveningSummary: View {
    let close: LedgerClose
    let day: DayLedger

    var body: some View {
        let rows = PNaploEvening.rows(for: close)
        let quote = PNaploEvening.quote(for: close, in: day)
        PNaploWellList {
            ForEach(Array(rows.enumerated()), id: \.element.label) { k, r in
                if k > 0 { PCRule(inset: 66) }
                PNaploRow(symbol: r.symbol, hue: .sky, title: r.label, value: r.value, valueColor: r.value == "–" ? PC.ink3 : PC.ink)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(r.label): \(r.value == "–" ? "nincs adat" : r.value)")
            }
            if let quote {
                PCRule(inset: 18)
                Group {
                    switch quote {
                    case .text(let t):
                        Text("„\(t)”").font(.system(.body, design: .rounded)).foregroundStyle(PC.ink).lineSpacing(3)
                    case .waitingForTranscript:
                        Text("Hangfelvétel · szöveggé alakítom, amint lesz net").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    case .transcriptFailed:
                        Text("Hangfelvétel · nem sikerült leírni").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18).padding(.vertical, 12)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Az esti zárás")
    }
}

// MARK: - The gym catch-up door

/// The past day's „Edzés pótlása" line, under the Edzés line on the same tile: opens the Megvolt sheet.
struct PNaploGymCatchUpRow: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PNaploRow(symbol: "calendar.badge.plus", hue: .load, title: "Edzés pótlása", value: nil, line: title, opens: true)
        }
        .buttonStyle(PCPress())
        .accessibilityLabel("Edzés pótlása: \(title)")
        .accessibilityHint("A terv számaival könyveli erre a napra")
    }
}

// MARK: - The Megvolt sheet (Porcelán face of `WorkoutAsPlannedSheet`)

/// The gym catch-up's sheet: the same model (`WorkoutAsPlannedModel`), the same sets, weights, time and booking as
/// `WorkoutAsPlannedSheet`; only the face is new. `onDone` gets the toast text (nil = closed without booking).
struct PWorkoutAsPlannedSheet: View {
    let onDone: (String?) -> Void
    @State private var model: WorkoutAsPlannedModel
    @State private var weightText = ""
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.pcSkin) private var skin

    init(templateSessionId: UUID?, date: String, title: String, train: TrainClient?, onDone: @escaping (String?) -> Void) {
        self.onDone = onDone
        _model = State(initialValue: WorkoutAsPlannedModel(templateSessionId: templateSessionId, date: date, title: title, train: train))
    }

    private var dayWord: String {
        guard let env = ritmus else { return model.date }
        return NaploDate.label(model.date, today: env.today, calendar: env.calendar).lowercased()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                head
                if model.loading {
                    VStack(alignment: .leading, spacing: 10) {
                        PCBone(height: 56, radius: PC.tileRadius)
                        PCBone(height: 56, radius: PC.tileRadius)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Nézem a terv sorozatait")
                } else if let problem = model.problem, model.workout == nil {
                    PCWell(padding: PC.tilePadding) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(problem).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            PCSecondaryButton("Újra", symbol: "arrow.clockwise") { Task { await model.load() } }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    sets
                    when
                    Text("A terv számaival könyvelem; a súlyt gyakorlatonként itt átírhatod, utána már nem.")
                        .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                    if let problem = model.problem {
                        Text(problem).font(PCFont.footnote).foregroundStyle(PC.worse).fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)
                    }
                }
            }
            .padding(.horizontal, PC.margin).padding(.top, 28).padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { PCGround(lean: .pale) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PCPrimaryButton(model.booking ? "Könyvelem…" : "Megvolt", symbol: "checkmark") {
                Task { if let toast = await model.book(ritmus: ritmus) { onDone(toast) } }
            }
            .disabled(model.payload == nil || model.booking)
            .opacity(model.payload == nil || model.booking ? 0.45 : 1)
            .padding(.horizontal, PC.margin).padding(.top, 10).padding(.bottom, 12)
            .background(skin.ground.opacity(0.92))
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button { model.editing = nil } label: { Image(systemName: "checkmark") }
                    .accessibilityLabel("Kész")
            }
        }
        .task {
            await model.load()
            model.useSessionTime(morning?.brief?.day.session?.plannedTime ?? morning?.brief?.day.session?.time)
        }
        .interactiveDismissDisabled(model.booking)
        .pcSheetStyle([.large])
    }

    private var head: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Edzés pótlása · \(dayWord)").font(PCFont.footnote).foregroundStyle(PC.ink2)
                Text(model.workout?.title ?? model.title).font(PCFont.page).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 8)
            PCRoundButton("xmark", label: "Bezárás", size: 40) { onDone(nil) }
                .disabled(model.booking)
        }
    }

    /// The plan's sets, one raised line per exercise; a tap opens its weight field.
    private var sets: some View {
        PCTray {
            ForEach(Array(model.rows.enumerated()), id: \.element.id) { k, r in
                if k > 0 { PCRule(inset: 16) }
                Button {
                    if model.editing == r.id { model.editing = nil } else { model.editing = r.id; weightText = "" }
                } label: {
                    PCShelfRow(title: r.name) {
                        Text(r.setsText).font(.system(.footnote, design: .rounded).weight(.medium)).monospacedDigit()
                            .foregroundStyle(r.needsWeight ? PC.ink3 : PCHue.load.text)
                            .multilineTextAlignment(.trailing)
                    }
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("\(r.name): \(r.setsText)")
                .accessibilityHint("A súly átírása")
                if model.editing == r.id {
                    PCWell(padding: 12) {
                        HStack(spacing: 10) {
                            TextField("", text: $weightText, prompt: Text("kg").foregroundStyle(PC.ink3))
                                .keyboardType(.decimalPad).font(.system(.body, design: .rounded)).foregroundStyle(PC.ink)
                                .tint(PC.action)
                                .onChange(of: weightText) { model.setWeight(weightText, for: r.id) }
                                .accessibilityLabel("\(r.name) súlya kilóban")
                            Text("kg").font(PCFont.body).foregroundStyle(PC.ink2).accessibilityHidden(true)
                            PCRoundButton("checkmark", label: "Kész", size: 40) { model.editing = nil }
                        }
                    }
                    .padding(.horizontal, 12).padding(.bottom, 8)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("A terv sorozatai")
    }

    /// When it started: the plan's time or another one.
    private var when: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                PCSymbol("clock").font(.subheadline.weight(.medium)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                Text("Mikor").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                Spacer(minLength: 8)
                Text(model.startLabel).font(PCFont.bodyStrong).foregroundStyle(PCHue.sky.text)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 8) {
                PCChip("A terv ideje", selected: model.planTime) { model.pickPlanTime() }
                PCChip("Más időpont", selected: !model.planTime) { model.pickOtherTime() }
            }
            if !model.planTime {
                DatePicker("Mikor", selection: Binding(get: { model.startedAt }, set: { model.startedAt = $0 }),
                           displayedComponents: [.hourAndMinute])
                    .datePickerStyle(.compact).labelsHidden().tint(PC.action)
                    .environment(\.locale, Locale(identifier: "hu_HU"))
                    .frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 4)
    }
}
