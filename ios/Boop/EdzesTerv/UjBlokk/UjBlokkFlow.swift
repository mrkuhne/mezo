import SwiftUI
import BoopCore
import BoopDesign

// The new-block flow (mezo-r36n9.113), ported from the approved spike (`spike/boop-eves-terv`, screens 2–3b): Alapok
// (length, session minutes, the season's days, the muscle tiers with the heti keret) → Jelöltek (1–3 flawless split
// candidates, or the closest one with what would make it fit) → „Ezzel kezdem". Every number is the server's
// (`NewBlockModel`). Presented by the Edzés room at page level (boop-ios.md §9); after the block is created the room
// opens the builder on it.

struct UjBlokkFlow: View {
    enum Step: Equatable { case alapok, jeloltek }

    @State var model: NewBlockModel
    let onClose: () -> Void
    /// The block is created: the room opens the builder on it, with the intake's session minutes as its target.
    let onCreated: (_ minutes: Int) -> Void
    /// Sends him to the Évad tab; the note (if any) is shown there as a one-line toast.
    let onOpenSeason: (_ note: String?) -> Void
    @State private var step: Step
    /// The raise he just tried that the budget or the Hangsúly cap does not allow.
    @State private var blocked: UjBlokkBlocked?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: NewBlockModel, step: Step = .alapok, blocked: UjBlokkBlocked? = nil, onClose: @escaping () -> Void,
         onCreated: @escaping (_ minutes: Int) -> Void, onOpenSeason: @escaping (_ note: String?) -> Void) {
        _model = State(initialValue: model)
        _step = State(initialValue: step)
        _blocked = State(initialValue: blocked)
        self.onClose = onClose
        self.onCreated = onCreated
        self.onOpenSeason = onOpenSeason
    }

    /// „Az Évad oldalra" — none while Évad is hidden (`mezo-r36n9.288.3`).
    private var seasonAction: (String, () -> Void)? {
        HiddenAreas.isHidden(HiddenArea.evad) ? nil : ("A Rutin oldalra", { onOpenSeason(nil) })
    }

    var body: some View {
        Group {
            if model.phase == .needsSeason {
                PlanStateView(title: "Előbb egy Rutin kell", text: planErrorText(.conflict("SEASON_REQUIRED")), mark: .calendar,
                              action: seasonAction, onClose: onClose)
            } else if case .seasonDaysOutOfRange(let n) = model.phase {
                PlanStateView(title: "Ennyi napra nem tudok tervet adni",
                              text: "A Rutinodban \(n) edzésnap van — a tervajánló 2–6 napra tud tervet adni. Állítsd át a Rutinban.",
                              mark: .calendar, action: seasonAction, onClose: onClose)
            } else {
                switch step {
                case .alapok:
                    UjBlokkAlapok(model: model, blocked: $blocked, onClose: onClose) { step = .jeloltek }
                        .transition(.opacity)
                case .jeloltek:
                    UjBlokkJeloltek(model: model, onBack: { step = .alapok }, onOpenSeason: onOpenSeason)
                        .transition(.opacity)
                }
            }
        }
        .overlay { if model.phase == .creating { creating } }
        .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: step)
        .onChange(of: model.phase) { _, phase in if case .created = phase { onCreated(model.minutes) } }
        .task { if model.phase == .editing { await model.refresh() } }
        .vkScheme()
    }

    /// „Ezzel kezdem" on its way: the AI picks the exercises, then the block is saved and started.
    private var creating: some View {
        ZStack {
            VK.ground.opacity(0.88).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView().tint(VK.fg).controlSize(.large)
                Text("Összerakom a mezociklust").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                    .multilineTextAlignment(.center)
                Text("Kiválasztom a gyakorlatokat, és elindítom.").font(.subheadline).foregroundStyle(VK.ink2)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)
        }
        .transition(.opacity)
        .accessibilityElement(children: .combine)
    }
}

struct UjBlokkBlocked: Equatable {
    let muscle: String
    let text: String
}

// MARK: - Shared pieces of the flow (the spike's ET* pieces), in the Világos look (S6 step 10e)

/// The head of a step: the lit training panel with a round button, the scope line, a bold title and a sentence.
/// Full width, reaching up under the status bar — put it first in the page's scroll content (`UjBlokkPage`).
struct UjBlokkHead: View {
    let eyebrow: String
    let title: String
    var sentence: String? = nil
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VKCloseButton(symbol: "chevron.left", label: "Vissza", action: onClose)
                Text(eyebrow).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(title).font(.title.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let sentence {
                        Text(sentence).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 24)
                PCHeadFigure("tervez", height: 150, maxWidth: 124).padding(.top, -36)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16).padding(.top, 6)
        .background { VKHeroPanel(tone: .terheles) }
    }
}

/// A section label: a quiet sentence-case line with an optional note on the right.
struct UjBlokkLabel: View {
    let text: String
    var trailing: String? = nil
    init(_ text: String, trailing: String? = nil) { self.text = text; self.trailing = trailing }
    var body: some View {
        HStack(spacing: 8) {
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 6)
            if let trailing { Text(trailing).font(.footnote).foregroundStyle(VK.ink3).lineLimit(1) }
        }
    }
}

