import SwiftUI
import BoopCore
import BoopDesign

// One exercise's settings and its technique (rebuild row 21). Every change goes through the draft's own edit calls, so
// the row marks what he set himself; the technique video saves at once and is no part of the plan.

struct PBlokkExerciseSheet: View {
    let model: BlockBuilderModel
    let rowId: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The Edzés room's one technique video model; absent outside the room, and then no video row.
    @Environment(TechniqueVideoModel.self) private var videos: TechniqueVideoModel?
    @State private var showsVideo = false

    var body: some View {
        if let draft = model.draft, let at = draft.locate(rowId) {
            let row = draft.days[at.day].exercises[at.index]
            if showsVideo, let videos {
                TechniqueSheet(target: TechniqueTarget(name: row.name, catalogId: row.catalogId.flatMap(UUID.init(uuidString:)), note: nil,
                                                       videoCopy: nil, stillStart: nil, stillEnd: nil),
                               videos: videos, hue: planHue, restEnds: nil,
                               onBack: { withAnimation(reduceMotion ? nil : .snappy) { showsVideo = false } })
            } else { settings(row, at: at, style: draft.style) }
        }
    }

    private func settings(_ row: DraftExercise, at: (day: Int, index: Int), style: BlockStyle?) -> some View {
        let recommended = RepRange.recommended(style: style, main: row.type == "compound")
        let current = RepRange.of(min: row.repMin, max: row.repMax)
        return PCSheetPage(row.name, scene: TrainScene.workout([.init(muscle: row.muscleKey, sets: 1)], name: nil), closeLabel: "Kész", onClose: { dismiss() }) {
            PCWell(padding: 16, radius: PC.tileRadius, tint: PBlokk.hue, lead: true) {
                VStack(alignment: .leading, spacing: 16) {
                    PCStepper(label: "Sorozat", value: "\(row.sets)",
                              onDown: { edit { $0.step(day: at.day, exercise: at.index, by: -1) } },
                              onUp: { edit { $0.step(day: at.day, exercise: at.index, by: 1) } })
                    if let w = EditorRules.setsWarning(row.sets) { PBlokkWarning(w) }
                    PCStepper(label: "Tartalék", value: row.targetRIR == 0 ? "bukásig" : "\(row.targetRIR)",
                              onDown: { reserve(row.targetRIR - 1, at) }, onUp: { reserve(row.targetRIR + 1, at) })
                    Text("Ennyi ismétlés maradna még benned a sorozat végén.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: PC.gap) {
                PCGroupHead("Ismétlés", line: current == nil ? "Most \(row.repMin)–\(row.repMax), válassz egyet a listából." : nil)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 10) {
                    ForEach(RepRange.all) { r in
                        tile(r, on: current == r, recommended: r == recommended) { edit { $0.setRepRange(day: at.day, at: at.index, min: r.min, max: r.max) } }
                    }
                }
                if let w = EditorRules.repsWarning(min: row.repMin, max: row.repMax) { PBlokkWarning(w) }
                PCSheetNote("Az ajánlott az edzésmódból jön\(style.map { " (\($0.name))" } ?? ""). Kutatások szerint 5 és 30 ismétlés között hasonló az izomnövekedés, ha közel mész a bukáshoz.")
            }
            weight(row, at)
            if !row.overrides.isEmpty {
                PCWell {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Ezt te állítottad, az edzésmód nem írja felül.").font(PCFont.body).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                        PBlokkWordButton("Visszaállítom az edzésmódra") { edit { $0.resetToStyle(day: at.day, at: at.index) } }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            video(row)
            PCSheetNote("A változás a következő edzéstől él; ami már kész, nem változik.")
        } foot: {
            PCSheetFoot("Kész") { dismiss() }
        }
    }

    private func reserve(_ v: Int, _ at: (day: Int, index: Int)) {
        guard RepRange.rirRange.contains(v) else { return }
        edit { $0.setReserve(day: at.day, at: at.index, v) }
    }

    private func tile(_ r: RepRange, on: Bool, recommended: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(r.label).font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink).lineLimit(1)
                    Spacer(minLength: 2)
                    if on { PAloldalRadio(on: true) } else if recommended {
                        Text("ajánlott").font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(PBlokk.hue.text).lineLimit(1)
                    }
                }
                .frame(minHeight: 26)
                Text(on && recommended ? "\(r.meaning) · ajánlott" : r.meaning).font(PCFont.footnote).foregroundStyle(PC.ink2)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            .padding(13).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { PCRaised(radius: 20, tint: on ? PBlokk.hue : nil) }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(r.label) ismétlés, \(r.meaning)\(recommended ? ", ajánlott" : "")")
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    private func weight(_ row: DraftExercise, _ at: (day: Int, index: Int)) -> some View {
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                if let kg = row.anchorWeightKg {
                    PCStepper(label: "Kezdősúly", value: nkKg(kg),
                              onDown: { edit { $0.setAnchor(day: at.day, at: at.index, max(0, kg - 0.5)) } },
                              onUp: { edit { $0.setAnchor(day: at.day, at: at.index, kg + 0.5) } })
                    PBlokkWordButton("Törlöm a kezdősúlyt") { edit { $0.setAnchor(day: at.day, at: at.index, nil) } }
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { weightText; Spacer(minLength: 4); weightAdd(at) }
                        VStack(alignment: .leading, spacing: 10) { weightText; weightAdd(at) }
                    }
                }
            }
        }
    }
    private var weightText: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Kezdősúly").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
            Text("Nem kötelező").font(PCFont.footnote).foregroundStyle(PC.ink2)
        }
    }
    private func weightAdd(_ at: (day: Int, index: Int)) -> some View {
        PBlokkWordButton("Megadom") { edit { $0.setAnchor(day: at.day, at: at.index, 20) } }
    }

    @ViewBuilder private func video(_ row: DraftExercise) -> some View {
        if let videos {
            Button { withAnimation(reduceMotion ? nil : .snappy) { showsVideo = true } } label: {
                PCTray { PCShelfRow(symbol: "play.rectangle.fill", hue: PBlokk.hue, title: "Technikavideó", line: videoLine(row, videos) ?? "Rögtön mentődik, a tervtől függetlenül.", opens: true) }
            }
            .buttonStyle(PCPress())
            .accessibilityHint("A videó rögtön mentődik, a terv mentésétől függetlenül.")
            .task { await videos.loadCatalog() }
        }
    }

    private func videoLine(_ row: DraftExercise, _ videos: TechniqueVideoModel) -> String? {
        switch videos.shown(catalogId: row.catalogId.flatMap(UUID.init(uuidString:)), copy: nil) {
        case .link(let s): if case .link(let l) = TechniqueVideoLink.parse(s) { return l.provider.displayName } else { return nil }
        case .none: return "Még nincs videó"
        case .unlinked, .loading, .failed: return nil
        }
    }

    private func edit(_ change: (inout BlockDraft) -> Void) {
        guard var d = model.draft else { return }
        change(&d)
        withAnimation(reduceMotion ? nil : .snappy) { model.draft = d }
    }
}

