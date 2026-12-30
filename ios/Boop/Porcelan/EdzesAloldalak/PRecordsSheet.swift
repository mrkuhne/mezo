import SwiftUI
import BoopCore
import BoopDesign

/// **Rekordok in Porcelán** (row 17): the same four parts as `RecordsSheet`, in the same order, from the same
/// `RecordsSheetModel`: the day's record (the one tinted card, gold only because it is a record), the all-time best,
/// the block's days on one weight scale, the all-time numbers. The dates of the all-time best and of the totals left
/// the face (VoiceOver still says them); the hero keeps its day.
struct PRecordsFace: View {
    let name: String
    let model: RecordsSheetModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        PCSheetPage("Rekordok", scene: "rekord", onClose: { dismiss() }) {
            PAloldalOwner(text: name)
            if model.isEmpty {
                PCWell {
                    Text("Ezzel még nincs előzményed: amint néhány szettet rögzítesz belőle, itt állnak a rekordjaid.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else if model.legacy {
                legacy
            } else {
                switch model.hero {
                case .best(let title, let set): hero(title, set)
                case .firstTime(let title): firstTime(title)
                case .none: EmptyView()
                }
                if let best = model.allTime { allTime(best) }
                if !model.days.isEmpty { days }
                totals
            }
        }
    }

    // MARK: The record

    private func hero(_ title: String, _ best: RecordSet) -> some View {
        PCTile(tint: PAloldal.hue, lead: true) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    PCSymbol("medal.fill", size: 30)
                    Text(title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                let value = Text(recordText(best)).font(PCFont.number(34, .semibold, relativeTo: .largeTitle))
                    .foregroundStyle(PKozben.goldText)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        value
                        Text(evesDate(best.date)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        value
                        Text(evesDate(best.date)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(title, best))
    }

    private func firstTime(_ title: String) -> some View {
        PCTile(tint: PAloldal.hue, lead: true) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    PCSymbol("star.fill", size: 28)
                    Text(title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                Text("Ezen a napon ez az első alkalmad. A mai edzésed lesz az alap.")
                    .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    /// „Hétfői rekord, 82,5 kg, 8 ismétlés, nov. 23."
    private func spoken(_ title: String, _ best: RecordSet) -> String {
        [title, best.weightKg.map(nkKg), "\(best.reps) ismétlés", evesDate(best.date)].compactMap { $0 }.joined(separator: ", ")
    }

    // MARK: The all-time best

    private func allTime(_ best: RecordSet) -> some View {
        PCTray {
            if type.isAccessibilitySize {
                // The shelf row keeps title and value side by side, which breaks the title mid-word at these sizes.
                numberRow("trophy.fill", "Összesített csúcs", recordText(best))
            } else {
                PCShelfRow(symbol: "trophy.fill", hue: PAloldal.hue, title: "Összesített csúcs") {
                    Text(recordText(best)).font(PCFont.number(18, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken("Összesített csúcs", best))
    }

    // MARK: The block's days

    private var days: some View {
        let scale = model.scale
        return VStack(alignment: .leading, spacing: 10) {
            PCCalmCard("A hét napjai", icon: "calendar", hue: .load) {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(model.days) { row in
                        dayRow(row, at: scale.flatMap { s in row.best?.weightKg.map { ($0 - s.low) / max(s.high - s.low, 0.001) } })
                    }
                    if let scale, !type.isAccessibilitySize {
                        HStack { Text(nkKg(scale.low)); Spacer(); Text(nkKg(scale.high)) }
                            .font(PCFont.number(12, .medium, relativeTo: .caption2)).foregroundStyle(PC.ink3)
                            .padding(.top, -6)
                            .accessibilityHidden(true)
                    }
                }
                .padding(16)
            }
        }
    }

    private func dayRow(_ row: RecordsSheetModel.DayRow, at x: Double?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                  : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            layout {
                Text(row.name).font(row.isCurrent ? PCFont.bodyStrong : PCFont.body)
                    .foregroundStyle(row.isCurrent ? PC.ink : PC.ink2)
                if row.isCurrent { PCStatusPill("ez a nap", hue: PAloldal.hue) }
                if !type.isAccessibilitySize { Spacer(minLength: 8) }
                Text(row.text).font(PCFont.number(15, row.isCurrent ? .semibold : .medium, relativeTo: .subheadline))
                    .foregroundStyle(row.best == nil ? PC.ink3 : row.isCurrent ? PC.ink : PC.ink2)
            }
            if !type.isAccessibilitySize { track(x, lit: row.isCurrent) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([row.name, row.isCurrent ? "ez a nap" : nil, spokenValue(row)].compactMap { $0 }.joined(separator: ", "))
    }

    private func spokenValue(_ row: RecordsSheetModel.DayRow) -> String {
        guard let best = row.best else { return row.text }
        return [best.weightKg.map(nkKg), "\(best.reps) ismétlés"].compactMap { $0 }.joined(separator: ", ")
    }

    /// The dot is a position on the scale (it does not start at zero), never a bar length; no weight, a dashed line.
    private func track(_ x: Double?, lit: Bool) -> some View {
        let size: CGFloat = lit ? 18 : 13
        return GeometryReader { g in
            ZStack(alignment: .leading) {
                if let x {
                    Capsule().fill(PC.ink3.opacity(0.18)).frame(height: 4)
                    Circle().fill(lit ? PAloldal.hue.strong : PAloldal.hue.strong.opacity(0.45))
                        .frame(width: size, height: size)
                        .offset(x: g.size.width * min(max(x, 0), 1) - size / 2)
                } else {
                    Path { p in p.move(to: CGPoint(x: 0, y: g.size.height / 2)); p.addLine(to: CGPoint(x: g.size.width, y: g.size.height / 2)) }
                        .stroke(PC.ink3.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [3, 5]))
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 18)
        .accessibilityHidden(true)
    }

    // MARK: The all-time numbers

    @ViewBuilder private var totals: some View {
        switch model.totals {
        case .empty: EmptyView()
        case .failed: totalsGroup { failedRow }
        case .loading: totalsGroup { loadingRows }
        case .rows(let r): totalsGroup { rows(r) }
        }
    }

    private func totalsGroup(@ViewBuilder _ rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PCCalmCard("Összesen", icon: "trophy.fill", hue: .load) { rows() }
        }
    }

    private var failedRow: some View {
        Text("Ezek most nem töltődtek be.").font(PCFont.body).foregroundStyle(PC.ink3)
            .frame(maxWidth: .infinity, alignment: .leading).padding(16)
    }

    private var loadingRows: some View {
        VStack(spacing: 0) {
            numberRow("bolt.fill", "Becsült egyismétléses maximum", "—", spoken: "betöltés")
            PCRule(inset: 66)
            numberRow("chart.bar.fill", "A legtöbb egy edzésen", "—", spoken: "betöltés")
            PCRule(inset: 66)
            numberRow("calendar", "Eddig összesen", "—", spoken: "betöltés")
        }
    }

    @ViewBuilder private func rows(_ r: ExerciseRecord) -> some View {
        VStack(spacing: 0) {
            if let e1rm = r.bestE1rm {
                numberRow("bolt.fill", "Becsült egyismétléses maximum", nkKg(e1rm), date: r.bestE1rmSet.map { evesDate($0.date) })
                PCRule(inset: 66)
            }
            if let volume = r.bestSessionVolumeKg {
                numberRow("chart.bar.fill", "A legtöbb egy edzésen", nkKg(volume), date: r.bestSessionVolumeDate.map(evesDate))
                PCRule(inset: 66)
            }
            numberRow("calendar", "Eddig összesen", "\(r.sessionCount) alkalom · \(r.totalSets) szett")
        }
    }

    /// One number on the shelf: its icon, its name, the value; a date is on screen only where nothing else tells when.
    private func numberRow(_ symbol: String, _ label: String, _ value: String, date: String? = nil, showsDate: Bool = false,
                           gold: Bool = false, spoken: String? = nil) -> some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                              : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            HStack(spacing: 12) {
                PCGlyphSeat(symbol, hue: gold ? .food : PAloldal.hue, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    if showsDate, let date { Text(date).font(PCFont.footnote).foregroundStyle(PC.ink3) }
                }
            }
            if !type.isAccessibilitySize { Spacer(minLength: 8) }
            Text(value).font(PCFont.number(16, .semibold, relativeTo: .subheadline))
                .foregroundStyle(gold ? PKozben.goldText : PC.ink)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([label, spoken ?? value, date].compactMap { $0 }.joined(separator: ", "))
        .frameProbe("rec.\(label)")
    }

    // MARK: Without a baseline

    @ViewBuilder private var legacy: some View {
        switch model.totals {
        case .rows(let r):
            PCTray {
                VStack(spacing: 0) {
                    if let best = r.bestSet {
                        numberRow("medal.fill", "A legnehezebb szett",
                                  [best.weightKg.map(nkKg), "\(best.reps) ismétlés"].compactMap { $0 }.joined(separator: " × "),
                                  date: evesDate(best.date), showsDate: true, gold: true)
                        PCRule(inset: 66)
                    }
                    rows(r)
                }
            }
        case .failed: PCTray { failedRow }
        case .loading: PCTray { loadingRows }
        case .empty: EmptyView()
        }
    }
}
