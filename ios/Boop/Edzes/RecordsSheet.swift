import SwiftUI
import BoopCore
import BoopDesign

/// The player's Rekordok sheet (spec 2026-11-30 §5.8–5.9, mezo-r36n9.235): the day's record, the all-time best, the
/// block's days on one weight scale, and the all-time numbers. What it says is decided in `RecordsSheetModel`.
struct RecordsSheet: View {
    let name: String
    let hue: Hue
    let model: RecordsSheetModel
    /// Loads the all-time numbers; they load again here after a failure.
    let onAppearLoad: () async -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        Group {
            // Átépítés 17: the Porcelán face (`Porcelan/EdzesAloldalak/PRecordsSheet.swift`), same model.
            if PorcelanLook.on {
                PRecordsFace(name: name, model: model)
            } else {
                VKSheetFrame(tone: .terheles, eyebrow: name, title: "Rekordok", scene: "rekord") {
                    content.padding(.top, model.legacy || model.isEmpty ? 0 : 8)
                }
            }
        }
        .task { await onAppearLoad() }
    }

    @ViewBuilder private var content: some View {
        if model.isEmpty {
            VKGlassCard {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ezzel még nincs előzményed").font(.headline).foregroundStyle(VK.ink)
                    Text("Amint néhány szettet rögzítesz ebből a gyakorlatból, itt fognak állni a rekordjaid.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
        } else if model.legacy {
            legacy
        } else {
            VStack(spacing: 30) {
                switch model.hero {
                case .best(let title, let set): hero(title, set)
                case .firstTime(let title): firstTime(title)
                case .none: EmptyView()
                }
                if let best = model.allTime { allTimeRow(best) }
                if !model.days.isEmpty { days }
                totals
            }
        }
    }

    // MARK: 1 · the hero

    private func hero(_ title: String, _ best: RecordSet) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                VKWGlyph("medal-sun", vkGold, size: 22)
                Text(title).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 10) { heroValue(best) }
                VStack(alignment: .leading, spacing: 0) { heroValue(best) }
            }
            .foregroundStyle(vkGold)
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            Text(evesDate(best.date)).font(.caption.weight(.medium)).foregroundStyle(VK.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .vkWorkoutCard(.hero, hue: hue)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(title, best))
    }

    @ViewBuilder private func heroValue(_ best: RecordSet) -> some View {
        if let kg = best.weightKg { Text(nkKg(kg)).font(.system(.largeTitle, design: .rounded).weight(.semibold)).monospacedDigit() }
        Text("× \(best.reps)").font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit().opacity(0.85)
    }

    private func firstTime(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                VKWGlyph("star-sun", VK.terheles2, size: 22)
                Text(title).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Ezen a napon ez az első alkalmad. A mai edzésed lesz az alap.")
                .font(.callout).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .vkWorkoutCard(.hero, hue: hue)
        .accessibilityElement(children: .combine)
    }

    /// „Hétfői rekord, 82,5 kg, 8 ismétlés, nov. 23."
    private func spoken(_ title: String, _ best: RecordSet) -> String {
        [title, best.weightKg.map(nkKg), "\(best.reps) ismétlés", evesDate(best.date)]
            .compactMap { $0 }.joined(separator: ", ")
    }

    // MARK: 2 · the all-time best, clearly second

    private func allTimeRow(_ best: RecordSet) -> some View {
        rowLayout(stacked: 6, inline: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Összesített csúcs").font(.subheadline).foregroundStyle(VK.ink2)
                Text(evesDate(best.date)).font(.caption2.weight(.medium)).foregroundStyle(VK.ink3)
            }
            if !type.isAccessibilitySize { Spacer(minLength: 8) }
            Text(recordText(best)).font(.title3.weight(.medium)).foregroundStyle(VK.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .vkWorkoutCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken("Összesített csúcs", best))
    }

    // MARK: 3 · the block's days on one weight scale

    private var days: some View {
        let scale = model.scale
        return VStack(alignment: .leading, spacing: 14) {
            heading("A hét napjai")
            ForEach(model.days) { row in
                dayRow(row, at: scale.flatMap { s in row.best?.weightKg.map { ($0 - s.low) / (s.high - s.low) } })
            }
            // The scale's ends: the dots are positions on it, never bar lengths, because it doesn't start at zero.
            if let scale, !type.isAccessibilitySize {
                HStack { Text(nkKg(scale.low)); Spacer(); Text(nkKg(scale.high)) }
                    .font(.caption2.weight(.medium)).foregroundStyle(VK.ink3)
                    .padding(.top, -8)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .vkWorkoutCard()
    }

    private func dayRow(_ row: RecordsSheetModel.DayRow, at x: Double?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            rowLayout(stacked: 4, inline: 8) {
                Text(row.name).font(.subheadline.weight(row.isCurrent ? .semibold : .regular))
                    .foregroundStyle(VK.fg.opacity(row.isCurrent ? 1 : 0.7))
                if row.isCurrent {
                    Text("ez a nap").font(.caption2.weight(.semibold)).foregroundStyle(VK.onHue)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(VK.terheles))
                }
                if !type.isAccessibilitySize { Spacer(minLength: 8) }
                Text(row.text)
                    .font(.subheadline.weight(row.isCurrent && row.best != nil ? .medium : .regular))
                    .foregroundStyle(VK.fg.opacity(row.best == nil ? 0.45 : row.isCurrent ? 1 : 0.75))
            }
            if !type.isAccessibilitySize { track(x, lit: row.isCurrent) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([row.name, row.isCurrent ? "ez a nap" : nil, spokenValue(row)]
            .compactMap { $0 }.joined(separator: ", "))
    }

    private func spokenValue(_ row: RecordsSheetModel.DayRow) -> String {
        guard let best = row.best else { return row.text }
        return [best.weightKg.map(nkKg), "\(best.reps) ismétlés"].compactMap { $0 }.joined(separator: ", ")
    }

    private func track(_ x: Double?, lit: Bool) -> some View {
        let size: CGFloat = lit ? 20 : 15
        return GeometryReader { g in
            ZStack(alignment: .leading) {
                if let x {
                    Capsule().fill(VK.fg.opacity(0.1)).frame(height: 4)
                    Circle().fill(lit ? VK.terheles : VK.terheles.opacity(0.45))
                        .frame(width: size, height: size)
                        .shadow(color: VK.terheles.opacity(lit ? 0.6 : 0), radius: 6)
                        .offset(x: g.size.width * x - size / 2)
                } else {
                    MidLine().stroke(VK.fg.opacity(0.22), style: StrokeStyle(lineWidth: 1.5, dash: [3, 5]))
                        .frame(height: 2)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 20)
    }

    private struct MidLine: Shape {
        func path(in r: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) }
        }
    }

    // MARK: 4 · the all-time numbers

    private static let failedLine = "Ezek most nem töltődtek be."

    @ViewBuilder private var totals: some View {
        switch model.totals {
        case .empty: EmptyView()
        case .failed: totalsCard { VKWNote(Self.failedLine) }
        case .loading: totalsCard { loadingRows }
        case .rows(let record): totalsCard { recordRows(record) }
        }
    }

    private func totalsCard(@ViewBuilder _ rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            heading("Összesen")
            rows()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .vkWorkoutCard()
    }

    /// The three rows with a dash for each value; the numbers replace them without animation.
    private var loadingRows: some View {
        VStack(alignment: .leading, spacing: 0) {
            row("Becsült egyismétléses maximum", "—", nil, spoken: "betöltés")
            row("A legtöbb egy edzésen", "—", nil, spoken: "betöltés")
            row("Eddig összesen", "—", nil, last: true, spoken: "betöltés")
        }
    }

    @ViewBuilder private func recordRows(_ r: ExerciseRecord) -> some View {
        if let e1rm = r.bestE1rm {
            row("Becsült egyismétléses maximum", nkKg(e1rm), r.bestE1rmSet.map { evesDate($0.date) })
        }
        if let volume = r.bestSessionVolumeKg {
            row("A legtöbb egy edzésen", nkKg(volume), r.bestSessionVolumeDate.map(evesDate))
        }
        row("Eddig összesen", "\(r.sessionCount) alkalom · \(r.totalSets) szett", nil, last: true)
    }

    // MARK: Without a baseline: the sheet as it was

    @ViewBuilder private var legacy: some View {
        switch model.totals {
        case .rows(let r):
            VStack(alignment: .leading, spacing: 12) {
                if let best = r.bestSet {
                    row("A legnehezebb szett",
                        [best.weightKg.map { nkKg($0) }, "\(best.reps) ismétlés"].compactMap { $0 }.joined(separator: " × "),
                        best.date, gold: true)
                }
                if let e1rm = r.bestE1rm { row("Becsült egyismétléses maximum", nkKg(e1rm), r.bestE1rmSet?.date) }
                if let volume = r.bestSessionVolumeKg {
                    row("A legtöbb egy edzésen", nkKg(volume), r.bestSessionVolumeDate)
                }
                row("Eddig összesen", "\(r.sessionCount) alkalom · \(r.totalSets) szett", nil)
            }
            .vkWorkoutCard(h: 10, v: 4)
        case .failed: VKWNote(Self.failedLine).vkWorkoutCard(h: 10, v: 4)
        case .loading: loadingRows.vkWorkoutCard(h: 10, v: 4)
        case .empty: EmptyView()
        }
    }

    // MARK: Shared pieces

    private func heading(_ text: String) -> some View {
        HStack(spacing: 8) {
            Capsule().fill(VK.terheles).frame(width: 3, height: 13)
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
        }
        .accessibilityAddTraits(.isHeader)
    }

    /// One line; at accessibility sizes its parts go under each other.
    private func rowLayout(stacked: CGFloat, inline: CGFloat, @ViewBuilder _ content: () -> some View) -> some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: stacked))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: inline))
        return layout { content() }
    }

    private func row(_ label: String, _ value: String, _ date: String?, gold: Bool = false,
                     last: Bool = false, spoken: String? = nil) -> some View {
        rowLayout(stacked: 4, inline: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.footnote).foregroundStyle(VK.ink2)
                if let date { Text(date).font(.caption2.weight(.medium)).foregroundStyle(VK.ink3) }
            }
            if !type.isAccessibilitySize { Spacer(minLength: 8) }
            Text(value).font(.body.weight(.medium)).foregroundStyle(gold ? vkGold : VK.fg)
                .accessibilityLabel(spoken ?? value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { if !last { Rectangle().fill(VK.fg.opacity(0.07)).frame(height: 0.5) } }
        .accessibilityElement(children: .combine)
        .frameProbe("rec.\(label)")
    }
}

