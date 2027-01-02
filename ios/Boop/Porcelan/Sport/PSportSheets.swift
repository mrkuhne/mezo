import SwiftUI
import BoopCore
import BoopDesign

// The Sport sheets' Porcelán faces (row 23, `mezo-r36n9.421.21`). Each sheet's `body` shows its face, so every
// presenter — the Sport page, the Edzés page, the „+" panel, the Napló's Sport row — gets it; the state, the save, the
// problem lines and the toasts stay in the sheet's own type: nothing is forked.
// The sheets wear the Edzés page's rose (`pcSkin`).

// MARK: - Sport rögzítése / Alkalom javítása

extension SportLogSheet {
    var porcelain: some View {
        PCSheetPage(title, scene: TrainScene.sport(kind), onClose: { dismiss() }) {
            if let date, editing == nil {
                Text([hetDayLine(date, today: ""), (health.flatMap { sportStartClock($0) } ?? tonight?.time).map(hetClock)].compactMap { $0 }.joined(separator: " · "))
                    .font(PCFont.bodyStrong).foregroundStyle(PC.ink2).padding(.horizontal, 4)
            }
            if let editing {
                Text(([sportMonthDay(editing.date), editing.time].compactMap { $0 }).joined(separator: " · "))
                    .font(PCFont.bodyStrong).foregroundStyle(PC.ink2).padding(.horizontal, 4)
            }
            if let h = health {
                PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .load, lead: true) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 6) {
                            PCSymbol("applewatch").font(.subheadline).foregroundStyle(PC.ink3).accessibilityHidden(true)
                            Text("Az órádról").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                        }
                        PSportFigures(figures: [SportFigure(sportClock(h.minutes), sportRange(h) ?? "az órádról")]
                                      + (h.kcal.map { [SportFigure("\($0)", "kcal", lit: true)] } ?? [])
                                      + (h.avgHr.map { [SportFigure("\($0)", "átlagpulzus")] } ?? []))
                    }
                }
            } else {
                // a detected movement's title already asks what it was
                PSportKindPicker(selected: kind, headed: detected == nil) {
                    kind = $0
                    if detected != nil, !effortPicked { rpe = DetectedMovement.effort(for: $0) }
                }
                if let detected { PSportDetected(movement: detected, start: $startedAt, minutes: $minutes) } else {
                    PCStepper(label: "Mennyi ideig?", value: hetSpan(minutes),
                              onDown: { minutes = max(15, minutes - 15) }, onUp: { minutes = min(300, minutes + 15) })
                }
            }
            if withWhen, health == nil {
                PWhenPicker(title: "Mikor sportoltál", withTime: true, choice: $when)
            }
            VStack(alignment: .leading, spacing: 10) {
                let big = typeSize.isAccessibilitySize
                (big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                     : AnyLayout(HStackLayout(alignment: .firstTextBaseline))) {
                    Text("Milyen nehéz volt?").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    if !big { Spacer(minLength: 8) }
                    Text(sportEffortWord(rpe)).font(PCFont.bodyStrong).foregroundStyle(PCHue.load.text)
                }
                .padding(.horizontal, 4)
                .accessibilityElement(children: .combine)
                PSportEffort(rpe: rpe) { rpe = $0; effortPicked = true }
            }
            if kind.hasSetsAndShoulder {
                PCStepper(label: "Hány szettet játszottál?", value: "\(sets)",
                          onDown: { sets = max(0, sets - 1) }, onUp: { sets = min(50, sets + 1) })
                VStack(alignment: .trailing, spacing: 6) {
                    PCStepper(label: "Hogy bírta a vállad?", value: "\(shoulder)",
                              onDown: { shoulder = max(1, shoulder - 1) }, onUp: { shoulder = min(10, shoulder + 1) })
                        .accessibilityValue(shoulder >= 7 ? "erősen terhelt" : "rendben")
                    Text(shoulder >= 7 ? "erősen terhelt" : "rendben").font(PCFont.footnote)
                        .foregroundStyle(shoulder >= 7 ? PC.worseText : PC.ink3).padding(.horizontal, 4)
                        .accessibilityHidden(true)
                }
            }
            PSportField(title: "Jegyzet", prompt: detected == nil ? "például: sok ütés a hálónál" : "", text: $note, multiline: true)
            if editing != nil {
                PCSecondaryButton("Alkalom törlése", symbol: "trash", destructive: true) { confirmDelete = true }
                    .disabled(busy)
                    .frame(maxWidth: .infinity)
                    .confirmationDialog("Törlöd ezt az alkalmat?", isPresented: $confirmDelete, titleVisibility: .visible) {
                        PCSystemButton("Törlés", role: .destructive) { Task { await delete() } }
                        PCSystemButton("Mégse", role: .cancel) {}
                    } message: {
                        Text("Kikerül a naplóból és a heti számból is. Ezt nem lehet visszavonni.")
                    }
            }
        } foot: {
            PCSheetFoot("Mentés", busy: busy, problem: problem) { Task { await save() } }
        }
        .environment(\.pcSkin, .edzes)
    }
}

