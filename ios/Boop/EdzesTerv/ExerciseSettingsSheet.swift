import SwiftUI
import BoopCore
import BoopDesign

// The settings of one exercise row (mezo-r36n9.288.28, spec 2026-12-08 §7.4, the approved spike): the gear next to ⋯
// opens it. Wheels for Sorozat (1–8) and Tartalék · RIR (0–4), the eight rep ranges with the mode's AJÁNLOTT one marked,
// the starting weight, the own-value line and the technique video. Every change goes through the draft's edit API, so
// the row marks what he set himself.

struct ExerciseSettingsSheet: View {
    let model: BlockBuilderModel
    let rowId: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The Edzés room's one technique video model (mezo-r36n9.234); absent outside the room, and then no Technika row.
    @Environment(TechniqueVideoModel.self) private var videos: TechniqueVideoModel?
    /// The Technika view switched in place of the settings (spec 2026-11-30 §5.6); the draft is not touched.
    @State private var showsTechnique = false

    var body: some View {
        if let draft = model.draft, let at = draft.locate(rowId) {
            let row = draft.days[at.day].exercises[at.index]
            if showsTechnique, let videos {
                TechniqueSheet(target: techniqueTarget(row), videos: videos, hue: planHue, restEnds: nil,
                               onBack: { withAnimation(reduceMotion ? nil : .snappy) { showsTechnique = false } })
            } else {
                settings(row, at: at, style: draft.style)
            }
        }
    }

    private func techniqueTarget(_ row: DraftExercise) -> TechniqueTarget {
        TechniqueTarget(name: row.name, catalogId: row.catalogId.flatMap(UUID.init(uuidString:)), note: nil, videoCopy: nil,
                        stillStart: nil, stillEnd: nil)
    }

