import SwiftUI
import BoopCore
import BoopDesign

// The Mezociklus tab's weeks editor (mezo-r36n9.288.28, spec 2026-12-08 §7.4 / §6.3, the approved spike): how many
// weeks, and which one is the light week. The rules are `BlockDraft`'s (`weekRange`, `setWeeks`); this view only says
// out loud — before he saves — what a change does: a cut light week moves to the last week, a started week is never cut,
// and a longer block may run into the next planned one (the server refuses that on save, in its own words).

struct WeeksEditor: View {
    let model: BlockBuilderModel
    /// The one line under the tiles: what the last change did, or why a tap did nothing.
    @State private var note: String?
    @State private var lightAsk: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The weeks already started: they keep their phase and are never cut. 0 for a template and a planned run.
    private var started: Int { model.isTemplate ? 0 : (model.draft?.startedWeek ?? 0) }

    var body: some View {
        if let draft = model.draft {
            let range = draft.weekRange(started: started)
            let light = draft.lightWeek
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Hetek").font(.headline).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                    Spacer()
                    stepper("minus", label: "Egy héttel kevesebb", enabled: draft.weeks > range.lowerBound) {
                        change(to: draft.weeks - 1, from: draft, range: range)
                    }
                    Text("\(draft.weeks)").font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(VK.ink)
                        .frame(minWidth: 30).contentTransition(.numericText())
                        .accessibilityLabel("\(draft.weeks) hét")
                    stepper("plus", label: "Egy héttel több", enabled: draft.weeks < range.upperBound) {
                        change(to: draft.weeks + 1, from: draft, range: range)
                    }
                }
                HStack(spacing: 6) {
                    ForEach(1...max(1, draft.weeks), id: \.self) { w in tile(w, light: light, weeks: draft.weeks) }
                }
                Text(note ?? hint(draft, range: range, light: light))
                    .font(.footnote).foregroundStyle(note == nil ? VK.ink2 : PlanInk.accent)
                    .fixedSize(horizontal: false, vertical: true)            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass(radius: VK.cardRadius) }
            .sensoryFeedback(.selection, trigger: draft.weeks)
            .confirmationDialog("Ez legyen a könnyítő hét?", isPresented: Binding(get: { lightAsk != nil }, set: { if !$0 { lightAsk = nil } }),
                                titleVisibility: .visible, presenting: lightAsk) { w in
                Button("A \(w). hét legyen könnyítő") { setLight(w, draft: draft) }
                if light != nil { Button("Ne legyen könnyítő hét") { setLight(nil, draft: draft) } }
                Button("Mégsem", role: .cancel) {}
            } message: { _ in
                Text("A hátralévő hetek terhelése ehhez igazodik.")
            }
        }
    }

    // MARK: pieces

    private func tile(_ w: Int, light: Int?, weeks: Int) -> some View {
        let locked = w <= started
        let isLight = w == light
        return Button {
            if locked { note = "A már elkezdett hetek nem változnak." }
            else if lightSpent { note = "A könnyítő hét már megvolt vagy most tart, ebben a mezociklusban nem lehet másik." }
            else { lightAsk = w }
        } label: {
            VStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(locked ? AnyShapeStyle(PlanInk.fill.opacity(w == started ? 0.45 : 0.9))
                                 : AnyShapeStyle(isLight ? PlanInk.accent.opacity(0.22) : VK.fg.opacity(0.07)))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(w == started ? PlanInk.accent : VK.fg.opacity(0.12), lineWidth: w == started ? 1.5 : 1))
                    .overlay { if locked { Image(systemName: "lock.fill").font(.caption2).foregroundStyle(VK.ink2) } }
                    .frame(height: isLight ? 28 : 40).frame(height: 40, alignment: .bottom)
                Text(isLight ? "K" : "\(w)").font(.caption.monospaced()).foregroundStyle(w == started ? VK.ink : VK.ink3)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(w). hét\(isLight ? ", könnyítő" : "")\(locked ? ", elkezdett, zárt" : "")")
        .accessibilityHint(locked ? "" : "Koppints, hogy könnyítő hét legyen")
    }

    private func stepper(_ symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                .frame(width: 44, height: 44).background(Circle().fill(VK.fg.opacity(0.1)))
                .opacity(enabled ? 1 : 0.35).contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        // A tap on a disabled one still explains itself (see `change`), so the button stays reachable for VoiceOver.
    }

    private func hint(_ draft: BlockDraft, range: ClosedRange<Int>, light: Int?) -> String {
        var lines: [String] = []
        if started > 0 {
            lines.append("A már elkezdett hetek zárva vannak (legalább \(range.lowerBound) hét marad). Koppints egy későbbi hétre, hogy könnyítő legyen.")
        } else {
            lines.append("Koppints egy hétre, hogy könnyítő legyen.")
        }
        // Said before he saves: a longer block can run into the next planned one; the server decides.
        if !model.isTemplate, let original = model.original, draft.weeks > original.weeks {
            lines.append("Ha az új vég belecsúszik a következő tervezett mezociklusodba, a mentés nem engedi; akkor rövidíts, vagy told el azt.")
        }
        return lines.joined(separator: " ")
    }

    // MARK: edits

    private func change(to weeks: Int, from draft: BlockDraft, range: ClosedRange<Int>) {
        guard range.contains(weeks) else {
            note = weeks < range.lowerBound
                ? (started > 0 ? "Az elkezdett heteket nem lehet levágni: legalább \(range.lowerBound) hét marad."
                               : "Ennél rövidebb mezociklus nem lehet: legalább \(range.lowerBound) hét kell.")
                : "Legfeljebb \(range.upperBound) hét lehet."
            return
        }
        // A light week that sat on the last week stays the last week when the block grows.
        // only a light week still ahead moves; one under way stays where it is (BlockDraft.setWeeks keeps it)
        let ahead = draft.lightWeek(after: started)
        let light = ahead.map { $0 == draft.weeks && weeks > draft.weeks ? weeks : $0 }
        var moved = false
        apply { moved = $0.setWeeks(weeks, lightWeek: light, started: started) }
        if moved {
            note = "A könnyítő hét átkerült az utolsó, \(weeks). hétre."
        } else if light != nil, light != ahead {
            note = "A könnyítő hét a végére, a \(weeks). hétre került."
        } else {
            note = nil
        }
    }

    /// A started week already holds the light week: no second one (the server's rule, mezo-r36n9.288.28 review).
    private var lightSpent: Bool { model.draft.map { $0.phaseCurve.prefix(started).contains("Deload") } ?? false }

    private func setLight(_ week: Int?, draft: BlockDraft) {
        apply { _ = $0.setWeeks(draft.weeks, lightWeek: week, started: started) }
        note = week.map { "A könnyítő hét a \($0). hét. A heti emelés újraszámolódik." } ?? "Nincs könnyítő hét."
    }

    private func apply(_ change: (inout BlockDraft) -> Void) {
        guard var d = model.draft else { return }
        change(&d)
        withAnimation(reduceMotion ? nil : .snappy) { model.draft = d }
    }
}