// MARK: - Ma kihagyom

extension SportSkipSheet {
    var porcelain: some View {
        PCSheetPage("Kihagyod a \(date.map(hetDayAdjective) ?? "mai") \(sportAccusative(kind))?", scene: "kihagy", onClose: { dismiss() }) {
            Text([date.map { hetDayLine($0, today: "") } ?? "Ma", tonight?.time.map(hetClock)].compactMap { $0 }.joined(separator: " · ")).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                .padding(.horizontal, 4)
            Text("Az ok nem kötelező, de segít: betegségnél nem számít kihagyásnak, és a kondit is ehhez igazítom.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
            NKFlowRow {
                ForEach(SportSkipReason.allCases, id: \.self) { r in
                    PCChip(r.label, selected: r == reason) { reason = r }
                        .accessibilityLabel(r.label)
                }
            }
        } foot: {
            PCSheetFoot("Kihagyom", busy: busy, problem: problem) { Task { await send() } }
        }
        .environment(\.pcSkin, .edzes)
    }
}

// MARK: - A heti rend: egy rendszeres alkalom

extension SportSlotSheet {
    var porcelain: some View {
        PCSheetPage(isNew ? "Új rendszeres alkalom" : sportSlotTitle(slot),
                    scene: TrainScene.sport(SportKind(wire: slot.sport), label: slot.sport), onClose: { dismiss() }) {
            PSportKindPicker(selected: SportKind(wire: slot.sport)) { slot.sport = $0.rawValue }
            PSportDayPicker(day: slot.dayOfWeek) { slot.dayOfWeek = $0 }
            PCStepper(label: "Kezdés", value: slot.time,
                      onDown: { slot.time = sportShiftTime(slot.time, by: -15) }, onUp: { slot.time = sportShiftTime(slot.time, by: 15) })
            PCStepper(label: "Hossz", value: sportLength(slot.durationMin),
                      onDown: { slot.durationMin = max(15, slot.durationMin - 15) }, onUp: { slot.durationMin = min(360, slot.durationMin + 15) })
            PSportMatchPicker(match: Binding(get: { slot.isMatch }, set: { slot.kind = $0 ? "match" : "training" }))
            PSportField(title: "Hol?", prompt: "például: Sportcsarnok", text: $place)
            let effect = sportSlotEffect(edited, others: others, week: week)
            PSportEffect(text: effect.text, clash: effect.clash)
            if !isNew {
                PCSecondaryButton("Alkalom törlése", symbol: "trash", destructive: true) {
                    Task { await run { try await delete(slot) } }
                }
                .disabled(busy)
                .frame(maxWidth: .infinity)
            }
        } foot: {
            PCSheetFoot(problem != nil ? "Újra próbálom" : isNew ? "Felveszem" : "Mentés", busy: busy, problem: problem) {
                Task { await run { try await save(edited) } }
            }
        }
        .environment(\.pcSkin, .edzes)
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "sportAutoSave") { await run { try await save(edited) } } }
        #endif
    }
}

// MARK: - Egyszeri esemény

