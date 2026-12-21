import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the closing's second step, „Részletek" (Átépítés 19, `mezo-r36n9.421.42`).
//
// An extension of `WorkoutCeremonyDetails`: the same frozen facts, the same block choice (`pick`: the server's block of
// this session once it is there, the local one until then), the same day read (`movement`, re-read when the kcal
// lands), the same summary-or-muscles rule (`showsSummary`), the same note and the same ways out. In today's order: the
// recap with the `kesz` scene on the one rose card, the gym block, the day summary or the muscles, the note, the stars'
// footnote, then the two ways out pinned at the bottom.
//
// Sorted (`elso-valtozat.md` §2): the gym block's clock span („16:14–17:18") and its section titles in capitals are left
// out — the head already says how long it was, and the content names itself; VoiceOver keeps „Edzőterem".

extension WorkoutCeremonyDetails {
    var porcelainFace: some View {
        ScrollView {
            VStack(spacing: PC.gap + 4) {
                pRecap
                PZarasGymBlock(block: block, heartNote: day != nil && block.id != localID)
                if let day, Self.showsSummary(day) {
                    PZarasSummary(day: day).transition(.opacity)
                } else if !facts.muscleRows.isEmpty {
                    pMuscles
                }
                if !review, let notes { pNoteRow(notes.saved) }
                if facts.result.stars != nil {
                    Text("A csillagok a tervezett szettekből, ismétlésekből és súlyból számolnak.")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 18).padding(.top, 2)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: day)
            .padding(.horizontal, PC.margin).padding(.top, 14).padding(.bottom, 22)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 2) {
                PKozbenButton(title: review ? "Vissza" : "Vissza a mai napra", action: onDone)
                    .frameProbe("cer.done")
                Button(action: onBack) {
                    Text("Vissza az értékeléshez").font(PCFont.bodyStrong).foregroundStyle(PC.actionText)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
            }
            .padding(.horizontal, PC.margin).padding(.top, 14).padding(.bottom, 4)
            .background { PElejeFootFade() }
        }
        .environment(\.pcSkin, .edzes)
        .task {
            if PZaras.opensNote, !review, notes != nil {
                try? await Task.sleep(for: .seconds(1))
                onNote()
            }
        }
    }

