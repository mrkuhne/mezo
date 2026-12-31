import SwiftUI
import BoopCore
import BoopDesign

// SPIKE (mezo-r36n9.593): the two sheets of a day in a block with alternating weeks.

enum PBlokkDaySheet: Identifiable {
    /// Which workout stands on this day.
    case put(Int)
    /// The other days of this day's workout.
    case linked(Int)
    var id: String { switch self { case .put(let i): "p\(i)"; case .linked(let i): "l\(i)" } }
}

/// What stands on the day: one of the block's workouts, nothing, or a new one.
struct PBlokkPutSheet: View {
    let model: BlockBuilderModel
    let index: Int
    let onClose: () -> Void
    private enum Choice { case workout(String), rest, new }
    /// The day held a workout that stands nowhere else: choosing another drops it, so he is asked first.
    @State private var losing: Choice?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let draft = model.draft, let d = draft.days[safe: index] {
            PCSheetPage(d.name + (d.week.map { ", \($0.title)" } ?? ""), onClose: onClose) {
                PCTray {
                    VStack(spacing: 0) {
                        ForEach(draft.workouts) { w in
                            row(w.title, PBlokkText.places(w, draft.days), on: w.id == d.workoutKey) { choose(.workout(w.id), draft) }
                            PCRule()
                        }
                        row("Pihenőnap", nil, on: d.workoutKey == nil) { choose(.rest, draft) }
                    }
                }
                Button { choose(.new, draft) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "plus").font(.headline.weight(.semibold)).dynamicTypeSize(...DynamicTypeSize.xxxLarge).foregroundStyle(PC.actionText).frame(width: 44, height: 44)
                            .background { PCRaised(radius: 22) }
                        Text("Új edzés").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Spacer(minLength: 0)
                    }
                    .padding(12).background { PCPressed(radius: 34) }.contentShape(Capsule())
                }
                .buttonStyle(PCPress())
            }
            .confirmationDialog("Eltűnik: \(d.title)", isPresented: Binding(get: { losing != nil }, set: { if !$0 { losing = nil } }), titleVisibility: .visible) {
                PCSystemButton("Cserélem", role: .destructive) { if let c = losing { apply(c) } }
                PCSystemButton("Mégsem", role: .cancel) { losing = nil }
            } message: { Text("Ez az edzés csak ezen a napon szerepel. Ha mást teszel ide, kikerül a tervből.") }
        }
    }

    private func row(_ title: String, _ line: String?, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    if let line { Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2) }
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                PAloldalRadio(on: on)
            }
            .padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 60).contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, line].compactMap { $0 }.joined(separator: ". "))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    private func choose(_ c: Choice, _ draft: BlockDraft) {
        let held = draft.workout(at: index)
        if case .workout(let k) = c, k == held?.id { return onClose() }
        if case .rest = c, held == nil { return onClose() }
        if let held, held.days.count == 1, held.exercises > 0 { losing = c } else { apply(c) }
    }

    private func apply(_ c: Choice) {
        guard var d = model.draft else { return }
        switch c {
        case .workout(let k): d.put(k, on: index)
        case .rest: d.rest(on: index)
        case .new: d.startNew(on: index)
        }
        withAnimation(reduceMotion ? nil : .snappy) { model.draft = d }
        losing = nil
        onClose()
    }
}

/// The days one workout stands on, and the way to give this day its own copy.
struct PBlokkLinkedSheet: View {
    let model: BlockBuilderModel
    let index: Int
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let draft = model.draft, let d = draft.days[safe: index], let w = draft.workout(at: index) {
            PCSheetPage(w.title, onClose: onClose) {
                PCWell(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(BlockWeek.allCases.enumerated()), id: \.element) { n, week in
                            let list = w.days.filter { draft.days[$0].week == week }
                            if !list.isEmpty {
                                if n > 0, w.days.contains(where: { draft.days[$0].week == .a }) { PCRule() }
                                HStack(alignment: .firstTextBaseline, spacing: 14) {
                                    Text(week.title).font(PCFont.bodyStrong).foregroundStyle(PBlokk.hue.text)
                                    Text(PBlokkText.weekdays(list, draft.days)).font(PCFont.body).foregroundStyle(PC.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 16).padding(.vertical, 14)
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
                Text("Amit az egyik napon átírsz, a többin is úgy lesz. Ha \(dayOfWeek(d)) mást akarsz, kérj külön másolatot.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                // The running workout stays one with its other days until he finishes it.
                if model.lockedDayIndex != index {
                    PBlokkWordButton("Külön másolat \(coverageSublative(d.name))") {
                        guard var next = model.draft else { return }
                        next.detach(index)
                        withAnimation(reduceMotion ? nil : .snappy) { model.draft = next }
                        onClose()
                    }
                }
            }
        }
    }

    /// „az A hét hétfőjén": the workout may stand on the same weekday in the other week too.
    private func dayOfWeek(_ d: DraftDay) -> String {
        let i = d.weekdayIndex ?? 0
        guard let w = d.week else { return planWeekdayOn(i) }
        let on = ["hétfőjén", "keddjén", "szerdáján", "csütörtökjén", "péntekjén", "szombatján", "vasárnapján"][safe: i] ?? ""
        return "\(w.the)\u{00A0}hét \(on)"
    }
}
