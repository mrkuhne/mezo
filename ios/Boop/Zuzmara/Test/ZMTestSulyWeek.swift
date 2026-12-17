import SwiftUI
import BoopCore
import BoopDesign

/// The last `count` days ending on `today` (oldest first) with each day's last weigh-in (nil = none that day).
/// Days are `yyyy-MM-dd` in `calendar`; an unreadable `today` gives an empty list.
func zmSulyLastDays(_ logs: [SulyLog], today: String, calendar: Calendar, count: Int = 7) -> [(day: String, kg: Double?)] {
    let f = DateFormatter(); f.calendar = calendar; f.timeZone = calendar.timeZone; f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "en_US_POSIX")
    guard let end = f.date(from: today) else { return [] }
    return (0..<count).map { k in
        let d = f.string(from: calendar.date(byAdding: .day, value: k - (count - 1), to: end) ?? end)
        return (day: d, kg: logs.last { $0.date == d }?.kg)
    }
}

/// The Súly room's week (the Codex round, mezo-r36n9.439): a slate chart card — the picked day's weigh-in large, the
/// week's weigh-ins as a line with a dot per day, the day numbers under it — then the day chips that pick a day, and
/// the round „+" that logs a weigh-in (the same quick sheet as the corner). It replaces the „Ami ma számít" tile:
/// its sentence (today against the trend, this week's count, the direction) is VoiceOver's, the trend is the next row.
struct ZMTestSulyWeek: View {
    let snapshot: SulySnapshot
    let today: String
    let calendar: Calendar
    let offlineAge: String?
    let words: String
    let capture: () -> Void
    @State private var picked: String?
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let days = zmSulyLastDays(snapshot.logs, today: today, calendar: calendar)
        let sel = picked ?? days.last(where: { $0.kg != nil })?.day ?? today
        let selKg = days.first { $0.day == sel }?.kg
        VStack(spacing: ZM.gap) {
            ZMTile(.slate, padding: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 7) {
                        ZMGlyphView(.calendar, size: 14).zmInk(.accent)
                        Text(zmSulyDayLabel(sel, calendar: calendar).uppercased(with: Locale(identifier: "hu_HU")))
                            .font(.zmLabel).tracking(1.4).zmInk(.secondary)
                        if let offlineAge {
                            Circle().fill(ZM.watch).frame(width: 7, height: 7)
                                .accessibilityLabel("Nincs net, \(offlineAge) adat")
                        }
                        Spacer(minLength: 4)
                        ZMRoundButton(.plus, label: "Súly rögzítése", hint: "Megnyitja a súly rögzítését", kind: .onSlate, action: capture)
                    }
                    ZMNumeral(selKg.map(sulyKg) ?? "–", unit: selKg == nil ? nil : "kg", size: 44)
                        .accessibilityLabel(selKg.map { "\(sulyKg($0)) kilogramm" } ?? "Ezen a napon nincs mérés")
                    ZMTestSulyWeekLine(days: days, selected: sel)
                        .frame(height: 96)
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(words)
            chips(days, selected: sel)
        }
    }

    private func chips(_ days: [(day: String, kg: Double?)], selected: String) -> some View {
        let cols = type.isAccessibilitySize ? 4 : days.count
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: max(cols, 1)), spacing: 6) {
            ForEach(days, id: \.day) { d in
                let on = d.day == selected
                Button { withAnimation(ZMMotion.component) { picked = d.day } } label: {
                    Text("\(Int(d.day.suffix(2)) ?? 0).").font(.subheadline.weight(on ? .semibold : .regular).monospacedDigit())
                        .foregroundStyle(on ? ZM.onSlate : (d.kg == nil ? ZM.ink3 : ZM.ink))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(on ? ZM.slateA : ZM.sunk))
                        .contentShape(Capsule())
                }
                .buttonStyle(ZMPressStyle())
                .accessibilityLabel(zmSulyDayLabel(d.day, calendar: calendar) + ": " + (d.kg.map { "\(sulyKg($0)) kilogramm" } ?? "nincs mérés"))
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
    }
}

/// „december 16." for `2026-12-16`.
func zmSulyDayLabel(_ ymd: String, calendar: Calendar) -> String {
    sulyDateText(ymd) ?? ymd
}

/// The week's weigh-ins as a white line on slate: a dot per day that has one (gaps where none), the picked day's
/// dot ringed, the day numbers under it.
private struct ZMTestSulyWeekLine: View {
    let days: [(day: String, kg: Double?)]
    let selected: String
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var drawn = false

    var body: some View {
        let vals = days.compactMap(\.kg)
        let lo = (vals.min() ?? 0) - 0.4, hi = (vals.max() ?? 1) + 0.4
        VStack(spacing: 6) {
            GeometryReader { g in
                let n = max(days.count - 1, 1)
                let x = { (i: Int) in 10 + CGFloat(i) / CGFloat(n) * (g.size.width - 20) }
                let y = { (v: Double) in g.size.height - 8 - CGFloat((v - lo) / max(hi - lo, 0.1)) * (g.size.height - 16) }
                ZStack(alignment: .topLeading) {
                    ForEach(0..<3, id: \.self) { k in
                        Rectangle().fill(ZM.onSlate.opacity(0.10)).frame(height: 1)
                            .offset(y: g.size.height * CGFloat(k + 1) / 4)
                    }
                    Path { p in
                        var pen = false
                        for (i, d) in days.enumerated() {
                            guard let v = d.kg else { pen = false; continue }
                            let pt = CGPoint(x: x(i), y: y(v))
                            if pen { p.addLine(to: pt) } else { p.move(to: pt); pen = true }
                        }
                    }
                    .trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(ZM.onSlate.opacity(0.9), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                        if let v = d.kg {
                            let on = d.day == selected
                            ZStack {
                                if on { Circle().fill(ZM.onSlate.opacity(0.25)).frame(width: 18, height: 18) }
                                Circle().fill(on ? ZM.onSlate : ZM.slateA).frame(width: on ? 9 : 7, height: on ? 9 : 7)
                                    .overlay(Circle().strokeBorder(ZM.onSlate, lineWidth: 1.4))
                            }
                            .position(x: x(i), y: y(v))
                            .opacity(drawn ? 1 : 0)
                        }
                    }
                }
            }
            HStack(spacing: 0) {
                ForEach(days, id: \.day) { d in
                    Text("\(Int(d.day.suffix(2)) ?? 0).").font(.caption2.weight(d.day == selected ? .bold : .medium).monospacedDigit())
                        .foregroundStyle(ZM.onSlate.opacity(d.day == selected ? 1 : 0.65))
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { drawn = true } }
    }
}