    /// The stars, the verdict and how long it was, beside the `kesz` scene: the page's one rose card.
    private var pRecap: some View {
        PCSceneCard(hue: PEleje.hue, scene: "kesz", object: "pc-obj-edzes", fallback: "dumbbell.fill", height: 176) {
            VStack(alignment: .leading, spacing: 10) {
                if let stars = facts.result.stars { PZarasStars(stars: stars, size: 24) }
                Text(facts.result.verdict).font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(facts.eyebrow).font(PCFont.body).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([facts.result.stars.map(starsSpoken), facts.result.verdict, facts.eyebrow]
                .compactMap { $0 }.joined(separator: ", "))
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($recapFocused)
        }
    }

    /// What he worked today, before the server's day summary is there: the body map and one row a muscle.
    private var pMuscles: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 18))
                                              : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
        return VStack(alignment: .leading, spacing: 14) {
            Text("Amit ma megdolgoztattál").font(PCFont.tile).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            layout {
                NKBodyMap(facts.heat, hue: .mozgas).frame(maxHeight: 176).accessibilityHidden(true)
                VStack(spacing: 11) {
                    ForEach(facts.muscleRows, id: \.name) { row in
                        PZarasMuscleLine(name: row.name.capitalizedFirst, value: "\(row.sets)", level: row.level)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(row.name), \(row.sets) szett")
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PCPressed(radius: PC.tileRadius) }
    }

    private func pNoteRow(_ saved: String) -> some View {
        Button(action: onNote) {
            HStack(spacing: 12) {
                PCSymbol("book.fill", size: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hogy ment?").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text(saved.isEmpty ? "Írd ide, ha van mit." : saved)
                        .font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .lineLimit(3).multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                PCSymbol("chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(PC.ink3)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .background { PCRaised(radius: PC.tileRadius) }
            .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        .buttonStyle(PCPress())
        .accessibilityLabel("Hogy ment?, " + (saved.isEmpty ? "Írd ide, ha van mit." : saved))
        .frameProbe("cer.note")
    }
}

// MARK: - Parts

/// One muscle: its name and value on a line, a thin rose bar under it.
struct PZarasMuscleLine: View {
    let name: String
    let value: String
    let level: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(name).font(PCFont.footnote).foregroundStyle(PC.ink)
                Spacer(minLength: 6)
                Text(value).font(PCFont.number(15, .semibold, relativeTo: .footnote)).foregroundStyle(PC.ink).fixedSize()
            }
            PCBar(fraction: min(1, max(0, level)), hue: PEleje.hue, height: 6)
        }
    }
}

/// Today's gym block in the new look (`NapiMozgasGymBlock`'s content and order, from the same `MovementBlock`): the
/// head opens and closes it; the numbers pressed in; when open, the new bests, the comparison, the effort, every
/// exercise with its sets, and the heart.
struct PZarasGymBlock: View {
    let block: MovementBlock
    var heartNote = true
    @State private var open = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button {
                if reduceMotion { open.toggle() } else { withAnimation(PCMotion.component) { open.toggle() } }
            } label: {
                HStack(spacing: 12) {
                    PCGlyphSeat("dumbbell.fill", hue: PEleje.hue, size: 44)
                    Text(block.title ?? "Edzés").font(PCFont.display(22, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                        .multilineTextAlignment(.leading)
                    Spacer()
                    PCSymbol(open ? "chevron.up" : "chevron.down").font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(PC.ink3).accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress())
            .accessibilityLabel("\(block.title ?? "Edzés"), Edzőterem" + (movementSpan(block).map { ", \($0)" } ?? ""))
            .accessibilityHint(open ? "Részletek becsukása" : "Részletek kinyitása")
            grid
            if open {
                if !block.records.isEmpty { records }
                if let c = block.comparison { comparison(c) }
                if let e = block.effort { effort(e) }
                if !block.exercises.isEmpty { exercises }
                if let heart = block.heart {
                    PZarasHeart(heart: heart, start: block.startAt, end: block.endAt)
                } else if heartNote {
                    HStack(spacing: 8) {
                        PCSymbol("heart.fill", size: 20).opacity(0.6)
                        Text(MovementCopy.heartMissing(block.device)).font(PCFont.footnote).foregroundStyle(PC.ink2)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PCRaised(radius: PC.tileRadius) }
    }

    private var items: [(String, String)] {
        var out: [(String, String)] = []
        if let s = block.activeSeconds, s > 0 { out.append((MovementCopy.clock(seconds: s), "aktív idő")) }
        if let s = block.startAt, let e = block.endAt {
            out.append((MovementCopy.clock(seconds: Int(e.timeIntervalSince(s))), "teljes idő"))
        } else if block.activeSeconds == nil {
            out.append((MovementCopy.duration(minutes: block.minutes), "időtartam"))
        }
        if let e = block.energy {
            out.append(("\(e.source == .estimate ? "kb. " : "")\(e.kcal) kcal", MovementCopy.energyLabel(e, device: block.device)))
        }
        if let kg = block.volumeKg, kg > 0 { out.append((NapiMozgasPage.weight(kg), "megmozgatott súly")) }
        return out
    }

    private var grid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
            ForEach(items, id: \.1) { v, t in
                VStack(alignment: .leading, spacing: 2) {
                    Text(v).font(PCFont.number(24, .semibold, relativeTo: .title2)).monospacedDigit().foregroundStyle(PC.ink)
                        .lineLimit(1).minimumScaleFactor(0.5)
                    Text(t).font(PCFont.footnote).foregroundStyle(PC.ink2)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(v.replacingOccurrences(of: "kcal", with: "kilokalória") + ", " + t)
            }
        }
        .padding(14)
        .background { PCPressed(radius: PC.wellRadius) }
    }

    private var records: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(block.records.enumerated()), id: \.offset) { _, r in
                HStack(spacing: 8) {
                    PCSymbol("medal.fill", size: 22)
                    Text(r.exerciseName).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Spacer(minLength: 6)
                    Text(recordValue(r)).font(PCFont.number(15, .semibold, relativeTo: .footnote)).foregroundStyle(PEleje.goldText)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Új csúcs: \(r.exerciseName), \(recordValue(r))")
            }
        }
    }

    private func recordValue(_ r: MovementBlock.Record) -> String {
        let v = r.value.formatted(.number.precision(.fractionLength(0...1)))
        switch r.unit.uppercased() {
        case "KG": return "\(v) kg"
        case "REPS": return "\(v) ismétlés"
        default: return v
        }
    }

    private func comparison(_ c: MovementBlock.Comparison) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("A legutóbbi \((block.title ?? "edzés").lowercased()) óta (\(shortDate(c.date)))")
                .font(PCFont.bodyStrong).foregroundStyle(PC.ink)
            HStack(spacing: 22) {
                if let p = c.volumePct { delta("Súly", "\(p >= 0 ? "+" : "−")\(abs(p))%", up: p >= 0) }
                delta("Ismétlés", "\(c.repsDelta >= 0 ? "+" : "−")\(abs(c.repsDelta))", up: c.repsDelta >= 0)
                if let m = c.minutesDelta { delta("Idő", "\(m > 0 ? "+" : m < 0 ? "−" : "")\(abs(m)) p", up: m <= 0) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func shortDate(_ ymd: String) -> String {
        EdzesFulBuild.dateLine(ymd).split(separator: ",").first.map(String.init) ?? ymd
    }

    private func delta(_ t: String, _ v: String, up: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).font(PCFont.number(19, .semibold, relativeTo: .headline)).foregroundStyle(up ? PC.better : PC.worse)
            Text(t).font(PCFont.footnote).foregroundStyle(PC.ink2)
        }
    }

    private func effort(_ e: MovementBlock.Effort) -> some View {
        HStack(spacing: 14) {
            PCDial(value: Double(e.score), max: 10, hue: PEleje.hue, size: 58, valueText: "\(e.score)",
                   accessibilityName: "Mennyire volt kemény")
            VStack(alignment: .leading, spacing: 2) {
                Text("Mennyire volt kemény: \(e.score) / 10").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(effortLine(e)).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func effortLine(_ e: MovementBlock.Effort) -> String {
        let rir = e.meanRir.formatted(.number.precision(.fractionLength(0...1)))
        let base = "A hagyott ismétlésekből (átlag \(rir))"
        switch e.nudge {
        case 1: return base + ", és a visszajelzéseid szerint sok volt."
        case -1: return base + ", és a visszajelzéseid szerint kevés volt."
        default: return base + "."
        }
    }

    private var exercises: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(block.exercises.enumerated()), id: \.offset) { _, ex in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(ex.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        if ex.record { PCSymbol("medal.fill", size: 18).accessibilityLabel("új csúcs") }
                    }
                    PZarasSetChips(items: ex.sets.map(setText))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func setText(_ s: MovementBlock.Exercise.Set) -> String {
        guard let w = s.weightKg, w > 0 else { return "\(s.reps) ism." }
        return "\(w.formatted(.number.precision(.fractionLength(0...1)))) kg × \(s.reps)"
    }
}

/// A set's value as a small pressed-in capsule, wrapping to a grid where one row does not fit.
struct PZarasSetChips: View {
    let items: [String]
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { chips }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 6, alignment: .leading)], alignment: .leading,
                      spacing: 6) { chips }
        }
    }
    @ViewBuilder private var chips: some View {
        ForEach(Array(items.enumerated()), id: \.offset) { _, s in
            Text(s).font(PCFont.number(13, .medium, relativeTo: .caption)).monospacedDigit().foregroundStyle(PC.ink2)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background { PCPressed(radius: 12) }
        }
    }
}

/// The day's short summary in the new look (`NapiMozgasSummaryCard(short: true)`'s content): the muscular load and the
/// heart's load as bars, the body map and the three muscles worked most. Read-only, so pressed in.
struct PZarasSummary: View {
    let day: DayMovement

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                PCSymbol("chart.bar.fill", size: 28)
                Text("Összesítő").font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 12) {
                if NapiMozgasPage.showsLoadBar(day), let ratio = day.muscular.ratio, let level = day.muscular.level {
                    loadRow("Izomterhelés", level: level, word: MovementCopy.loadWord(ratio: ratio), hue: PEleje.hue)
                } else if day.muscular.volumeKg > 0 {
                    Text("\(NapiMozgasPage.weight(day.muscular.volumeKg)) megmozgatva")
                        .font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                }
                if let c = day.cardio {
                    loadRow("Szívterhelés", level: c.level, word: MovementCopy.cardioWord(trimp: c.trimp), hue: .lavender)
                }
            }
            if !day.muscles.isEmpty {
                HStack(alignment: .center, spacing: 16) {
                    NKBodyMap(day.muscles.map { NKBodyHeat(muscle: $0.muscle, level: $0.level) }, hue: .mozgas, views: .both)
                        .frame(height: 170)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(NapiMozgasSummaryCard.lines(day.muscles).prefix(3)), id: \.name) { m in
                            PZarasMuscleLine(name: m.name, value: m.sets == 0 ? "sport" : "\(m.sets) szett", level: m.level)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PCPressed(radius: PC.tileRadius) }
        .accessibilityElement(children: .combine)
    }

    private func loadRow(_ t: String, level: Double, word: String, hue: PCHue) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(t).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Spacer()
                Text(word).font(PCFont.body).foregroundStyle(PC.ink2)
            }
            PCBar(fraction: min(1, max(0, level)), hue: hue, height: 10).accessibilityHidden(true)
        }
    }
}