extension SportEventSheet {
    /// A saved event is read and deleted (no foot); a new one is a form with its foot.
    @ViewBuilder var porcelain: some View {
        if let e = existing {
            PCSheetPage(sportEventTitle(e), scene: "naptar", onClose: { dismiss() }) {
                PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .load, lead: true) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(sportEventDateLabel(e.date)) · \(sportEventLine(e))").font(PCFont.tile).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(sportEventEffect).font(PCFont.body).foregroundStyle(PCHue.load.text).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                if let problem {
                    Text(problem).font(PCFont.footnote).foregroundStyle(PC.worse).fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                }
                PCSecondaryButton(busy ? "Törlöm…" : problem != nil ? "Újra próbálom a törlést" : "Esemény törlése",
                                  symbol: "trash", destructive: true) {
                    Task { await run { try await delete(e) } }
                }
                .disabled(busy)
                .frame(maxWidth: .infinity)
            }
            .environment(\.pcSkin, .edzes)
        } else {
            PCSheetPage("Mikor lesz?", scene: "naptar", onClose: { dismiss() }) {
                PSportKindPicker(selected: SportKind(wire: draft.sport)) { draft.sport = $0.rawValue }
                PCStepper(label: "Melyik nap?", value: sportEventDateLabel(draft.date),
                          onDown: { if draft.date > today { draft.date = sportAddDays(draft.date, -1) } },
                          onUp: { if draft.date < sportAddDays(today, 365) { draft.date = sportAddDays(draft.date, 1) } })
                PCStepper(label: "Kezdés", value: draft.time,
                          onDown: { draft.time = sportShiftTime(draft.time, by: -15) }, onUp: { draft.time = sportShiftTime(draft.time, by: 15) })
                PCStepper(label: "Hossz", value: sportLength(draft.durationMin),
                          onDown: { draft.durationMin = max(15, draft.durationMin - 15) }, onUp: { draft.durationMin = min(360, draft.durationMin + 15) })
                PSportMatchPicker(match: Binding(get: { draft.kind == "match" }, set: { draft.kind = $0 ? "match" : "training" }))
                PSportField(title: "Hol?", prompt: "például: Sportcsarnok", text: $place)
                let day = sportEventDateLabel(draft.date)
                PSportEffect(text: "\(day.prefix(1).uppercased() + day.dropFirst()) \(draft.time)-kor \(draft.sportKind.name.lowercased()), \(sportLength(draft.durationMin)). \(sportEventEffect)")
            } foot: {
                PCSheetFoot(problem != nil ? "Újra próbálom" : "Felveszem", busy: busy, problem: problem) {
                    var d = draft
                    d.location = place
                    Task { await run { try await create(d) } }
                }
            }
            .environment(\.pcSkin, .edzes)
        }
    }
}

// MARK: - „Miért?"

/// The „miért?" page of one Test hint: what Atlas sees, who sees what in it, the closing.
struct PSportWhyPage: View {
    let why: SportWhy
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PCSheetPage(why.title, onClose: { dismiss() }) {
            Text(why.sub).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
            if !why.facts.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    PSportSubhead(title: "Amit látok") { EmptyView() }
                    PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .load, lead: true) {
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .top, spacing: 18) { facts }
                            VStack(alignment: .leading, spacing: 12) { facts }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            if !why.experts.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    PSportSubhead(title: "Ki mit lát benne") { EmptyView() }
                    PCWell(padding: 0, radius: PC.tileRadius) {
                        VStack(spacing: 0) {
                            ForEach(Array(why.experts.enumerated()), id: \.offset) { i, e in
                                if i > 0 { PCRule(inset: 18) }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(e.label).font(PCFont.label).foregroundStyle(PCHue.load.text)
                                    Text(e.text).font(PCFont.body).italic(e.doubt)
                                        .foregroundStyle(e.doubt ? PC.ink2 : PC.ink).fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
            }
            PCSheetNote(why.closing)
        }
        .environment(\.pcSkin, .edzes)
    }