    @ViewBuilder private func settings(_ row: DraftExercise, at: (day: Int, index: Int), style: BlockStyle?) -> some View {
        let recommended = RepRange.recommended(style: style, main: row.type == "compound")
        let current = RepRange.of(min: row.repMin, max: row.repMax)
        VKSheetFrame(tone: .terheles, eyebrow: "Beállítások · \(SubMuscles.name(row.muscleKey))", title: row.name) {
            HStack(spacing: 12) {
                wheel("Sorozat", selection: Binding(
                    get: { model.draft?.days[safe: at.day]?.exercises[safe: at.index]?.sets ?? row.sets },
                    set: { v in
                        let now = model.draft?.days[safe: at.day]?.exercises[safe: at.index]?.sets ?? row.sets
                        edit { $0.step(day: at.day, exercise: at.index, by: v - now) }
                    }), values: Array(RepRange.setsRange)) { "\($0)" }
                wheel("Tartalék · RIR", selection: Binding(
                    get: { model.draft?.days[safe: at.day]?.exercises[safe: at.index]?.targetRIR ?? row.targetRIR },
                    set: { v in edit { $0.setReserve(day: at.day, at: at.index, v) } }),
                      values: Array(RepRange.rirRange)) { $0 == 0 ? "bukásig" : "\($0)" }
            }
            if let w = EditorRules.setsWarning(row.sets) { warningLine(w) }
            Text("A tartalék azt mondja meg, hány ismétlés maradna még benned a sorozat végén. 0 = bukásig.")
                .font(.caption).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Ismétlés").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    Spacer()
                    Text(style.map { "\($0.name) edzésmód" } ?? "nincs edzésmód").font(.caption.weight(.semibold)).foregroundStyle(PlanInk.accent)
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(RepRange.all) { r in
                        rangeTile(r, on: current == r, recommended: r == recommended) {
                            edit { $0.setRepRange(day: at.day, at: at.index, min: r.min, max: r.max) }
                        }
                    }
                }
                if current == nil {
                    Text("Most \(row.repMin)–\(row.repMax) ismétlés; válassz egyet a listából.")
                        .font(.caption).foregroundStyle(VK.ink2)
                }
                if let w = EditorRules.repsWarning(min: row.repMin, max: row.repMax) { warningLine(w) }
                Text("Kutatások szerint 5 és 30 ismétlés között hasonló az izomnövekedés, ha közel mész a bukáshoz. Az ajánlott sáv az edzésmódból jön; ezzel indul minden új gyakorlat.")
                    .font(.caption).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass(radius: VK.cardRadius) }
            .overlay(RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous)
                .strokeBorder(PlanInk.accent.opacity(row.overrides.contains("repRange") ? 0.45 : 0), lineWidth: 1))

            field("Kezdősúly", note: "nem kötelező") {
                if let kg = row.anchorWeightKg {
                    HStack(spacing: 14) {
                        DayEditStepper(text: nkKg(kg), label: "Kezdősúly",
                                       down: { edit { $0.setAnchor(day: at.day, at: at.index, max(0, kg - 0.5)) } },
                                       up: { edit { $0.setAnchor(day: at.day, at: at.index, kg + 0.5) } })
                        Button("törlöm") { edit { $0.setAnchor(day: at.day, at: at.index, nil) } }
                            .buttonStyle(.plain).font(.footnote.weight(.semibold))
                            .foregroundStyle(VK.ink2).underline().frame(minHeight: 44)
                    }
                } else {
                    Button { edit { $0.setAnchor(day: at.day, at: at.index, 20) } } label: {
                        Text("+ megadom").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                            .padding(.horizontal, 16).frame(minHeight: 44)
                            .background(Capsule().fill(VK.fg.opacity(0.1)))
                    }
                    .buttonStyle(.plain)
                }
            }
            // No warm-up field: the app never shows warm-ups (owner, 2026-11-25), and the row keeps the
            // server's own count untouched on save.
            if !row.overrides.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 9) {
                        Circle().fill(PlanInk.accent).frame(width: 7, height: 7).padding(.top, 6)
                        Text("Ezt te állítottad; az edzésmód nem írja felül.")
                            .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    Button { edit { $0.resetToStyle(day: at.day, at: at.index) } } label: {
                        Text("Visszaállítom az edzésmódra").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                            .padding(.horizontal, 16).frame(minHeight: 44)
                            .background(Capsule().fill(VK.fg.opacity(0.08)).overlay(Capsule().stroke(VK.fg.opacity(0.16))))
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
            }
            techniqueRow(row)
            Text("A változás a következő edzéstől él; ami már kész, nem változik.")
                .font(.caption).foregroundStyle(VK.ink3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            VKButton("Kész") { dismiss() }.padding(.top, 4)
        }
    }

    // MARK: pieces

    private func wheel(_ title: String, selection: Binding<Int>, values: [Int], label: @escaping (Int) -> String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
            Picker(title, selection: selection) {
                ForEach(values, id: \.self) { v in Text(label(v)).foregroundStyle(VK.ink).tag(v) }
            }
            .pickerStyle(.wheel).frame(height: 130).clipped()
        }
        .padding(.vertical, 10).frame(maxWidth: .infinity)
        .background { VKGlass(radius: 20) }
        .accessibilityElement(children: .contain)
    }

    private func rangeTile(_ r: RepRange, on: Bool, recommended: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(r.label).font(.headline.monospacedDigit()).foregroundStyle(on ? VK.ground : VK.ink)
                    Spacer(minLength: 4)
                    if recommended {
                        Text("AJÁNLOTT").font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(on ? VK.ground : PlanInk.accent)
                    }
                }
                Text(r.meaning).font(.caption2).foregroundStyle(on ? VK.ground.opacity(0.75) : VK.ink3)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(on ? AnyShapeStyle(VK.fg) : AnyShapeStyle(VK.fg.opacity(0.06))))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(recommended && !on ? PlanInk.accent.opacity(0.5) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(r.label) ismétlés, \(r.meaning)\(recommended ? ", ajánlott" : "")")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func warningLine(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(PlanInk.warn)
            Text(text).font(.caption).foregroundStyle(PlanInk.warn).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    /// „Technika": the exercise's video and stills, saved at once and never part of the block draft.
    @ViewBuilder private func techniqueRow(_ row: DraftExercise) -> some View {
        if let videos {
            let id = row.catalogId.flatMap(UUID.init(uuidString:))
            let detail: String? = {
                switch videos.shown(catalogId: id, copy: nil) {
                case .link(let s):
                    if case .link(let l) = TechniqueVideoLink.parse(s) { return l.provider.displayName }
                    return nil
                case .none: return "Még nincs videó"
                case .unlinked, .loading, .failed: return nil
                }
            }()
            Button { withAnimation(reduceMotion ? nil : .snappy) { showsTechnique = true } } label: {
                PlanCard("Technika") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Videó és képek").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                                if let detail { Text(detail).font(.footnote).foregroundStyle(VK.ink2) }
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(VK.ink3).accessibilityHidden(true)
                        }
                        Text("A videó rögtön mentődik, a terv mentésétől függetlenül.")
                            .font(.caption).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .task { await videos.loadCatalog() }
        }
    }

    private func edit(_ change: (inout BlockDraft) -> Void) {
        guard var d = model.draft else { return }
        change(&d)
        withAnimation(reduceMotion ? nil : .snappy) { model.draft = d }
    }

    private func field(_ title: String, note: String? = nil, @ViewBuilder control: () -> some View) -> some View {
        PlanCard(title) {
            VStack(alignment: .leading, spacing: 10) {
                if let note { Text(note).font(.caption).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true) }
                control()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 4)
        }
    }
}
