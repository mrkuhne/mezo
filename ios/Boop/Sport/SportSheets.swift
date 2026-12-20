import SwiftUI
import BoopCore
import BoopDesign

/// Sport → „Sport rögzítése" (`mezo-r36n9.203`, spec §5.6): after a session the watch recorded, the time, length and
/// kcal come pre-filled from Apple Health („Az órádról") and he marks only the effort (+ sets and shoulder for
/// volleyball); without a watch he picks the sport and the length. Saved on the phone first (`OutboxKind.sportSession`)
/// and sent when the net allows; the room shows it as done at once.
///
/// The same sheet corrects a logged session from the Napló (`mezo-r36n9.205`): pre-filled, „Alkalom javítása", the
/// correction and the delete go straight to the server (they need the net; the sheet stays open on failure).
struct SportLogSheet: View {
    let tonight: SportTonight?
    let saved: (SportSessionPayload) -> Void
    let editing: SportSessionRecord?
    let update: ((SportSessionEdit) async throws -> Void)?
    let remove: (() async throws -> Void)?
    @State var confirmDelete = false
    @Environment(\.dismiss) var dismiss
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State var kind: SportKind
    @State var minutes: Int
    @State var rpe: Int
    @State var sets = 5
    @State var shoulder = 6
    @State var note = ""
    @State var busy = false
    @State var problem: String?
    /// S6: the „+" sheet's quick entry also asks „Mikor?" (a session from earlier today or yesterday) — only while no
    /// Watch workout fills the time in.
    var withWhen = false
    @State var when: WhenChoice = .previewDefault

    init(tonight: SportTonight?, lastRpe: Int, withWhen: Bool = false, saved: @escaping (SportSessionPayload) -> Void) {
        self.tonight = tonight; self.saved = saved; editing = nil; update = nil; remove = nil
        self.withWhen = withWhen
        _kind = State(initialValue: tonight?.sportKind ?? .volleyball)
        _minutes = State(initialValue: tonight?.health?.minutes ?? tonight?.durationMin ?? 90)
        _rpe = State(initialValue: (1...10).contains(lastRpe) ? lastRpe : 6)
    }

    init(editing record: SportSessionRecord, update: @escaping (SportSessionEdit) async throws -> Void,
         remove: @escaping () async throws -> Void) {
        tonight = nil; saved = { _ in }; editing = record; self.update = update; self.remove = remove
        _kind = State(initialValue: record.kind)
        _minutes = State(initialValue: record.duration.map { max(1, $0) } ?? 60)
        _rpe = State(initialValue: record.rpe.map { min(10, max(1, Int($0.rounded()))) } ?? 6)
        _sets = State(initialValue: record.setsPlayed ?? 5)
        _shoulder = State(initialValue: record.shoulderStrain.map { min(10, max(1, $0)) } ?? 6)
        _note = State(initialValue: record.notes ?? "")
    }

    /// The watch's workout, when tonight has one — and only for a session not logged yet (never when correcting).
    var health: SportHealthWorkout? { editing != nil || tonight?.moment == "DONE" ? nil : tonight?.health }

    /// The face: Porcelán with the „Új kinézet" switch on (`PSportSheets.swift`), else this one. One state, one save.
    var body: some View {
        if PorcelanLook.on { porcelain } else { classic }
    }

