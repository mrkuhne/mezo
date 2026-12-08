import SwiftUI
import BoopCore
import BoopDesign

// One dimension of a score in full (mezo-r36n9.199, shared by the recipe's and the meal's page since mezo-r36n9.227):
// the drawer over the blurred page. MIT MÉR (fixed copy) · MIÉRT ENNYI (the AI paragraph, else the engine's sentence) · A SZÁMOK (the
// envelope's own payload) · HONNAN JÖN (per-ingredient, computed on the server) · ÍGY JAVÍTHATÓ (tips for this one).

/// What was scored: it picks the drawer's wording.
enum ScoreSubject {
    case recipe, meal, food

    private var name: String { switch self { case .recipe: "a recept"; case .meal: "az étkezés"; case .food: "az étel" } }
    var weakest: String { "\(name) leggyengébb pontja" }
    var strongest: String { "\(name) legerősebb pontja" }
    /// How much of it the dimension could see, 0…1.
    func seen(_ coverage: Double) -> String {
        "\(self == .recipe ? "az adag" : self == .food ? "az étel adatainak" : "a tányér") \(Int((coverage * 100).rounded()))%-át láttam"
    }
    /// Names, numbers and points go under each other at the accessibility text sizes; the recipe's drawer keeps its rows.
    func stacks(_ size: DynamicTypeSize) -> Bool { self == .meal && size.isAccessibilitySize }
    /// What VoiceOver says for the points; missing ones are said on a meal, as on its tile.
    func spokenPoints(_ points: Int?) -> String { points.map(String.init) ?? (self == .meal ? "nincs adat" : "—") }
    func measures(_ id: String) -> String { self == .meal ? mealDimensionMeasures(id) : recipeDimensionMeasures(id) }
}

/// Why a dimension got its points: the server's sentence. A degraded one keeps the server's reason on a meal and the
/// fixed line on a recipe; one the score does not have says what is missing.
func scoreDimensionWhy(_ e: DimensionEntry, subject: ScoreSubject) -> String {
    switch (subject, e.dimension) {
    case (.meal, nil):
        "Ennél az étkezésnél még nincs pontszám erre a szempontra — akkor jelenik meg, ha az étkezés pontozása megérkezik."
    case (.meal, let d?): d.detail
    case (.recipe, let d?) where d.points != nil: d.detail
    case (.recipe, _): "Még tanulom: ennél a receptnél nincs elég adat hozzá, a pontszám nélküle számol."
    case (.food, let d?) where d.points != nil:
        d.detail.trimmingCharacters(in: .whitespaces).isEmpty ? "Az étel címkéjének számaiból számoltam." : d.detail
    case (.food, _): "Még tanulom: ennél az ételnél nincs elég adat hozzá, a pontszám nélküle számol."
    }
}

/// A macro's share of the energy. It is a whole percent on the wire (31 = 31%); `fraction` is the bar's 0…1.
func macroShare(_ percent: Double) -> (text: String, fraction: Double) {
    ("\(Int(percent.rounded()))%", percent / 100)
}

/// What each template dimension measures — fixed copy, the same for every recipe.
func recipeDimensionMeasures(_ id: String) -> String {
    switch id {
    case "macro": "Hogyan oszlik meg egy adag energiája fehérje, szénhidrát és zsír között a célarányaidhoz képest. A több fehérje nem jár levonással."
    case "micro": "Mennyi rost jut egy adagba az étkezésre eső keretből."
    case "who": "A WHO ajánlásai szerint: a cukor legfeljebb az energia 10%-a legyen, a só pedig férjen bele az étkezésre jutó keretbe."
    case "fat_quality": "Mennyi a telített zsír: legfeljebb az energia 10%-a legyen, és a zsírnak minél kisebb része legyen telített."
    case "nova": "A kalóriák mekkora része jön alig feldolgozott alapanyagból, és mennyi ultra-feldolgozott tételből."
    case "plant_diversity": "Hány különböző növényi csoport van a receptben — a cél legalább három."
    case "energy_density": "Hány kcal jut 100 grammra: a kisebb sűrűségű étel jobban laktat ugyanannyi kalóriából."
    case "portion": "Egy adag mekkora része az étkezésre jutó keretnek — túl nagy vagy túl kicsi-e."
    default: "Egy szempont a recept pontszámában."
    }
}

