import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Alvás: why it matters, how much and from when; the two chains

/// Between food and sleep: how much sleep his week asks for, from his own numbers only.
struct PRVAlvasKoz: View {
    @Environment(RTModel.self) private var d
    @Environment(\.prvMove) private var move
    @Environment(RTWizardFlow.self) private var flow
    var body: some View {
        PCShowPage(picture: "pc-ind-hajnal", title: "Az izom alvás közben nő",
                   text: "A mély alvásban szabadul fel a legtöbb növekedési hormon. Az edzéseidből számolom, mennyi kell.",
                   mark: PRVLines.mark(.alvasKoz, lancaidOn: flow.lancaidOn()), onBack: move.back) {
            PRVFacts(facts: [PRVFact(symbol: "dumbbell.fill", value: "\(d.gym + d.volley) alkalom", name: "Terhelésed a héten"),
                             PRVFact(symbol: "moon.fill", value: PRVLines.hours(d.sleepMin), name: "Alvás éjszakánként")], hue: .lavender)
        } foot: {
            PCStepFoot("Tovább", action: move.next)
        }
    }
}

/// 20 · „Mennyit aludj?" The night on top, live; its length, and the end he wants to fix.
struct PRVAlvas: View {
    @Environment(RTModel.self) private var d
    @State private var showDay = false

    var body: some View {
        let diff = d.sleep - d.sleepMin
        PRVStep(step: .alvas, title: "Mennyit aludj?") {
            PRVNight()
            VStack(alignment: .leading, spacing: 10) {
                PRVStepper(label: "Alvás", value: PRVLines.hours(d.sleep),
                          onDown: { d.sleepSet = max(360, d.sleep - 15) }, onUp: { d.sleepSet = min(570, d.sleep + 15) })
                Text(PRVLines.sleepWhy(diff: diff, sessions: d.gym + d.volley)).font(PCFont.footnote)
                    .foregroundStyle(diff < 0 ? PCHue.load.text : PC.ink2).fixedSize(horizontal: false, vertical: true)
                if diff != 0 { PCSecondaryButton("Vissza az ajánlottra: \(PRVLines.hours(d.sleepMin))") { d.sleepSet = nil } }
            }
            VStack(alignment: .leading, spacing: 10) {
                PRVGroupHead(title: "Melyik legyen fix?")
                PRVKeys(options: [0, 1], selected: d.anchor, name: { $0 == 0 ? "Az ébredés" : "A lefekvés" },
                        spoken: { $0 == 0 ? "Az ébredés legyen fix" : "A lefekvés legyen fix" }) { d.anchor = $0 }
                PRVStepper(label: d.anchor == 0 ? "Ébredés" : "Lefekvés", value: d.anchor == 0 ? rtTime(d.wake) : d.bedtime,
                          onDown: { d.wake = PRVLines.clock(d.wake, moved: -15) }, onUp: { d.wake = PRVLines.clock(d.wake, moved: 15) })
            }
            PRVDoor(symbol: "calendar", title: "Egy napod", line: "Az étkezéseiddel és az edzéseddel") { showDay = true }
        }
        .sheet(isPresented: $showDay) { PRVDaySheet().environment(d).pcSheetStyle([.large]) }
    }
}

/// The night, read: going to bed on the left, waking on the right, the sleep between them as a drawn arc.
struct PRVNight: View {
    @Environment(RTModel.self) private var d
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        VStack(alignment: .leading, spacing: 10) {
            layout {
                end("moon.fill", d.bedtime)
                Capsule().fill(LinearGradient(colors: [PCHue.lavender.strong, PCHue.food.strong], startPoint: .leading, endPoint: .trailing))
                    .frame(height: 8).frame(maxWidth: .infinity).accessibilityHidden(true)
                end("sun.max.fill", rtTime(d.wake))
            }
            Text("15 perc elalvással számolva").font(PCFont.footnote).foregroundStyle(PC.ink2)
        }
        .padding(16)
        .background { PCPressed(radius: PC.wellRadius) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Lefekvés \(d.bedtime), ébredés \(rtTime(d.wake)), 15 perc elalvással számolva")
    }
    private func end(_ symbol: String, _ time: String) -> some View {
        HStack(spacing: 8) {
            PCSymbol(symbol, size: 24).foregroundStyle(PCHue.lavender.text)
            Text(time).font(PCFont.number(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink).contentTransition(.numericText())
                .lineLimit(1).fixedSize()
        }
    }
}

/// „Egy napod": a training, a sport or a rest day in his own times, from waking to bed.
struct PRVDaySheet: View {
    @Environment(RTModel.self) private var d
    @Environment(\.dismiss) private var dismiss
    @State private var picked: PRVDayType?