    private var facts: some View {
        ForEach(Array(why.facts.enumerated()), id: \.offset) { _, f in
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(f.value).font(PCFont.number(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    Text(f.unit).font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                Text(f.label).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Form parts of the Sport sheets

/// The noticed stretch, his to correct in five-minute steps, and what the body did in it as one quiet sentence.
struct PSportDetected: View {
    let movement: DetectedMovement
    @Binding var start: Date
    @Binding var minutes: Int

    var body: some View {
        PCStepper(label: movement.isToday(now: BoopClock.now()) ? "Kezdés" : "Kezdés tegnap", value: clockLabel(start),
                  onDown: { shift(-5) }, onUp: { shift(5) })
        PCStepper(label: "Hossz", value: sportLength(minutes),
                  onDown: { minutes = max(5, minutes - 5) }, onUp: longer)
        if let line {
            Text(line).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }

    /// Never ends in the future, never longer than ten hours (the server's limit).
    private func longer() {
        let untilNow = Int(BoopClock.now().timeIntervalSince(start) / 60)
        minutes = max(minutes, min(600, untilNow, minutes + 5))
    }

    /// Stays on its own day and never ends in the future.
    private func shift(_ m: Int) {
        let next = start.addingTimeInterval(Double(m) * 60)
        guard Calendar.current.isDate(next, inSameDayAs: movement.start),
              next.addingTimeInterval(Double(minutes) * 60) <= BoopClock.now() || m < 0 else { return }
        start = next
    }

    /// The energy follows the length he sets.
    private var line: String? {
        switch (movement.avgHr, movement.kcal(for: minutes)) {
        case let (hr?, k?): return "Az átlagpulzusod \(hr) volt, és nagyjából \(k)\u{00A0}kcal fogyott."
        case let (hr?, nil): return "Az átlagpulzusod \(hr) volt."
        case let (nil, k?): return "Nagyjából \(k)\u{00A0}kcal fogyott."
        default: return nil
        }
    }
}

/// „Milyen sport?": the fourteen kinds as chips that wrap whole words; the chosen one in the action colour.
struct PSportKindPicker: View {
    let selected: SportKind
    /// false = the sheet's own title asks the question; the row then says it only aloud.
    var headed = true
    let pick: (SportKind) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if headed {
                Text("Milyen sport?").font(PCFont.bodyStrong).foregroundStyle(PC.ink2).padding(.horizontal, 4)
                    .accessibilityAddTraits(.isHeader)
            }
            NKFlowRow {
                ForEach(SportKind.chips, id: \.self) { k in
                    // the question is answered by „Egyéb", not by „Sport"
                    let name = k == .other ? "Egyéb" : k.name
                    PCChip(name, selected: k == selected) { pick(k) }
                        .accessibilityLabel(name)
                }
            }
        }
    }
}

/// „Melyik nap?": seven raised day tiles, the chosen one pressed in, in the page's rose.
struct PSportDayPicker: View {
    let day: Int
    let pick: (Int) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Melyik nap?").font(PCFont.bodyStrong).foregroundStyle(PC.ink2).padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { d in
                    let on = d == day
                    Button { pick(d) } label: {
                        Text(sportDayTiles[d]).font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(on ? PCHue.load.text : PC.ink2)
                            .lineLimit(1).minimumScaleFactor(0.5)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background { if on { PCPressed(radius: 14, tint: .load) } else { PCRaised(radius: 14) } }
                            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(PCPress())
                    .accessibilityLabel(sportDayNames[d])
                    .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                }
            }
        }
    }
}

/// „Edzés vagy meccs?": two raised halves of one tray, the chosen one pressed in.
struct PSportMatchPicker: View {
    @Binding var match: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Edzés vagy meccs?").font(PCFont.bodyStrong).foregroundStyle(PC.ink2).padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 4) {
                half("Edzés", on: !match) { match = false }
                half("Meccs", on: match) { match = true }
            }
            .padding(5)
            .background { PCRaised(radius: 25) }
        }
    }

    private func half(_ t: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(on ? PCHue.load.text : PC.ink2)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background { if on { PCPressed(radius: 20, tint: .load) } }
                .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

/// A text field in a pressed-in well (the place, the note).
struct PSportField: View {
    let title: String
    let prompt: String
    @Binding var text: String
    var multiline = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink2).padding(.horizontal, 4).accessibilityHidden(true)
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(PC.ink3), axis: multiline ? .vertical : .horizontal)
                .font(.body).foregroundStyle(PC.ink).padding(14)
                .background { PCPressed(radius: 16) }
                .accessibilityLabel(title)
        }
    }
}

/// The effort, one to ten: ten small raised tiles, the chosen one pressed in; two rows of five at the largest sizes.
struct PSportEffort: View {
    let rpe: Int
    let pick: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let rows: [ClosedRange<Int>] = typeSize.isAccessibilitySize ? [1...5, 6...10] : [1...10]
        VStack(spacing: 6) {
            ForEach(rows, id: \.lowerBound) { r in
                HStack(spacing: 4) {
                    ForEach(Array(r), id: \.self) { n in
                        let on = n == rpe
                        Button { pick(n) } label: {
                            Text("\(n)").font(PCFont.number(16, on ? .bold : .medium, relativeTo: .subheadline))
                                .foregroundStyle(on ? PCHue.load.text : PC.ink2)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background { if on { PCPressed(radius: 12, tint: .load) } else { PCRaised(radius: 12) } }
                                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(PCPress())
                        .accessibilityLabel("Megterhelés \(n)")
                        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                    }
                }
            }
        }
    }
}

/// „Ez változik": what a slot or event changes in the week, read only; a clash with the gym in the bad mark's red.
struct PSportEffect: View {
    let text: String
    var clash: String?
    var body: some View {
        PCWell(padding: 16, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Ez változik").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                Text(text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if let clash {
                    Text(clash).font(PCFont.body).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}
