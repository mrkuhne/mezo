import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — „Kaja beállítások" (Átépítés 16, `mezo-r36n9.421.62`), the Porcelán face of `DietSettingsSheet`:
// the day the settings give, the split and the protein (the Rutin's when it is on), water and fibre. The same
// `DietSettingsModel`: the same reads, the same preview before saving, the same payload.

struct PDietSheet: View {
    let food: FoodClient?
    let onSaved: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(EvadStore.self) private var evad: EvadStore?
    @State private var model: DietSettingsModel?
    @State private var message: String?
    @State private var rutinLaunch: RutinLaunch?

    /// With the Rutin on, the split is set only there (mezo-r36n9.339): this sheet shows it and opens the Rutin's step.
    private var splitInRutin: Bool { RutinFeature.enabled && rutin != nil }

    private func aranyLaunch(_ hub: RutinHub) -> RutinLaunch {
        let season: EvadSeason? = evad?.overview?.season
        let base = season.map { hub.modifyLaunch($0) } ?? hub.startLaunch()
        return RutinLaunch(draft: base.draft, startAt: RutinStep.flow.firstIndex(of: .arany))
    }

    private func reload() async { await model?.load(); await model?.refreshPreview() }

    var body: some View {
        // a soft hyphen: at the largest text on the smallest iPhone the word breaks at a syllable
        PCSheetPage("Kaja beállí\u{00AD}tások", scene: "alma", onClose: { dismiss() }) {
            if let m = model { content(m) } else { PFoodSettingsProblem(text: "A beállításaidat most nem érem el.", detail: .unauthorized) }
        } foot: {
            if let m = model, m.draft != nil {
                PCSheetFoot("Mentem", busy: m.saving, disabled: !m.dirty || !m.canSave, problem: m.splitProblem ?? message) { save(m) }
            }
        }
        .task {
            guard model == nil, let food else { return }
            model = DietSettingsModel(food: food)
            await reload()
        }
        .fullScreenCover(item: $rutinLaunch) { l in
            if let rutin { RutinWizardCover(launch: l, hub: rutin) { Task { await reload() } } }
        }
    }

    private func save(_ m: DietSettingsModel) {
        guard m.dirty, m.canSave else { return }
        message = nil
        Task {
            let text = await m.save()
            if m.dirty { message = text } else { onSaved(text); dismiss() }
        }
    }

    @ViewBuilder private func content(_ m: DietSettingsModel) -> some View {
        if m.draft == nil {
            if m.problem != nil, !m.loading {
                PFoodSettingsProblem(text: "A beállításaidat most nem látom, ezért nem is írom át őket.", detail: m.problem) { Task { await reload() } }
            } else {
                PFoodSettingsLoading(label: "A beállítások betöltése folyamatban")
            }
        } else {
            preview(m)
            if splitInRutin, let rutin {
                rutinSplit(m, rutin)
                if m.saved?.proteinGkgX10 == nil { tier(m) }
            } else {
                split(m)
                tier(m)
            }
            targets(m)
                // every change asks for a fresh projection, once the owner stops tapping
                .task(id: m.draft) {
                    guard m.needsPreview else { return }
                    try? await Task.sleep(for: .milliseconds(350))
                    guard !Task.isCancelled else { return }
                    await m.refreshPreview()
                }
        }
    }

    // MARK: the day these settings give

