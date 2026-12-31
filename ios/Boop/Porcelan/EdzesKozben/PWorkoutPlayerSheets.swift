import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the running workout's own sheets (Átépítés 18, `mezo-r36n9.421.40`): the note, the correction of a
// set, the „…" menu and „Mit csinálsz helyette?". Same rows in the same order, same words, same writes as the Világos
// ones in `WorkoutPlayer.swift`; the canon's sheet frame (`PCSheetPage`: the title big, a round close, the one saving
// action as a filled round button). The exercise's name, the old frame's eyebrow, is the quiet rose line under the title.
//
// The swap, the records, the technique video and the gym: row 17 („Edzés aloldalai", `Porcelan/EdzesAloldalak/`).

extension WorkoutPlayer {
    @ViewBuilder func porcelainSheet(for sheet: PlayerSheet) -> some View {
        switch sheet {
        case .note(let id): pNoteSheet(id).environment(\.pcSkin, .edzes).pcSheetStyle()
        case .editSet(let id): pEditSheet(id).environment(\.pcSkin, .edzes).pcSheetStyle()
        case .exerciseMenu(let id): pMenuSheet(id).environment(\.pcSkin, .edzes).pcSheetStyle()
        case .pick: pPickSheet.environment(\.pcSkin, .edzes).pcSheetStyle()
        // Row 17 (`Porcelan/EdzesAloldalak/`): the swap, the records, the technique video and the gym in Porcelán too,
        // full height as before; each sheet shows its own Porcelán face.
        case .swap(let id, let whole): swapSheet(id, wholeBlock: whole).environment(\.pcSkin, .edzes).pcSheetStyle([.large])
        case .records(let id): recordsSheet(id).environment(\.pcSkin, .edzes).pcSheetStyle([.large])
        case .technique(let id): techniqueSheet(id).environment(\.pcSkin, .edzes).pcSheetStyle([.large])
        case .gym: gymSheet?().environment(\.pcSkin, .edzes).pcSheetStyle([.large])
        }
    }

    private func pOwner(_ name: String?) -> some View {
        Text(name ?? "Gyakorlat").font(PCFont.bodyStrong).foregroundStyle(PKozben.hue.text)
            .padding(.top, -10)
    }

    private func pClose() { self.sheet = nil }

    // MARK: Note