#if DEBUG
/// Example states for the simulator; every number is invented.
/// `-previewEdzesSheet records -previewRekord nap|elso|kozos|tolt|hiba|regi|ures`: the sheet in that state.
/// `-previewEdzesStep rest -previewRekordVerdict nap|ossz`: the rest card with a day or an all-time record.
/// `-previewEdzesCeremony none -previewRekord zaras`: the closing rows with both labels.
/// `-previewEdzesPlayer YES -previewRekordBar YES`: today's preview gets invented bars, to tap through every case: the
/// first exercise has a Monday record at last time's weight and an all-time best 5 kg above it, the others share one
/// all-time best at last time's weight.
enum RecordsDemo {
    static func withBars(_ session: WorkoutSession) -> WorkoutSession? {
        guard UserDefaults.standard.bool(forKey: "previewRekordBar"),
              session.all.first?.recordBaseline == nil else { return nil }
        let exercises = session.all.enumerated().map { i, e in
            let kg = e.bestKg ?? 20, reps = e.bestReps ?? 8
            let bar = RecordSet(weightKg: kg, reps: reps, date: "2026-11-23")
            let baseline = i == 0
                ? RecordBaseline(scope: .day, source: .day,
                                 allTimeBest: RecordSet(weightKg: kg + 5, reps: reps, date: "2026-09-14"),
                                 days: [RecordDay(templateSessionId: UUID(), dayLabel: "Hét", isCurrent: true, best: bar),
                                        RecordDay(templateSessionId: UUID(), dayLabel: "Csü", isCurrent: false,
                                                  best: RecordSet(weightKg: kg - 5, reps: reps + 1, date: "2026-11-26"))])
                : RecordBaseline(scope: .shared, source: .shared, allTimeBest: bar)
            return PlannedExercise(id: e.id, name: e.name, muscle: e.muscle, type: .compound, sets: e.planned,
                                   warmupCount: 0, workingCount: e.planned.count, repMin: 6, repMax: 12, targetRIR: 2,
                                   lastWeek: LastWeekSet(weightKg: kg, reps: reps, rir: 2), note: e.note,
                                   technique: e.technique, challenge: e.challenge ?? false,
                                   challengeBest: e.challengeBest, catalogId: e.catalogId, recordBaseline: baseline)
        }
        var barred = session
        barred.apply(plan: TodayWorkout(templateSessionId: session.templateSessionId, exercises: exercises))
        return barred
    }