    private var types: [PRVDayType] {
        PRVDayType.allCases.filter { $0 == .rest || ($0 == .gym && !d.session.isEmpty) || ($0 == .sport && d.sportOn) }
    }
    var body: some View {
        let type = picked ?? types[0]
        let l = PRVLines.moments(type, wake: d.wake, bed: d.bed, meals: d.mealTimes, session: d.session.first,
                                 sport: (d.draft.sportStart, d.draft.sportMinutes, d.sportName))
        PCSheetPage("Egy napod", onClose: { dismiss() }) {
            if types.count > 1 {
                PRVKeys(options: types, selected: type, name: \.name, spoken: \.name) { picked = $0 }
            }
            VStack(spacing: 0) {
                ForEach(Array(l.enumerated()), id: \.element.id) { i, m in
                    if i > 0 { PCRule(inset: 66) }
                    HStack(spacing: 12) {
                        PCGlyphSeat(m.symbol, hue: m.hue, size: 38)
                        Text(m.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Spacer(minLength: 6)
                        Text(rtTime(m.at)).font(PCFont.number(19, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.vertical, 4)
            .background { PCRaised(radius: PC.tileRadius) }
        } foot: {
            PCStepFoot("Kész") { dismiss() }
        }
    }
}

/// 21 · „Mi kerüljön a láncaidba?" His two chains as ropes with the habits the goal asks for; a tap leaves a new one out.
struct PRVLancaid: View {
    @Environment(RTModel.self) private var d
    @Environment(HabitStore.self) private var store: HabitStore?

    private var proposal: (morning: [SzProposedHabit], evening: [SzProposedHabit]) {
        LancaidProposal.make(goal: d.draft.goal, existing: store?.chains ?? [], resting: store?.restingMetrics ?? [])
    }
    private var kept: Set<SzProposedHabit> {
        if d.draft.lancaid == .skip { return [] }
        if case .edited(let m, let e)? = d.draft.lancaid { return Set(m + e) }
        return Set(proposal.morning + proposal.evening)
    }

    var body: some View {
        let p = proposal, skipped = d.draft.lancaid == .skip, new = (p.morning + p.evening).contains(where: \.isNew)
        PRVStep(step: .lancaid, title: "Mi kerüljön a láncaidba?",
                why: new ? "Az újak az adataidból pipálódnak. Koppints arra, amelyiket nem kéred." : "Minden megvan bennük, nincs mit hozzátenni.") {
            rope("Reggeli lánc", p.morning, hue: .food, skipped: skipped)
            rope("Esti lánc", p.evening, hue: .lavender, skipped: skipped)
        } foot: {
            PRVFoot(step: .lancaid, quiet: !new ? nil : skipped ? "Mégis kérem az új szokásokat" : "Most kihagyom") {
                d.draft.lancaid = skipped ? .accept : .skip
            }
        }
        .task { await store?.refresh() }
    }

    private func rope(_ title: String, _ habits: [SzProposedHabit], hue: PCHue, skipped: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PRVGroupHead(title: title)
            VStack(spacing: 0) {
                if habits.isEmpty {
                    Text("Ide most nem kell új szokás.").font(PCFont.body).foregroundStyle(PC.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
                }
                ForEach(Array(habits.enumerated()), id: \.element.id) { i, h in
                    let on = !h.isNew || kept.contains(h)
                    let bead = PRVBead(habit: h, on: on, hue: hue, last: i == habits.count - 1)
                    if h.isNew, !skipped {
                        Button { d.draft.lancaid = RTModel.lancaidToggled(h, choice: d.draft.lancaid, proposal: proposal) } label: { bead }
                            .buttonStyle(PCPress(tick: false))
                            .accessibilityLabel("\(h.title), \(on ? "új" : "kimarad")")
                            .accessibilityHint(on ? "Koppints, ha nem kéred" : "Koppints, ha mégis kéred")
                    } else {
                        bead.accessibilityElement(children: .ignore)
                            .accessibilityLabel(h.isNew ? "\(h.title), kimarad" : "\(h.title), már a láncodban")
                    }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background { PCRaised(radius: PC.tileRadius) }
        }
        .sensoryFeedback(.selection, trigger: kept)
    }
}

/// A habit on the rope: his own quiet, a new one filled in the chain's colour, one left out dimmed.
struct PRVBead: View {
    let habit: SzProposedHabit
    let on: Bool
    let hue: PCHue
    let last: Bool

    static func symbol(_ metric: String) -> String {
        switch metric {
        case "weight_logged_today": "scalemass.fill"
        case "breakfast_protein": "fork.knife"
        case "no_stim_after": "cup.and.saucer.fill"
        case "last_meal_before": "clock"
        case "sleep_wake_window": "sun.horizon.fill"
        case "bedtime_next_day": "bed.double.fill"
        case "training_done_today": "dumbbell.fill"
        case "ritual_closed", "intention_reflected", "intention_focus_set": "book.closed.fill"
        default: "star.fill"
        }
    }

    var body: some View {
        let lit = habit.isNew && on
        HStack(spacing: 12) {
            ZStack {
                if !last { Rectangle().fill(hue.strong.opacity(0.45)).frame(width: 3).offset(y: 28) }
                Circle().fill(PC.tile).frame(width: 40, height: 40)
                Circle().fill(lit ? hue.strong : on ? hue.soft : PC.ink3.opacity(0.18)).frame(width: 40, height: 40)
                PCSymbol(Self.symbol(habit.metric), size: 18).foregroundStyle(lit ? PC.onAction : hue.text)
                    .saturation(on ? 1 : 0).opacity(on ? 1 : 0.5)
            }
            .frame(width: 40, height: 56)
            Text(habit.title).font(lit ? PCFont.bodyStrong : PCFont.body).foregroundStyle(on ? PC.ink : PC.ink3).strikethrough(!on)
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            if habit.isNew { PCStatusPill(on ? "új" : "kimarad", hue: on ? hue : .neutral) }
        }
        .contentShape(Rectangle())
    }
}
