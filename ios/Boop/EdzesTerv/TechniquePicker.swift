import SwiftUI
import BoopCore
import BoopDesign

// The technique picker (mezo-r36n9.94, owner 2026-11-19): tapping an exercise's technique pill on Napok opens this
// sheet instead of cycling through the techniques. Every technique is listed; the ones this exercise may not carry are
// dimmed with the reason. The round „i" button shows a short description under each.

/// Which exercise the picker is open for.
struct TechniquePick: Identifiable, Equatable {
    let day: Int
    let exercise: Int
    var id: String { "\(day)-\(exercise)" }
}

struct TechniquePicker: View {
    let exercise: DraftExercise
    let choose: (SetTechnique) -> Void
    /// Puts the day's challenge on this exercise (true) or takes it off (false).
    let challenge: (Bool) -> Void
    /// The server's rule-based recommendation for this exercise, if any.
    var recommendation: TechniqueRecommendation? = nil
    /// The weekly AI's sentence about this exercise, if any.
    var aiNote: String? = nil
    let onClose: () -> Void
    /// DEBUG review: `-previewBlokkPickerInfo YES` opens with the descriptions shown.
    @State private var showInfo = UserDefaults.standard.bool(forKey: "previewBlokkPickerInfo")
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VKSheetFrame(tone: .terheles, eyebrow: "Technika · az utolsó sorozaton", title: exercise.name, closable: false) {
            HStack {
                Spacer(minLength: 0)
                VKChip(showInfo ? "Leírások elrejtése" : "Mit jelentenek?", on: showInfo) {
                    withAnimation(reduceMotion ? nil : .snappy) { showInfo.toggle() }
                }
                .accessibilityLabel(showInfo ? "Leírások elrejtése" : "Mit jelentenek?")
            }
            if recommendation != nil || aiNote != nil { recommendationCard }
            ForEach(SetTechnique.allCases, id: \.self) { t in row(t) }
            PlanLabel("A nap kihívása", color: PlanInk.warn)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10)
            challengeRow
            if exercise.pickedByBoop {
                Text("A mostani választást Boop tette ide a heti javaslatban. Ha átállítod, a te döntésed lesz.")
                    .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
            }
        }
        .vkSheetStyle([.large])
    }

    private func row(_ t: SetTechnique) -> some View {
        let reason = exercise.unavailableReason(t)
        let on = exercise.technique == t && !(exercise.challenge && t == .none)
        return Button {
            guard reason == nil else { return }
            choose(t)
            onClose()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    PlanMark(mark(t), color: on ? VK.ground : (reason == nil ? PlanInk.accent : VK.ink3), size: 20)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(on ? Color.white : PlanInk.fill.opacity(reason == nil ? 0.20 : 0.05)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t.name).planFont(16, .semibold).foregroundStyle(reason == nil ? VK.ink : VK.ink3)
                        if let reason {
                            Text(reason).planFont(12).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 6)
                    if on && exercise.pickedByBoop { boopTag }
                    if on { PlanMark(.check, color: PlanInk.good, size: 18) }
                }
                if showInfo {
                    Text(t.about).planFont(13).foregroundStyle(reason == nil ? VK.ink2 : VK.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 48)
                        .transition(.opacity)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { VKCardBackground(radius: 18) }
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(on ? PlanInk.good.opacity(0.7) : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .disabled(reason != nil)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityHint(reason ?? t.about)
        .sensoryFeedback(.selection, trigger: on)
    }

    /// „Boop ajánlása": the rule-based pick with its reason, the AI's sentence under it, and one tap to take it.
    private var recommendationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            PlanLabel("Boop ajánlása", color: PlanInk.accent)
            if let r = recommendation {
                HStack(spacing: 10) {
                    PlanMark(mark(r.technique), color: PlanInk.accent, size: 20)
                    Text(r.technique.name + (r.challengeFit ? " · jó kihívás-gyakorlat" : ""))
                        .planFont(16, .semibold).foregroundStyle(VK.ink)
                }
                Text(r.reason).planFont(13).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if let note = aiNote {
                HStack(alignment: .top, spacing: 8) {
                    PlanMark(.spark, color: PlanInk.accent, size: 14).padding(.top, 2)
                    Text(note).planFont(13).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            if let r = recommendation, r.technique != exercise.technique, exercise.unavailableReason(r.technique) == nil {
                Button { choose(r.technique); onClose() } label: {
                    Text("Ezt választom").planFont(14, .semibold).foregroundStyle(VK.ground)
                        .padding(.horizontal, 18).frame(minHeight: 44).background(Capsule().fill(.white))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKCardBackground(radius: 18) }
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(PlanInk.fill.opacity(0.45), lineWidth: 1))
    }

    private var boopTag: some View {
        Text("Boop").planFont(9, .semibold, design: .monospaced).foregroundStyle(VK.ground)
            .padding(.horizontal, 6).padding(.vertical, 3).background(Capsule().fill(PlanInk.accent))
    }

    /// The day's challenge as a row of its own: half reps after the last set, one exercise a day.
    private var challengeRow: some View {
        let reason = exercise.challengeUnavailableReason
        let on = exercise.challenge
        return Button {
            guard reason == nil else { return }
            challenge(!on)
            onClose()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    PlanMark(.flag, color: on ? VK.ground : (reason == nil ? PlanInk.warn : VK.ink3), size: 20)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(on ? PlanInk.warn : PlanInk.fill.opacity(reason == nil ? 0.20 : 0.05)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(on ? "Kihívás · koppints a levételhez" : (exercise.technique == .none ? "Kihívás a végén" : "Kihívás a technika után")).planFont(16, .semibold)
                            .foregroundStyle(reason == nil ? VK.ink : VK.ink3)
                        if let reason {
                            Text(reason).planFont(12).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 6)
                    if on && exercise.pickedByBoop { boopTag }
                    if on { PlanMark(.check, color: PlanInk.good, size: 18) }
                }
                if showInfo {
                    Text("Az utolsó sorozat után félismétlések a nyújtott helyzetben, amennyi megy — egy szám, amit legközelebb megdöntesz. Naponta egy gyakorlaton. Ha technika is van rajta, a kihívás utána jön, és csak az ugyanígy végzett korábbi alkalmakhoz mérjük.")
                        .planFont(13).foregroundStyle(reason == nil ? VK.ink2 : VK.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 48)
                        .transition(.opacity)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { VKCardBackground(radius: 18) }
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(on ? PlanInk.warn.opacity(0.7) : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .disabled(reason != nil)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityHint(reason ?? "A nap kihívása: félismétlések az utolsó sorozat után.")
    }

    private func mark(_ t: SetTechnique) -> PlanMark.Kind {
        switch t {
        case .none: .keep
        case .restDrop: .timer
        case .drop: .drop
        case .myo, .restPause: .myo
        case .partials: .partials
        case .topPause: .timer
        }
    }
}
