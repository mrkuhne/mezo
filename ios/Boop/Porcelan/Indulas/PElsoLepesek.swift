import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The first days on the Ma page (delivery 2 of `mezo-r36n9.421.18`)
//
// A person who has just finished the first run lands on an almost empty Ma page. Two things lead them on: the three
// first steps (each opens the place where it is done, and ticks itself off), and the learning indicator (how many
// nights Atlas has seen of the 14 it needs for the first connection).

/// The first steps and which of them are done.
struct ElsoLepesek: Equatable {
    enum Step: String, CaseIterable, Sendable {
        case merleg, etkezes, checkin, zaras
        var title: String {
            switch self {
            case .merleg: "Első mérlegelés"
            case .etkezes: "Első étkezés"
            case .checkin: "Első check-in"
            case .zaras: "Esti zárás"
            }
        }
        var line: String {
            switch self {
            case .merleg: "Ebből számolom ki a napi kereted."
            case .etkezes: "Fotóval, hanggal vagy kézzel."
            case .checkin: "Négy koppintás: hogy vagy most."
            case .zaras: "Egy perc a nap végén."
            }
        }
        var symbol: String {
            switch self {
            case .merleg: "scalemass.fill"
            case .etkezes: "fork.knife"
            case .checkin: "heart.fill"
            case .zaras: "moon.fill"
            }
        }
    }
    /// The steps this person has (the weigh-in only for someone who skipped it in the first run).
    var steps: [Step]
    var done: Set<Step>

    var count: Int { steps.filter(done.contains).count }
    var finished: Bool { count == steps.count }

    #if DEBUG
    static let sample = ElsoLepesek(steps: [.etkezes, .checkin, .zaras], done: [.etkezes])
    #endif

    /// The card for now, or nil: the first run was not finished in the new flow on this device, three calendar days
    /// have passed since (it leaves at the start of the fourth), or every step is done. `remembered` are the steps
    /// already seen done on an earlier day (today's meal list no longer shows yesterday's meal).
    static func of(finishedAt: Date?, now: Date, calendar: Calendar, skippedWeight: Bool, hasWeight: Bool,
                   hasMeal: Bool, hasCheckIn: Bool, hasClose: Bool, remembered: Set<Step> = []) -> ElsoLepesek? {
        guard let finishedAt,
              let end = calendar.date(byAdding: .day, value: 4, to: calendar.startOfDay(for: finishedAt)),
              now < end else { return nil }
        let steps: [Step] = (skippedWeight ? [.merleg] : []) + [.etkezes, .checkin, .zaras]
        var done = remembered.intersection(steps)
        if hasWeight, skippedWeight { done.insert(.merleg) }
        if hasMeal { done.insert(.etkezes) }
        if hasCheckIn { done.insert(.checkin) }
        if hasClose { done.insert(.zaras) }
        let card = ElsoLepesek(steps: steps, done: done)
        return card.finished ? nil : card
    }
}

extension IndulasMemory {
    /// The first steps seen done, kept for the card's three days.
    var firstStepsDone: Set<ElsoLepesek.Step> {
        get { Set((store.stringArray(forKey: "atlas.indulas.\(userId).firstStepsDone") ?? []).compactMap(ElsoLepesek.Step.init(rawValue:))) }
        nonmutating set { store.set(newValue.map(\.rawValue).sorted(), forKey: "atlas.indulas.\(userId).firstStepsDone") }
    }
    /// The first run skipped the weigh-in (the card then starts with it).
    var skippedWeight: Bool {
        get { store.bool(forKey: "atlas.indulas.\(userId).skippedWeight") }
        nonmutating set { store.set(newValue, forKey: "atlas.indulas.\(userId).skippedWeight") }
    }
}

/// The waiting plan as the short setup's goal change.
func indulasGoalChange(_ plan: IndulasWaitingPlan) -> (EvadDraft) -> EvadDraft {
    let trajectory = TDTrajectory(rawValue: plan.trajectory) ?? .maintain
    let maintain = trajectory == .maintain
    let tempo = TDTempo.allCases.indices.contains(plan.tempo) ? TDTempo.allCases[plan.tempo] : .kozepes
    let time = String(format: "%02d:%02d", plan.anchorMinute / 60, plan.anchorMinute % 60)
    let anchor = EvadSleepAnchor(anchor: plan.wake ? "WAKE" : "BED", time: time)
    return { tdGoalDraft(base: $0, trajectory: trajectory.rawValue, targetKg: maintain ? nil : plan.targetKg,
                         tempo: maintain ? nil : tempo, anchor: anchor) }
}

/// The goal chosen without a weigh-in is applied once, when the first weigh-in exists. True when it was applied now
/// (and forgotten); a failed apply keeps it for the next try.
@MainActor func applyWaitingPlan(memory: IndulasMemory, hasWeight: Bool,
                                 apply: (IndulasWaitingPlan) async throws -> Void) async -> Bool {
    guard hasWeight, let plan = memory.waitingPlan else { return false }
    do {
        try await apply(plan)
        memory.waitingPlan = nil
        return true
    } catch {
        return false
    }
}

/// The card: a short head with the count drawn, then one row a step.
struct PMaElsoLepesek: View {
    let state: ElsoLepesek
    let onOpen: (ElsoLepesek.Step) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                Text("Az első lépéseid").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                HStack(spacing: 5) {
                    ForEach(Array(state.steps.enumerated()), id: \.offset) { _, s in
                        Capsule().fill(state.done.contains(s) ? PC.action : PC.well).frame(width: 18, height: 6)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("\(state.count) kész a \(state.steps.count)-ből")
            }
            .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 8)
            ForEach(Array(state.steps.enumerated()), id: \.offset) { i, step in
                if i > 0 { PCRule(inset: 70) }
                row(step)
            }
        }
        .padding(.bottom, 6)
        .background { PCRaised(radius: PC.tileRadius) }
    }

    private func row(_ step: ElsoLepesek.Step) -> some View {
        let done = state.done.contains(step)
        return Button { onOpen(step) } label: {
            HStack(spacing: 12) {
                PCGlyphSeat(step.symbol, hue: done ? .action : .neutral, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(step.title).font(PCFont.bodyStrong).foregroundStyle(done ? PC.ink2 : PC.ink)
                    if !done { Text(step.line).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 8)
                if done {
                    Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(PC.onAction)
                        .frame(width: 24, height: 24).background(Circle().fill(PC.action)).accessibilityHidden(true)
                } else {
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 8).frame(minHeight: 58).contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
        .disabled(done)
        .accessibilityLabel(done ? "\(step.title), kész" : step.title)
    }
}

/// The learning line of the empty Ma card: the nights seen so far and what is being watched. No target number: nothing
/// happens at a fixed night, so none is promised (mezo-r36n9.526). A count shows only when a real rule is counting
/// (`wait`, the check-in's own hypothesis).
struct PMaTanulas: View {
    let nights: Int
    var wait: WaitProgress? = nil
    static let sentence = "Figyelem, hogyan függ össze az alvásod a napjaiddal."

    var body: some View {
        let seen = "\(nights) éjszakát láttam eddig."
        VStack(alignment: .leading, spacing: 8) {
            Text(seen).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            if let wait {
                PCWaitLine(wait, sentence: Self.sentence, hue: .recovery)
            } else {
                Text(Self.sentence).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wait.map { seen + " " + PCWaitWords.spoken(title: nil, state: .init($0), sentence: Self.sentence) }
                            ?? "\(seen) \(Self.sentence)")
    }
}
