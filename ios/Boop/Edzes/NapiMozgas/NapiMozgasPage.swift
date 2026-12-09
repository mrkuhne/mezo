import BoopCore
import BoopDesign
import SwiftUI

/// „Aznapi mozgás” (mezo-r36n9.326, spec 2026-12-09): one day's workouts — a hero with the week strip and three
/// stats, the shared summary, the cross effects, then one block per workout (the first gym block open).
struct NapiMozgasPage: View {
    let marks: Set<String>
    let onBack: () -> Void
    let onPick: (String) -> Void
    @State private var store: NapiMozgasStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(date: String, marks: Set<String>, train: TrainClient?, cache: ServerCache?,
         onBack: @escaping () -> Void, onPick: @escaping (String) -> Void) {
        self.marks = marks; self.onBack = onBack; self.onPick = onPick
        _store = State(initialValue: NapiMozgasStore(date: date, train: train, cache: cache))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                hero
                content
            }
            .padding(.horizontal, 20).padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task(id: store.date) { await store.load() }
    }

    // MARK: Pure rules (pinned by NapiMozgasPageTests)

    static func showsBurnedStat(_ d: DayMovement) -> Bool { d.burned != nil }
    static func burnedLabel(_ b: DayMovement.Burned) -> String { b.source == .estimate ? "kcal (becslés)" : "kcal égetés" }
    static func showsLoadBar(_ d: DayMovement) -> Bool { d.muscular.ratio != nil && d.muscular.level != nil }
    static func showsCrossEffects(_ d: DayMovement) -> Bool { !d.crossEffects.isEmpty }
    static func showsStars(_ b: MovementBlock) -> Bool { b.stars != nil }

    /// „8,4 t” from kilograms; under a tonne „640 kg”.
    static func weight(_ kg: Int) -> String {
        kg >= 1000 ? String(format: "%.1f t", Double(kg) / 1000).replacingOccurrences(of: ".", with: ",") : "\(kg) kg"
    }

    /// „Evett 2420 · égetett 1010 → +1410 kcal”.
    static func eatenBurnedLine(_ c: DayMovement.CrossEffect) -> String? {
        guard let eaten = c.eatenKcal, let burned = c.burnedKcal else { return nil }
        let net = eaten - burned
        return "Evett \(eaten) · égetett \(burned) → \(net >= 0 ? "+" : "−")\(abs(net)) kcal"
    }

    // MARK: Hero

    private var day: DayMovement? {
        if case .loaded(let d, _) = store.state { return d }
        return nil
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left").font(.headline).foregroundStyle(VK.ink)
                        .frame(width: 44, height: 44).background(Circle().fill(.white.opacity(0.12)))
                }
                .accessibilityLabel("Vissza")
                VStack(alignment: .leading, spacing: 0) {
                    Text("Aznapi mozgás").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(EdzesFulBuild.dateLine(store.date)).font(.subheadline).foregroundStyle(VK.ink2)
                }
                Spacer()
            }
            weekStrip
            if let day {
                // The largest text sizes stack the three numbers instead of breaking them mid-word.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .bottom, spacing: 22) { stats(day) }
                    VStack(alignment: .leading, spacing: 10) { stats(day) }
                }
                .padding(.top, 6)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 20).padding(.top, 60).padding(.bottom, 26)
        .background { VKHeroPanel(tone: .terheles) }
        .padding(.horizontal, -20)
    }

    @ViewBuilder private func stats(_ day: DayMovement) -> some View {
        stat(MovementCopy.duration(minutes: day.movementMinutes), "mozgás")
        if let b = day.burned { stat("\(b.kcal)", Self.burnedLabel(b), icon: burnedEnergyArt) }
        stat("\(day.workoutCount)", "edzés")
    }

    private var weekStrip: some View {
        HStack(spacing: 6) {
            ForEach(Array(EdzesFulBuild.weekDates(of: store.date).enumerated()), id: \.element) { i, date in
                let selected = date == store.date
                let marked = marks.contains(date)
                Button { onPick(date) } label: {
                    VStack(spacing: 4) {
                        Text(EdzesFulBuild.letters[i]).font(.caption).foregroundStyle(VK.ink3)
                        Text(String(Int(date.suffix(2)) ?? 0)).font(.headline).foregroundStyle(selected ? VK.ink : VK.ink2)
                        Circle().fill(marked ? VK.terheles : .white.opacity(0.15)).frame(width: 6, height: 6)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 16).fill(.white.opacity(selected ? 0.14 : 0)))
                }
                .buttonStyle(.plain)
                .disabled(!marked || selected)
                .accessibilityLabel(EdzesFulBuild.dateLine(date) + (marked ? ", volt edzés" : ", nem volt edzés"))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func stat(_ v: String, _ t: String, icon: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                if let icon { Image(icon).resizable().scaledToFit().frame(width: 20, height: 20).accessibilityHidden(true) }
                Text(v).font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
                    .lineLimit(1).fixedSize()
            }
            Text(t).font(.footnote).foregroundStyle(VK.ink2).lineLimit(1).fixedSize()
        }
    }

    // MARK: Content per state

    @ViewBuilder private var content: some View {
        switch store.state {
        case .loading:
            ForEach(0..<3, id: \.self) { _ in
                VKGlassCard { Color.clear.frame(height: 120) }.redacted(reason: .placeholder)
            }
            .accessibilityLabel("Betöltés")
        case .offline:
            NKNotLiveYet(hue: .mozgas, title: "Nincs kapcsolat",
                         line: "Most nem érem el ezt a napot. Ha visszajön a net, itt lesz.", eyebrow: "OFFLINE")
        case .failed:
            VKGlassCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Most nem sikerült betölteni.").font(.subheadline).foregroundStyle(VK.ink)
                    Button("Újra") { Task { await store.load() } }.font(.subheadline.weight(.semibold))
                }
            }
        case .loaded(let d, let stale):
            if stale {
                Label("A legutóbb látott adat. Frissítem, ha elérem a szervert.", systemImage: "wifi.slash")
                    .font(.footnote).foregroundStyle(VK.ink3).frame(maxWidth: .infinity, alignment: .leading)
            }
            if d.blocks.isEmpty {
                VKGlassCard {
                    Text("Ezen a napon nem volt edzés.").font(.subheadline).foregroundStyle(VK.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                NapiMozgasSummaryCard(day: d)
                if Self.showsCrossEffects(d) { NapiMozgasCrossEffects(day: d) }
                let firstGym = d.blocks.first { $0.kind == .gym }?.id
                ForEach(d.blocks) { b in
                    if b.kind == .gym {
                        NapiMozgasGymBlock(block: b, startsOpen: b.id == firstGym)
                    } else {
                        NapiMozgasSportBlock(block: b)
                    }
                }
            }
        }
    }
}