/// The one primary button at the bottom of a step, over a fade into the ground.
struct UjBlokkBottomBar: View {
    let title: String
    var enabled = true
    let action: () -> Void
    var body: some View {
        VKButton(title, action: action)
            .disabled(!enabled)
            .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 4)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .background(LinearGradient(colors: [VK.ground.opacity(0), VK.ground.opacity(0.95)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }
}

/// A choice pill (weeks, minutes, start): white when chosen.
struct UjBlokkChoice: View {
    let text: String
    let on: Bool
    var sub: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(text).font(.headline).foregroundStyle(on ? VK.ground : VK.ink).lineLimit(1).minimumScaleFactor(0.7)
                if let sub { Text(sub).font(.caption2).foregroundStyle(on ? VK.ground.opacity(0.7) : VK.ink3) }
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                if on { RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.fg) }
                else { RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.fg.opacity(0.085))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(VK.fg.opacity(0.12))) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// One „why" line: a mark in the tone's colour and the sentence.
struct UjBlokkWhyLine: View {
    let tone: PlanTone
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            PlanMark(tone.mark, color: tone.color, size: 14).padding(.top, 2)
            Text(text).font(.footnote).foregroundStyle(tone == .warn ? PlanInk.warn : (tone == .good ? VK.ink : VK.ink2))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A quiet card inside a step: loading, or a failure with „Újra".
struct UjBlokkNotice: View {
    let title: String
    let text: String
    var loading = false
    var retry: (() -> Void)? = nil
    var body: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 10) {
                if !loading { edzesIcon(PlanMark.symbol(.shield), hue: PlanInk.accent, size: 21.6).frame(width: 36, height: 36) }
                Text(title).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(text).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                if loading {
                    VStack(alignment: .leading, spacing: 12) { VKBone(height: 44); VKBone(height: 44); VKBone(180, height: 12) }
                        .vkShimmer().padding(.top, 6).accessibilityHidden(true)
                }
                if let retry { VKButton("Újra", primary: false, action: retry).padding(.top, 4) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The week as seven columns: each training day's minutes as a bar against the limit line, rest days as a dash.
struct UjBlokkDayBars: View {
    /// Minutes per weekday (0 = Monday … 6), nil = rest day.
    let minutes: [Int?]
    let limit: Int
    /// The scale's top: the limit or the longest day, whichever is higher, plus a tenth — a 90-minute limit still reads.
    private var top: CGFloat { CGFloat(max(limit, minutes.compactMap { $0 }.max() ?? 0)) * 1.1 }

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(minutes.enumerated()), id: \.offset) { i, m in
                VStack(spacing: 5) {
                    if let m {
                        Text("\(m)").font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(m > limit ? PlanInk.warn : VK.ink)
                            .lineLimit(1).fixedSize()
                    }
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 4).fill(VK.fg.opacity(0.06)).frame(height: 44)
                        if let m {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(m > limit ? PlanInk.warn.opacity(0.9) : PlanInk.fill.opacity(0.6))
                                .frame(height: max(6, 44 * CGFloat(m) / top))
                        }
                    }
                    .frame(height: 44)
                    Text(planWeekdayShort[i]).font(.caption2.weight(.semibold))
                        .foregroundStyle(m == nil ? VK.ink3 : VK.ink2).lineLimit(1).fixedSize()
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(m.map { "\(planWeekdayShort[i]): kb. \($0) perc" } ?? "\(planWeekdayShort[i]): pihenőnap")
            }
        }
        .overlay(alignment: .bottom) {
            // The limit line across the bars, at the limit's height above the bars' floor (day label 12 + spacing 5).
            Rectangle().fill(VK.ink2)
                .frame(height: 1)
                .mask(HStack(spacing: 3) { ForEach(0..<40, id: \.self) { _ in Rectangle().frame(width: 4) } })
                .padding(.bottom, 17 + 44 * CGFloat(limit) / top)
                .accessibilityHidden(true)
        }
        .padding(.top, 4)
    }

    /// A candidate's week: each evaluated day's minutes on its weekday.
    static func minutes(_ evaluation: WireEvaluation) -> [Int?] {
        var out = [Int?](repeating: nil, count: 7)
        for d in evaluation.days where d.minutesEstimate > 0 {
            if let i = planWeekdayIndex(d.day) { out[i] = d.minutesEstimate }
        }
        return out
    }
}

extension WireCandidate {
    /// The longest session of the week, in minutes.
    var longest: Int { evaluation.days.map(\.minutesEstimate).max() ?? 0 }
    /// „felső · alsó · felső · alsó" — the day types in week order, when the template names them; „minden nap: teljes
    /// test" when every day is the same.
    var dayLine: String? {
        let types = (template.json["days"]?.array ?? []).compactMap { $0["type"]?.string?.lowercased() }
        if types.isEmpty { return nil }
        // Every day the same (full body): say it once.
        if Set(types).count == 1, types.count > 1 { return "minden nap: \(types[0])" }
        return types.joined(separator: " · ")
    }
}
