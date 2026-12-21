import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the running workout (Átépítés 18 · Edzés közben, `mezo-r36n9.421.40`).
//
// **The player's own face in the new look, nothing else.** This is an extension of `WorkoutPlayer`: the same state
// (`kg`, `reps`, `rir`, `sheet`, `feedback`…), the same `session`, the same writes (`logSet`, `logLeg`, `sendNew`,
// `onLogged`…), the same tick and the same sheets' enum. `WorkoutPlayer.body` picks this face when `PorcelanLook.on`.
//
// A re-skin, not a redesign (owner, 2026-12-21): every screen keeps its blocks in today's order — the header and the
// strip; the exercise card, the scales, the plan and the sets, the one button; the rest with its verdict, the sets, what
// comes next and the two buttons; the three questions; the technique steps; the half reps — and every word. Only the
// materials change: the porcelain ground in the Edzés rose, raised = tappable, pressed in = read, clay icons, Outfit
// numbers, the teal action.
//
// The swap, the records, the technique video and the gym keep today's sheets until row 17; the briefing until row 19.

extension WorkoutPlayer {
    var porcelainFace: some View {
        ZStack {
            PCGround().ignoresSafeArea()
            VStack(spacing: 0) {
                pHeader
                ScrollView {
                    VStack(spacing: 18) {
                        switch session.step {
                        case .set: pLifting
                        case .rest: pResting
                        case .debrief: pDebrief
                        case .techniqueRest, .leg: pTechniqueStep
                        case .partials: pPartials
                        case .finish: pAllDone
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 40)
                }
                .scrollIndicators(.hidden)
            }
        }
        .environment(\.pcSkin, .edzes)
    }

    // MARK: - The top

    private var pHeader: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                PCRoundButton("chevron.down", label: "Kis méretre — az edzés tovább fut", action: onMinimise)
                    .frameProbe("player.minimise")
                VStack(spacing: 1) {
                    Text(title).font(PCFont.display(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink).lineLimit(1)
                    Text("\(minutes) perc · \(session.progress.done) / \(session.progress.total) szett")
                        .font(PCFont.number(13, .medium, relativeTo: .caption)).foregroundStyle(PC.ink2)
                }
                .frame(maxWidth: .infinity)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                PCRoundButton("ellipsis", label: "Mit csinálunk ezzel a gyakorlattal?") {
                    if let id = session.currentExerciseId { sheet = .exerciseMenu(id) }
                }
                .disabled(session.currentExerciseId == nil)
                .frameProbe("player.menu")
            }
            PKozbenStrip(groups: strip)
                .padding(.horizontal, 4)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    // MARK: - Lifting

    @ViewBuilder private var pLifting: some View {
        if let e = session.current {
            VStack(spacing: 16) {
                pExerciseHead(e)
                if let note = e.note, !note.isEmpty {
                    Button { sheet = .note(e.id) } label: {
                        HStack(alignment: .top, spacing: 10) {
                            PCSymbol("book.fill", size: 22)
                            Text(note).font(PCFont.footnote).foregroundStyle(PC.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .background { PCRaised(radius: 18) }
                        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(PCPress())
                    .accessibilityLabel("Jegyzet: \(note)")
                    .accessibilityHint("Megnyitja a jegyzetet")
                    .frameProbe("player.note")
                }
                if let plan = e.plan(at: e.logged.count), plan.technique == .topPause, let seconds = plan.topHoldSec {
                    HStack(alignment: .top, spacing: 10) {
                        PCSymbol("timer", size: 22)
                        Text("Minden ismétlés tetején tartsd meg \(seconds) másodpercig.")
                            .font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .pkWell()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Minden ismétlés tetején tartsd meg \(seconds) másodpercig.")
                }
            }
            .pkCard(lead: true)

            pNumberPads
            VStack(spacing: 18) {
                pPlanLine(e)
                pSetList(e)
            }
            .pkCard(padding: 14)

            pPrimary(liftLabel(e)) { logSet() }
        }
    }

    private func pExerciseHead(_ e: SessionExercise) -> some View {
        HStack(alignment: .top, spacing: 13) {
            if showsVideoButton(e) {
                Button { openTechnique(e.id) } label: {
                    pThumb(e, size: 58)
                        .overlay(alignment: .bottomTrailing) { PKozbenPlayBadge().offset(x: 4, y: 4) }
                        .frame(width: 58, height: 58)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("Technikavideó megnyitása")
                .frameProbe("player.videoButton")
            } else {
                pThumb(e, size: 58)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(e.name).font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let line = TechniqueHeadline.today(technique: e.liveTechnique, challenge: e.liveChallenge,
                                                      best: e.challengeBest) {
                    PKozbenHeadline(text: line, challenge: e.liveChallenge, technique: techniqueToShow(e))
                        .padding(.top, 3)
                }
                if let line = TechniqueHeadline.skipped(e.skippedToday, keptTechnique: e.liveTechnique) {
                    PKozbenSkippedLine(text: line, challenge: e.skippedToday?.challenge == true)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frameProbe("player.head")
    }

    /// The server's demo still, rounded like the cards, on a white seat.
    private func pThumb(_ e: SessionExercise, size: CGFloat) -> some View {
        NKRemoteThumb(BoopConfig.mediaURL(photo(for: e)), size: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .background { PCRaised(radius: size * 0.28).padding(-2) }
    }

    private var pNumberPads: some View {
        let plan = session.current.flatMap { $0.plan(at: $0.logged.count) }
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                PKozbenScale(label: "Súly · kg", value: kg, step: 0.5, range: 0...300, tag: tag, plan: plan?.targetKg,
                             format: { $0 > 0 ? Self.plain($0) : "–" },
                             onChange: { kg = $0; touched = true },
                             onSet: { typed in if let v = Self.decimal(typed) { kg = max(0, v); touched = true } })
                .frameProbe("player.kg")
                PKozbenScale(label: "Ismétlés", value: Double(reps), step: 1, range: 1...60, tag: tag,
                             plan: plan?.targetReps.map(Double.init), format: { "\(Int($0))" },
                             onChange: { reps = max(1, Int($0)); touched = true },
                             onSet: { typed in if let v = Int(typed.filter(\.isNumber)), v > 0 { reps = v; touched = true } })
                .frameProbe("player.reps")
            }
            PCStepper(label: "Tartalék · ismétlés", value: rir >= 5 ? "5+" : "\(rir)",
                      onDown: { rir = max(0, rir - 1) }, onUp: { rir = min(5, rir + 1) })
            .frameProbe("player.rir")
        }
    }

    /// The plan's own line, which stays whatever the scales say: the chart icon, the three numbers in wells, his best in
    /// gold beside them, one bar per set.
    private func pPlanLine(_ e: SessionExercise) -> some View {
        let plan = e.plan(at: e.logged.count)
        let known = plan?.targetKg.map { nkKg($0) }
        let special = plan?.technique != nil
        let best: String? = e.bestKg.map { kg in [nkKg(kg), e.bestReps.map { "× \($0)" }].compactMap { $0 }.joined(separator: " ") }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                PCSymbol(special ? "sparkles" : "chart.bar.fill", size: 30).frame(width: 34, height: 34)
                // The set's place is drawn by the strip below and the medal says „record": no grey lines (owner,
                // 2026-12-21). VoiceOver still hears both.
                Text(special ? "Különleges szett jön" : "A terv erre a szettre")
                    .font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    .accessibilityLabel((special ? "Különleges szett jön, " : "A terv erre a szettre, ")
                        + (e.logged.count < e.setCount ? "\(e.logged.count + 1). szett / \(e.setCount)" : "\(e.logged.count + 1). szett"))
                Spacer(minLength: 6)
                if let best {
                    HStack(spacing: 6) {
                        PCSymbol("medal.fill", size: 22)
                        Text(best).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PKozben.goldText)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Csúcsod: \(best)")
                }
            }
            if known == nil {
                Text("Ehhez még nincs ajánlott súly, az első alkalom után lesz.").font(PCFont.footnote).foregroundStyle(PC.ink2)
            }
            HStack(spacing: 8) {
                pPlanChip(known ?? "–", "súly", ink: PKozben.hue.text)
                pPlanChip(plan?.targetReps.map { "\($0)" } ?? "–", "ismétlés", ink: PC.ink)
                pPlanChip(plan?.targetRIR.map { "\($0)" } ?? "–", "tartalék", ink: PC.ink)
            }
            HStack(spacing: 5) {
                ForEach(0..<max(e.setCount, 1), id: \.self) { i in
                    Capsule().fill(i < e.logged.count ? AnyShapeStyle(PKozben.hue.strong)
                                   : i == e.logged.count ? AnyShapeStyle(PKozben.hue.strong.opacity(0.4)) : AnyShapeStyle(PC.ink3.opacity(0.18)))
                        .frame(height: 5)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private func pPlanChip(_ value: String, _ label: String, ink: Color) -> some View {
        VStack(spacing: 1) {
            Text(value).font(PCFont.number(17, .semibold, relativeTo: .headline)).foregroundStyle(ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption2).foregroundStyle(PC.ink3)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 8)
        .pkWell(radius: 14)
    }

    private func pSetList(_ e: SessionExercise) -> some View {
        PKozbenSetTable {
            ForEach(Array(e.logged.enumerated()), id: \.element.id) { i, set in
                PKozbenSetRow(index: i + 1, kg: set.kg.map(Self.plain) ?? "–", reps: "\(set.reps)",
                              reserve: set.rir.map { "\($0)" } ?? "–",
                              mark: mark(set.verdict), special: set.technique != nil) { sheet = .editSet(set.id) }
                if let note = TechniqueLines.rowNote(plan: nil, logged: set) { pTechniqueNote(note, set.technique) }
            }
            ForEach(e.logged.count..<max(e.logged.count, e.setCount), id: \.self) { i in
                let plan = e.plan(at: i)
                PKozbenSetRow(index: i + 1, kg: plan?.targetKg.map(Self.plain) ?? "–",
                              reps: plan?.targetReps.map { "\($0)" } ?? "–",
                              reserve: plan?.targetRIR.map { "\($0)" } ?? "–",
                              mark: i == e.logged.count ? .now : .planned, special: plan?.technique != nil)
                if let plan, let note = TechniqueLines.rowNote(plan: plan, logged: nil) { pTechniqueNote(note, plan.technique) }
            }
        }
        .frameProbe("player.sets")
    }

    private func pTechniqueNote(_ text: String, _ t: SetTechnique?) -> some View {
        let challenge = t == .partials && session.current?.liveChallenge == true
        return HStack(spacing: 6) {
            if let t {
                if challenge { PCSymbol("flag.fill", size: 14) } else { PlanMark(techniqueMark(t), color: PKozben.hue.text, size: 12) }
            }
            Text(challenge ? "kihívás · \(text)" : text).font(.caption2.weight(.medium)).foregroundStyle(PKozben.hue.text)
                .lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.leading, 38)
        .padding(.top, -2)
    }

    // MARK: - Rest

    @ViewBuilder private var pResting: some View {
        if let current = session.current {
            PCBeside("szunet", height: 150, maxWidth: 130) {
                PKozbenRestBar(remaining: remaining, total: session.restTotal ?? WorkoutSession.restSeconds)
                    .padding(.vertical, 6)
                    .frameProbe("player.restbar")
            }
            if let done = session.lastLogged { pVerdictCard(done.set, exercise: done.exercise) }
            pSetList(current).pkCard(padding: 14)
            if let next = nextUp { pNextRow(next) }
            HStack(spacing: 10) {
                PKozbenButton(title: "+30 mp", primary: false) { session.addRest() }
                    .frameProbe("player.add30")
                PKozbenButton(title: "Tovább", trailing: "chevron.right") { session.skipRest() }
                    .frameProbe("player.skipRest")
            }
        }
    }

    /// The verdict of the set just done — the reason the rest screen exists. The lead card of the rest, in the rose.
    private func pVerdictCard(_ logged: SessionSet, exercise: SessionExercise) -> some View {
        #if DEBUG
        let set = RecordsDemo.rest(logged)
        #else
        let set = logged
        #endif
        return HStack(alignment: .top, spacing: 12) {
            Group {
                switch set.verdict {
                case .record: PCSymbol("medal.fill", size: 30)
                case .below: PCSymbol("arrow.down.right").font(.system(size: 20, weight: .bold)).foregroundStyle(PC.worse)
                default: PCSymbol("arrow.up.right").font(.system(size: 20, weight: .bold)).foregroundStyle(PC.better)
                }
            }
            .frame(width: 30)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(verdictEyebrow(set, exercise))
                    .font(PCFont.number(12, .medium, relativeTo: .caption2)).foregroundStyle(PC.ink2)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.8)
                Text(set.recordMark.map(recordTitle) ?? set.verdict.hungarian)
                    .font(PCFont.display(21, .semibold, relativeTo: .title3))
                    .foregroundStyle(set.verdict == .record ? PKozben.goldText : PC.ink)
                Text(verdictLine(set, exercise))
                    .font(PCFont.footnote).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .pkCard(lead: true, padding: 15)
        .accessibilityElement(children: .combine)
        .frameProbe("player.verdict")
    }

    private func pNextRow(_ next: (exercise: SessionExercise, setIndex: Int)) -> some View {
        HStack(spacing: 12) {
            pThumb(next.exercise, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text("Következik · \(next.setIndex + 1). szett / \(next.exercise.setCount)")
                    .font(.caption2.weight(.medium)).foregroundStyle(PC.ink3)
                Text("\(next.exercise.name) · \(planText(next.exercise, next.setIndex))")
                    .font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(13)
        .pkWell(radius: 22)
        .accessibilityElement(children: .combine)
        .frameProbe("player.next")
    }

    // MARK: - Inside a technique set

    @ViewBuilder private var pTechniqueStep: some View {
        if let e = session.current, let run = session.technique, let plan = techniquePlanOfRun(e) {
            pExerciseHead(e).pkCard()
            let card = TechniqueLines.lines(plan: plan, run: run)
            let resting: Bool = { if case .techniqueRest = session.step { return true } else { return false } }()
            PKozbenStepCard(technique: run.technique, lines: card.lines, current: card.current,
                            remaining: resting ? techniqueRemaining : nil, total: run.restTotal)
            if resting {
                HStack(spacing: 10) {
                    pSecondary("Elég volt · befejezem") { stopSteps() }
                    PKozbenButton(title: "Kezdem", trailing: "chevron.right") { session.skipTechniqueRest() }
                        .frameProbe("player.tech.start")
                }
            } else {
                pLegPads(run)
                pPrimary(legLabel(run)) { logLeg() }
                pSecondary("Elég volt · befejezem a sorozatot") { stopSteps() }
            }
        }
    }

    private func pLegPads(_ run: TechniqueRun) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                PKozbenScale(label: "Súly · kg", value: kg, step: 0.5, range: 0...300,
                             format: { $0 > 0 ? Self.plain($0) : "–" },
                             onChange: { kg = $0; touched = true },
                             onSet: { typed in if let v = Self.decimal(typed) { kg = max(0, v); touched = true } })
                PKozbenScale(label: "Ismétlés", value: Double(reps), step: 1, range: 0...60,
                             format: { "\(Int($0))" },
                             onChange: { reps = max(0, Int($0)); touched = true },
                             onSet: { typed in if let v = Int(typed.filter(\.isNumber)), v >= 0 { reps = v; touched = true } })
            }
            if run.next?.kind == .drop, let main = run.main.kg {
                Text("\(run.next?.dropPercent ?? 30)%-kal kevesebb, mint \(nkKg(main))")
                    .font(.caption.weight(.medium)).foregroundStyle(PKozben.hue.text)
            } else if run.next?.kind == .mini, let min = run.next?.minReps {
                Text("Ha \(min)-nál kevesebb jön ki, ott a vége.").font(.caption).foregroundStyle(PC.ink2)
            }
        }
    }

    @ViewBuilder private var pPartials: some View {
        if let e = session.current {
            PKozbenPartials(count: $partials, best: e.liveChallenge ? e.challengeBest : nil, challenge: e.liveChallenge)
            pPrimary(partials == 0 ? "Most nem megy · kihagyom" : "Megvan: \(partials) félismétlés") {
                let before = sentIds
                let step = partials == 0 ? session.endTechnique() : session.logLeg(kg: nil, reps: partials)
                partials = 0
                sendNew(since: before)
                if step == .finish { onFinish() }
            }
        }
    }

    // MARK: - The three questions

    @ViewBuilder private var pDebrief: some View {
        if let e = session.current {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("\(e.name) kész").font(.caption.weight(.medium)).foregroundStyle(PC.ink2)
                    if e.recordCount > 0 {
                        HStack(spacing: 4) {
                            PCSymbol("medal.fill", size: 16)
                            Text("\(e.recordCount) rekord").font(.caption2.weight(.semibold)).foregroundStyle(PKozben.goldText)
                        }
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Capsule().fill(PKozben.gold.opacity(0.16)))
                    }
                }
                Text("Hogy ment?").font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                if let line = partialsLine(e) {
                    HStack(spacing: 6) {
                        if line.beaten { PCSymbol("medal.fill", size: 16) } else { PCSymbol("flag.fill", size: 16) }
                        Text(line.text).font(.footnote.weight(.medium)).foregroundStyle(line.beaten ? PKozben.goldText : PC.ink2)
                    }
                    .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if case .rest = session.step {} else if nextUp != nil {
                PKozbenRestBar(remaining: remaining, total: session.restTotal ?? WorkoutSession.restSeconds)
            }
            pSetList(e).pkCard(padding: 14)

            VStack(spacing: 18) {
                pQuestion("Pumpa · érzed?", ["Semmi", "Enyhe", "Jó", "Brutális"], value: $feedback.pump)
                pQuestion("Ízületi fájdalom", ["Nincs", "Enyhe", "Erős"], value: $feedback.jointPain)
                pQuestion("Akarunk még?", ["Kevés volt", "Pont jó", "Sok volt"], value: $feedback.workload)
            }
            // White, not the rose lead: a chosen answer is pressed in, in the rose, and must stand out from its card.
            .pkCard()

            Button { sheet = .note(e.id) } label: {
                HStack(spacing: 10) {
                    PCSymbol("book.fill", size: 22)
                    Text(e.note?.isEmpty == false ? e.note! : "Jegyzet a következő alkalomra")
                        .font(PCFont.footnote).foregroundStyle(e.note?.isEmpty == false ? PC.ink : PC.ink3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(13)
                .background { PCRaised(radius: 22) }
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(PCPress())
            .frameProbe("player.debrief.note")

            pPrimary(nextUp == nil ? "Mentés · edzés vége" : "Mentés · tovább") {
                let id = e.id
                let step = session.finishExercise(feedback)
                onExerciseDone(id, feedback)
                feedback = ExerciseFeedback()
                if step == .finish { onFinish() }
            }
        }
    }

    /// One question as equal raised choices; the chosen one pressed in, in the rose (the canon's choice tiles).
    private func pQuestion(_ title: String, _ options: [String], value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
            HStack(spacing: 7) {
                ForEach(Array(options.enumerated()), id: \.offset) { i, option in
                    let on = value.wrappedValue == i
                    Button { value.wrappedValue = i } label: {
                        Text(option)
                            .font(.system(.footnote, design: .rounded).weight(on ? .semibold : .medium))
                            .foregroundStyle(on ? PKozben.hue.text : PC.ink2)
                            .lineLimit(1).minimumScaleFactor(0.75)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background { if on { PCPressed(radius: 22, tint: PKozben.hue) } else { PCRaised(radius: 22) } }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PCPress(tick: false))
                    .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
                }
            }
            .sensoryFeedback(.selection, trigger: value.wrappedValue)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .frameProbe("player.q.\(title)")
    }

    // MARK: - Nothing left

    private var pAllDone: some View {
        VStack(spacing: 18) {
            Text("Minden gyakorlat végére értél.")
                .font(PCFont.body).foregroundStyle(PC.ink)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            pPrimary("Lezárom az edzést") { onFinish() }
        }
        .padding(.top, 60)
        .opacity(allDoneShown ? 1 : 0)
        .allowsHitTesting(allDoneShown)
        .accessibilityHidden(!allDoneShown)
        .task {
            try? await Task.sleep(for: .milliseconds(800))
            if !Task.isCancelled { allDoneShown = true }
        }
    }

    // MARK: - Shared bits

    private func pPrimary(_ label: String, action: @escaping () -> Void) -> some View {
        PKozbenButton(title: label, symbol: "checkmark", height: 60, action: action)
            .padding(.top, 2)
            .frameProbe("player.primary")
    }

    private func pSecondary(_ label: String, action: @escaping () -> Void) -> some View {
        PKozbenButton(title: label, primary: false, action: action)
            .frameProbe("player.secondary.\(label)")
    }
}