/// „0,9 g só" / „300 kcal".
func contributorAmount(_ c: Contributor) -> String {
    let noun = ["salt": " só", "sugar": " cukor", "saturated_fat": " telített zsír", "fiber": " rost"][c.nutrient] ?? ""
    return "\(huNumber((c.amount * 10).rounded() / 10)) \(c.unit)\(noun)"
}

struct ScoreDimensionDetail: View {
    let entry: DimensionEntry
    let subject: ScoreSubject
    let isWeak: Bool
    let isStrong: Bool
    let tips: [MealImprove]
    let note: String?
    let close: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    static let nameSize: CGFloat = 24
    /// The stacked name stops growing here, so its longest word is not broken in two.
    static let stackedNameMax = DynamicTypeSize.accessibility2

    private var stacked: Bool { subject.stacks(typeSize) }
    private var c: Color { EtelPalette.dimension(entry.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                ScoreBar(fraction: Double(entry.points ?? 0) / 100, color: c, height: 10)
                if let d = entry.dimension {
                    NKFlowRow(spacing: 6, rowSpacing: 6) {
                        if isWeak { EtelPill(text: subject.weakest, tone: .warn) }
                        if isStrong { EtelPill(text: subject.strongest, tone: .hue) }
                        if d.weight > 0 { EtelPill(text: "súlya a pontszámban \(Int((d.weight * 100).rounded()))%") }
                        if let cov = d.coverage { EtelPill(text: subject.seen(cov)) }
                    }
                }
                block("MIT MÉR", subject.measures(entry.id))
                block("MIÉRT ENNYI", scoreDimensionWhy(entry, subject: subject))
                if let d = entry.dimension, d.points != nil {
                    if hasNumbers(d) { numbers(d) }
                    if !d.contributors.isEmpty { sources(d) }
                }
                if !tips.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        NKMono("ÍGY JAVÍTHATÓ")
                        ForEach(Array(tips.enumerated()), id: \.offset) { _, tip in
                            HStack(alignment: .top, spacing: 10) {
                                NKGlyph("spark-cream", EtelPalette.honey, size: 15).padding(.top, 2).accessibilityHidden(true)
                                Text(tip.text).nkFont(14.5).foregroundStyle(.white.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                if let note, !note.isEmpty {
                    block("BOOP MEGJEGYZÉSE", note)
                }
                Button(action: close) {
                    Text("Kész").nkFont(15, .semibold).foregroundStyle(NK.ground)
                        .frame(maxWidth: .infinity, minHeight: 48).background(Capsule().fill(.white.opacity(0.95)))
                }
                .buttonStyle(.plain)
            }
            .padding(22).padding(.top, 8).padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .background(LinearGradient(colors: [c.opacity(0.22), .clear], startPoint: .top, endPoint: .center).ignoresSafeArea())
        // One height only: a drag-down closes it, it never just steps down.
        .presentationDetents([.fraction(0.85)])
        .presentationBackground { EtelGround() }
        .presentationCornerRadius(34)
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder private var header: some View {
        if stacked {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 14) {
                    icon
                    Spacer(minLength: 4)
                    points
                }
                VStack(alignment: .leading, spacing: 2) {
                    NKMono("EGY SZEMPONT", wraps: true)
                    name.dynamicTypeSize(...Self.stackedNameMax)
                }
            }
            // read in the same order as the one-row header: the eyebrow, the name, the points
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("EGY SZEMPONT, \(entry.name), \(subject.spokenPoints(entry.points))")
        } else {
            HStack(alignment: .center, spacing: 14) {
                icon
                VStack(alignment: .leading, spacing: 2) {
                    NKMono("EGY SZEMPONT")
                    name
                }
                Spacer(minLength: 4)
                points
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var icon: some View {
        ZStack { Circle().fill(c.opacity(0.2)).frame(width: 54, height: 54); NKGlyph(ScoreDimensionLook.glyph(entry.id), c, size: 26) }
            .accessibilityHidden(true)
    }

    private var name: some View {
        Text(entry.name).nkFont(Self.nameSize, design: .serif).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
    }

    private var points: some View {
        Text(entry.points.map(String.init) ?? "—").font(.custom(Lagy.outfitFamily, size: 40).weight(.light))
            .foregroundStyle(isWeak ? EtelPalette.amber : .white)
            .accessibilityLabel(subject.spokenPoints(entry.points))
    }

    private func block(_ label: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            NKMono(label)
            Text(text).nkFont(15).lineSpacing(3.5).foregroundStyle(.white.opacity(0.88)).fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: A SZÁMOK

    private func hasNumbers(_ d: ScoreDimension) -> Bool { d.macro != nil || !d.micros.isEmpty || d.nova != nil || !d.context.isEmpty }

    private func numbers(_ d: ScoreDimension) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            NKMono("A SZÁMOK")
            if let m = d.macro {
                macroFact("Fehérje", m.ratioP, m.targetP)
                macroFact("Szénhidrát", m.ratioC, m.targetC)
                macroFact("Zsír", m.ratioF, m.targetF)
            }
            ForEach(Array(d.micros.enumerated()), id: \.offset) { _, row in
                // limit rows (sugar/salt/sat fat) report "low" when over the allotment
                fact(row.name, row.value, "a keret \(row.pct)%-a", Double(row.pct) / 100, over: row.status == "low" && row.pct > 100)
            }
            if let n = d.nova {
                ForEach(Array(n.stack.enumerated()), id: \.offset) { _, s in
                    fact("NOVA \(s.nova) · \(s.label)", "\(s.pct)%", "", Double(s.pct) / 100)
                }
            }
            ForEach(Array(d.context.enumerated()), id: \.offset) { _, row in
                let line = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                line {
                    Text(row.label).nkFont(14, .medium).foregroundStyle(.white)
                    if !stacked { Spacer() }
                    Text(row.value).nkFont(14).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(stacked ? .leading : .trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.05)))
    }

    private func macroFact(_ name: String, _ percent: Double, _ target: String) -> some View {
        let share = macroShare(percent)
        return fact(name, share.text, "cél \(target)", share.fraction)
    }

    private func fact(_ name: String, _ value: String, _ ref: String, _ fraction: Double, over: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if stacked {
                Text(name).nkFont(14, .medium).foregroundStyle(.white)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) { factValues(value, ref, over: over) }
                    VStack(alignment: .leading, spacing: 2) { factValues(value, ref, over: over) }
                }
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text(name).nkFont(14, .medium).foregroundStyle(.white)
                    Spacer()
                    factValues(value, ref, over: over)
                }
            }
            ScoreBar(fraction: fraction, color: over ? EtelPalette.amber : c, height: 7)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func factValues(_ value: String, _ ref: String, over: Bool) -> some View {
        Text(value).font(.custom(Lagy.outfitFamily, size: 17).weight(.medium)).foregroundStyle(.white)
        if !ref.isEmpty { Text(ref).nkFont(12).foregroundStyle(.etelSoft) }
        if over { EtelPill(text: "felett", tone: .warn) }
    }

    // MARK: HONNAN JÖN

    private func sources(_ d: ScoreDimension) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            NKMono("HONNAN JÖN")
            ForEach(Array(d.contributors.enumerated()), id: \.offset) { _, src in
                ViewThatFits(in: .horizontal) {
                    if !stacked {
                        HStack(spacing: 10) {
                            Text(src.name).nkFont(14).foregroundStyle(.white.opacity(0.85)).frame(width: 96, alignment: .leading).lineLimit(2)
                            ScoreBar(fraction: src.share, color: c.opacity(0.85), height: 7)
                            Text(contributorAmount(src)).nkFont(12.5).foregroundStyle(.etelSoft).fixedSize()
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        let line = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout())
                        line {
                            Text(src.name).nkFont(14).foregroundStyle(.white.opacity(0.85))
                            if !stacked { Spacer() }
                            Text(contributorAmount(src)).nkFont(12.5).foregroundStyle(.etelSoft)
                        }
                        ScoreBar(fraction: src.share, color: c.opacity(0.85), height: 7)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(src.name): \(contributorAmount(src)), az összes \(Int((src.share * 100).rounded())) százaléka")
            }
        }
    }
}