    private var classic: some View {
        VKSheetFrame(tone: .terheles,
                     eyebrow: editing.map { ([sportMonthDay($0.date), $0.time].compactMap { $0 }).joined(separator: " · ") }
                         ?? "Sport rögzítése",
                     title: title, scene: TrainScene.sport(kind)) {
            if let h = health {
                VKTintCard(hue: sportBlue, padding: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            PCSymbol("applewatch").font(.subheadline).foregroundStyle(VK.ink3).accessibilityHidden(true)
                            Text("Az órádról").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        }
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .top, spacing: 22) { watchFigures(h) }
                            VStack(alignment: .leading, spacing: 10) { watchFigures(h) }
                        }
                    }
                }
            } else {
                SportKindCard(title: "Milyen sport?", selected: kind) { kind = $0 }
                SportStepperCard(label: "Mennyi ideig?", value: sportClock(minutes), less: "Rövidebb", more: "Hosszabb",
                                 down: { minutes = max(15, minutes - 15) }, up: { minutes = min(300, minutes + 15) })
            }
            if withWhen, health == nil {
                VWhenRow(title: "Mikor sportoltál", hue: sportBlueLight, withTime: true, choice: $when)
            }
            SportFormCard("Milyen nehéz volt?", sub: sportEffortWord(rpe)) { effortRow }
            if kind.hasSetsAndShoulder {
                SportStepperCard(label: "Hány szettet játszottál?", value: "\(sets)", less: "Kevesebb szett", more: "Több szett",
                                 down: { sets = max(0, sets - 1) }, up: { sets = min(50, sets + 1) })
                SportStepperCard(label: "Hogy bírta a vállad?", value: "\(shoulder)", less: "Kevesebb", more: "Több",
                                 down: { shoulder = max(1, shoulder - 1) }, up: { shoulder = min(10, shoulder + 1) },
                                 sub: shoulder >= 7 ? "erősen terhelt" : "rendben")
            }
            SportTextCard(title: "Jegyzet", prompt: "például: sok ütés a hálónál", text: $note, multiline: true)
            if let problem { SportProblemLine(text: problem) }
            VKButton(busy ? "Mentem…" : "Mentés") { Task { await save() } }
                .disabled(busy)
                .padding(.top, 6)
            if editing != nil {
                SportDestructiveLine(title: "Alkalom törlése") { confirmDelete = true }
                    .disabled(busy)
                    .confirmationDialog("Törlöd ezt az alkalmat?", isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button("Törlés", role: .destructive) { Task { await delete() } }
                        Button("Mégse", role: .cancel) {}
                    } message: {
                        Text("Kikerül a naplóból és a heti számból is. Ezt nem lehet visszavonni.")
                    }
            }
        }
    }

    var title: String {
        if editing != nil { return "Alkalom javítása" }
        guard let h = health else { return "Mit sportoltál?" }
        return "\(kind.name) · ma\(sportStartClock(h).map { " \($0)" } ?? "")"
    }

    @ViewBuilder private func watchFigures(_ h: SportHealthWorkout) -> some View {
        SportBigNumber(SportFigure(sportClock(h.minutes), sportRange(h) ?? "az órádról"))
        if let kcal = h.kcal { SportBigNumber(SportFigure("\(kcal)", "kcal", lit: true)) }
        if let hr = h.avgHr { SportBigNumber(SportFigure("\(hr)", "átlagpulzus")) }
    }

    /// One to ten; two rows of five at the accessibility sizes.
    private var effortRow: some View {
        let rows: [ClosedRange<Int>] = typeSize.isAccessibilitySize ? [1...5, 6...10] : [1...10]
        return VStack(spacing: 6) {
            ForEach(rows, id: \.lowerBound) { r in
                HStack(spacing: 4) {
                    ForEach(Array(r), id: \.self) { n in
                        Button { rpe = n } label: {
                            Text("\(n)").font(.subheadline.weight(n == rpe ? .bold : .regular)).monospacedDigit()
                                .foregroundStyle(n == rpe ? VK.ground : VK.ink)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(n == rpe ? VK.fg : VK.fg.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Megterhelés \(n)")
                        .accessibilityAddTraits(n == rpe ? .isSelected : [])
                    }
                }
            }
        }
    }

    func save() async {
        if let editing, let update {
            busy = true
            defer { busy = false }
            do {
                try await update(SportSessionEdit.of(editing, kind: kind, minutes: minutes, rpe: rpe, sets: sets,
                                                     shoulder: shoulder, note: note))
            } catch {
                problem = Self.failure(error, "javításhoz")
            }
            return
        }
        guard let ritmus else { problem = "Most nem tudom eltenni."; return }
        busy = true
        defer { busy = false }
        let now = BoopClock.now()
        let h = health
        var payload = SportSessionPayload(
            sport: kind.rawValue, date: ritmus.day(of: now),
            time: h.flatMap { sportStartClock($0) } ?? tonight?.time ?? clockLabel(now),
            durationMinutes: h?.minutes ?? minutes,
            setsPlayed: kind.hasSetsAndShoulder ? sets : nil, rpe: Double(rpe),
            shoulderStrain: kind.hasSetsAndShoulder ? shoulder : nil,
            notes: note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : note,
            kcalOverride: h?.kcal)
        if withWhen, h == nil {
            let moment = whenResolved(when, now: now, calendar: .current)
            payload = Self.dated(payload, day: ritmus.day(of: moment), moment: moment)
        }
        do {
            try await ritmus.captureSport(payload)
            saved(payload)
        } catch {
            problem = "Nem tudtam eltenni a telefonra — próbáld újra."
        }
    }
}

extension SportLogSheet {
    /// The session moved to the „Mikor?" choice: its day and its clock time reach the server unchanged.
    static func dated(_ payload: SportSessionPayload, day: String, moment: Date) -> SportSessionPayload {
        var p = payload
        p.date = day
        p.time = clockLabel(moment)
        return p
    }

    func delete() async {
        guard let remove else { return }
        busy = true
        defer { busy = false }
        do { try await remove() } catch { problem = Self.failure(error, "törléshez") }
    }

    static func failure(_ error: Error, _ what: String) -> String {
        if let e = error as? PlanFetchError, e == .offline { return "Nincs net — a \(what) kapcsolat kell. Próbáld újra, ha van net." }
        return "Most nem sikerült — próbáld újra."
    }
}
/// Sport → „Ma kihagyom" (spec §5.6): eight reasons; illness or injury does not count as a skip, and the gym follows.
struct SportSkipSheet: View {
    let tonight: SportTonight?
    let skip: (SportSkipReason) async throws -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State var reason: SportSkipReason = .TIRED
    @State var busy = false
    @State var problem: String?
    @Environment(\.dismiss) var dismiss

    /// The face: Porcelán with the „Új kinézet" switch on (`PSportSheets.swift`), else this one.
    var body: some View {
        if PorcelanLook.on { porcelain } else { classic }
    }

    private var classic: some View {
        VKSheetFrame(tone: .terheles, eyebrow: eyebrow, title: "Kihagyod a mai \(sportAccusative(kind))?", scene: "kihagy") {
            Text("Az ok nem kötelező, de segít: betegségnél nem számít kihagyásnak, és a kondit is ehhez igazítom.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
            VKTintCard(hue: sportBlue, padding: 16) {
                NKFlowRow {
                    ForEach(SportSkipReason.allCases, id: \.self) { r in
                        VKChip(r.label, on: r == reason) { reason = r }
                            .frame(minHeight: 44)
                            .accessibilityLabel(r.label)
                    }
                }
            }
            if let problem { SportProblemLine(text: problem) }
            VKButton(busy ? "Küldöm…" : "Kihagyom") { Task { await send() } }
                .disabled(busy)
                .padding(.top, 6)
        }
    }

    var kind: SportKind { tonight?.sportKind ?? .other }
    private var eyebrow: String {
        let part = tonight?.time.map { "Ma · \($0)" } ?? "Ma"
        return "\(part) · \(kind.name)"
    }

    func send() async {
        busy = true
        defer { busy = false }
        do {
            try await skip(reason)
        } catch let e as PlanFetchError where e == .offline {
            problem = "Nincs net — a kihagyáshoz kapcsolat kell. Próbáld újra, ha van net."
        } catch {
            problem = "Most nem sikerült — próbáld újra."
        }
    }
}
