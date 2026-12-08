import SwiftUI
import BoopCore
import BoopDesign

// Small shared pieces of the Mezociklusaim home, its sheets and the detail page (mezo-r36n9.288.28, spec
// 2026-12-08 §7.1): Hungarian dates, the hero's pills, the weeks as bars, the library cards. Look: the approved
// spike `MezoEletutSpike`, with the colour-scheme-aware kit tokens (never a literal white / black).

// MARK: - Dates

private let mezoHuMonths = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]
private let mezoHuWeekdays = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]

private var mezoCalendar: Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
    cal.firstWeekday = 2
    return cal
}

private func mezoDate(_ iso: String?) -> Date? {
    guard let iso else { return nil }
    let p = iso.prefix(10).split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    return mezoCalendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
}

private func mezoIso(_ date: Date) -> String {
    let c = mezoCalendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}

/// „jan. 19." — empty when the date is unknown.
func mezoShortDate(_ iso: String?) -> String {
    guard let d = mezoDate(iso) else { return "" }
    let c = mezoCalendar.dateComponents([.month, .day], from: d)
    return "\(mezoHuMonths[(c.month ?? 1) - 1]) \(c.day ?? 1)."
}

/// „jan. 19., hétfő".
func mezoLongDate(_ iso: String?) -> String {
    guard let d = mezoDate(iso) else { return "" }
    let weekday = (mezoCalendar.component(.weekday, from: d) + 5) % 7
    return "\(mezoShortDate(iso)), \(mezoHuWeekdays[weekday])"
}

/// Whole days from `today` to `iso`; 0 when it is today or past, or unknown.
func mezoDaysUntil(_ iso: String?, today: Date) -> Int {
    guard let d = mezoDate(iso) else { return 0 }
    return max(0, mezoCalendar.dateComponents([.day], from: mezoCalendar.startOfDay(for: today), to: d).day ?? 0)
}

/// `iso` moved by `days`.
func mezoAddDays(_ iso: String?, _ days: Int) -> String? {
    guard let d = mezoDate(iso), let moved = mezoCalendar.date(byAdding: .day, value: days, to: d) else { return nil }
    return mezoIso(moved)
}

/// Days from `a` to `b` (yyyy-MM-dd), 0 when unknown.
func mezoDaysBetween(_ a: String?, _ b: String?) -> Int {
    guard let x = mezoDate(a), let y = mezoDate(b) else { return 0 }
    return mezoCalendar.dateComponents([.day], from: x, to: y).day ?? 0
}

/// „2 hete" / „6 napja".
func mezoPausedAgo(_ days: Int) -> String {
    if days == 0 { return "ma állt le" }
    if days >= 14 { return "\(days / 7) hete" }
    return "\(days) napja"
}

/// The „week the run stands in" of an active run from its start date, 1-based, clamped to its length.
func mezoWeekNow(_ card: MezoCard, today: Date) -> Int {
    guard card.kind == .running else { return card.kind == .paused ? (card.pausedWeek ?? card.currentWeek) : 0 }
    return max(1, min(card.weeks, card.currentWeek))
}

/// How far into the current week, 0…1 (for the ring on the week strip).
func mezoWeekProgress(_ card: MezoCard, today: Date) -> Double {
    let d = mezoDaysSince(card.startDate, today: today)
    return min(1, Double(d % 7 + 1) / 7)
}

/// The closed run's one-line report: records first, else the sessions done.
func mezoReportLine(_ r: WireReport?) -> String {
    guard let r else { return "" }
    if let medals = r.records?.medalCount, medals > 0 { return "\(medals) új rekord" }
    if let a = r.adherence, let c = a.completedSessions, let p = a.plannedSessions, p > 0 { return "\(c) / \(p) edzés kész" }
    return ""
}

// MARK: - Buttons and labels

/// The hero's main move: the inverted pill (fill `VK.fg`, ink `VK.ground`) with a small symbol.
struct MezoHeroButton: View {
    let title: String
    let icon: String
    var busy = false
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy { ProgressView().tint(VK.ground) }
                else {
                    Image(systemName: icon).font(.subheadline.weight(.semibold)).accessibilityHidden(true)
                    Text(title).font(.body.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                }
            }
            .foregroundStyle(VK.ground)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Capsule().fill(VK.fg))
            .opacity(enabled ? 1 : 0.45)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

