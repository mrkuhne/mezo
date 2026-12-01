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
        NKSheetFrame(hue: hue, eyebrow: name, title: "Rekordok") {
            content.padding(.top, model.legacy || model.isEmpty ? 0 : 8)
        }
        .task { await onAppearLoad() }
    }

    @ViewBuilder private var content: some View {
        if model.isEmpty {
            NKNotLiveYet(hue: hue, title: "Ezzel még nincs előzményed",
                         line: "Amint néhány szettet rögzítesz ebből a gyakorlatból, itt fognak állni a rekordjaid.")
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
                NKGlyph("medal-sun", NK.gold, size: 22)
                Text(title).nkFont(19, design: .serif).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 10) { heroValue(best) }
                VStack(alignment: .leading, spacing: 0) { heroValue(best) }
            }
            .foregroundStyle(NK.gold)
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            Text(evesDate(best.date)).nkFont(12, design: .monospaced).foregroundStyle(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .workoutCard(.hero, hue: hue)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(title, best))
    }

    @ViewBuilder private func heroValue(_ best: RecordSet) -> some View {
        if let kg = best.weightKg { Text(nkKg(kg)).nkFont(44, .medium) }
        Text("× \(best.reps)").nkFont(30, .medium).opacity(0.85)
    }

    private func firstTime(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                StillOrb(palette: hue.orb, size: 24, level: 0.35)
                Text(title).nkFont(19, design: .serif).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Ezen a napon ez az első alkalmad. A mai edzésed lesz az alap.")
                .nkFont(16).foregroundStyle(.white.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .workoutCard(.hero, hue: hue)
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
                Text("Összesített csúcs").nkFont(14).foregroundStyle(.white.opacity(0.75))
                Text(evesDate(best.date)).nkFont(11, design: .monospaced).foregroundStyle(.white.opacity(0.45))
            }
            if !type.isAccessibilitySize { Spacer(minLength: 8) }
            Text(recordText(best)).nkFont(19, .medium).foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .workoutCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken("Összesített csúcs", best))
    }

    // MARK: 3 · the block's days on one weight scale

    private var days: some View {
        let scale = model.scale
        return VStack(alignment: .leading, spacing: 14) {
            heading("A HÉT NAPJAI")
            ForEach(model.days) { row in
                dayRow(row, at: scale.flatMap { s in row.best?.weightKg.map { ($0 - s.low) / (s.high - s.low) } })
            }
            // The scale's ends: the orbs are positions on it, never bar lengths, because it doesn't start at zero.
            if let scale, !type.isAccessibilitySize {
                HStack { Text(nkKg(scale.low)); Spacer(); Text(nkKg(scale.high)) }
                    .nkFont(10, design: .monospaced).foregroundStyle(.white.opacity(0.4))
                    .padding(.top, -8)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .workoutCard()
    }

    private func dayRow(_ row: RecordsSheetModel.DayRow, at x: Double?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            rowLayout(stacked: 4, inline: 8) {
                Text(row.name).nkFont(15, row.isCurrent ? .semibold : .regular)
                    .foregroundStyle(.white.opacity(row.isCurrent ? 1 : 0.7))
                if row.isCurrent {
                    Text("ez a nap").nkFont(10, .semibold, design: .monospaced).foregroundStyle(NK.ground)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(hue.glow))
                }
                if !type.isAccessibilitySize { Spacer(minLength: 8) }
                Text(row.text)
                    .nkFont(15, row.isCurrent && row.best != nil ? .medium : .regular)
                    .foregroundStyle(.white.opacity(row.best == nil ? 0.45 : row.isCurrent ? 1 : 0.75))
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
                    Capsule().fill(.white.opacity(0.1)).frame(height: 4)
                    StillOrb(palette: hue.orb, size: size, level: lit ? 0.8 : 0.35)
                        .opacity(lit ? 1 : 0.6)
                        .offset(x: g.size.width * x - size / 2)
                } else {
                    MidLine().stroke(.white.opacity(0.22), style: StrokeStyle(lineWidth: 1.5, dash: [3, 5]))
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
        case .failed: totalsCard { NKNoFreshData(Self.failedLine) }
        case .loading: totalsCard { loadingRows }
        case .rows(let record): totalsCard { recordRows(record) }
        }
    }

    private func totalsCard(@ViewBuilder _ rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            heading("ÖSSZESEN")
            rows()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .workoutCard()
    }

    /// The three rows with a dash for each value, so nothing moves when the numbers arrive.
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
            .workoutCard(h: 10, v: 4)
        case .failed: NKNoFreshData(Self.failedLine).workoutCard(h: 10, v: 4)
        case .loading: loadingRows.workoutCard(h: 10, v: 4)
        case .empty: EmptyView()
        }
    }

    // MARK: Shared pieces

    private func heading(_ text: String) -> some View {
        HStack(spacing: 8) {
            Capsule().fill(hue.glow).frame(width: 3, height: 13)
            Text(text).nkFont(10, .medium, design: .monospaced).tracking(1.6).foregroundStyle(.white.opacity(0.6))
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
                Text(label).nkFont(13).foregroundStyle(.white.opacity(0.65))
                if let date { Text(date).nkFont(10, design: .monospaced).foregroundStyle(.white.opacity(0.4)) }
            }
            if !type.isAccessibilitySize { Spacer(minLength: 8) }
            Text(value).nkFont(17, .medium).foregroundStyle(gold ? NK.gold : .white)
                .accessibilityLabel(spoken ?? value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { if !last { Rectangle().fill(.white.opacity(0.07)).frame(height: 0.5) } }
        .accessibilityElement(children: .combine)
        .frameProbe("rec.\(label)")
    }
}