    @ViewBuilder private func preview(_ m: DietSettingsModel) -> some View {
        // a split that does not add up is asked of nobody: say so instead of „Számolom…" over the last numbers
        if let p = m.preview, m.splitProblem == nil {
            PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .food, lead: true) {
                VStack(alignment: .leading, spacing: 14) {
                    let line = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
                    line {
                        Text(huInt(p.kcal)).font(PCFont.number(44, .semibold, relativeTo: .largeTitle)).contentTransition(.numericText())
                        Text("kcal a mai célod").font(PCFont.bodyStrong)
                    }
                    .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                    PDietMacroBar(macros: pDietMacros(p))
                    Text(pDietStatus(current: m.previewIsCurrent, dirty: m.dirty)).font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    if !p.fromGoal {
                        Text("Nincs aktív célod vagy testadatod, amiből számolhatnék, ezért ez az alapértelmezett számítás.")
                            .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .opacity(m.previewIsCurrent ? 1 : 0.55)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(pDietSpoken(p, current: m.previewIsCurrent, dirty: m.dirty)
                + (p.fromGoal ? "" : " Nincs aktív célod vagy testadatod, amiből számolhatnék, ezért ez az alapértelmezett számítás."))
        } else if m.splitProblem != nil {
            PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .food, lead: true) {
                Text("Amíg az arányok nem adnak ki 100%-ot, nem tudom kiszámolni.").font(PCFont.body).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else if m.previewProblem != nil {
            PFoodSettingsProblem(text: "Az előnézetet most nem tudom kiszámolni. Menteni ettől még lehet.", detail: m.previewProblem) {
                Task { await m.refreshPreview() }
            }
        } else {
            PFoodSettingsLoading(label: "Az előnézet számítása folyamatban")
        }
    }

    // MARK: the split and the protein

    private func rutinSplit(_ m: DietSettingsModel, _ hub: RutinHub) -> some View {
        let title = pDietRutinTitle(preset: m.saved?.splitPreset, proteinGkgX10: m.saved?.proteinGkgX10)
        let line = pDietRutinLine(proteinGkgX10: m.saved?.proteinGkgX10)
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
        return Button { rutinLaunch = aranyLaunch(hub) } label: {
            PCTile {
                row {
                    PCGlyphSeat("chart.bar.fill", hue: .food, size: 44)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title).font(PCFont.tile).foregroundStyle(PC.ink)
                        Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2)
                    }
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(title). \(line)")
        .accessibilityHint("Megnyitja a Rutin arány-lépését")
        .accessibilityAction { rutinLaunch = aranyLaunch(hub) }
    }

    private func split(_ m: DietSettingsModel) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Makróarány")
            NKFlowRow(spacing: 8, rowSpacing: 4) {
                ForEach(dietPresets, id: \.id) { o in
                    PCChip(o.label, selected: m.draft?.splitPreset == o.id) { m.draft?.splitPreset = o.id }
                }
            }
            if m.draft?.splitPreset == "custom" {
                percent("Szénhidrát", .carbs, m.draft?.carbsPctX10) { m.draft?.carbsPctX10 = $0 }
                percent("Fehérje", .protein, m.draft?.proteinPctX10) { m.draft?.proteinPctX10 = $0 }
                percent("Zsír", .fat, m.draft?.fatPctX10) { m.draft?.fatPctX10 = $0 }
                PCSheetNote("A fehérje-cél testsúly szerint védett; az eltérést a szénhidrát nyeli el.")
            }
        }
    }

    private func percent(_ name: String, _ macro: DayMacro, _ x10: Int?, _ set: @escaping (Int) -> Void) -> some View {
        PFoodScaleGroup(name) { PEtelMacroIcon(macro: macro, size: 30) } scale: {
            PFoodScale(label: name, value: Double(x10 ?? 0) / 10, step: 0.5, range: 0...100, hue: .food,
                    format: { huPct(Int(($0 * 10).rounded())) }, onChange: { set(Int(($0 * 10).rounded())) })
        }
    }

    private func tier(_ m: DietSettingsModel) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Fehérjeszint")
            PCChoiceTiles(dietTiers.map(\.id), selected: m.draft?.proteinTier ?? "", name: { id in dietTiers.first { $0.id == id }?.label ?? id },
                          onPick: { m.draft?.proteinTier = $0 }) { id in
                VStack(spacing: 8) {
                    TDLevelBars(level: (dietTiers.firstIndex { $0.id == id } ?? 0) + 1, hue: PCHue.food.strong)
                    PEtelMacroIcon(macro: .protein, size: 34)
                }
                .frame(maxWidth: .infinity)     // the kit's tick sits in the tile's corner, not on the drumstick
            }
            PCSheetNote("A testsúlyod és a zsírmentes tömeged szerinti számítást is állítja; a cél a kettő közül a nagyobb, egy felső korláttal.")
        }
    }

    // MARK: water and fibre

    private func targets(_ m: DietSettingsModel) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            PFoodScaleGroup("Víz naponta") { PCGlyphSeat("drop.fill", hue: .sky, size: 38) } scale: {
                // in litres: the neighbours of a four-digit value run into each other on the ruler; the step stays 100 ml
                PFoodScale(label: "Víz-cél", value: Double(m.draft?.waterMl ?? 2500) / 1000, step: 0.1, range: 0.5...8, hue: .sky,
                        format: { pWaterLiters(ml: Int(($0 * 1000).rounded())) },
                        onChange: { m.draft?.waterMl = Int(($0 * 1000).rounded()) })
            }
            PFoodScaleGroup("Rost naponta") { PCGlyphSeat("leaf.fill", hue: .recovery, size: 38) } scale: {
                PFoodScale(label: "Rost-cél", value: Double(m.draft?.fiberG ?? 30), step: 1, range: 10...80, hue: .recovery,
                        format: { "\(Int($0.rounded())) g" }, onChange: { m.draft?.fiberG = Int($0.rounded()) })
            }
        }
    }
}