/// A glass circle with „…" (the home's and the detail page's menu).
struct MezoMoreButton: View {
    let label: String
    var size: CGFloat = 44
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "ellipsis").font(.system(size: 17, weight: .semibold)).foregroundStyle(VK.ink)
                .frame(width: size, height: size).glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// „AJÁNLOTT" — the little pill on Boop's own suggestion.
struct MezoRecommendedTag: View {
    let hue: VKHue
    var body: some View {
        Text("AJÁNLOTT").font(.caption2.weight(.bold).monospaced()).foregroundStyle(VK.onHue)
            .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(hue.light))
            .accessibilityLabel("ajánlott")
    }
}

/// One row-shaped door (Boop javasol, Tervezett, Éves terv): a drawn icon, two lines, an arrow.
struct MezoDoorRow: View {
    let icon: String
    let title: String
    let line: String
    var recommended = false
    var tinted = false
    var hue: VKHue = .terheles
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                edzesIcon(icon, hue: hue.strong, size: 20).frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(title).font(.headline).foregroundStyle(VK.ink).lineLimit(2)
                        if recommended { MezoRecommendedTag(hue: hue) }
                    }
                    Text(line).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                    .accessibilityHidden(true)
            }
            .padding(14)
            .background { VKGlass(radius: VK.cardRadius) }
            .vkTint(tinted ? hue.strong : .clear, strength: tinted ? 0.22 : 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title)\(recommended ? ", ajánlott" : ""). \(line)")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Graphics

/// The weeks as bars rising with the plan's load curve, the light week low and pale, each labelled under it.
struct MezoWeekBars: View {
    let loads: [Double]
    let phases: [String]
    var current: Int? = nil
    let hue: VKHue

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            ForEach(Array(loads.enumerated()), id: \.offset) { i, load in
                let light = phases.indices.contains(i) && phases[i] == "Pihenőhét"
                VStack(spacing: 6) {
                    GeometryReader { g in
                        VStack {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 8)
                                .fill(light ? AnyShapeStyle(hue.light.opacity(0.35))
                                            : AnyShapeStyle(LinearGradient(colors: [hue.light, hue.strong], startPoint: .top, endPoint: .bottom)))
                                .overlay(RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(i + 1 == current ? VK.fg : .clear, lineWidth: 1.5))
                                .frame(height: g.size.height * min(1, max(0.12, load)))
                        }
                    }
                    Text(light ? "K" : "\(i + 1)").font(.caption.weight(.semibold).monospaced()).foregroundStyle(VK.ink2)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(loads.count) hét, emelkedő terhelés\(phases.firstIndex(of: "Pihenőhét").map { ", a \($0 + 1). könnyítő" } ?? "")")
    }
}

/// A library card: a template (body map, mini curve, „N×") or a closed run (ring, dates, report line).
struct MezoLibraryCard: View {
    let card: MezoCard
    let report: WireReport?
    let hue: Hue

    private var vh: VKHue { .terheles }

    var body: some View {
        let closed = card.kind == .closed
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                if closed {
                    MezoRing(value: card.adherence, hue: hue, size: 52)
                } else if !card.heat.isEmpty {
                    NKBodyMap(mezoHeat(card), hue: hue, views: .front).frame(width: 40, height: 56).accessibilityHidden(true)
                }
                Spacer(minLength: 0)
                if !closed {
                    MezoTag(text: card.runCount == 0 ? "Új" : "\(card.runCount)×", lit: card.runCount > 0, hue: hue)
                }
            }
            Text(card.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(2)
            Text(closed ? card.dateText : mezoLine(card)).font(.caption).foregroundStyle(VK.ink2).lineLimit(1)
            Spacer(minLength: 0)
            if closed {
                let line = mezoReportLine(report)
                Text(line.isEmpty ? (card.hasReport ? "Zárójelentés" : "Nincs jelentés") : line)
                    .font(.caption.weight(.medium)).foregroundStyle(vh.text).lineLimit(2)
            } else {
                MezoMiniCurve(loads: card.loads, lit: true, height: 22)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { VKGlass(radius: VK.cardRadius) }
        .contentShape(RoundedRectangle(cornerRadius: VK.cardRadius))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(closed
            ? "Lezárt: \(card.title), \(card.dateText)\(card.adherence.map { ", \(Int(($0 * 100).rounded())) százalék kész" } ?? "")"
            : "Sablon: \(card.title), \(mezoLine(card)), \(card.runCount == 0 ? "még nem futott" : "\(card.runCount)-szor futott")")
        .accessibilityHint("Megnyitja; semmi nem indul el")
        .accessibilityAddTraits(.isButton)
    }
}