    private func pNoteSheet(_ id: UUID) -> some View {
        PCSheetPage("Jegyzet", scene: "iras", onClose: pClose) {
            pOwner(session.exercises[id]?.name)
            VStack(alignment: .leading, spacing: 10) {
                TextField("Például: a váll végig nyugton volt", text: $noteDraft, axis: .vertical)
                    .lineLimit(3...6)
                    .font(PCFont.body).foregroundStyle(PC.ink)
                    .focused($noteFocused)
                    .padding(14)
                    .background { PCPressed(radius: 18) }
                    .frameProbe("note.field")
                    .onAppear {
                        noteOpen = id
                        noteDraft = session.exercises[id]?.note ?? ""
                        noteFocused = true
                    }
                PCSheetNote("A jegyzet a gyakorlatnál marad: edzés közben végig látod, és a következő alkalommal is itt lesz.")
            }
        } foot: {
            PCSheetFoot("Mentés") { self.sheet = nil }
                .frameProbe("note.save")
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                PCSystemButton("Kész") { noteFocused = false }
            }
        }
    }

    // MARK: Correction of a set

    private func pEditSheet(_ setId: UUID) -> some View {
        let found = session.all.compactMap { e in e.logged.first { $0.id == setId }.map { (e, $0) } }.first
        return PCSheetPage("Szett javítása", onClose: pClose) {
            pOwner(found?.0.name ?? "Szett")
            if let (e, set) = found {
                let plan = e.plan(at: e.logged.firstIndex { $0.id == setId } ?? 0)
                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        PKozbenScale(label: "Súly · kg", value: set.kg ?? 0, step: 0.5, range: 0...300, plan: plan?.targetKg,
                                     format: { $0 > 0 ? Self.plain($0) : "–" },
                                     onChange: { correct(setId, kg: $0 > 0 ? $0 : nil, reps: set.reps, rir: set.rir) },
                                     onSet: { typed in
                                         if let v = Self.decimal(typed) { correct(setId, kg: v > 0 ? v : nil, reps: set.reps, rir: set.rir) }
                                     })
                        PKozbenScale(label: "Ismétlés", value: Double(set.reps), step: 1, range: 1...60,
                                     plan: plan?.targetReps.map(Double.init), format: { "\(Int($0))" },
                                     onChange: { correct(setId, kg: set.kg, reps: max(1, Int($0)), rir: set.rir) },
                                     onSet: { typed in
                                         if let v = Int(typed.filter(\.isNumber)), v > 0 { correct(setId, kg: set.kg, reps: v, rir: set.rir) }
                                     })
                    }
                    .frameProbe("edit.scales")
                    PCStepper(label: "Tartalék", value: set.rir.map { $0 >= 5 ? "5+" : "\($0)" } ?? "–",
                              onDown: { correct(setId, kg: set.kg, reps: set.reps, rir: max(0, (set.rir ?? 2) - 1)) },
                              onUp: { correct(setId, kg: set.kg, reps: set.reps, rir: min(5, (set.rir ?? 2) + 1)) })
                    .frameProbe("edit.rir")
                    PCSheetNote("A javítás azonnal érvényes, és amint van net, a szerverre is felmegy — ugyanazt a sorozatot írja át, nem vesz fel újat.")
                }
            }
        }
    }

    // MARK: The „…" menu

    private func pMenuSheet(_ id: UUID) -> some View {
        let e = session.exercises[id]
        let left = session.progress.total - session.progress.done
        return PCSheetPage("Mit csinálunk vele?", onClose: pClose) {
            pOwner(e?.name)
            PCTray {
                // Note, records and technique sit under the exercise's name now; the two swaps and ±1 set are one row
                // each (owner, 2026-12-21: „van amit összevonni, van amit pici ikonnal kitenni").
                // On the rest, the questions and the half reps the exercise's head (and its small doors) is not on screen:
                // there the menu keeps note, records and technique, so they stay one tap away („rest or no rest").
                if !pHeadOnScreen {
                    pMenuRow("book.fill", "Jegyzet a gyakorlathoz") { sheet = .note(id) }
                    PCRule(inset: 56)
                    pMenuRow("medal.fill", "Rekordok") { sheet = .records(id) }
                    PCRule(inset: 56)
                    pMenuRow("camera.fill", "Technika") { openTechnique(id) }
                    PCRule(inset: 56)
                }
                pMenuRow("list.clipboard.fill", "Eligazítás — a mai edzés") { sheet = nil; onBriefing() }
                PCRule(inset: 56)
                PKozbenSwapRow(today: { sheet = .swap(id, false) }, forGood: { sheet = .swap(id, true) })
                PCRule(inset: 56)
                // „Foglalt a gép" and „Később csinálom meg" are one door (owner, 2026-12-21): the pick sheet offers the end of
                // the line first, then any other exercise.
                pMenuRow("clock.fill", "Most mást csinálok, ezt később") { sheet = .pick }
                PCRule(inset: 56)
                pMenuRow("forward.end.fill", "Kihagyom ezt a gyakorlatot") {
                    let before = sentIds
                    let step = session.skip(id); sendNew(since: before); sheet = nil
                    if Self.questionsFirst(step) {
                        say(Self.questionsFirstLine)
                        return
                    }
                    onSkipped(id)
                    say("Kihagyva — az összegzés nem büntet érte")
                    if step == .finish { onFinish() }
                }
            }
            if let e {
                PCStepper(label: "Szettek", value: "\(e.setCount)",
                          onDown: {
                              guard e.setCount - 1 >= max(1, e.logged.count) else { return }
                              session.dropSet(from: id)
                          },
                          onUp: { session.addSet(to: id) })
                .frameProbe("menu.sets")
            }
            PCTray {
                pMenuRow("flag.checkered", left > 0 ? "Befejezem az edzést · \(left) szett hátra" : "Lezárom az edzést") {
                    let before = sentIds
                    _ = session.endTechnique(); sendNew(since: before)
                    sheet = nil; onFinish()
                }
            }
        }
    }

    /// The lift and the technique steps draw the exercise's head with its small doors; the other screens do not.
    private var pHeadOnScreen: Bool {
        switch session.step {
        case .set, .techniqueRest, .leg: true
        default: false
        }
    }

    private func pMenuRow(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PCShelfRow(symbol: symbol, hue: PKozben.hue, title: label, opens: true)
        }
        .buttonStyle(PCPress())
        .frameProbe("menu.\(label)")
    }

    // MARK: „Mit csinálsz helyette?"

    private var pPickSheet: some View {
        let others = session.all.filter { !$0.isDone && $0.id != session.currentExerciseId }
        return PCSheetPage("Mit csinálsz helyette?", scene: "terem", onClose: pClose) {
            if others.isEmpty {
                PCWell {
                    Text("Nincs mire váltani — a mai sorból ez az egyetlen gyakorlat, ami még hátravan.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                if let current = session.currentExerciseId {
                    PCTray {
                        Button {
                            guard session.canPostpone(current) else {
                                sheet = nil
                                say("Ez az utolsó hátralévő gyakorlat, nincs mögé mit tenni.")
                                return
                            }
                            let before = sentIds
                            let step = session.postpone(current); sendNew(since: before); sheet = nil
                            say(Self.questionsFirst(step) ? Self.questionsFirstLine : "A gyakorlat a sor végére került")
                        } label: {
                            PCShelfRow(symbol: "clock.fill", hue: PKozben.hue, title: "A sor végére teszem", opens: true)
                        }
                        .buttonStyle(PCPress())
                        .frameProbe("pick.later")
                    }
                }
                PCTray {
                    ForEach(Array(others.enumerated()), id: \.element.id) { i, e in
                        if i > 0 { PCRule(inset: 70) }
                        Button {
                            let before = sentIds
                            let step = session.switchTo(e.id)
                            sendNew(since: before)
                            sheet = nil
                            say(Self.questionsFirst(step) ? Self.questionsFirstLine : "\(e.name) következik")
                        } label: {
                            HStack(spacing: 12) {
                                NKRemoteThumb(BoopConfig.mediaURL(photo(for: e)), size: 42)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(vkSentence(SubMuscles.name(e.muscle)))
                                        .font(.caption2.weight(.semibold)).foregroundStyle(PKozben.hue.text)
                                    Text(e.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1)
                                    Text("\(e.logged.count) / \(e.setCount) szett · \(planText(e, e.logged.count))")
                                        .font(PCFont.number(12, .medium, relativeTo: .caption2)).foregroundStyle(PC.ink3)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PCPress())
                        .frameProbe("pick.\(e.name)")
                    }
                }
                PCSheetNote("A terved sorrendje nem változik — ha ezzel megvagy, ott folytatod, ahol tartottál.")
            }
        }
    }
}
