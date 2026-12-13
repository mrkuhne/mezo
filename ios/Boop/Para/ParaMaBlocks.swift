import SwiftUI
import BoopCore
import BoopDesign

// **Ma in the mist** — what I need to know today. The blocks `MaPage` composes in the Pára shell; every one is a
// pure view over values `MaPage` already owns (the brief, the stores), so the page's logic stays in one place.

/// Glance: the day's three scores as three small dials on one sheet of glass. Each opens its own page.
struct ParaMaScores: View {
    let rings: [ScoreRing]
    var waiting = false
    var disabled = false
    let onScore: (ScoreKind) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PRTile(.thin, padding: 14) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
            layout {
                ForEach(Array(rings.enumerated()), id: \.element.id) { i, ring in
                    if i > 0, !typeSize.isAccessibilitySize { Rectangle().fill(PR.faint).frame(width: 1).padding(.vertical, 14) }
                    Button { onScore(ring.kind) } label: { dial(ring) }
                        .buttonStyle(PRPressStyle())
                        .vkZoomSource(ShellPage.score(ring.kind), radius: PR.radiusSmall)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
                        .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
                        .disabled(disabled)
                }
            }
        }
    }

    private func hue(_ k: ScoreKind) -> Color {
        switch k { case .terheles: PR.terheles; case .regeneracio: PR.regeneracio; case .alvas: PR.alvas }
    }

    private func dial(_ ring: ScoreRing) -> some View {
        VStack(spacing: 6) {
            ParaLoadGauge(value: Double(min(ring.percent ?? 0, 100)), top: 100,
                          band: ring.band.map { Double(min(max($0.lowerBound, 0), 100))...Double(min(max($0.upperBound, $0.lowerBound), 100)) },
                          hue: hue(ring.kind), empty: ring.percent == nil, over: ring.over)
                .frame(height: 64).frame(maxWidth: 120)
                .overlay(alignment: .bottom) {
                    if let p = ring.percent {
                        Text("\(p)").font(.prNumberSmall).monospacedDigit().foregroundStyle(PR.ink).contentTransition(.numericText())
                            .offset(y: 6)
                    } else if !waiting {
                        Text("–").font(.prNumberSmall).foregroundStyle(PR.ink3).offset(y: 6)
                    }
                }
            VStack(spacing: 1) {
                Text(ring.kind.title).font(.prLabel).foregroundStyle(PR.ink).lineLimit(1).minimumScaleFactor(0.7)
                if waiting { PRSkeleton(width: 62, height: 10).padding(.top, 4) }
                else {
                    Text(ring.caption).font(.prCaption).foregroundStyle(PR.ink3).multilineTextAlignment(.center)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 10).padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// The one porcelain tile of Ma: Atlas's message for the day, the way into the conversation, and yesterday's note.
struct ParaMaMessage: View {
    let title: String
    let text: String
    let time: String?
    var today = true
    /// Yesterday's short review, when one exists.
    var yesterday: String? = nil
    var onYesterday: () -> Void = {}
    /// How many lines of the text show before it is cut (the conversation has the rest).
    var lines = 6
    let onOpen: () -> Void

    var body: some View {
        PRTile(.porcelain, padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            PRAtlasMark(color: PR.teal).frame(width: 20, height: 20)
                            Text("ATLAS").font(.prCaption).tracking(2.2).prInk(2)
                            if let time { Text(today ? "ma \(time)" : time).font(.prCaption).prInk(3) }
                            Spacer(minLength: 0)
                        }
                        Text(title).font(.prTitle).prInk(1).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Text(text).font(.prBody).lineSpacing(3).prInk(2).multilineTextAlignment(.leading)
                            .lineLimit(lines).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            Text("Beszéljük meg").font(.pr(15, .medium, relativeTo: .subheadline))
                            Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18).frame(minHeight: PR.touch).background(Capsule().fill(PR.teal))
                        .accessibilityHidden(true)
                    }
                    .padding(PR.pad)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PRPressStyle(scale: 0.985))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Atlas üzenete: \(title). \(text)")
                .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
                .accessibilityAddTraits(.isButton)
                if let yesterday {
                    PRDivider().padding(.horizontal, PR.pad)
                    Button(action: onYesterday) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Atlas a tegnapodról").font(.prLabel).prInk(1)
                                Text(yesterday).font(.prCaption).prInk(3).lineLimit(2).multilineTextAlignment(.leading)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).prInk(3)
                        }
                        .padding(.horizontal, PR.pad).padding(.vertical, 14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PRPressStyle(scale: 0.985))
                    .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
                }
            }
        }
    }
}