// MARK: - Összesítő

struct NapiMozgasSummaryCard: View {
    let day: DayMovement
    var short: Bool = false

    var body: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 16) {
                movementHead("chart.bar.fill", "Összesítő")
                VStack(alignment: .leading, spacing: 10) {
                    if NapiMozgasPage.showsLoadBar(day), let ratio = day.muscular.ratio, let level = day.muscular.level {
                        loadRow("Izomterhelés", level: level, word: MovementCopy.loadWord(ratio: ratio), color: VK.terheles)
                    } else if day.muscular.volumeKg > 0 {
                        Text("\(NapiMozgasPage.weight(day.muscular.volumeKg)) megmozgatva")
                            .font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                    }
                    if let c = day.cardio {
                        loadRow("Szívterhelés", level: c.level, word: MovementCopy.cardioWord(trimp: c.trimp), color: VK.alvas)
                    }
                    if !short {
                        Text(MovementCopy.formulaLine(day)).font(.caption).foregroundStyle(VK.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if !day.muscles.isEmpty {
                    HStack(alignment: .center, spacing: 16) {
                        NKBodyMap(day.muscles.map { NKBodyHeat(muscle: $0.muscle, level: $0.level) }, hue: .mozgas, views: .both)
                            .frame(height: 170)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 9) {
                            ForEach(Array(Self.lines(day.muscles).prefix(short ? 3 : 6)), id: \.name) { m in
                                muscleLine(m)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func loadRow(_ t: String, level: Double, word: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(t).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                Spacer()
                Text(word).font(.subheadline).foregroundStyle(VK.ink2)
            }
            HStack(spacing: 3) {
                ForEach(0..<24, id: \.self) { i in
                    Capsule().fill(Double(i) / 24 < level ? color : VK.track).frame(height: 16)
                        .shadow(color: Double(i) / 24 < level ? color.opacity(0.5) : .clear, radius: 4)
                }
            }
            .accessibilityHidden(true)
        }
    }

    struct Line: Equatable { var name: String; var sets: Int; var level: Double }

    /// One line per shown name (several muscle keys share one Hungarian name, e.g. lats and traps → „Hát”): sets
    /// summed, the strongest level kept, strongest first.
    static func lines(_ muscles: [DayMovement.Muscle]) -> [Line] {
        var byName: [String: Line] = [:]
        for m in muscles {
            let raw = muscleName(m.muscle)
            let name = raw.prefix(1).uppercased() + raw.dropFirst()
            var line = byName[name] ?? Line(name: name, sets: 0, level: 0)
            line.sets += m.sportOnly ? 0 : m.sets
            line.level = max(line.level, m.level)
            byName[name] = line
        }
        return byName.values.sorted { $0.level == $1.level ? $0.name < $1.name : $0.level > $1.level }
    }

    private func muscleLine(_ m: Line) -> some View {
        let level = m.level
        return VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(m.name).font(.footnote).foregroundStyle(VK.ink)
                Spacer()
                Text(m.sets == 0 ? "sport" : "\(m.sets) szett").font(.caption).foregroundStyle(VK.ink3)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    Capsule().fill(LinearGradient(colors: [VK.terheles2, VK.terheles], startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * min(1, max(0, level)))
                }
            }
            .frame(height: 6)
        }
    }
}

// MARK: - Kereszthatások

struct NapiMozgasCrossEffects: View {
    let day: DayMovement

    var body: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                movementHead("arrow.triangle.branch", "Kereszthatások")
                ForEach(Array(day.crossEffects.enumerated()), id: \.offset) { _, c in
                    switch c.kind {
                    case .eatenBurned:
                        if let line = NapiMozgasPage.eatenBurnedLine(c) {
                            effect(icon: DayMacro.kcal.art, title: "Evés és égetés", text: line + ".")
                        }
                    case .protein:
                        if let g = c.proteinG, let target = c.proteinTargetG {
                            effect(icon: "kaja-protein", title: "Fehérje",
                                   text: "Ma \(g) g fehérje a \(target) g célból. Edzésnapon ez segít a regenerációban.")
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func effect(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(icon).resizable().scaledToFit().frame(width: 30, height: 30).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(text).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

func movementHead(_ symbol: String, _ title: String) -> some View {
    HStack(spacing: 8) {
        Image(systemName: symbol).font(.subheadline).foregroundStyle(VK.ink3).accessibilityHidden(true)
        Text(title).font(.headline).foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
    }
}