    private static let state = UserDefaults.standard.string(forKey: "previewRekord")
    private static let verdict = UserDefaults.standard.string(forKey: "previewRekordVerdict")

    static var model: RecordsSheetModel? { state.flatMap { model($0) } }

    static func model(_ state: String) -> RecordsSheetModel? {
        func best(_ kg: Double, _ reps: Int, _ date: String) -> RecordSet { RecordSet(weightKg: kg, reps: reps, date: date) }
        func day(_ label: String, _ best: RecordSet?, current: Bool = false) -> RecordDay {
            RecordDay(templateSessionId: UUID(), dayLabel: label, isCurrent: current, best: best)
        }
        let allTime = best(87.5, 6, "2026-09-14"), thursday = day("Csü", best(75, 9, "2026-11-26"))
        let week = RecordBaseline(scope: .day, source: .day, allTimeBest: allTime,
                                  days: [day("Hét", best(82.5, 8, "2026-11-23"), current: true), thursday,
                                         day("Szo", nil)])
        let numbers = RecordsLoad.loaded([
            ExerciseRecord(name: "Evezés", muscle: "back", type: .compound, bestSet: allTime, bestE1rm: 105,
                           bestE1rmSet: allTime, bestSessionVolumeKg: 2640, bestSessionVolumeDate: "2026-10-19",
                           totalVolume: 48000, totalSets: 78, totalReps: 620, sessionCount: 24)
        ])
        let shown: (RecordBaseline?, RecordsLoad)
        switch state {
        case "nap": shown = (week, numbers)
        case "elso":
            shown = (RecordBaseline(scope: .day, source: .firstOnDay, allTimeBest: allTime,
                                    days: [day("Hét", nil, current: true), thursday]), numbers)
        case "kozos": shown = (RecordBaseline(scope: .shared, source: .shared, allTimeBest: allTime), numbers)
        case "tolt": shown = (week, .loading)
        case "hiba": shown = (week, .failed)
        case "regi": shown = (nil, numbers)
        case "ures": shown = (RecordBaseline(scope: .shared, source: .shared), .loaded([]))
        default: return nil
        }
        return RecordsSheetModel(
            exercise: SessionExercise(id: UUID(), name: "Evezés", muscle: "back", planned: [], recordBaseline: shown.0),
            records: shown.1, today: "2026-11-30")
    }

    static func rest(_ set: SessionSet) -> SessionSet {
        guard let verdict else { return set }
        var set = set
        set.verdict = .record
        let day = verdict == "nap"
        set.kg = day ? 85 : 90
        set.reps = day ? 8 : 6
        set.recordMark = day ? RecordMark(level: .day, previousKg: 82.5, previousReps: 8, dayLabel: "Hét")
                             : RecordMark(level: .allTime, previousKg: 87.5, previousReps: 6)
        return set
    }

    static var closing: [WorkoutRecord]? {
        guard state == "zaras" else { return nil }
        return [WorkoutRecord(name: "Evezés", value: "85 kg × 8", before: "82,5 kg × 8", label: "Hétfői rekord"),
                WorkoutRecord(name: "Húzódzkodás súllyal", value: "12,5 kg × 8", before: "10 kg × 8",
                              label: "Összesített csúcs")]
    }
}
#endif