/// Explore: the day at a glance — food across the top (the way into Étel), movement and health side by side.
/// The three used to hide behind one another in a carousel; here all three are on screen at once.
struct ParaMaDay: View {
    let brief: Brief
    let kajaPoints: Int?
    let today: Bool
    let health: MaHealthFacts?
    let onKaja: () -> Void
    let onSport: () -> Void
    let onHealth: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: PR.gap) {
            food
            let stacked = typeSize >= .xxLarge
            let layout = stacked ? AnyLayout(VStackLayout(spacing: PR.gap)) : AnyLayout(HStackLayout(alignment: .top, spacing: PR.gap))
            layout {
                sport
                if let health { healthTile(health) }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    // food

    private var food: some View {
        let d = brief.day
        return Button(action: onKaja) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Étel").font(.prHeadline).foregroundStyle(PR.ink)
                    if let p = kajaPoints {
                        Text("\(p) pont").font(.prCaption).foregroundStyle(PR.ink)
                            .padding(.horizontal, 9).padding(.vertical, 4).background(Capsule().fill(.white.opacity(0.16)))
                    }
                    Spacer(minLength: 0)
                }
                .padding(.trailing, 44)
                PRValue(maThousands(d.kcalSoFar), unit: "/ \(maThousands(d.kcalTarget)) kcal")
                HStack(spacing: 12) {
                    bar("Fehérje", d.proteinG, Double(d.proteinG) / max(Double(d.proteinTarget), 1), PR.protein)
                    bar("Szénhidrát", d.carbsG, Double(d.carbsG) / max(Double(d.kcalTarget) * 0.5 / 4, 1), PR.carbs)
                    bar("Zsír", d.fatG, Double(d.fatG) / max(Double(d.kcalTarget) * 0.3 / 9, 1), PR.fat)
                }
            }
            .padding(PR.pad)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { PRSurface(.glass, shape: PRTileShape(radius: PR.radius, notch: 58)) }
            .overlay(alignment: .topTrailing) { ParaOpenMark().frame(width: 50, height: 50) }
            .contentShape(PRTileShape(radius: PR.radius))
        }
        .buttonStyle(PRPressStyle(scale: 0.985))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Étel: \(d.kcalSoFar) a \(d.kcalTarget) kilokalóriából. Fehérje \(d.proteinG) gramm, szénhidrát \(d.carbsG) gramm, zsír \(d.fatG) gramm\(kajaPoints.map { ". \($0) pont" } ?? "")")
        .accessibilityHint("Megnyitja az Étel oldalt")
        .accessibilityAddTraits(.isButton)
    }

    private func bar(_ word: String, _ g: Int, _ f: Double, _ hue: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(g)").font(.pr(17, .regular, relativeTo: .headline)).monospacedDigit().foregroundStyle(PR.ink)
                Text("g").font(.prCaption).foregroundStyle(PR.ink3)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.16))
                    Capsule().fill(hue).frame(width: max(geo.size.width * min(max(f, 0), 1), 3))
                }
            }
            .frame(height: 3)
            Text(word).font(.prCaption).foregroundStyle(PR.ink3).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // movement

    private struct Item { let title: String; let detail: String; let time: String?; let done: Bool; let gym: Bool }

    private var item: Item? {
        let d = brief.day
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            let detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: " · ")
            return Item(title: s.title, detail: detail, time: s.time ?? s.plannedTime, done: s.done, gym: true)
        }
        if let sp = d.sport.first {
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            return Item(title: SportKind(wire: sp.sport).name, detail: minutes.map { "\($0) perc" } ?? "", time: sp.time,
                        done: sp.done, gym: false)
        }
        return nil
    }

    private var sport: some View {
        let d = brief.day
        let it = item
        return Button(action: onSport) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Mozgás").font(.prLabel).foregroundStyle(PR.ink3)
                    Spacer(minLength: 4)
                    if let t = it?.time { Text(t).font(.prLabel).monospacedDigit().foregroundStyle(PR.ink2) }
                }
                Text(it?.title ?? (today ? "Ma pihenőnap" : "Pihenőnap")).font(.prHeadline).foregroundStyle(PR.ink).lineLimit(3).minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                if let it, !it.detail.isEmpty { Text(it.detail).font(.prCaption).foregroundStyle(PR.ink3) }
                if let it, it.done {
                    Label("Kész", systemImage: "checkmark").font(.prLabel).foregroundStyle(PR.better)
                } else if it != nil, today {
                    HStack(spacing: 6) {
                        Text("Indítás").font(.prLabel)
                        Image(systemName: "arrow.right").font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(PR.onPorcelain).padding(.horizontal, 12).frame(minHeight: 30).background(Capsule().fill(.white))
                }
                Spacer(minLength: 0)
                if let steps = d.steps {
                    VStack(alignment: .leading, spacing: 4) {
                        PRTrack(value: Double(steps) / Double(max(d.stepsGoal, 1)), hue: ParaEdzes.gym)
                        Text("\(maThousands(steps)) lépés").font(.prCaption).monospacedDigit().foregroundStyle(PR.ink2)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { PRSurface(.glass, shape: PRTileShape(radius: PR.radius)) }
            .contentShape(PRTileShape(radius: PR.radius))
        }
        .buttonStyle(PRPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sportSpoken)
        .accessibilityHint("Megnyitja az Edzés oldalt")
        .accessibilityAddTraits(.isButton)
    }

    private var sportSpoken: String {
        let d = brief.day
        var parts = ["Mozgás"]
        if let it = item { parts.append("\(it.title)\(it.time.map { ", \($0)" } ?? "")\(it.detail.isEmpty ? "" : ", \(it.detail)")\(it.done ? ", kész" : "")") }
        else { parts.append(today ? "ma pihenőnap" : "pihenőnap") }
        if let steps = d.steps { parts.append("\(steps) lépés a \(d.stepsGoal)-ből") }
        return parts.joined(separator: ". ")
    }

    // health

    private func healthTile(_ h: MaHealthFacts) -> some View {
        Button(action: onHealth) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Egészség").font(.prLabel).foregroundStyle(PR.ink3)
                if let s = h.summary {
                    ParaLoadGauge(value: Double(s.normal), top: Double(max(s.checked, 1)), band: nil, hue: PR.regeneracio)
                        .frame(height: 52).frame(maxWidth: 110)
                        .overlay(alignment: .bottom) {
                            Text("\(s.normal)/\(s.checked)").font(.pr(20, .regular, relativeTo: .title3)).monospacedDigit()
                                .foregroundStyle(PR.ink).offset(y: 4)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 4)
                }
                if h.waiting {
                    VStack(alignment: .leading, spacing: 8) { PRSkeleton(width: 110, height: 16); PRSkeleton(height: 10) }
                } else {
                    Text(h.headline).font(.pr(15.5, .medium, relativeTo: .subheadline)).foregroundStyle(PR.ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Text(h.sub).font(.prCaption).foregroundStyle(PR.ink3).multilineTextAlignment(.leading).lineLimit(4)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { PRSurface(.glass, shape: PRTileShape(radius: PR.radius)) }
            .contentShape(PRTileShape(radius: PR.radius))
        }
        .buttonStyle(PRPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészségfigyelő: \(h.headline). \(h.sub)")
        .accessibilityHint("Megnyitja a Test oldalt")
        .accessibilityAddTraits(.isButton)
    }
}

/// The round ↗ of a tile that is one button as a whole (decoration: the tile itself is the control).
struct ParaOpenMark: View {
    var body: some View {
        Image(systemName: "arrow.up.right").font(.system(size: 15, weight: .medium)).foregroundStyle(PR.onPorcelain)
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(Circle().fill(.white))
            .accessibilityHidden(true)
    }
}

/// Deep dive: the day's line — what happened and what is still ahead, in clock order.
struct ParaMaTimeline: View {
    let entries: [TimelineEntry]
    var brief: Brief?

    var body: some View {
        PRSectionTitle("Idővonal")
        PRTile(.glass, padding: 0) {
            if entries.isEmpty {
                Text("Ma még nem történt semmi.").font(.prBody).foregroundStyle(PR.ink2).padding(PR.pad)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                        row(e, first: i == 0, last: i == entries.count - 1)
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }

    private func symbol(_ k: TimelineEntry.Kind) -> String {
        switch k {
        case .sleep: "moon"
        case .checkin: "checkmark"
        case .meal: "fork.knife"
        case .workout: "dumbbell"
        case .sport: "sportscourt"
        case .bedtime: "bed.double"
        }
    }

    private func row(_ e: TimelineEntry, first: Bool, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(e.time).font(.prLabel).monospacedDigit().foregroundStyle(e.planned ? PR.ink3 : PR.ink2)
                .lineLimit(1).minimumScaleFactor(0.6).frame(minWidth: 44, alignment: .leading).fixedSize(horizontal: true, vertical: false)
                .padding(.top, 7)
            VStack(spacing: 0) {
                Rectangle().fill(first ? .clear : PR.faint).frame(width: 1, height: 8)
                Image(systemName: symbol(e.kind)).font(.system(size: 12, weight: .medium))
                    .foregroundStyle(e.planned ? PR.ink2 : PR.onPorcelain)
                    .frame(width: 28, height: 28)
                    .background { if e.planned { Circle().strokeBorder(.white.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3])) } else { Circle().fill(.white) } }
                Rectangle().fill(last ? .clear : PR.faint).frame(width: 1).frame(maxHeight: .infinity)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.title).font(.prBody).foregroundStyle(e.planned ? PR.ink2 : PR.ink).fixedSize(horizontal: false, vertical: true)
                // a meal's detail is already its kcal and protein: the numbers below say it once
                if !e.detail.isEmpty, meal(e) == nil { Text(e.detail).font(.prCaption).foregroundStyle(PR.ink3).fixedSize(horizontal: false, vertical: true) }
                if let m = meal(e) {
                    Text("\(m.kcal) kcal · \(m.proteinG) g fehérje").font(.prCaption).monospacedDigit().foregroundStyle(PR.ink2)
                }
            }
            .padding(.top, 6).padding(.bottom, 12)
            Spacer(minLength: 6)
            if let s = score(e) {
                ZStack {
                    PRMiniDial(value: Double(s) / 100, hue: PR.alvas).frame(width: 34, height: 34)
                    Text("\(s)").font(.pr(12, .medium, relativeTo: .caption)).monospacedDigit().foregroundStyle(PR.ink)
                }
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, PR.pad)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(e.time), \(e.title)\(e.detail.isEmpty || meal(e) != nil ? "" : ", \(e.detail)")\(e.planned ? ", tervezett" : "")"
                            + (meal(e).map { ", \($0.kcal) kilokalória, \($0.proteinG) gramm fehérje" } ?? "")
                            + (score(e).map { ", pontszám \($0)" } ?? ""))
    }

    private func meal(_ e: TimelineEntry) -> (kcal: Int, proteinG: Int)? {
        guard e.kind == .meal, let brief, let i = Int(e.id.dropFirst("meal-".count)), brief.day.meals.indices.contains(i) else { return nil }
        let m = brief.day.meals[i]
        return (Int(m.kcal), Int(m.proteinG))
    }

    private func score(_ e: TimelineEntry) -> Int? {
        guard e.kind == .sleep else { return nil }
        return dailyScores(brief).first { $0.kind == .alvas }?.percent.map { min($0, 100) }
    }
}

/// While the first brief loads: quiet bones in the mist (never made-up numbers).
struct ParaMaPlaceholder: View {
    var body: some View {
        Group {
            PRTile(.porcelain) { VStack(alignment: .leading, spacing: 12) { PRSkeleton(width: 90, height: 10); PRSkeleton(width: 230, height: 26); PRSkeleton(); PRSkeleton(width: 200); PRSkeleton(width: 130, height: 40) } }
            PRSkeletonTile(lines: 3)
            HStack(spacing: PR.gap) { PRSkeletonTile(lines: 3); PRSkeletonTile(lines: 3) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Töltöm a napodat")
    }
}