// MARK: - The technique

/// Every technique as a card of its own, the ones this exercise may not carry dimmed with the reason; the day's
/// challenge under them, and Atlas's own pick on top.
struct PBlokkTechniqueSheet: View {
    let exercise: DraftExercise
    let choose: (SetTechnique) -> Void
    /// Puts the day's challenge on this exercise (true) or takes it off (false).
    let challenge: (Bool) -> Void
    let recommendation: TechniqueRecommendation?
    let aiNote: String?
    let onClose: () -> Void
    @State private var showInfo = UserDefaults.standard.bool(forKey: "previewBlokkPickerInfo")
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PCSheetPage("Mi legyen az utolsó sorozaton?", onClose: onClose) {
            PAloldalOwner(text: exercise.name)
            advice
            VStack(alignment: .leading, spacing: 10) {
                Button { withAnimation(reduceMotion ? nil : .snappy) { showInfo.toggle() } } label: {
                    Text(showInfo ? "Leírások elrejtése" : "Mit jelentenek?").font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(PC.actionText).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                ForEach(SetTechnique.allCases, id: \.self) { t in
                    row(symbol: PBlokkText.symbol(t), title: t.name, about: t.about, reason: exercise.unavailableReason(t),
                        on: exercise.technique == t && !(exercise.challenge && t == .none)) { choose(t); onClose() }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                PCGroupHead("A nap kihívása")
                row(symbol: "flag.fill", title: exercise.challenge ? "Kihívás, koppints a levételhez" : (exercise.technique == .none ? "Kihívás a végén" : "Kihívás a technika után"),
                    about: "Az utolsó sorozat után félismétlések a nyújtott helyzetben, amennyi megy: egy szám, amit legközelebb megdöntesz. Naponta egy gyakorlaton. Ha technika is van rajta, a kihívás utána jön, és csak az ugyanígy végzett korábbi alkalmakhoz mérjük.",
                    reason: exercise.challengeUnavailableReason, on: exercise.challenge) { challenge(!exercise.challenge); onClose() }
            }
            if exercise.pickedByBoop {
                PCSheetNote("A mostani választást Atlas tette ide a heti javaslatban. Ha átállítod, a te döntésed lesz.")
            }
        }
    }

    @ViewBuilder private var advice: some View {
        if recommendation != nil || aiNote != nil {
            PCWell(padding: 18, radius: PC.tileRadius, tint: .action, lead: true) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) { PCAtlasMark(size: 26); Text("Atlas ajánlja").font(PCFont.label).foregroundStyle(PC.actionText) }
                    if let r = recommendation {
                        Text(r.technique.name + (r.challengeFit ? ", és jó kihívás-gyakorlat" : "")).font(PCFont.tile).foregroundStyle(PC.ink)
                        Text(r.reason).font(PCFont.body).foregroundStyle(PC.ink2)
                    }
                    if let aiNote { Text(aiNote).font(PCFont.body).foregroundStyle(PC.ink2) }
                    if let r = recommendation, r.technique != exercise.technique, exercise.unavailableReason(r.technique) == nil {
                        PBlokkWordButton("Ezt választom", filled: true) { choose(r.technique); onClose() }
                    }
                }
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func row(symbol: String, title: String, about: String, reason: String?, on: Bool, action: @escaping () -> Void) -> some View {
        Button { if reason == nil { action() } } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    PCGlyphSeat(symbol, hue: reason == nil ? PBlokk.hue : .neutral, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(PCFont.bodyStrong).foregroundStyle(reason == nil ? PC.ink : PC.ink3)
                        if let reason { Text(reason).font(PCFont.footnote).foregroundStyle(PC.ink3) }
                    }
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    if reason == nil { PAloldalRadio(on: on) }
                }
                if showInfo {
                    Text(about).font(PCFont.footnote).foregroundStyle(reason == nil ? PC.ink2 : PC.ink3).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true).padding(.leading, 52).transition(.opacity)
                }
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background { if reason == nil { PCRaised(radius: 22, tint: on ? PBlokk.hue : nil) } else { PCPressed(radius: 22) } }
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PCPress())
        .disabled(reason != nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityHint(reason ?? about)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}