/// The heart of a block in the new look (`NapiMozgasHeartSection`'s content): the curve over the zone floors in one
/// colour, the zones 5 to 1 as bars, the one-minute recovery. The chart is one VoiceOver element.
struct PZarasHeart: View {
    let heart: MovementBlock.Heart
    let start: Date?
    let end: Date?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if heart.points.count >= 2 { chart }
            zones
            if let r = heart.recovery1min {
                let line = MovementCopy.recoveryLine(r)
                HStack(spacing: 12) {
                    PCSymbol("heart.fill", size: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Text(line.text).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var chart: some View {
        let bpm = heart.points.map { Double($0.bpm) }
        let floors = NapiMozgasHeartSection.zoneFloors.map { $0 * Double(heart.maxHr) }
        let lo = min(bpm.min() ?? 0, floors.first ?? 0) - 6
        let hi = max(bpm.max() ?? 0, floors.last ?? 0) + 6
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                PCSymbol("waveform.path.ecg", size: 24)
                Text("Pulzus").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
            }
            GeometryReader { g in
                let y = { (v: Double) in g.size.height * (1 - (v - lo) / (hi - lo)) }
                ZStack {
                    ForEach(floors, id: \.self) { z in
                        Path { p in p.move(to: .init(x: 0, y: y(z))); p.addLine(to: .init(x: g.size.width, y: y(z))) }
                            .stroke(PC.hairline, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    }
                    Path { p in
                        for (i, v) in bpm.enumerated() {
                            let pt = CGPoint(x: g.size.width * Double(i) / Double(bpm.count - 1), y: y(v))
                            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                        }
                    }
                    .stroke(PEleje.hue.strong, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }
            }
            .frame(height: 110)
            .padding(12)
            .background { PCPressed(radius: PC.wellRadius) }
            HStack {
                Text(clock(start ?? heart.points.first?.at)); Spacer()
                Text(clock(end ?? heart.points.last?.at))
            }
            .font(.caption2).foregroundStyle(PC.ink3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(NapiMozgasHeartSection.chartLabel(heart))
    }

    private func clock(_ d: Date?) -> String { d.map { clockFormat.string(from: $0) } ?? "" }

    private var zones: some View {
        let rows = heart.zones.sorted { $0.zone > $1.zone }
        let top = Double(max(1, rows.map(\.seconds).max() ?? 1))
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(rows, id: \.zone) { z in
                let word = NapiMozgasHeartSection.zoneNames[max(0, min(4, z.zone - 1))]
                let time = MovementCopy.duration(minutes: Int((Double(z.seconds) / 60).rounded()))
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                                                          : AnyLayout(HStackLayout(spacing: 10))
                layout {
                    Text("\(z.zone) · \(word)").font(.caption).foregroundStyle(PC.ink2)
                        .frame(width: typeSize.isAccessibilitySize ? nil : 104, alignment: .leading)
                    PCBar(fraction: Double(z.seconds) / top, hue: PEleje.hue, height: 8)
                    Text(time).font(.caption).monospacedDigit().foregroundStyle(PC.ink).fixedSize()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(NapiMozgasHeartSection.zoneOrdinal(z.zone)) zóna, \(word): \(time)")
            }
        }
    }
}
